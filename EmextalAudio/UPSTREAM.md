# EmextalAudio — Upstream Provenance & Sync Guide

This package is a **hand-extracted subset** of the Swift sources we actually use from
[`mlx-audio-swift`](https://github.com/Blaizzy/mlx-audio-swift) (branch `main`). It exists so the
app doesn't pull the entire upstream package (and its large transitive dependency graph). The
files here are copies — lightly edited (see *Intentional divergences* below) — not a submodule.

Periodically we do a **sync pass**: diff upstream `main` since the last synced commit, and fold any
changes that touch the files we extracted back into this package. This document records everything
needed to do that quickly.

## Last synced

| | |
|---|---|
| Upstream repo | `https://github.com/Blaizzy/mlx-audio-swift` |
| Upstream branch | `main` |
| **Last synced upstream commit** | `ea001a1087a813abd1d73d7267fb9f807bddb319` |

> When you finish a sync pass, **update the commit hash above** to the upstream `main` HEAD you
> reconciled against. That hash is the `<baseline>` for the next pass.

## File → upstream mapping

Several files were renamed during extraction, so you can't match by filename alone. The original
upstream path for each file is also recorded in its header comment (`// MLXAudio…` module name).
Mapping (paths relative to the upstream repo root):

| Local file | Upstream path |
|---|---|
| `AdaLayerNorm.swift` | `Sources/MLXAudioCodecs/Vocos/Vocos.swift` *(subset: `AdaLayerNorm` only)* |
| `DSP.swift` | `Sources/MLXAudioCore/DSP.swift` *(upstream header still reads `MelSpectrogram.swift`)* |
| `GLMASR.swift` | `Sources/MLXAudioSTT/Models/GLMASR/GLMASR.swift` |
| `GLMASRConfig.swift` | `Sources/MLXAudioSTT/Models/GLMASR/GLMASRConfig.swift` |
| `GLMASRLayers.swift` | `Sources/MLXAudioSTT/Models/GLMASR/GLMASRLayers.swift` |
| `GenerationTypes.swift` | `Sources/MLXAudioCore/Generation/GenerationTypes.swift` |
| `STTGeneration.swift` | `Sources/MLXAudioSTT/Generation.swift` *(subset; match by `STTGenerateParameters`)* |
| `STTAudioChunking.swift` | `Sources/MLXAudioSTT/Models/Qwen3ASR/Qwen3ASR.swift` *(subset: `UncheckedSendableBox` and `splitAudioIntoChunks` only)* |
| `STTOutput.swift` | `Sources/MLXAudioSTT/Models/GLMASR/STTOutput.swift` |
| `SileroVAD.swift` | `Sources/MLXAudioVAD/Models/SileroVAD/SileroVAD.swift` |
| `SileroVADConfig.swift` | `Sources/MLXAudioVAD/Models/SileroVAD/SileroVADConfig.swift` |
| `Soprano.swift` | `Sources/MLXAudioTTS/Models/Soprano/Soprano.swift` |
| `SopranoConfig.swift` | `Sources/MLXAudioTTS/Models/Soprano/SopranoConfig.swift` |
| `SopranoDecoder.swift` | `Sources/MLXAudioTTS/Models/Soprano/SopranoDecoder.swift` |
| `TTSGeneration.swift` | `Sources/MLXAudioTTS/Generation.swift` *(subset; match by `SpeechGenerationModel`)* |
| `TextProcessor.swift` | `Sources/MLXAudioTTS/TextProcessor.swift` |
| `TextUtils.swift` | `Sources/MLXAudioTTS/Models/Soprano/TextUtils.swift` |
| `VADOutput.swift` | `Sources/MLXAudioVAD/VADOutput.swift` |
| `VocosBackbone.swift` | `Sources/MLXAudioCodecs/Vocos/VocosBackbone.swift` |
| `TokenizerLoader.swift` | **Local only — no upstream equivalent.** Bridges `swift-tokenizers` to `MLXLMCommon`; replaces the `swift-tokenizers-mlx` integration package. Do not look for it upstream. |

The models we extract span these upstream targets only: **MLXAudioSTT** (GLM-ASR), **MLXAudioTTS**
(Soprano), **MLXAudioVAD** (SileroVAD), **MLXAudioCore**, **MLXAudioCodecs** (Vocos). Upstream
changes to any *other* model/target (Whisper, Nemo/Nemotron, Parakeet, Voxtral, Irodori, Qwen3-TTS,
Kokoro, Sortformer, …) are irrelevant to us and can be ignored.

## Intentional divergences from upstream

These are deliberate and should be preserved when folding in upstream changes — don't "fix" them
back:

- **Visibility:** types/members are widened to `public` so the app can use them across the package
  boundary.
- **Dependencies trimmed:** the package depends only on `mlx-swift`, `mlx-swift-lm`, and
  `swift-tokenizers`. Notably the direct dependency on `swift-transformers` was removed (see
  `TokenizerLoader.swift`). If an upstream change introduces a new import, prefer re-implementing
  the small piece locally over re-adding a heavy dependency.
- **Still on `MLXLMCommon`:** upstream dropped `mlx-swift-lm` in `92ca66c` (#287) and now carries its
  own copy of the LM layer (KV caches, samplers, `GenerateParameters`, attention helpers) under
  `Sources/MLXAudioCore/`. We don't extract that: the app depends on `mlx-swift-lm` anyway, and
  passes its `GenerateParameters` straight to Soprano. Keep `import MLXLMCommon` where upstream has
  `import MLXAudioCore`. The explicit `kvCacheStart` properties in `GLMASR.swift` and
  `Soprano.swift` exist only because of this.
- **No `Memory.clearCache()` in GLM-ASR:** removed locally because other models may still have GPU
  work in flight.
- **Original headers retained:** the `// MLXAudio…` header comments are kept on purpose — they are
  our provenance breadcrumbs for this mapping.
- **No formatting:** this package is exempt from the repo-wide SwiftFormat config (see the
  `.swiftformat` in this directory with `--disable all`). Formatting these files churns every
  future upstream diff, and the root config's `-header ""` strips the provenance headers above.
  A formatter pass was accidentally run on 2026-07 and reverted; keep the override file in place.
- **Symbol renames to avoid collisions:** because we flatten multiple upstream targets into one
  module, upstream namespacing sometimes has to be applied locally too. Example (sync of
  2026-06: upstream `0c71eba`): GLM-ASR's `WhisperConfig` / `WhisperAttention` /
  `WhisperEncoderLayer` / `WhisperEncoder` were renamed to `GLMASRWhisper…`. Upstream did this to
  avoid clashing with its new Whisper model family; we don't extract that family, but we mirror the
  rename to keep diffs clean.

## Sync procedure

```sh
# 1. Clone upstream (blobless clone is fast and enough for diffing).
git clone --filter=blob:none https://github.com/Blaizzy/mlx-audio-swift.git /tmp/mlx-audio-swift
cd /tmp/mlx-audio-swift

BASELINE=ea001a1087a813abd1d73d7267fb9f807bddb319   # <-- "Last synced" commit above
HEAD=$(git rev-parse HEAD)

# 2. See which upstream files changed, then intersect with the mapping table above.
git diff --name-only $BASELINE..$HEAD

# 3. For each affected mapped file, read the actual diff and fold relevant changes in,
#    preserving the intentional divergences listed above.
git diff $BASELINE..$HEAD -- Sources/MLXAudioSTT/Models/GLMASR/GLMASRLayers.swift   # etc.
```

Then, back in this package:
- Apply the changes to the corresponding local files.
- Sanity-check with Xcode (`XcodeRefreshCodeIssuesInFile` on edited files, or a full `BuildProject`).
- **Update the "Last synced" commit hash** in this document to `$HEAD` — in *two* places: the table
  above and the `BASELINE=` line in the snippet. Edit those two literally; do **not** do a
  find-and-replace-all of the old hash across this file, or you'll also rewrite the History row that
  legitimately records it (this happened in the 2026-08-24 and 2026-09-04 passes and had to be
  repaired).
- Commit with a message noting the upstream range synced.

## History

| Date | Synced to upstream | Notes |
|---|---|---|
| 2026-06-14 | `856e04afb3c6eb931d92bb0d6ae7bbfbdfa89b15` | Initial extraction (`dfd3df4` in this repo). |
| 2026-06-20 | `3f6b0553188a921f635df54b5e20442001037336` | First maintenance pass. Only GLM-ASR `Whisper*` → `GLMASRWhisper*` rename affected us; everything else upstream was in non-extracted models. |
| 2026-07-04 | `580e952adda0cd6bdc5c04f402822adbb61525c8` | No-op sync: none of our extracted files changed upstream (9 commits, all in non-extracted models/codecs). Noted but did not extract the new `MLXAudioVAD/SpeechSegmenter.swift` (batch VAD segmentation on top of SileroVAD; app uses streaming VAD instead). Also reverted an accidental formatter pass and added the `.swiftformat` override. |
| 2026-08-10 | `4266f988d170a83017d1e82e2e4654602f277f1d` | 17 commits upstream; only two mapped files touched, both purely additive. `GenerationTypes.swift`: new `AudioGeneration.progress(Double)` case (for models with a deterministic step count) plus a doc-comment change on `.audio` — no exhaustive switch over the enum exists here, so adding the case is safe. `STTGeneration.swift`: new `kvBits` / `kvGroupSize` / `quantizedKVStart` params on `STTGenerateParameters`. Both are unused by the models we extract (the KV-quantization params are consumed by the new MOSS-Transcribe-Diarize model, `.progress` by OmniVoice) — folded in anyway to keep future diffs clean. Everything else upstream was in non-extracted models (new MOSS-Transcribe-Diarize and IndexTTS, plus Voxtral/Whisper/Nemotron/Fish/Chatterbox/Qwen3 fixes). Upstream `Package.swift` dependency requirements unchanged, so no manifest work here. |
| 2026-08-24 | `cae704f53bc32a3d0b606823828fbc5bedaaf388` | No-op sync. Upstream has been quiet: a single commit since the last pass, touching only `MLXAudioTTS/Models/StyleTTS2/Kokoro/KokoroModel.swift` (new `generateWithDurations` exposing per-phoneme durations). Kokoro is not extracted, and the change is self-contained — no shared protocol (`SpeechGenerationModel`) or shared type was touched, so nothing rippled into our files. No local edits beyond this record; no build needed. |
| 2026-09-04 | `bf14ae0c26e4e85553dd989571cae29d70fa6735` | 5 commits upstream; one mapped file touched: `DSP.swift`, from the Qwen3-ASR mel-frontend fix (`#247`). `hanningWindow` gained a `periodic:` flag and `computeMelSpectrogram` gained `melScale:` / `hannPeriodic:`, threading the scale through to `melFilters`. **All three new params default to the old behaviour** (`.htk`, non-periodic), so GLM-ASR's `computeMelSpectrogram` call is byte-for-byte unaffected — this is API surface for Whisper-style front-ends we don't extract, folded in to keep diffs clean. Local `MelScale` / `melFilters(melScale:)` already existed, so no new plumbing was needed. Everything else upstream was non-extracted: new BreezeTTS model (plus its registration in `TTSModel.swift`, which is the TTS loader and not mapped — `SpeechGenerationModel` lives in the untouched `Generation.swift`), FireRedASR2/SenseVoice/Qwen3-ASR fixes, and a `Package.swift` README exclusion for upstream's `MLXAudioVAD` target that our flat manifest doesn't need. |
| 2026-09-24 | `01dec7c9bdce3088a6b6b7ab9f2e403458195efb` | No-op sync. 5 commits upstream, none touching a mapped file: new Spark-TTS model (`MLXAudioTTS/Models/Spark/**`, plus its registration in the unmapped `TTSModel.swift` loader — a `"spark"`/`"spark_tts"` case and a `qwen2`→`spark` fallback-name override) and three VoxtralRealtime streaming-decoder optimisations (`#263`–`#265`). No shared type or protocol was touched, so nothing rippled into our files. Upstream `Package.swift` added the `MLXFFT` product to its `MLXAudioTTS` target for `SparkMel.swift`; nothing we extract uses FFT, so our flat manifest needs no change. No local edits beyond this record; no build needed. |
| 2026-12-28 | `ea001a1087a813abd1d73d7267fb9f807bddb319` | Large pass: 130 commits upstream, nine mapped files touched, folded in with a three-way merge per file. **GLM-ASR:** audio over 30 s is now split at quiet points and transcribed in chunks (`#365`; needs the new local `STTAudioChunking.swift`), streaming runs off the calling thread and honours cancellation (`#349`), attention goes through `attentionWithCacheUpdate`. Chunking only applies to the `generationParameters:` overloads, so `Mic.swift` now calls those; it previously used the plain overload, which stopped at 128 tokens. **DSP:** `computeMelSpectrogram` drops the last centred frame to match `WhisperFeatureExtractor` (`#363`); this does change GLM-ASR's input. **Soprano:** text normaliser fixes for ordinals, decimals, times, phone numbers, `<=`/`>=`, dashes, curly quotes and accented letters (`#358`, `#377`, `#394`, `#408`–`#410`, `#415`). **Concurrency:** `MaterializedArray` replaces `MLXArray` in `AudioGeneration.audio`, `SpeechGenerationModel` and `DiarizationOutput` (`#360`), and `SileroVADStreamingState` is no longer `Sendable`. Not taken: upstream's own LM layer (see *Intentional divergences*) and everything in non-extracted models. Checked with a Soprano → GLM-ASR round trip on 40 s of speech. |
