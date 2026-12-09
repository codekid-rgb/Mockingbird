# Mockingbird

A local-first macOS lecture companion. Mockingbird records permitted classes, transcribes speech on-device, organizes editable Markdown notes, and makes past lessons searchable.

## Status

The repository is being bootstrapped as a native Swift application. The initial milestone establishes the macOS app shell, menu-bar status, local audio capture, and recoverable session storage. The current transcription milestone adds Apple's on-device SpeechAnalyzer post-recording file pipeline, an offline speech-asset preparation action, timestamped transcript viewing, full-text search across transcripts and notes, a separate editable Markdown notes document for every lecture, and Markdown/JSON/plain-text export. Original audio can also be played back in the lecture detail view with a seekable timeline, adjustable playback speed from 0.75× to 2×, and transcript timestamps that jump directly to their corresponding audio positions. Recordings can be exported, lecture folders can be opened directly in Finder, and lectures can be deleted with their associated local files. A Settings pane lets users choose English (Canada), English (United States), or French (Canada) for speech recognition. The menu-bar panel can start a recording with a title and subject without opening the main window. The session library groups lectures by subject and supports deleting a lecture and its local files with an explicit confirmation; titles and subjects can be edited after recording, and recordings show elapsed time. Failed or interrupted transcription can be retried while the original audio remains available. Completed recordings are transcribed automatically when the model is available. Live partial transcription, speaker diarization, local language models, and note intelligence remain subsequent milestones.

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

All session data is stored locally under:

`~/Library/Application Support/Mockingbird/Sessions/`

A session stores its audio and metadata locally. No audio is uploaded. The app shows a persistent red recording indicator in the menu bar while capture is active.

Recording must only be used where permitted by applicable law, school policy, and the people involved. A one-time recording-responsibility notice is planned; Mockingbird does not interrupt every session with a confirmation dialog.

## Design principles

1. Recording reliability and recoverable data come before AI features.
2. Original captured audio and original transcription are preserved separately from AI-generated notes.
3. AI-generated interpretations and uncertain material must be distinguishable from verbatim lecture content.
4. Models run locally; model assets are installed before offline use.
5. Notes are ordinary Markdown and remain usable without Mockingbird.
