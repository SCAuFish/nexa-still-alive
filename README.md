# Still Alive

A daily emotional check-in app built with Flutter. Speak into your phone, and an on-device LLM analyzes your emotional state and responds with a personalized message — all running locally on the Qualcomm NPU via the Nexa SDK.

## What the App Does

1. **Tap to talk** — the user taps the screen to begin a voice check-in (up to 21 seconds).
2. **Speech-to-text** — Android's native `SpeechRecognizer` transcribes the user's speech in real time.
3. **Emotion classification & response** — the transcription is sent to an on-device LLM (LFM2.5-1.2B) running on the Qualcomm NPU. The model classifies the user's emotional state into one of five categories and generates a short, personalized response.
4. **Animated result** — the app displays an expressive character face matching the detected emotion, along with the LLM's message streamed word-by-word.

### Emotional States

| State | Meaning |
|---|---|
| **death** | Completely exhausted, burned out |
| **sad** | Feeling down, melancholic |
| **vitality** | Energetic, happy, feeling alive |
| **fighting** | Determined, pushing through challenges |
| **heartbroken** | Emotionally hurt, grieving |

### Personality Roles

Users can choose a response personality in settings:
- **Roasting** — sarcastic, witty friend who roasts you
- **Caring** — warm, supportive friend who checks in gently
- **Custom** — user-defined system prompt

## How to Build and Run

### Prerequisites

- Flutter SDK (stable channel)
- Android SDK with NDK (minSdk 27, arm64-v8a only)
- A Qualcomm Snapdragon device with NPU support (tested on Snapdragon 8 Elite / SM8750)
- Java 17

### Steps

```bash
# 1. Clone the repository
git clone <repo-url>
cd still_alive

# 2. Install Flutter dependencies
flutter pub get

# 3. Connect your Android device via USB (ensure USB debugging is enabled)
adb devices

# 4. Run in debug mode
flutter run

# 5. Or build a release APK and install
flutter build apk --release
adb install build/app/outputs/flutter-apk/app-release.apk
```

On first launch, the app automatically downloads the LFM2.5-1.2B-mobile model (~1.3 GB) from ModelScope. Subsequent launches skip the download.

## Where and Why NexaSDK Is Used

### Where

The Nexa SDK is used on the **Android native layer** (Kotlin) in `MainActivity.kt`, bridged to Flutter via `MethodChannel` and `EventChannel`.

| Component | File | Purpose |
|---|---|---|
| Dart bridge | `lib/utils/nexa_sdk_bridge.dart` | Flutter-side MethodChannel/EventChannel wrapper |
| Native integration | `android/app/.../MainActivity.kt` | SDK initialization, LLM loading, chat template, streaming generation |
| Model download | `lib/utils/download_model.dart` | Downloads LFM2.5-1.2B-mobile model files on first launch |
| Gradle dependency | `android/app/build.gradle.kts` | `ai.nexa:core` Maven dependency |

### Why

The app needs **on-device AI inference** for two reasons:

1. **Privacy** — voice check-ins are personal. All processing (ASR + LLM) happens locally on the device with no data sent to any server.
2. **Performance** — running the LLM on the Qualcomm NPU via the Nexa SDK enables fast, low-latency inference without requiring a network connection. The LFM2.5-1.2B model is specifically compiled for Qualcomm's Hexagon NPU, allowing efficient on-device emotion classification and response generation.

### SDK Usage Flow

```
User speaks → Android SpeechRecognizer (ASR) → transcription text
    → NexaSdk.init() (environment setup)
    → LlmWrapper.builder().llmCreateInput(...).build() (load model on NPU)
    → LlmWrapper.applyChatTemplate() (format prompt with system + user messages)
    → LlmWrapper.generateStreamFlow() (stream tokens from NPU)
    → Parse STATE + MESSAGE from LLM output
    → Send to Flutter UI via EventChannel
```
