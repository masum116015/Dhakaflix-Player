# Professional App Specification & Prompt — BDIX / DhakaFlix Media Player

## 1. Project Overview
Build a cross-platform mobile application (**Android first**, **iOS ready**) using **Flutter** that turns any local ISP HTTP/FTP media server (such as `http://172.16.50.4/` — DhakaFlix, or any h5ai / Apache / Nginx HTTP directory server) into a Netflix-like streaming & download media player **without requiring any backend or admin access to the server**.

## 2. Core User Flow
1. **Server Connection:** User enters a server IP or URL (e.g., `172.16.50.4` or `http://172.16.50.4/`). The app saves recent servers locally.
2. **Automatic Category Discovery:** The app fetches the portal HTML, parses all category links (even across sibling IPs such as `172.16.50.7`, `172.16.50.14`, `172.16.50.12`, etc.), and displays them in a clean, categorized grid.
3. **Directory & Media Browsing:** Tapping a category parses the target server's HTTP directory listing (`h5ai` fallback table, Apache `autoindex`, or Nginx directory listing) and lists folders, video files (`.mp4`, `.mkv`, `.avi`, `.webm`, `.mov`), and subtitles (`.srt`, `.vtt`).
4. **Instant Streaming (Built-in Player):** Tapping **Play** streams the video directly over HTTP using `media_kit` (libmpv backend) with full support for `.mkv`, `.mp4`, H.264/HEVC, multiple audio tracks, subtitles, seek bar, and fullscreen landscape mode.
5. **Local Download Manager:** Tapping **Download** downloads the movie/episode to the device's local storage with live progress percentage, speed/size display, cancel option, and offline playback from the **Downloads** tab.

## 3. Technical Architecture
- **Framework:** Flutter 3.24+ (single codebase for Android APK & iOS IPA).
- **HTTP & HTML Parsing:** `http` + `html` (DOM parser) with automatic relative/absolute URL resolution and h5ai/autoindex filtering.
- **Video Playback:** `media_kit` + `media_kit_video` + `media_kit_libs_video` (hardware-accelerated, plays MKV/MP4/AVI without transcoding).
- **Downloads:** `dio` + `path_provider` + `permission_handler`.
- **Network Security:** Android `usesCleartextTraffic="true"` and iOS `NSAllowsArbitraryLoads` / `NSAllowsLocalNetworking` enabled so local `http://172.16.x.x` servers work seamlessly.
- **UI/UX:** Modern dark cinema Material 3 theme, responsive grid/list, real-time search/filter within any folder, breadcrumb navigation.

## 4. Folder Structure
```text
dhakaflix-player/
├── PROMPT.md
├── pubspec.yaml
├── setup_and_build_apk.ps1
├── .github/workflows/build-apk.yml
└── lib/
    ├── main.dart
    ├── models/media_item.dart
    ├── services/server_parser.dart
    ├── services/download_manager.dart
    └── screens/
        ├── home_screen.dart
        ├── browser_screen.dart
        ├── player_screen.dart
        └── downloads_screen.dart
```
