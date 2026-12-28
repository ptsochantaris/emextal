import Foundation

/// Regroups streamed reply text into pieces that end at natural pauses, so the speaker gets whole
/// phrases to render.
///
/// Punctuation only counts as a pause once whitespace follows it, which keeps the likes of "2.5",
/// "3:30" and "example.com" in one piece.
nonisolated struct SentenceSplitter {
    struct Piece: Equatable {
        let text: String
        /// Whether this piece finishes a sentence or line, rather than pausing at a comma or similar.
        let endsSentence: Bool
    }

    private static let sentenceEnds: Set<Character> = [":", "!", "?", ".", ")"]
    private static let pauses: Set<Character> = [";", ",", "—"]

    private var buffer = ""

    mutating func ingest(_ text: String) -> [Piece] {
        var pieces = [Piece]()
        for char in text {
            if char.isNewline {
                buffer.append(char)
                pieces.append(take(endsSentence: true))
                continue
            }
            if char.isWhitespace, let last = buffer.last {
                if Self.sentenceEnds.contains(last) {
                    pieces.append(take(endsSentence: true))
                } else if Self.pauses.contains(last) {
                    pieces.append(take(endsSentence: false))
                }
            }
            buffer.append(char)
        }
        return pieces
    }

    /// Whatever is left once the stream ends.
    mutating func finish() -> Piece? {
        buffer.isEmpty ? nil : take(endsSentence: true)
    }

    private mutating func take(endsSentence: Bool) -> Piece {
        defer { buffer.removeAll(keepingCapacity: true) }
        return Piece(text: buffer, endsSentence: endsSentence)
    }
}
