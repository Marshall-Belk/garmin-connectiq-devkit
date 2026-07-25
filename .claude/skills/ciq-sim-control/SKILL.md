---
name: ciq-sim-control
description: Drive the Garmin Connect IQ simulator for any Monkey C project — set device state (battery, charging, DND, notifications, color-shift, sleep, units, time), switch weather and AOD/display mode, run reusable scenario configs, build a screenshot gallery, and capture store screenshots. Use whenever asked to launch/run the simulator, reproduce a device condition, test how code renders under some state, screenshot a watch face/app, or run simulator test automation. File-first and deterministic; AI only orchestrates.
---

# Connect IQ simulator control

All commands are `scripts/simctl.sh <cmd>`. Prefer them over clicking menus.

**Mental model:** device state lives in `simulator.ini`, read only at sim startup — so
`simctl` sets it by *stop → patch → relaunch* (deterministic, no UI). Only **weather** and
**display-mode/AOD** have no file; those use UI automation (needs macOS Accessibility) and
print `[UI]`.

## Cheat sheet

```sh
simctl.sh launch | reload                     # run in fresh sim | repush to running sim
simctl.sh set battery=15 charging=on dnd=on notify=3   # batch state (one relaunch)
simctl.sh battery 8 off | dnd on | notify 5 | time 24 | units statute | colorshift red
simctl.sh display aod        # [UI] high|aod|off
simctl.sh weather --avail on --cond Rain --temp 9      # [UI]
simctl.sh shot [path]        # face-only PNG; then READ it
simctl.sh scenario <name> | list | gallery all         # reusable configs + matrix
simctl.sh test [device]      # unit tests
```

`set` keys: `battery charging days dnd notify alarms sleep time units colorshift training wifi ble`.
Run `simctl.sh help` for the full list; **batch related keys into one `set`** (each `set`
relaunches once, ~8–10 s).

## Configs & verifying

- Named configs: `scenarios/default.scenarios` + a project `scenarios.local`
  (`name: battery=25 charging=on` or `name: ui:weather --avail on --cond Snow --temp -4`).
- Verify a change: `reload` → set the state → `shot` and READ the PNG. Prefer a unit test
  (`test.sh`) for logic; use screenshots to confirm the visual.

## Depth on demand (don't load unless needed)

- Why file-first, full key table, evidence: [`docs/SIMULATOR_CONTROL.md`](../../../docs/SIMULATOR_CONTROL.md)
- Test strategy / coverage mapping: [`docs/TESTING.md`](../../../docs/TESTING.md)
- Screenshots / store frames: [`docs/SCREENSHOTS.md`](../../../docs/SCREENSHOTS.md)

## Rules

- Changing `simctl` behavior REQUIRES updating this skill + docs in the same change and
  re-verifying on a real simulator ([`CONTRIBUTING.md`](../../../CONTRIBUTING.md)).
- Errors: "not running" → `launch`; `[UI]`/`shot` fails → grant Accessibility, close any
  open modal; file-based change not showing → it needs the relaunch that `set`/`scenario` do.
