import Foundation
import MLXLMCommon

/// Owns the language-model inference behind a reply: building the chat session from the installed
/// model, and turning a prompt into a stream of display- and speech-ready tokens.
///
/// `Conversation` coordinates with it the same way it does with `Mic` and `Speaker` — it feeds the
/// input and consumes the resulting async stream, while the raw decoding and token parsing stay in
/// here rather than being woven into the conversation hub.
final class Brain {
    private let model: Model

    /// Held here so the memory is freed when the conversation ends.
    private var modelContainer: ModelContainer?

    init(model: Model) {
        self.model = model
    }

    deinit {
        log("\(Self.self) deinit")
    }

    /// Downloads (if needed) and loads the language model into memory, reporting into the supplied
    /// parent progress. Must complete before `makeSession` can produce a session.
    func install(parentProgress: Progress, progressCount: Int64, detailHandler: (@MainActor (String?) -> Void)? = nil) async throws {
        modelContainer = try await model.install(parentProgress: parentProgress, progressCount: progressCount, detailHandler: detailHandler)
    }

    /// Builds a fresh chat session seeded with prior history. Returns `nil` if the model isn't
    /// installed yet.
    func makeSession(history: [Chat.Message]) -> ChatSession? {
        guard let modelContainer else {
            log("Warning: The model is not installed.")
            return nil
        }
        return ChatSession(
            modelContainer,
            history: history,
            generateParameters: model.params.mlx,
            additionalContext: model.additionalContext
        )
    }

    enum ReplyPart {
        /// Part of the model's private reasoning, wrapped in `<think>` tags for the log to render.
        case thinking(String)
        /// Part of the answer itself.
        case answer(SentenceSplitter.Piece)
        /// Generation stopped with an error.
        case failure(any Error)
    }

    /// Streams a reply to `text`. The package separates each model family's reasoning from its answer;
    /// this puts the reasoning back between `<think>` tags, which is how the log stores and shows it.
    ///
    /// Cancelling the task that consumes the returned stream tears the generation down promptly: the
    /// generation task is unstructured, so it doesn't get cancelled on its own; the stream's
    /// `onTermination` (which fires on normal completion *and* on consumer cancellation) forwards the
    /// cancellation so reset/barge-in doesn't block until the full reply generates.
    func reply(in session: ChatSession, to text: String, images: [UserInput.Image]) -> AsyncStream<ReplyPart> {
        let (stream, continuation) = AsyncStream.makeStream(of: ReplyPart.self)

        let task = Task {
            var splitter = SentenceSplitter()
            var isThinking = false

            func endThinking() {
                if isThinking {
                    continuation.yield(.thinking("\n</think>\n\n"))
                    isThinking = false
                }
            }

            var failure: (any Error)?

            do {
                for try await item in session.streamDetails(to: text, images: images, videos: []) {
                    switch item {
                    case let .reasoning(thought):
                        if !isThinking {
                            if let piece = splitter.finish() {
                                continuation.yield(.answer(piece))
                            }
                            continuation.yield(.thinking("<think>\n"))
                            isThinking = true
                        }
                        continuation.yield(.thinking(thought))

                    case let .chunk(chunk):
                        endThinking()
                        for piece in splitter.ingest(chunk) {
                            continuation.yield(.answer(piece))
                        }

                    case .info, .rejectedToolCall, .steering, .toolCall:
                        break
                    }
                }
            } catch {
                if !(error is CancellationError) {
                    log("Warning: Reply generation failed: \(error)")
                    failure = error
                }
            }

            endThinking()
            if let piece = splitter.finish() {
                continuation.yield(.answer(piece))
            }
            if let failure {
                continuation.yield(.failure(failure))
            }
            continuation.finish()
        }

        continuation.onTermination = { _ in
            task.cancel()
        }

        return stream
    }
}
