# Changelog

## Unreleased

- Added a session-only preference for fullscreen browser playback. Idle
  browser windows on other screens can cover when one fullscreen display
  matches a single audio session. No tab or title access is needed.

- Added an optional session setting under Automation that lets a screen with
  a parked pointer go idle while you type on another screen. The default
  still credits both displays.
- Display controls now explain when media without a clear display assignment
  keeps all media-aware displays awake.

- Quick setup now rejects outdated Advanced settings drafts, including drafts
  that would restore hardware permissions revoked while the editor was open.
- Display starts wait for discovery. A failed sticky start releases the affected
  display so input and idle timers work again.
- A shutdown request arriving during a clock sample now gets its full grace
  period. The supervisor reports timeouts with exit code 124.
- Settings saves preserve the per-host diagnostic limit. Schedule fields reject
  signed zero.
- Safety checks now compare the preflight candidate and console session, verify
  both checksum files and record registry value digests instead of command text.
  The observer records the process exit code.

- **Reproducible Setup across time zones.** Setup now stores one fixed UTC time
  (2026-10-08 00:00, the package's file time) for every installed file, so a
  local build and the GitHub build of the same commit give identical Setup bytes.
  Before, payload file times followed the build host's time zone, so only file
  dates differed. Installer verification now checks the stored times, and the
  integrity suite rebuilds Setup with UTC-06:00 and UTC+14:00 file times and
  requires identical bytes.
- **Safety harness re-pinned** to the guided 0.1.0-alpha.1 Setup (SHA-256
  `ea418f9f…`, identical to the release asset). The runbook's Stage 1 now says to
  clear the Finish-page "Open DAC" box or run Setup with `/SILENT`.

## 0.1.0-alpha.1 — 2026-12-02

First public prerelease of standalone DAC, for Windows 11 x64.

- **Installer.** A per-user Setup (no administrator rights) installs to
  `%LOCALAPPDATA%\Programs\DAC` with a Start menu entry and an optional desktop
  shortcut. On a fresh install, Finish can open Quick setup. Sign-in startup is
  optional. Setup preserves portable copies and uninstall keeps your preferences.
- **Display controls.** A tray panel shows each connected display's state, reason
  and countdown, with Start, Stop and temporary keep-awake (5–60 minutes, a custom
  1–1440 minutes, or until a time within 24 hours).
- **Friendly display names**, set in Advanced settings and shared across profiles.
- **Display inspector and OS-only rescan** under Diagnostics, and a **visual
  display map** for picking a display by its position.
- **Background running-application rules**: a running program can pause automatic
  protection on chosen displays, regardless of focus.
- **Release tooling.** Tagged releases are built and verified by GitHub Actions
  (Release and Debug test suites, static analysis, reproducible package and
  installer, privacy audit) and attached to a draft release with SHA-256 checksums.
- Operator-run real-hardware safety harness and runbook for staged monitor testing.

Known limits: the files are unsigned, so Windows SmartScreen may warn. Automatic
protection and hardware power control start off. DAC has not yet been qualified on
real monitors; hardware power control (DDC/CI) is experimental. See
[qualification](https://github.com/StarlightDaemon/DAC/blob/main/docs/QUALIFICATION.md).

## 0.1.0 development candidate — 2026-10-08

- Establish independent standalone native Windows application history and versioning.
- Port MIT-licensed per-display policy, native presentation, settings, profiles,
  schedules, slideshow, saver hosting, and diagnostics from the historical project.
- Carry forward the R01C wake counters, attribution boundaries, and regression matrix.
- Replace injected host integration with an ordinary Win32 executable and owned lifecycle.
- Generate native Fujin theme values from the verified v0.1.0 dependency checkout.
- Add CMake builds, private-desktop regression execution, and portable package checks.

This is a new product version line. The historical Windhawk v0.3.0 release is
not the immediately preceding version of standalone DAC. Qualification and
remaining limitations are recorded separately; this entry is not a production
readiness claim.
