# MacMixer 🎛️

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-macOS%2014.2%2B-lightgrey.svg)](https://apple.com/macos)
[![Swift](https://img.shields.io/badge/Swift-6.0%2B-orange.svg)](https://swift.org)
[![CI](https://github.com/HEXRA0/MacMixer/actions/workflows/build.yml/badge.svg)](https://github.com/HEXRA0/MacMixer/actions/workflows/build.yml)

> **A native, modern, per-application volume mixer for macOS.**  
> Control the volume of individual apps (Chrome, Spotify, Discord, Games, etc.) directly from your menu bar — just like the Windows Volume Mixer, but designed natively for macOS.

---

## ✨ Features

- 🎚️ **Per-App Volume Sliders:** Individually lower or boost the volume of any running application.
- 🔇 **One-Click Mute:** Mute annoying background music or noisy browser tabs instantly without touching the master volume.
- 👆 **Two-Finger Trackpad Gestures:** Adjust any slider with horizontal two-finger swipes across the entire row card, just like native macOS volume sliders.
- ⚡ **Direct Menu Bar Scroll:** Hover over the menu bar icon and swipe with two fingers to adjust volume instantly without even opening the popover.
- ⌨️ **Global Shortcut (`⌘ + ⇧ + M`):** Toggle the mixer popover from anywhere, even inside full-screen games or videos, with zero Accessibility permissions required.
- 🚀 **Zero Drivers Required:** No kernel extensions (kexts) and no virtual audio drivers (BlackHole/Soundflower). Uses Apple's modern Core Audio Process Tap APIs (`AudioHardwareCreateProcessTap`).
- 🔄 **Launch at Login:** Option to automatically start MacMixer in the background when logging into macOS.
- 📈 **Smooth Gain Ramping:** Eliminates sudden pops and audio crackles during rapid volume adjustments using exponential smoothing filters.
- 🧩 **Smart App Grouping:** Automatically groups helper processes (e.g. `Google Chrome Helper` or renderer processes) under their main application.
- 💾 **Persistent Settings:** Remembers your volume levels and mute states for each app across relaunches.
- 🎧 **Master Output Control:** Real-time master volume control and active device status (AirPods, MacBook Speakers, Display Audio).
- 🌙 **Native macOS Design:** Lightweight Menu Bar popover built with SwiftUI, supporting both Dark and Light appearance.

---

## 🛠️ How It Works

macOS does not provide a native per-application volume mixer in System Settings. Historically, third-party software had to install low-level virtual audio drivers.

Starting in **macOS 14.2**, Apple introduced the **CoreAudio Process Tap API** (`CATapDescription` & `AudioHardwareCreateProcessTap`). **MacMixer** leverages this modern architecture:
1. **Detection:** Queries `kAudioHardwarePropertyProcessObjectList` to discover running apps registered with CoreAudio.
2. **Process Tap:** Creates a private `CATapDescription` with `.mutedWhenTapped` behavior to intercept the process's raw PCM stream.
3. **Real-time Mixer:** Uses a private aggregate device and high-priority IO callback to scale Float32 PCM buffers by the target volume gain.
4. **Playback:** Renders the adjusted audio stream back to the system default output device with ultra-low latency.

---

## 📋 Requirements

- **macOS 14.2 (Sonoma)** or **macOS 15+ (Sequoia)**
- **Apple Silicon (M1/M2/M3/M4)** or Intel Mac

---

## 🚀 Building and Running

### 1. Clone the repository
```bash
git clone https://github.com/HEXRA0/MacMixer.git
cd MacMixer
```

### 2. Build via Swift Package Manager
```bash
swift build -c release
```

### 3. Package as macOS `.app` bundle
We provide an automated script that creates `MacMixer.app` ready to run:
```bash
./scripts/build_app.sh
```

### 4. Launch the application
```bash
open build/MacMixer.app
```

---

## 🔒 Permissions

When adjusting an application's volume for the first time, macOS will prompt you to grant **System Audio Recording** permissions.

* **Why?** macOS considers tapping another process's audio stream as audio capture for privacy protection.
* **Privacy Guarantee:** MacMixer **never records, saves, or transmits** any audio. Audio data is only scaled in memory in real time and sent directly to your speakers.

---

## 📁 Project Structure

```
MacMixer/
├── Package.swift                    # Swift Package Manager definition
├── Sources/
│   └── MacMixer/
│       ├── App/
│       │   ├── MacMixerApp.swift    # App entry point
│       │   └── AppDelegate.swift    # Status bar item & Popover lifecycle
│       ├── Audio/
│       │   ├── AudioHardwareUtils.swift   # CoreAudio C API wrapper
│       │   ├── AudioDeviceManager.swift   # Hardware output device observer
│       │   ├── ProcessTap.swift           # Real-time PCM buffer tap & gain scaler
│       │   └── MixerEngine.swift          # Main coordinator & app scanner
│       ├── Models/
│       │   ├── AudioApplication.swift     # App metadata & state model
│       │   └── VolumeStore.swift          # UserDefaults volume persistence
│       ├── UI/
│       │   ├── MenuBarView.swift          # Main popover interface
│       │   ├── AppVolumeRowView.swift     # Individual app volume row
│       │   └── MasterVolumeView.swift     # Master output device & volume
│       └── Utils/
│           ├── ProcessHelper.swift        # PID to App/Icon resolver
│           ├── HotKeyManager.swift        # Carbon global hotkey (Cmd+Shift+M)
│           └── LaunchAtLoginManager.swift # macOS SMAppService login item
├── Resources/
│   └── Info.plist                   # App configuration & permissions
├── scripts/
│   ├── build_app.sh                 # App bundle builder & codesigner
│   └── create_dmg.sh                # Packaged .dmg installer creator
├── .github/workflows/
│   └── build.yml                    # Automated GitHub Actions CI
├── LICENSE                          # MIT License
└── README.md                        # Documentation
```

---

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

1. Fork the Project
2. Create your Feature Branch (`git checkout -b feature/AmazingFeature`)
3. Commit your Changes (`git commit -m 'Add some AmazingFeature'`)
4. Push to the Branch (`git push origin feature/AmazingFeature`)
5. Open a Pull Request

---

## 📄 License

Distributed under the **MIT License**. See `LICENSE` for more information.
