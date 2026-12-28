<p align="center">
  <img src="assets/AppIcon.png" width="118" alt="RM Connect App Icon" />
</p>

<h1 align="center">RM Connect</h1>

<p align="center">
  <strong>Next-level native macOS &amp; Windows video, audio &amp; thumbnail downloader for creators and editors.</strong><br/>
  Electric Blue (<code>#315CFF</code>) &amp; Ink Black (<code>#080B12</code>) Liquid Glass theme by <a href="https://www.instagram.com/byrabbymia/">@byrabbymia</a>. Bundled standalone <code>yt-dlp</code>, <code>FFmpeg</code>, <code>ffprobe</code> &amp; <code>Deno</code>.
</p>

<p align="center">
  <a href="https://github.com/byrabbymia/RM-Connect/releases/latest">
    <img src="https://img.shields.io/badge/macOS-RM--Connect--macOS.dmg-315CFF?style=for-the-badge&logo=apple&logoColor=F5F6FA" alt="Download macOS DMG" />
  </a>
  <a href="https://github.com/byrabbymia/RM-Connect/releases/latest">
    <img src="https://img.shields.io/badge/Windows-RM--Connect--Windows--Setup.exe-315CFF?style=for-the-badge&logo=windows&logoColor=F5F6FA" alt="Download Windows Installer" />
  </a>
  <a href="https://github.com/byrabbymia/RM-Connect/releases/latest">
    <img src="https://img.shields.io/badge/Portable-RM--Connect--Windows--Portable.zip-080B12?style=for-the-badge&logo=windows&logoColor=F5F6FA" alt="Download Windows Portable Zip" />
  </a>
  <a href="https://github.com/byrabbymia/RM-Connect/releases/latest">
    <img src="https://img.shields.io/badge/Extension-RMConnect--BrowserExtension.zip-080B12?style=for-the-badge&logo=googlechrome&logoColor=F5F6FA" alt="Download Browser Extension" />
  </a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14.0%2B%20(arm64%20%2B%20x86__64)-080B12?style=for-the-badge&logo=macos&logoColor=F5F6FA" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Windows-10%20%2F%2011%20(x64)-080B12?style=for-the-badge&logo=windows&logoColor=F5F6FA" alt="Windows 10/11 x64" />
  <a href="https://www.instagram.com/byrabbymia/">
    <img src="https://img.shields.io/badge/Instagram-%40byrabbymia-315CFF?style=for-the-badge&logo=instagram&logoColor=F5F6FA" alt="@byrabbymia" />
  </a>
</p>

---

## What's New in `v3.2.0` — Flagship Apple Liquid Glass Commercial Release

- **LinkedIn Video Fix (1080p / 720p Direct Extraction + Auth Cookie Sync):** Fixed LinkedIn feed posts, `/posts/` permalinks, and Activity URN downloads across both the extension and desktop app (`sites/linkedin.js` + `LinkedInFallbackResolver` parsing `data-sources`, `bpr-guid` JSON, and direct `dms.licdn.com` 1080p/720p MP4 & HLS streams + `.linkedin.com` / `.licdn.com` cookies).
- **100% Full App Inside the macOS Menu Bar Icon:** Redesigned Menu Bar popover with **5 Apple Control Center Tabs (`Grab` • `Queue` • `Folders` • `Pro` • `History`)** — paste single or **5–20 batch links**, pick presets, configure Smart Quality Folders, adjust Frame Trimmer / SponsorBlock / Subtitles / Streams, search download history, or switch themes without ever opening a desktop window.
- **3-Tab Apple Liquid Glass Extension Companion (`v3.2.0`):** Redesigned browser popup (**`Grab` • `Queue` • `Streams & Site`**) with live queue reordering/removal (`↑` / `✕`), batch multi-link paste, inline sniffed streams, and zero-overhead debounced content scripts (no background mousemove wakeups on YT/IG/FB/LI/X).
- **Pro Creator Workflow Upgrades:** Drag-and-drop URLs / link lists / `cookies.txt` onto window or Menu Bar, in-memory metadata & thumbnail cache, searchable download history, `Copy Path` button on completion, Duplicate Guard toggle, subtle completion chime, plus first-launch animated **@byrabbymia Follow-for-Unlock** experience.

## Previous `v3.1.0` Highlights

- **Always-On Background Mode & Auto-Start at Boot (macOS + Windows):** Lightweight background agent starts automatically & silently (`--background`) whenever your Mac or Windows PC turns on, keeping the Chrome/Edge/Brave bridge (`127.0.0.1:47921`), live Menu Bar / System Tray progress, and per-quality smart folders always ready.
- **Sequential Multi-Download Queue with Visual Thumbnails:** Queue 5–10+ reels or videos back-to-back from the Desktop app, Menu Bar, or Chrome Extension even while another video is actively downloading. Track an ordered **Up Next Queue** list showing **video thumbnails**, titles, platforms, quality presets, and reorder (`↑`) / remove (`✕`) controls.
- **Maximum Speed & Instant Grab Start:** Default **8x parallel fragments** (`concurrentFragments = 8`), fast socket timeouts (`--socket-timeout 8/10 --no-mtime`), 10-minute session cache skipping locked browser cookie DBs, background metadata/thumbnail prefetching for queued links, and parallelized cookie + `.m3u8` stream collection in the extension.
- **Animated First-Launch "Follow for Unlock" Onboarding (`@byrabbymia`):** Sleek Electric Blue (`#315CFF`) & Ink Black (`#080B12`) glass welcome card (`ফলো ফর আনলক • FOLLOW FOR UNLOCK`) featuring `@byrabbymia` on Instagram.

## Previous `v3.0.0` Highlights

- **@byrabbymia Brand System (`#315CFF` + `#080B12`):** Full **RM Connect** identity across macOS, Windows, and Chrome/Edge/Brave extension — curved Electric Blue glass motif, Ink Black surfaces, Off White (`#F5F6FA`) high-contrast typography, and the iconic joined `RM` blue square mark.
- **Direct 1-Click `Thumbnail JPG` + Quality Picker Inside Browser Popover (`v3.0.0`):** Click `▾` on any **▪ RM Connect ▾** site pill *(or open the extension popup)* to grab full-resolution `.jpg` thumbnails silently to your `Thumbnails` folder, or switch quality across 8 creator presets (`4K / Max`, `1080p HD`, `Best MP4`, `Apple ProRes 422`, `Audio WAV`, `FLAC`, `MP3`, `M4A`) without opening the main desktop window.
- **Apple Transparent-Border Glass Companion:** Blends seamlessly with zero overlap across **YouTube** Watch & Shorts, **Instagram** Reels & Posts, **Facebook** Reels & Watch, **X**, **TikTok**, **Threads**, **Reddit**, **LinkedIn**, **Vimeo**, **Twitch**, plus a smart non-overlapping **Edge Dock** + `.m3u8`/`.mp4` stream sniffer across all other websites.
- **Menu Bar / System Tray First:** Instant metadata preview on paste, silent background queuing, live `%` & speed readout in the macOS Menu Bar / Windows System Tray, plus dedicated per-quality folder routing (`~/Downloads/RM Connect/{4K Videos, 1080p Videos, Videos, Audio, Thumbnails}`).
- **Creator & NLE Pro Tools:** Frame-accurate clip trimmer (`--download-sections` + `--force-keyframes-at-cuts`), SponsorBlock actions, subtitle embedding, chapter & metadata embedding, multi-stream acceleration, and in-app `yt-dlp` updates.
- **Built-In Themes:** **RM Electric Glass**, **Apple Liquid Glass**, and **RM Ink Black**.

---

## Install

### macOS (`14.0+`)
1. Download **`RM-Connect-macOS.dmg`** from [**Releases**](https://github.com/byrabbymia/RM-Connect/releases/latest).
2. Drag **`RM Connect.app`** into **`Applications`**.
3. First launch (Gatekeeper): Open **System Settings → Privacy &amp; Security → Open Anyway**, or run:
   ```zsh
   xattr -cr "/Applications/RM Connect.app"
   ```

### Windows (`10 / 11 x64`)
1. Download **`RM-Connect-Windows-Setup.exe`** *(recommended)* or **`RM-Connect-Windows-Portable.zip`** from [**Releases**](https://github.com/byrabbymia/RM-Connect/releases/latest).
2. First launch (SmartScreen): Click **More info → Run anyway**.

---

## Browser Extension (`RM Connect v3.2.0`)

1. Open **RM Connect** → click **`Connect`** (`⌘⇧B` on macOS, `Ctrl+Shift+B` on Windows) → **Reveal Extension Folder** *(or unzip **`RMConnect-BrowserExtension.zip`** from Releases)*.
2. Open `chrome://extensions` *(or `edge://extensions` / `brave://extensions` / `arc://extensions`)* and turn **Developer mode** ON.
3. Click **Load unpacked** and select **`RMConnect-BrowserExtension`**.
4. Visit YouTube, Instagram, TikTok, X, Facebook, Vimeo, or any video page — click **`▪ RM Connect`** to grab silently or **`▾`** for **Thumbnail JPG** & the **Quality Picker**.

---

## Build from Source

### macOS
```zsh
git clone https://github.com/byrabbymia/RM-Connect.git
cd RM-Connect
chmod +x scripts/fetch-vendor-binaries.sh build-app.sh
./scripts/fetch-vendor-binaries.sh
./build-app.sh
swift test -Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
```

### Windows (`10 / 11 x64`)
```powershell
git clone https://github.com/byrabbymia/RM-Connect.git
cd RM-Connect
pwsh -ExecutionPolicy Bypass -File windows\scripts\fetch-vendor-binaries.ps1
pwsh -ExecutionPolicy Bypass -File windows\scripts\build-windows.ps1
```

---

## Creator &amp; License

Built by **Rabby Mia (`@byrabbymia`)** — [**Instagram**](https://www.instagram.com/byrabbymia/) • [**Facebook**](https://www.facebook.com/byrabbymia/).

Released under the [MIT License](LICENSE).
