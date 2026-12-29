# Controlling the Connect IQ simulator (scripted)

How to drive the Connect IQ simulator for scenario testing **without clicking through
the UI**, and exactly where the line is. The model was reverse-engineered on macOS with
Connect IQ SDK 9.2 by the original project. Re-tested on Windows 11
with SDK 9.3.1 (simulated Forerunner 265, 2026-12-29): `launch`, `reload`, `shot`, `display`,
`weather`, `scenario`, `gallery`, and the `set` keys battery, charging, days, dnd, notify, alarms,
sleep, time, units and colorshift. Not re-tested there: the `set` keys training, wifi, ble and
fontscale, pushing an app's settings JSON, and the persistence findings below. Tool:
[`scripts/simctl.ps1`](../scripts/simctl.ps1), run as `ciqkit sim`.

## TL;DR

- `ciqkit sim set battery=15 charging=on dnd=on notify=3` — deterministic,
  file-based, no UI. Covers most device state.
- Only **weather** and **display-mode/AOD** need UI automation. Nothing else does.

## The two control surfaces

### 1. `simulator.ini` — file-based, deterministic (preferred)

`%APPDATA%\Garmin\ConnectIQ\simulator.ini` is plain `key=value`
device state. The simulator **reads it at process startup** and **rewrites it on
change / exit**. Consequences:

- Editing it while the sim runs does nothing live, and gets clobbered on the next exit.
- A `monkeydo` app reload does **not** re-read it.
- The reliable apply is therefore: **stop the sim → patch the ini → relaunch**.
  `ciqkit sim` does exactly this (a hard `Stop-Process -Force`, so no flush fights the edit).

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
written **lazily** — they only appear after the feature is touched once. `ciqkit sim`
appends them if missing.

### 2. App settings JSON — file-based, no UI

Your app's own properties (e.g. from `resources/settings/`) are pushed with
`monkeydo.bat <prg> <device> /a <src> GARMIN/Settings/<PRG_UPPER>-settings.json`. The Windows
script joins the two paths with `;`, because `C:\` already contains the `:` that macOS uses.
Applied on load, no UI, and skipped for apps without settings.
`ciqkit sim launch` / `reload` do this for you.

## What is NOT file-controllable: weather and display mode

Tested by the original project on macOS, not assumed:

- **Behavioral round-trip:** set Weather = Thunderstorms/7° and Display = Always-On via
  the UI, quit the sim cleanly, relaunch — both revert to defaults (Partly cloudy / High
  Power). They do not persist.
- **File instrumentation:** toggling them writes no state file. On clean quit the sim
  flushes `GARMIN/*.fit` + `GARMIN/SQL/bkd*.db` (device/activity sim state), but those do
  not carry weather or display mode, and are not read back to seed them.
- **No SDK command:** the sim ↔ `shell`/`monkeydo` link is Protocol Buffers over TCP
  `127.0.0.1:1234`, but `monkeybrains.jar` / `era.jar` expose no `SetWeather`/`SetBattery`
  message — the socket is for app load / debug / file-push only. Weather lives entirely
  inside the native `simulator` binary (`Toybox_Weather_get*`), settable only through the
  Set Weather dialog.

So weather and display mode require **UI automation**. `ciqkit sim display` and
`ciqkit sim weather` do this and are marked `[UI]`. On Windows it means finding the menu item or
dialog control and sending it the same message a click would (`WM_COMMAND`, `BM_CLICK`,
`WM_SETTEXT`; see [`lib/simui.ps1`](../lib/simui.ps1)). No special permission is needed, and the
simulator window doesn't have to be in front.

`ciqkit sim weather` also restarts the app, because apps often cache weather and would keep
drawing the old conditions. Weather survives that restart; display mode doesn't, so run
`ciqkit sim display` **after** `ciqkit sim weather`.

**Headless AOD alternative:** exercise the AOD renderer in a unit test with a mock `Dc`
instead of toggling display mode in the sim.

## Screenshots

`File → Save Screen Capture` writes a face-only PNG (no device chrome). `ciqkit sim shot`
drives that menu + save dialog with the same window messages. It reads the simulator's own
picture, so other windows covering the simulator don't affect it.

## Gotchas

- Each file-based change costs one sim relaunch (~8–10 s). Batch with a single
  `ciqkit sim set a=… b=… c=…` instead of chaining commands.
- After a test build, a leftover test PRG can confuse settings lookup — relaunch.
- UI-automation commands fail if a modal dialog is already open; `ciqkit sim` closes the
  dialogs it opens, but a hand-left-open one must be dismissed first.

## How this was determined (so you can re-verify on a new SDK)

1. Note the time (`$t = Get-Date`). The places to watch are `%APPDATA%\Garmin` and the
   simulator's temporary `GARMIN` folder under `%TEMP%`.
2. Toggle a setting, then list what changed:
   `Get-ChildItem $env:APPDATA\Garmin, $env:TEMP -Recurse -File | Where-Object LastWriteTime -gt $t`
3. For "does it persist", set via UI → quit the sim → relaunch → read the value back.
4. For "is there a command", inspect `monkeybrains.jar`/`era.jar` classes and search
   the native `simulator.exe` for readable text (e.g. Sysinternals `strings.exe`).
