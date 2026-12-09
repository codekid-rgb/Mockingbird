# Mockingbird

A local-first macOS class companion. Mockingbird records permitted classes, transcribes speech on-device, organizes editable Markdown notes, and makes past classes searchable.

## Branding

Mockingbird uses a vintage-inspired bird badge in the library, menu-bar panel, and menu-bar label. The app sets its Dock icon from the same SwiftUI mark at launch. The visual direction is a restrained navy, sky-blue, and warm-cream recording-studio emblem.

## Current features

- Native SwiftUI macOS app with a menu-bar capture panel and persistent red recording indicator.
- Dashboard with class-library statistics, recent classes, a prominent new-class workflow, and direct access to cross-class study Q&A.
- Class library grouped by subject, with search across class names, subjects, transcripts, and notes.
- Local microphone capture to CAF audio, session metadata, interrupted-recording recovery, and cleanup if recording setup fails.
- Live partial captions during recording using Apple's on-device Speech Recognition when the selected language supports it.
- Automatic post-recording transcription using Apple's on-device SpeechAnalyzer / SpeechTranscriber on macOS 26 or later.
- Offline speech-asset preparation and language selection for English (Canada), English (United States), and French (Canada).
- Separate Overview, Notes, Transcript, and AI Summary workspaces for each class.
- Editable class metadata and Markdown notes.
- Timestamped transcript segments; selecting a timestamp starts playback at that point.
- Optional local speaker diarization can run after transcription using FluidAudio's Core ML pipeline; enable it in Settings when you want speaker labels. It is off by default so first-class recording/transcription is not delayed by downloading diarization models.
- Local OpenAI-compatible inference integration (llama.cpp or Ollama) for class summaries and cross-class question answering. Configure the endpoint and model in Settings; no hosted AI service is required, and requests are sent only to the endpoint you configure.
- Cross-class Q&A retrieves relevant excerpts from saved transcripts and notes and asks the local model to answer with class/date/timestamp citations. It reports when the library has no matching excerpts. Retrieval currently uses local keyword overlap to rank transcript segments and note paragraphs (up to 18 excerpts), not vector embeddings; the exact retrieved excerpts are shown below each answer for checking.
- In-app audio playback, seekable timeline, 15-second rewind, 30-second skip, and playback rates from 0.5× to 2×.
- Transcript search, Markdown/JSON/plain-text transcript export, summary and notes export, and original audio export.
- Open class folders in Finder and delete classes with an explicit confirmation.
- Local storage errors and transcription progress/status are surfaced in the UI.

## Implementation notes

Live partial captions use the macOS Speech Recognition permission and request on-device recognition. If the system does not support on-device recognition for the chosen locale, recording continues and the limitation is shown; post-recording transcription remains available. Automatic speaker diarization runs after transcription using FluidAudio's local Core ML models and can be disabled in Settings.

Local summaries and cross-class Q&A require an OpenAI-compatible inference server (for example, llama.cpp's server or Ollama's OpenAI-compatible API) with a model loaded. The fresh-install default is Ollama at `http://127.0.0.1:11434` with model `qwen3.5:4b`. In Settings → Speech & study AI, use **Discover Ollama models** to list installed models and see which are currently loaded, select a model from the list, and use **Test connection** to verify generation. The endpoint field remains compatible with other OpenAI-compatible servers; for llama.cpp, enter that server's base URL. Existing saved endpoint/model preferences are preserved. The server can run on this Mac or on another computer on your private LAN; for a LAN server, enter that machine's reachable address. The model is not bundled with the app.

Speaker diarization is optional and off by default. When enabled, it runs locally after the transcript is created. FluidAudio downloads and compiles its Core ML diarization models on first use; this requires an internet connection once. Diarization is an estimate, not guaranteed identity recognition, and the transcript UI lets you correct labels. The current offline pipeline maps diarization time ranges onto transcript segments.

## Requirements

- macOS 15 or later for the base app. Apple's SpeechAnalyzer transcription requires macOS 26 or later; the intended primary machine is an Apple Silicon Mac running macOS 27.
- Xcode with the matching macOS SDK and Swift toolchain.
- Microphone access.

## Before your first class

1. Open Mockingbird and allow microphone access when macOS asks.
2. On the dashboard, choose **Prepare** under speech recognition and wait for the language assets to finish downloading. Do this while online; it avoids a first-time model download after class.
3. Make a short test recording, stop it, and confirm that audio appears in the class folder and a transcript is generated.
4. AI summaries and cross-class Q&A are optional; configure Ollama later if you want them. Recording and on-device transcription do not require Ollama.
5. Keep the Mac connected to power for long classes. Mockingbird prevents idle sleep while recording, but cannot protect against a drained battery, a crash, or a forced shutdown.

For the most dependable first class, leave automatic speaker diarization off until you have confirmed the basic recording and transcription workflow. Enable it later in Settings if you need speaker labels.

## Build and run

Open `Package.swift` in Xcode, or run:

```sh
swift build
swift run
```

To build a local `.app` bundle with the microphone privacy description included:

```sh
bash Scripts/build-app.sh
open dist/Mockingbird.app
```

The generated `.app` is unsigned. Signing and notarization are release tasks.

## Data and privacy

All class data is stored locally under:

`~/Library/Application Support/Mockingbird/Sessions/`

Each class has its own folder containing the original audio, metadata, transcript files (when available), editable `notes.md`, and generated `summary.md` files. Original audio is never sent to the language model. Summary generation sends transcript text to the model endpoint you configured; cross-class Q&A sends only the retrieved transcript and note excerpts. If you configure a server on another computer, that text travels over your network to that machine. The app shows a persistent red recording indicator in the menu bar while capture is active.

Recording must only be used where permitted by applicable law, school policy, and the people involved. Mockingbird relies on macOS microphone permission and does not add a separate per-class confirmation prompt.

## Design principles

1. Recording reliability and recoverable data come before AI features.
2. Original captured audio and original transcription are preserved separately from AI-generated notes.
3. AI-generated interpretations and uncertain material must be distinguishable from verbatim class content.
4. Speech and diarization models run on-device; the language model runs on this Mac or a private-LAN inference host configured by the user.
5. Notes are ordinary Markdown and remain usable without Mockingbird.
