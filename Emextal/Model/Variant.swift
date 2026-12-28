import Foundation
import MLX

extension Model {
    static let gb: Int64 = 1024 * 1024 * 1024

    enum Architecture {
        case llm, vlm

        var supportsImageInputs: Bool {
            switch self {
            case .llm: false
            case .vlm: true
            }
        }
    }

    enum Variant: Identifiable {
        case qwen4moe,
             qwen36regular,
             qwen36moe,
             qwen36deckard,
             qwen38regular,
             qwen3coderNext,
             gptOss,
             gptOssLarge,
             nemotron3,
             smol,
             llama,
             gemma4,
             bonsai25

        var repoId: String {
            switch self {
            case .bonsai25: "prism-ml/Ternary-Bonsai-2.5-27B-mlx-2bit"
            case .qwen4moe: "mlx-community/Qwen4-35B-A3B-4bit"
            case .qwen38regular: "mlx-community/Qwen3.8-27B-OptiQ-4bit"
            case .qwen36regular: "mlx-community/Qwen3.6-27B-OptiQ-4bit"
            case .qwen36moe: "mlx-community/Qwen3.6-35B-A3B-OptiQ-4bit"
            case .qwen3coderNext: "mlx-community/Qwen3-Coder-Next-4bit"
            case .gptOss: "txgsync/gpt-oss-20b-Derestricted-mxfp4-mlx"
            case .nemotron3: "mlx-community/NVIDIA-Nemotron-3-Nano-30B-A3B-OptiQ-4bit"
            case .smol: "mlx-community/SmolLM3-3B-4bit"
            case .llama: "mlx-community/Llama-3.3-70B-Instruct-4bit"
            case .gemma4: "mlx-community/gemma-4-31B-it-qat-OptiQ-4bit"
            case .gptOssLarge: "txgsync/gpt-oss-120b-Derestricted-mxfp4-mlx"
            case .qwen36deckard: "mlx-community/Qwen3.6-40B-Claude-4.6-Opus-Deckard-Heretic-Uncensored-Thinking-8bit"
            }
        }

        var recommended: Bool {
            self == .qwen38regular
        }

        private var defaultPrompt: String {
            switch self {
            case .qwen3coderNext:
                "You are an AI coding assistant"
            case .gemma4, .gptOss, .gptOssLarge, .llama, .nemotron3, .qwen36deckard, .qwen36moe, .qwen36regular, .smol, .qwen38regular, .qwen4moe, .bonsai25:
                "You are a conversational AI chatbot"
            }
        }

        var originalRepoUrl: URL {
            URL(string: "https://huggingface.co/\(repoId)")!
        }

        var sizeDescription: String {
            switch self {
            case .qwen3coderNext: "44.8 GB"
            case .qwen36regular: "26.2 GB"
            case .qwen36moe: "21.6 GB"
            case .gptOss: "13.8 GB"
            case .nemotron3: "22.1 GB"
            case .smol: "1.8 GB"
            case .gptOssLarge: "65.2 GB"
            case .llama: "39.7 GB"
            case .gemma4: "18.4 GB"
            case .qwen36deckard: "41.5 GB"
            case .qwen38regular: "20.7 GB"
            case .bonsai25: "8.9 GB"
            case .qwen4moe: "32.2 GB"
            }
        }

        var memoryEstimate: Int64 {
            switch self {
            case .qwen3coderNext: 44 * gb
            case .qwen36regular: 26 * gb
            case .qwen38regular: 26 * gb // TODO
            case .qwen36moe: 22 * gb
            case .gptOss: 18 * gb
            case .nemotron3: 22 * gb
            case .smol: 4 * gb
            case .gptOssLarge: 66 * gb
            case .llama: 39 * gb
            case .gemma4: 23 * gb
            case .qwen36deckard: 42 * gb
            case .bonsai25: 12 * gb
            // Well under the download size: 11.5 GB of it is n-gram lookup tables, which mlx-swift-lm leaves
            // on disk when the checkpoint is larger than the GPU working set. Macs with room load them too.
            case .qwen4moe: 22 * gb
            }
        }

        var memoryStrings: (used: String, max: String, system: String) {
            let bytes = memoryBytes
            return (memoryFormatter.format(bytes.used),
                    memoryFormatter.format(bytes.max),
                    memoryFormatter.format(Int64(bytes.systemTotal)))
        }

