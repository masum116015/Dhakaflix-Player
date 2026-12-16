# Professional App Specification & Prompt — DhakaFlix Player v2 (Lightweight VLC-Style)

## 1. Project Overview
Build a lightweight, low-RAM, low-CPU cross-platform mobile media player (**Android first**, **iOS ready**) using **Flutter** for local ISP HTTP/FTP media servers (e.g., `172.16.50.4` — DhakaFlix) with **zero backend/server access required**.

## 2. UI & Navigation Architecture
- **Clean Home Screen:** Displays only the category grid (no clutter on the main screen).
- **Slide-out Navigation Menu (Drawer):**
  - **Server IP Configuration:** Input field (default `172.16.50.4`, persisted locally) + **Load** button.
  - **Downloads:** Manage active & offline downloaded videos.
  - **Check for Updates:** One-tap in-app updater via GitHub Releases.
  - **Refresh:** Reload current server categories.

## 3. Professional VLC-Style Video Player
- **Gesture Controls:**
  - Left-side vertical swipe (up/down): Smooth **Brightness** control with HUD indicator.
  - Right-side vertical swipe (up/down): Smooth **Volume** control with HUD indicator.
  - Double-tap left/right: Seek backward/forward 10 seconds.
- **Screen Fit Modes:** Instant toggle between **Fit** (`contain`), **Fill / Crop** (`cover`), and **Stretch** (`fill`).
- **Video Resolution & Track Control:** Bottom sheet to switch **Video Resolution/Track**, **Audio Track**, and **Subtitles** (when multiple tracks exist in the stream/container).
- **Playback Speed Control:** Quick selector for `0.5x`, `0.75x`, `1.0x`, `1.25x`, `1.5x`, `2.0x`.

## 4. Performance, Low RAM & Low CPU Optimization
- **Zero bloated dependencies:** Reuse `media_kit`'s native hardware-accelerated decoding (`hwdec`) and built-in gesture engine instead of stacking redundant plugins.
- **Capped Stream Buffer:** Limit `PlayerConfiguration(bufferSize: 16 * 1024 * 1024)` (16 MB) to keep RAM footprint minimal on budget Android phones.
- **Strict Lifecycle Cleanup:** Immediately release `Player` and `VideoController` on screen exit so zero background CPU/RAM is consumed.
- **Auto-Update Pipeline:** GitHub Actions automatically builds and publishes versioned releases (`v1.0.<run_number>`) for 1-tap in-app updates.

## 5. v2.1 Update Prompt
- **Audio names:** show language names (Hindi, English...) with channels/codec, using track metadata, falling back to the languages written in the file name (e.g. `[Hindi 5.1+English 5.1]`).
- **Video quality:** the server stores each quality as a separate file, so the quality menu lists sibling video files in the same folder (1080p/720p/480p...) and switches to the chosen one. Embedded video tracks are shown too.
- **Seek bar:** moved above the bottom buttons, thicker (6 px) with a larger thumb.

## 6. v3 UI Update Prompt
- **Day/Night/Auto theme** (saved locally) from the side menu; professional indigo + orange accent palette, rounded cards.
- **Home search:** one search bar on the first page. A lightweight local index (category -> year -> movie folders) is built once, cached 24h, and matched fuzzily (typo tolerant, partial keywords), best matches first.
- **Poster cards:** movie folders show the `a_AL_.jpg` thumbnail found inside each folder (decoded at small size to save RAM), with an icon fallback.
