# Mockingbird

A local-first macOS class companion. Mockingbird records permitted classes, transcribes speech on-device, organizes editable Markdown notes, and makes past classes searchable.

## Current features

- Native SwiftUI macOS app with a menu-bar capture panel and persistent red recording indicator.
- Dashboard with class-library statistics, recent classes, and a prominent new-class recording workflow.
- Class library grouped by subject, with search across class names, subjects, transcripts, and notes.
- Local microphone capture to CAF audio, session metadata, interrupted-recording recovery, and cleanup if recording setup fails.
- Automatic post-recording transcription using Apple's on-device SpeechAnalyzer / SpeechTranscriber on macOS 26 or later.
- Offline speech-asset preparation and language selection for English (Canada), English (United States), and French (Canada).
- Separate Overview, Notes, and Transcript workspaces for each class.
- Editable class metadata and Markdown notes.
- Timestamped transcript segments; selecting a timestamp starts playback at that point.
- In-app audio playback, seekable timeline, 15-second rewind, 30-second skip, and playback rates from 0.5× to 2×.
- Transcript search, Markdown/JSON/plain-text transcript export, notes export, and original audio export.
- Open class folders in Finder and delete classes with an explicit confirmation.
- Local storage errors and transcription progress/status are surfaced in the UI.

## Planned milestones

Live partial transcription during recording, speaker diarization and speaker renaming, richer transcript/topic navigation, local language-model summaries and study materials, and question answering across class notes are not yet implemented. The current transcription pipeline runs after a recording is stopped; the app does not claim to identify speakers or generate AI interpretations.

## Requirements

- macOS 15 or later for the base app. Apple's SpeechAnalyzer transcription requires macOS 26 or later; the intended primary machine is an Apple Silicon Mac running macOS 27.
- Xcode with the matching macOS SDK and Swift toolchain.
- Microphone access.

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

Each class has its own folder containing the original audio, metadata, transcript files (when available), and editable `notes.md`. No audio is uploaded. The app shows a persistent red recording indicator in the menu bar while capture is active.

Recording must only be used where permitted by applicable law, school policy, and the people involved. Mockingbird relies on macOS microphone permission and does not add a separate per-class confirmation prompt.

## Design principles

1. Recording reliability and recoverable data come before AI features.
2. Original captured audio and original transcription are preserved separately from AI-generated notes.
3. AI-generated interpretations and uncertain material must be distinguishable from verbatim class content.
4. Models run locally; model assets are installed before offline use.
5. Notes are ordinary Markdown and remain usable without Mockingbird.