        var memoryBytes: (used: Int64, max: Int64, systemTotal: UInt64) {
            (Int64(Memory.activeMemory),
             Int64(Memory.memoryLimit),
             ProcessInfo.processInfo.physicalMemory)
        }

        var aboutText: String {
            switch self {
            case .qwen4moe: "The latest Qwen mixture-of-experts model. On smaller Macs, part of it is read from disk as needed."
            case .qwen3coderNext, .qwen36moe, .qwen36regular, .qwen38regular: "A consistently well regarded all-round model by users and benchmarks."
            case .qwen36deckard: "Qwen 3.6 uncensored and trained on Deckard/PDK, and Claude 4.6 Opus Distill"
            case .gptOss: "Compact version of OpenAI's open-weight language model."
            case .nemotron3: "Nvidia's full nemotron 3 model."
            case .smol: "A very capable mini-model by HuggingFace, currently with the top performance in the compact model range."
            case .llama: "The regular version of the latest Llama-3 model from Meta."
            case .gemma4: "The latest Gemma 4 model."
            case .gptOssLarge: "Full version of OpenAI's open-weight language model."
            case .bonsai25: "Qwen 3.8 squeezed into ternary weights by Prism ML, at a fraction of the usual size."
            }
        }

        /// The model's native maximum context length (`max_position_embeddings`), used as the ceiling
        /// for the user-adjustable context-size slider. Verified against each repo's config.json.
        var maxContextTokens: Int {
            switch self {
            case .gemma4, .nemotron3, .qwen3coderNext, .qwen36deckard, .qwen36moe, .qwen36regular, .qwen38regular, .bonsai25: 262_144
            case .qwen4moe: 1_048_576
            case .gptOss, .gptOssLarge, .llama: 131_072
            case .smol: 65536
            }
        }

        var warningBeforeStart: Bool {
            (memoryEstimate + Model.gb) > Memory.memoryLimit
        }

        private var defaultTopK: Int {
            switch self {
            case .nemotron3, .qwen3coderNext:
                40
            case .gptOss, .gptOssLarge, .llama, .qwen36deckard, .qwen36moe, .qwen36regular, .smol, .qwen38regular, .qwen4moe, .bonsai25:
                20
            case .gemma4:
                64
            }
        }

        private var defaultTopP: Float {
            switch self {
            case .gemma4, .nemotron3, .qwen3coderNext, .qwen4moe:
                0.95
            case .gptOss, .gptOssLarge, .llama, .qwen36deckard, .qwen36moe, .qwen36regular, .smol, .qwen38regular, .bonsai25:
                0.8
            }
        }

        private var defaultMinP: Float {
            0.0
        }

        private var defaultTemperature: Float {
            switch self {
            case .gemma4, .nemotron3, .qwen3coderNext, .qwen4moe:
                1.0
            case .gptOss, .gptOssLarge, .llama, .qwen36deckard, .qwen36moe, .qwen36regular, .smol, .qwen38regular, .bonsai25:
                0.7
            }
        }

        private var defaultRepeatPenatly: Float {
            1.0
        }

        private var defaultFrequencyPenalty: Float {
            switch self {
            case .nemotron3, .qwen3coderNext, .qwen4moe:
                0.0
            case .gemma4, .gptOss, .gptOssLarge, .llama, .qwen36deckard, .qwen36moe, .qwen36regular, .smol, .qwen38regular, .bonsai25:
                0.7
            }
        }

        var supportsQuantisation: Bool {
            switch self {
            case .gptOss, .gptOssLarge, .qwen4moe:
                false
            case .gemma4, .llama, .nemotron3, .qwen3coderNext, .qwen36deckard, .qwen36moe, .qwen36regular, .smol, .qwen38regular, .bonsai25:
                true
            }
        }

        /// Whether the context can be capped to a rotating window. Qwen 4 refuses to run with one.
        var supportsContextWindow: Bool {
            self != .qwen4moe
        }

        var supportsThinkingSwitch: Bool {
            switch self {
            case .gemma4, // TODO: implement on system prompt for gemma4
                    .nemotron3, .qwen36deckard, .qwen36moe, .qwen36regular, .smol, .qwen38regular, .qwen4moe, .bonsai25:
                true
            case .gptOss, .gptOssLarge, .llama, .qwen3coderNext:
                false
            }
        }

        private var defaultEnableThinking: Bool {
            false
        }

