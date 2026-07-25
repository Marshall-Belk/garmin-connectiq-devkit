# Controlling the Connect IQ simulator (scripted)

How to drive the Connect IQ simulator for scenario testing **without clicking through
the UI**, and exactly where the line is. Reverse-engineered and verified against Connect
IQ SDK 9.2 on macOS. Tool: [`scripts/simctl.sh`](../scripts/simctl.sh).

## TL;DR

- `scripts/simctl.sh set battery=15 charging=on dnd=on notify=3` — deterministic,
  file-based, no UI. Covers most device state.
- Only **weather** and **display-mode/AOD** need UI automation. Nothing else does.

## The two control surfaces

### 1. `simulator.ini` — file-based, deterministic (preferred)

`~/Library/Application Support/Garmin/ConnectIQ/simulator.ini` is plain `key=value`
device state. The simulator **reads it at process startup** and **rewrites it on
change / exit**. Consequences:

- Editing it while the sim runs does nothing live, and gets clobbered on the next exit.
- A `monkeydo` app reload does **not** re-read it.
- The reliable apply is therefore: **stop the sim → patch the ini → relaunch**.
  `simctl` does exactly this (a hard `pkill`, so no flush fights the edit).

Verified keys and value encodings:

| Key | Meaning | Values |
|-----|---------|--------|
| `BatteryLevel` | battery % | 0–100 |
| `BatteryCharging` | charging | 0 / 1 |
| `BatteryDaysRemaining` | days | integer |
| `DoNotDisturb` | DND | 0 / 1 |
| `NotificationCount` | phone notifications | integer |
| `AlarmCount` | alarms | integer |
| `SleepMode` | sleep | 0 / 1 |
| `TimeSetting` | time format | 0 = 12h, 1 = 24h |
| `Units` | units | 0 = metric, 1 = statute |
| `colorMode` | AMOLED burn-in shift | 0 none, 1 red, 2 green, 3 orange |
| `TrainingStatus` | training status | integer |
| `WifiState` / `BleState` | radios | integer |
| `fontScale` | font scaling | float (device min–max) |

Some keys (`DoNotDisturb`, `NotificationCount`, `colorMode`, `CalendarEventTime`) are
written **lazily** — they only appear after the feature is touched once. `simctl`
appends them if missing.

### 2. App settings JSON — file-based, no UI

Your app's own properties (e.g. from `resources/settings/`) are pushed with
`monkeydo -a <src>:GARMIN/Settings/<PRG_UPPER>-settings.json`. Applied on load, no UI.
`simctl launch` / `reload` do this for you.

## What is NOT file-controllable: weather and display mode

Proven, not assumed:

- **Behavioral round-trip:** set Weather = Thunderstorms/7° and Display = Always-On via
  the UI, quit the sim cleanly, relaunch — both revert to defaults (Partly cloudy / High
  Power). They do not persist.
- **File instrumentation:** toggling them writes no state file. On clean quit the sim
  flushes `GARMIN/*.fit` + `GARMIN/SQL/bkd*.db` (device/activity sim state), but those do
  not carry weather or display mode, and are not read back to seed them.
- **No `NSUserDefaults`/plist state:** the sim's preferences plist holds only window
  geometry.
- **No SDK command:** the sim ↔ `shell`/`monkeydo` link is Protocol Buffers over TCP
  `127.0.0.1:1234`, but `monkeybrains.jar` / `era.jar` expose no `SetWeather`/`SetBattery`
  message — the socket is for app load / debug / file-push only. Weather lives entirely
  inside the native `simulator` binary (`Toybox_Weather_get*`), settable only through the
  Set Weather dialog.

So weather and display mode require **UI automation** (AppleScript / System Events).
`simctl display` and `simctl weather` do this and are marked `[UI]`. They need macOS
Accessibility permission for the terminal and briefly focus the sim window.

**Headless AOD alternative:** exercise the AOD renderer in a unit test with a mock `Dc`
instead of toggling display mode in the sim.

## Screenshots

`File → Save Screen Capture` writes a face-only PNG (no device chrome). `simctl shot`
drives that menu + save dialog. It is UI automation but needs no Screen Recording
permission. (`/usr/bin/screencapture` is an alternative but requires granting the
terminal Screen Recording permission.)

## Gotchas

- Each file-based change costs one sim relaunch (~8–10 s). Batch with a single
  `simctl set a=… b=… c=…` instead of chaining commands.
- After a test build, a leftover test PRG can confuse settings lookup — relaunch.
- UI-automation commands fail if a modal dialog is already open; `simctl` closes the
  dialogs it opens, but a hand-left-open one must be dismissed first.

## How this was determined (so you can re-verify on a new SDK)

1. Snapshot file mtimes under `~/Library/Application Support/Garmin`, the temp virtual
   `GARMIN` FS (`$TMPDIR/com.garmin.connectiq`), and the cache dir.
2. Toggle a setting; `find <roots> -newer <marker>` to see its file footprint.
3. For "does it persist", set via UI → quit the sim → relaunch → read the value back.
4. For "is there a command", inspect `monkeybrains.jar`/`era.jar` classes and `strings`
   the native `simulator` binary.
