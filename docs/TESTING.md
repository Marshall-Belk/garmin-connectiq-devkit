# Testing a Connect IQ app

Two complementary layers: **unit tests** (fast, headless, deterministic) and
**simulator scenario checks** (visual, for rendering/state behavior).

## 1. Unit tests (prefer these for logic)

Connect IQ supports a `(:test)` annotation; test code is excluded from production builds.
The toolkit builds and runs them:

```powershell
ciqkit test                 # default device
ciqkit test venu445mm       # specific device
ciqkit test venu445mm myTestName
```

A pass looks like `PASSED (passed=N, failed=0, errors=0)`; Garmin's docs also show
`PASSED (failures=0, errors=0)`. (`monkeydo` can exit non-zero even on a passing suite, so
`ciqkit test` trusts that summary line. No summary counts as a failure, and so does a run that
takes longer than `CIQKIT_TEST_TIMEOUT` seconds, 300 by default.)

### Where test output goes

By default the test build goes to `bin/` and the results are only printed. To keep test output
apart from your builds, set `CIQKIT_TEST_DIR` in `ciqkit.conf` and add the folder to your
`.gitignore`:

| Folder | Holds |
|--------|-------|
| `<dir>/builds` | Test builds, with the compiler's `gen` and `mir` files |
| `<dir>/results` | The text of every test run, `<device>-<date>-<time>.log`, failed and timed-out runs included |
| `<dir>/pictures` | Screenshots, unless `CIQKIT_SHOT_DIR` names another folder |

A test build that doesn't compile has no run, so it leaves no log.

Put pure, deterministic helpers behind `(:test)` and assert on them: number formatting,
unit conversions, clamping, hour/label math, geometry, hit-testing. **Anything you can
test without the screen, test here** — it's faster and needs no UI.

### Rendering logic without the screen

To exercise draw code (including AOD) headlessly, call your renderer with a **mock `Dc`**
that records calls, and assert on what it drew. This is the headless way to cover the AOD
path instead of toggling display mode in the simulator.

## 2. Simulator scenario checks (for state + rendering)

Decide which device states exercise your change, then reproduce them deterministically:

```powershell
ciqkit sim reload                       # get your latest build in the sim
ciqkit sim set battery=8 charging=off   # reproduce a state (file-based)
ciqkit sim shot                         # capture (prints the path), then look at it
```

### Reusable configs, not ad-hoc clicking

Name the states your app cares about in `scenarios/default.scenarios` (toolkit) or a
project `scenarios.local`, then:

```powershell
ciqkit sim scenario low-battery
ciqkit sim gallery all      # every scenario -> one folder + index.md
```

`gallery` is your regression eyeball: run it before and after a change and diff the
folders.

## What maps to what

| You changed… | Test with |
|--------------|-----------|
| A pure function / formatter / math | unit test (`ciqkit test`) |
| Draw code / layout / colors | `ciqkit sim set …` + `shot`, or a mock-`Dc` unit test |
| Battery / charging / DND / notifications / units / time | `ciqkit sim set …` (file-based) |
| Weather rendering | `ciqkit sim weather …` `[UI]` |
| AOD / always-on rendering | mock-`Dc` unit test (headless) **or** `ciqkit sim display aod` `[UI]` |

## Deciding coverage as an agent

Given a diff, ask: *which inputs does this code read?* Map each to a state above, pick the
boundary values (0/100 battery, charging on/off, DND on/off, 12/24h, C/F, empty vs present
weather), and either add a unit test or a scenario + screenshot. Prefer unit tests; use
screenshots to confirm the visual result.
