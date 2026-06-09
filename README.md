# VoiceDictation (minimal)

A tiny, fully local macOS menu-bar dictation app. Press a hotkey, speak, and
your words are typed into whatever app you're focused on — transcribed
**on-device** with the Apple Neural Engine. No cloud, no account, no network.

This is the **minimal open-source core**: record → transcribe → insert. That's it.

## Features
- Global hotkey **⌥Space** to start/stop dictation
- On-device English transcription via [WhisperKit](https://github.com/argmaxinc/WhisperKit) (`base.en`)
- Floating glass HUD with a live waveform
- Text inserted into any app via the clipboard + synthetic ⌘V
- Menu-bar only (no Dock icon)

## Requirements
- macOS 13 (Ventura) or later
- Apple Silicon recommended (Neural Engine); Intel falls back to GPU/CPU
- Swift 6 toolchain (Xcode 16 / Command Line Tools)

## Build & run
```sh
./build.sh          # builds VoiceDictation.app and ad-hoc signs it
open VoiceDictation.app
```
On first launch, grant **Microphone** and **Accessibility** permissions when
prompted. Then focus any text field, press **⌥Space**, speak, and press
**⌥Space** again.

> First transcription is slow (~10–15s) the first time a model runs — macOS is
> compiling the model for the Neural Engine. It's cached after that.

## How it works
| File | Role |
|---|---|
| `AppDelegate` | Coordinator + state machine |
| `AudioRecorder` | Mic capture (AVAudioEngine) + live level |
| `WhisperTranscriber` | On-device speech-to-text (WhisperKit) |
| `TextInjector` | Clipboard + synthetic ⌘V into the focused app |
| `HotkeyManager` | Global ⌥Space hotkey (Carbon) |
| `RecordingOverlayPanel` / `OverlayContentView` | Floating HUD |
| `PermissionOnboardingWindow` | First-run permission flow |

## License
MIT — see `LICENSE`.
