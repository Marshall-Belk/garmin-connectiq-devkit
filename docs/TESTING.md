# Testing a Connect IQ app

Two complementary layers: **unit tests** (fast, headless, deterministic) and
**simulator scenario checks** (visual, for rendering/state behavior).

## 1. Unit tests (prefer these for logic)

Connect IQ supports a `(:test)` annotation; test code is excluded from production builds.
The toolkit builds and runs them:

```sh
scripts/test.sh                 # default device
scripts/test.sh venu445mm       # specific device
scripts/test.sh venu445mm myTestName
```

A pass looks like `PASSED (passed=N, failed=0, errors=0)`. (SDK 9.2's `monkeydo` can exit
non-zero even on a passing suite, so `test.sh` trusts that summary line.)

Put pure, deterministic helpers behind `(:test)` and assert on them: number formatting,
unit conversions, clamping, hour/label math, geometry, hit-testing. **Anything you can
test without the screen, test here** — it's faster and needs no UI.

### Rendering logic without the screen

To exercise draw code (including AOD) headlessly, call your renderer with a **mock `Dc`**
that records calls, and assert on what it drew. This is the headless way to cover the AOD
path instead of toggling display mode in the simulator.

## 2. Simulator scenario checks (for state + rendering)

Decide which device states exercise your change, then reproduce them deterministically:

```sh
scripts/simctl.sh reload                       # get your latest build in the sim
scripts/simctl.sh set battery=8 charging=off   # reproduce a state (file-based)
scripts/simctl.sh shot bin/screenshots/low.png # capture, then look at it
```

### Reusable configs, not ad-hoc clicking

Name the states your app cares about in `scenarios/default.scenarios` (toolkit) or a
project `scenarios.local`, then:

```sh
scripts/simctl.sh scenario low-battery
scripts/simctl.sh gallery all      # every scenario -> one folder + index.md
```

`gallery` is your regression eyeball: run it before and after a change and diff the
folders.

## What maps to what

| You changed… | Test with |
|--------------|-----------|
| A pure function / formatter / math | unit test (`test.sh`) |
| Draw code / layout / colors | `simctl set …` + `shot`, or a mock-`Dc` unit test |
| Battery / charging / DND / notifications / units / time | `simctl set …` (file-based) |
| Weather rendering | `simctl weather …` `[UI]` |
| AOD / always-on rendering | mock-`Dc` unit test (headless) **or** `simctl display aod` `[UI]` |

## Deciding coverage as an agent

Given a diff, ask: *which inputs does this code read?* Map each to a state above, pick the
boundary values (0/100 battery, charging on/off, DND on/off, 12/24h, C/F, empty vs present
weather), and either add a unit test or a scenario + screenshot. Prefer unit tests; use
screenshots to confirm the visual result.