        private var defaultPresentPenalty: Float {
            switch self {
            case .nemotron3, .qwen3coderNext, .qwen4moe:
                1.0
            case .gemma4, .gptOss, .gptOssLarge, .llama, .qwen36deckard, .qwen36moe, .qwen36regular, .smol, .qwen38regular, .bonsai25:
                1.5
            }
        }

        var architecture: Architecture {
            switch self {
            case .gptOss, .gptOssLarge, .llama, .nemotron3, .qwen3coderNext, .smol:
                .llm
            case .gemma4, .qwen36deckard, .qwen36moe, .qwen36regular, .qwen38regular, .qwen4moe, .bonsai25:
                .vlm
            }
        }

        var acceptsSystemPrompt: Bool {
            switch self {
            case .qwen3coderNext:
                false
            case .gemma4, .gptOss, .gptOssLarge, .llama, .nemotron3, .qwen36deckard, .qwen36moe, .qwen36regular, .smol, .qwen38regular, .qwen4moe, .bonsai25:
                true
            }
        }

        var displayName: String {
            switch self {
            case .qwen4moe: "Qwen 4 (MoE)"
            case .qwen38regular: "Qwen 3.8 Regular"
            case .qwen36regular: "Qwen 3.6 Regular"
            case .qwen36moe: "Qwen 3.6 (MoE)"
            case .qwen36deckard: "Qwen 3.6 Deckard"
            case .qwen3coderNext: "Qwen 3 Coder Next"
            case .gptOss: "GPT OSS Compact"
            case .nemotron3: "Nemotron 3"
            case .smol: "SmolLM 2"
            case .gptOssLarge: "GPT OSS Regular"
            case .llama: "Llama 3.3"
            case .gemma4: "Gemma 4"
            case .bonsai25: "Ternary Bonsai 2.5"
            }
        }

        var detail: String {
            switch self {
            case .qwen4moe: "35b params MoE"
            case .qwen38regular: "27b params, OptiQ variant"
            case .bonsai25: "27b params, ternary 2-bit"
            case .qwen36moe: "35b params MoE, OptiQ variant"
            case .qwen36regular: "27b params, OptiQ variant"
            case .qwen36deckard: "40b params"
            case .qwen3coderNext: "80b params"
            case .gptOss: "20b params"
            case .nemotron3: "30b params, OptiQ variant"
            case .smol: "1.7b params"
            case .gptOssLarge: "117b params"
            case .llama: "70b params"
            case .gemma4: "31b params, OptiQ variant"
            }
        }

        var id: String {
            switch self {
            case .qwen4moe: "7D1B0C52-3E8F-4A96-B2D4-95F6E0A7C318"
            case .qwen38regular: "E5816E2F-DB29-4A48-B7AB-0C4CFE0791FB"
            case .qwen36regular: "A16F4CE6-CC01-4EBC-9444-EC07E80FCA5C"
            case .qwen36moe: "231FF4DE-ECD2-45A1-87B5-79084B0ECFBF"
            case .qwen3coderNext: "A6D0B2BC-7C5E-4692-8ABA-8779D57665AC"
            case .gptOss: "CD9DF04E-A0A7-4EAE-803F-80BCB173040E"
            case .nemotron3: "D9AAF39E-DE93-44C8-A613-71756BB5C57E"
            case .smol: "650C7684-B76F-42CE-9EAD-8BCC4BD9C247"
            case .gptOssLarge: "D45DB369-0F20-490C-A18B-9989DB487879"
            case .llama: "73476AA8-9D1E-444C-B6C0-140A4682A67D"
            case .gemma4: "5B90E2EA-A97F-4AF5-BF99-F4E1C684D7D5"
            case .qwen36deckard: "8286D907-F97A-43C1-B046-2162D0CEE654"
            case .bonsai25: "3F6C2A9E-7B41-4D8A-9E25-C1D07A4B8F63"
            }
        }

        var defaultParams: Params {
            Params(
                topK: defaultTopK,
                topP: defaultTopP,
                minP: defaultMinP,
                systemPrompt: defaultPrompt,
                temperature: defaultTemperature,
                repeatPenatly: defaultRepeatPenatly,
                frequencyPenatly: defaultFrequencyPenalty,
                presentPenatly: defaultPresentPenalty,
                enableThinking: defaultEnableThinking,
                cacheStrategy: supportsQuantisation ? .quantized(bits: 8) : .unbounded
            )
        }
    }
}
