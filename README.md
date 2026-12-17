# 🤖 Local AI Assistant

**The missing Android client for LM Studio** — and more.

*[🇹🇷 Türkçe Dökümantasyon (Turkish README) için tıklayın](README_tr.md)*

There was no way to use your local LLMs running on LM Studio from your Android phone. This app fixes that. Connect to your PC's LM Studio server over your local network and chat with your models on the go.

But it doesn't stop there — you can also plug in **OpenAI**, **Google Gemini**, **Groq**, and **Nvidia NIM** API keys to use cloud models, all from the same sleek interface.

<p align="center">
  <img src="assets/icon.png" width="120" alt="App Icon" />
</p>

---

## ✨ Features

### 🏠 Local AI (LM Studio)
- Connect to any LM Studio instance on your local network
- Full native API support (`/api/v1/chat`) with SSE streaming
- Auto-discover and switch between loaded models
- **Speed Indicator (t/s)**: Calculates and displays the real-time token generation speed (tokens per second) of local models.
- **MCP (Model Context Protocol)** support — let your AI search the web via Tavily or any MCP plugin
- Bearer token authentication support

### 🧠 Smart Memory & Folders
- **Automated Memory (Cognitive Profiling)**: The AI automatically extracts important information about you (e.g. profession, coding stacks, interests) from your chats, saves it locally, and customizes future conversations using this context.
- **Memory Management**: Easily view, manually add, or delete saved memories.
- **Folder Management**: Group and organize your chats into folders, upload folder resources, set unlimited per-folder or global persona prompts, and track folder-specific project memory.

### ☁️ Cloud AI Providers
- **OpenAI**, **Google Gemini**, **Groq**, and **Nvidia NIM** support
- **Automatic Live Model Discovery**: Fetches available chat models directly from each provider's API, filters out non-chat artifacts (TTS/embeddings/image/dated snapshots), caches results for 12 hours, and includes a one-tap refresh button + offline curated fallback.
- **Self-Healing Compatibility**: Automatically retries once if a newly released model rejects sampling or token-limit parameters (`temperature`, `max_tokens` / `max_completion_tokens`) with HTTP 400.
- Switch providers on the fly from the quick provider menu

### 🎙️ Voice & TTS
- **Voice Chat Mode** — Full hands-free conversation with optional 3D avatar support
- **Voice Typing** — Dictate messages in the text chat using your device microphone
- **Text-to-Speech** — Listen to AI responses with:
  - OpenAI TTS (Nova, Echo, Alloy, Onyx, Fable, Shimmer)
  - Google Gemini TTS (`gemini-3.8-flash-tts` with Puck, Charon, Kore, Fenrir, Aoede)
  - Edge TTS fallback (free, no API key needed)

### 🧊 3D Avatar (Bring Your Own Model)
- No third-party or copyrighted 3D character assets are bundled in this open-source repository.
- To enable the 3D avatar in Voice Chat Mode, place your own `.glb` model at `assets/models/model.glb` (with `idle`, `talking`, and `thinking` animations) or select a custom local `.glb` file path in Settings.

### 💬 Premium Chat & Cards
- **Math & LaTeX Markdown Rendering**: Crisp inline and block LaTeX equations (`math_markdown.dart`) alongside formatted Markdown.
- **Upgraded Quote Cards**: Elegant, glassmorphic quote cards with smooth gradient accent lines, a quotation icon background, and clean typography.
- **Code Blocks**: Clean code container cards with syntax highlighting, auto language detection, and one-tap copy animations.
- **Multi-Image & Document Upload**: Send multiple images from your gallery/camera, or upload PDF/TXT/MD documents to let the AI analyze them.
- **Tactile Haptic Feedback**: Light impact haptics for copy buttons, speech toggles, plus menu options, and mic triggers.
- **Scroll Stabilization**: Advanced scroll listener that locks the viewport while reading streaming messages, completely eliminating layout jitter.

### 🎨 UI / UX
- **Glassmorphism design** — blurred glass backgrounds, animated shimmer borders, and Android Adaptive Icon support (including Material You monochrome layer)
- **Dynamic typing indicator** — dots animate through analyzing → searching → thinking → exploding states
- "Searching the web" indicator when MCP tools are active
- Dark & Light mode (follows system)
- Bilingual — English & Turkish (auto-detected from device locale)
- Customizable bot name & avatar photo

---

## 🚀 Getting Started

### Installation via APK (Recommended)
Download the latest APK from this repository's Releases page and install it on your Android device.

### Building from Source Prerequisites
- [Flutter SDK](https://flutter.dev/docs/get-started/install) (>= 3.11)
- Android SDK
- (Optional) [LM Studio](https://lmstudio.ai/) running on your PC

### Setup

Clone or download this repository, open its directory, then run:

```bash
flutter pub get
flutter run
```

---

## 🏗️ Project Structure

```
lib/
├── main.dart                          # App entry point
├── screens/
│   ├── setup_screen.dart              # First-time setup wizard
│   ├── chat_screen.dart               # Main chat interface
│   ├── settings_screen.dart           # Full settings panel
│   ├── folder_screen.dart             # Folder management screen
│   ├── memory_list_screen.dart        # AI Memory viewer screen
│   └── voice_screen.dart              # Voice chat mode with optional 3D avatar
├── services/
│   ├── lmstudio_service.dart          # Core API service (local + cloud)
│   ├── localization_service.dart      # i18n (EN/TR)
│   ├── groq_stt_service.dart          # Groq STT API integration
│   ├── openai_tts_service.dart        # OpenAI TTS integration
│   └── gemini_tts_service.dart        # Gemini TTS integration
└── widgets/
    ├── glass_header.dart              # App bar with model info
    ├── glass_input.dart               # Chat input bar with voice/image
    ├── glass_drawer.dart              # Chat history sidebar
    ├── glass_menu_button.dart         # Menu trigger button
    ├── voice_input_overlay.dart       # Voice activity visualizer
    ├── math_markdown.dart             # LaTeX math & markdown renderer
    ├── message_bubble.dart            # Chat bubble with glass effect
    └── dynamic_typing_indicator.dart  # Animated thinking indicator
```

---

## 🔐 Security & Privacy

- **No hardcoded API keys** — all credentials are entered by the user and stored locally on-device via `SharedPreferences`.
- **Offline Conversations & Memory** — your chats and automated memories are never uploaded or synced to external telemetry servers.
- **No Analytics** — zero telemetry, zero trackers.

---

## 📄 License

This project is open source under the MIT License. See [LICENSE](LICENSE) for details.
