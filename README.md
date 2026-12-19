<div align="center">

# DAC · Display Activity Controls

**Protect idle monitors one display at a time, from a small Windows tray app.**

[![Release](https://img.shields.io/github/v/release/StarlightDaemon/DAC?include_prereleases&label=release&color=7c3aed)](https://github.com/StarlightDaemon/DAC/releases)
[![Windows CI](https://github.com/StarlightDaemon/DAC/actions/workflows/windows-ci.yml/badge.svg?branch=main)](https://github.com/StarlightDaemon/DAC/actions/workflows/windows-ci.yml)
![Platform](https://img.shields.io/badge/platform-Windows%2011%20x64-0078D4)
[![License: MIT](https://img.shields.io/badge/license-MIT-22c55e)](LICENSE)

[**Download**](https://github.com/StarlightDaemon/DAC/releases) ·
[Install](#install) ·
[Features](#features) ·
[Everyday use](#everyday-use) ·
[Docs](#documentation)

</div>

> [!NOTE]
> **0.1.0-alpha.1 is an early prerelease.** The files are unsigned, and DAC has not
> yet been qualified on real monitors. Automatic protection and hardware power
> control start **off** until you turn them on.

## What it does

When a monitor sits idle, DAC covers it with black, a slow moving clock, a dim
scene or your photos. Each display has **its own timer**, so the screen you're
using stays on while the others are protected. Move the mouse or type on a
covered display and only that display wakes.

```mermaid
flowchart LR
    m1["🖥️ <b>Display 1</b><br/>in use<br/>stays on"]:::active
    m2["🖥️ <b>Display 2</b><br/>idle 3 min<br/>timer running"]:::waiting
    m3["🖥️ <b>Display 3</b><br/>idle 10 min<br/>covered by DAC"]:::covered
    m1 ~~~ m2 ~~~ m3
    classDef active fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef waiting fill:#fef3c7,stroke:#d97706,color:#78350f
    classDef covered fill:#1f2937,stroke:#7c3aed,color:#f9fafb
```

## Who it's for

- **OLED and multi-monitor setups** where side screens sit idle with static images
  while you work on one.
- **Anyone who wants different idle times per screen**, or wants some screens left
  alone entirely.
- **People who want a small, local tool**: no administrator rights, service,
  account, internet connection or telemetry.

## Features

| | Feature | What you get |
| :-: | --- | --- |
| 🖥️ | **Per-display protection** | Turn protection on per display, each with its own idle time and style. |
| 🎨 | **Protection styles** | Black, Moving Clock, Constellation, a photo slideshow, or a trusted installed Windows screensaver. |
| 🎛️ | **Display controls panel** | Every connected display's state, reason and countdown, with Start and Stop. |
| ☕ | **Keep awake** | Hold one display open for 5–60 minutes, a custom 1–1440 minutes, or until a set time. |
| 📋 | **Running-app rules** | While a chosen program runs, DAC pauses automatic protection on the displays you pick. |
| 🔁 | **Profiles and schedules** | Switch settings manually, by foreground app, or on a schedule. |
| 🗺️ | **Display map and inspector** | Pick a display by where it sits, and see what Windows reports about it. |
| 🏷️ | **Friendly names** | Name your displays ("Left OLED") once; the names show up everywhere. |
| 🌗 | **Light, dark and high contrast** | Follows Windows, or choose Light or Dark. |
| 🛑 | **Emergency exit** | **Ctrl+Alt+Shift+F12** stops protection and closes DAC at any time. |

## At a glance

| | |
| --- | --- |
| **Runs on** | Windows 11, 64-bit (x64) |
| **Installs to** | Your account only (`%LOCALAPPDATA%\Programs\DAC`), no admin prompt |
| **Download size** | About 3 MB (Setup) or 0.5 MB (portable ZIP) |
| **Needs** | Nothing else: no runtime, service, account or internet |
| **Settings** | `%LOCALAPPDATA%\DAC`, kept when you uninstall |
| **License** | [MIT](LICENSE) |

## Install

### 1. Download

From the [latest release](https://github.com/StarlightDaemon/DAC/releases), download
**`DAC-Setup-0.1.0-alpha.1-windows-x64.exe`**.

<details>
<summary>Optional: check the download</summary>

In PowerShell, in your Downloads folder:

```powershell
Get-FileHash .\DAC-Setup-0.1.0-alpha.1-windows-x64.exe
```

The hash must match the release's `.sha256` file.
</details>

### 2. Run Setup

1. Open the Setup file and choose **Install**. No administrator prompt appears.
2. On the last page, leave **Open DAC and choose display settings** ticked and
   click **Finish**.

> [!TIP]
> The alpha is unsigned, so Windows SmartScreen may warn. If your organization's
> policy blocks it, wait for a signed build.

### 3. Quick setup

1. Select a display and tick **Enable protection on this display**.
2. Choose a protection style and an idle time.
3. Repeat for any other display you want protected.
4. Tick **Start protection automatically when idle**, then click **Save setup**.

Close any other display or screensaver tool first, so the two don't compete.

### 4. Optional: start with Windows

Right-click the DAC icon near the clock (it may be under the **^** arrow), open
**Settings & setup**, and tick **Start DAC when I sign in**.

### Portable version

Prefer no installer? Download **`DAC-0.1.0-alpha.1-windows-x64.zip`**, extract it
to a folder you control, and open **`DAC.exe`**. You get the same Quick setup.

### Uninstall

1. In the tray menu, turn off **Start DAC when I sign in**, then choose **Exit DAC**.
2. Open **Settings → Apps → Installed apps**, find **DAC**, and choose **Uninstall**.

For the portable version, exit DAC and delete its folder. Your settings stay in
`%LOCALAPPDATA%\DAC` either way.

## Everyday use

| To... | Do this |
| --- | --- |
| Open settings | Right-click the tray icon → **Quick setup** or **Advanced settings** |
| Toggle protection | Left-click the tray icon (you can change what left-click does) |
| See every display at once | Tray → **Display controls…** |
| Keep one display on for a while | **Display controls** → select it → **Keep awake** |
| Leave the pointer parked on an idle display while typing elsewhere | **Automation** → **Typing follows focus only (this session)** in development builds |
| Find a display by position | Tray → **Visual display map…** |
| Pause for a program | **Advanced settings → Profiles / application rules → Add background running rule…** |
| Rename a display | **Advanced settings** → **Friendly name** → **Save** |
| Stop everything now | **Ctrl+Alt+Shift+F12** |

## Good to know

- **Typing follows focus only** starts off each time DAC launches. With
  per-monitor input enabled, typing counts on the screens containing the
  focused window. DAC falls back to the pointer if focus is unavailable or
  stale. Mouse input, explicit input rules and hardware wake routes stay the same.
- **Automation → Prefer fullscreen browser for playback (this session)**
  is off by default in development builds. Use it when watching fullscreen
  video while another window of that browser sits idle on a different
  screen. With per-monitor media enabled, DAC can let that other screen
  cover. DAC checks window bounds without reading titles, URLs or tab data.
  A fullscreen document can look just like video, so leave this off when
  watching windowed video alongside fullscreen browsing. Multiple contributing
  audio sessions or competing fullscreen displays keep the wider hold.
- **Media display unknown** means DAC cannot confidently place playback.
  All screens that respect media stay awake. A screen set to ignore media
  can still cover, even if you move a video there.

- **Keep awake and app rules only affect DAC.** Windows can still sleep, and a
  monitor can still power itself off.
- **Covering a screen doesn't lock Windows** and can't guarantee burn-in prevention.
- **Custom `.scr` screensavers are programs** that run with your permissions. Only
  pick ones you trust. DAC never downloads them.
- **Hardware power control (DDC/CI) is experimental** and off by default. It hasn't
  been qualified on real monitors.
- **Imported settings arrive with automation and hardware permission turned off**,
  so you can review them first.

## Documentation

| Topic | Read |
| --- | --- |
| What changed | [Changelog](CHANGELOG.md) |
| What's been tested, and how | [Verification](docs/VERIFICATION.md) · [Qualification](docs/QUALIFICATION.md) |
| Security and recovery limits | [Security](docs/SECURITY.md) |
| How it's built | [Architecture](docs/ARCHITECTURE.md) · [Toolchain](docs/TOOLCHAIN.md) |
| Releases | [Releasing](docs/RELEASING.md) |
| Roadmap | [Feature review and roadmap](docs/COMPARATIVE_REVIEW.md) |
| Third-party code | [Notices](THIRD_PARTY_NOTICES.md) |

## Build from source

<details>
<summary>Build and test commands</summary>

You need PowerShell 7 and Git. The bootstrap script downloads the pinned MSVC and
Windows SDK payloads into `.tools` without installing anything (details in
[TOOLCHAIN](docs/TOOLCHAIN.md)); an existing x64 Visual Studio developer shell also works.

```powershell
pwsh -NoProfile -File tools/bootstrap-toolchain.ps1
pwsh -NoProfile -File tools/bootstrap-fujin.ps1
. ./tools/use-toolchain.ps1
cmake -S . -B build/release -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build/release --parallel 3
ctest --test-dir build/release --output-on-failure
pwsh -NoProfile -File tools/package.ps1 -BuildDirectory build/release
```

Automated tests run on a private desktop with simulated power operations; they
never touch your real displays. GitHub Actions runs the same build, tests,
analysis, packaging, installer and privacy checks on every change
([CI details](docs/GITHUB_INTEGRATION.md#windows-ci-foundation)).
</details>

## Background

DAC succeeds [Display Activity Controls for Windhawk](https://github.com/StarlightDaemon/dac-windhawk)
as a standalone app. It has its own history and versioning and doesn't need
Windhawk ([source provenance](docs/SOURCE_INVENTORY.md)).
