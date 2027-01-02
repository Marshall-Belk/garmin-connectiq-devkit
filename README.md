# garmin-connectiq-devkit

**A Windows toolkit for developing and _testing_ Garmin Connect IQ (Monkey C) apps —
including deterministic, scriptable control of the Connect IQ simulator.**

Clone it, run one setup script, and you get: a bootstrapped SDK/Java/key/VS Code
environment, thin `build` / `test` / `export` wrappers for any Monkey C project, and
`ciqkit sim` — a command-line driver that puts the simulator into any device state (battery,
charging, Do Not Disturb, notifications, weather, always-on/AOD, …), runs reusable test
scenarios, and captures screenshots. It works as **plain scripts and config files** (no
AI required); an AI agent is an optional layer that adds orchestration and reads the
screenshots back.

> Why it exists: simulator device-state is normally set by hand through menus. This
> toolkit reverse-engineered what the simulator persists, so almost everything can be set
> from a file — making watch-face/app testing repeatable, automatable, and agent-friendly.

## What you get

- **One-command setup** — Java, a signing developer key, the VS Code Monkey C
  extension, and SDK verification (`ciqkit setup`).
- **Project-agnostic build/test/export** — auto-detects app name + devices from your
  `manifest.xml`, or configure via `ciqkit.conf`.
- **`ciqkit sim` simulator control** — file-based device state (no UI), plus UI automation
  for the two states that have no file (weather + display mode), plus screenshots.
- **Reusable configs + a gallery runner** — name device states once, then `scenario` or
  `gallery all` them into a screenshot folder to eyeball differences.
- **Publish-ready from day one** — every build/test/export uses Garmin's strict
  type-check level 3 + warnings, and `ciqkit check` runs the full submission gate
  (strict release build for all devices → tests → `.iq` export). No type/lint debt to
  clean up later. See [docs/PUBLISHING.md](docs/PUBLISHING.md).
- **Agent skills** — `ciq-setup` and `ciq-sim-control` so an AI agent knows how to use all
  of the above, with a strict rule that scripts and skills change together.

## Quickstart

```powershell
git clone https://github.com/Marshall-Belk/garmin-connectiq-devkit
cd garmin-connectiq-devkit
.\install.cmd         # puts `ciqkit` on your PATH, then open a NEW terminal
ciqkit setup          # checks/installs Java, key, extension; guides the SDK install

# then, from your Monkey C project directory:
ciqkit build                          # BUILD SUCCESSFUL
ciqkit sim launch                     # runs in the simulator
ciqkit sim set battery=15 charging=on # deterministic device state
ciqkit sim shot                       # face-only PNG
```

> Prefer not to install? Call the launcher by its full path instead, e.g.
> `C:\path\to\garmin-connectiq-devkit\ciqkit.cmd sim launch`.

The SDK itself needs a free Garmin account (the SDK Manager download can't be scripted) —
`ciqkit setup` walks you through that one manual step. See [docs/INSTALL.md](docs/INSTALL.md).

## Configure your project

Zero-config works if you run the scripts from your project dir: the app name defaults to
the directory name and devices are read from `manifest.xml`. To be explicit, copy
[`ciqkit.conf.example`](ciqkit.conf.example) → `ciqkit.conf` in your project root:

```powershell
# CIQKIT_APP="MyWatchFace"
# CIQKIT_DEVICES="venu441mm venu445mm"
# CIQKIT_DEV_KEY="$HOME/.garmin/keys/developer_key.der"
# CIQKIT_TEST_DIR="$CIQKIT_PROJECT/test-output"
```

`CIQKIT_TEST_DIR` keeps test builds, test results and screenshots in a folder of their own
instead of `bin/`. Add that folder to your `.gitignore`. Details:
[docs/TESTING.md](docs/TESTING.md#where-test-output-goes).

`CIQKIT_WAIT="ready"` makes the simulator commands faster: they go on as soon as your app is on
the screen instead of waiting a fixed time. Details:
[docs/SIMULATOR_CONTROL.md](docs/SIMULATOR_CONTROL.md#waiting-for-the-simulator).

## `ciqkit sim` at a glance

```powershell
ciqkit sim launch | reload [--no-build]
ciqkit sim set battery=15 charging=on dnd=on notify=3   # file-based, deterministic
ciqkit sim display aod                                   # [UI] high|aod|off
ciqkit sim weather --avail on --cond Rain --temp 9       # [UI]
ciqkit sim shot [path]
ciqkit sim scenario <name> | list | gallery all
ciqkit test [device]
```

`set` keys: `battery charging days dnd notify alarms sleep time units colorshift
training wifi ble fontscale`. Weather and display-mode/AOD are the only states that require
UI automation (window messages, no extra permission) — everything else is a file edit. The
"why" and full evidence: [docs/SIMULATOR_CONTROL.md](docs/SIMULATOR_CONTROL.md).

## Reusable configs & automation

Named device states live in [`scenarios/default.scenarios`](scenarios/default.scenarios)
(and a project's own `scenarios.local`). Run one, or run them all into a screenshot folder
with an `index.md`:

```powershell
ciqkit sim scenario low-battery
ciqkit sim gallery all
```

Runnable examples (smoke test, battery sweep, store screenshots) are in
[`examples/`](examples/); project file templates are in [`templates/`](templates/).

## Repository layout

```
ciqkit.cmd  single CLI entry point (starts ciqkit.ps1; install.cmd puts it on your PATH)
install.cmd write a ciqkit launcher into %USERPROFILE%\.local\bin and add it to Path
scripts/    setup, build, test, export, check (preflight gate), simctl (the CLI)
lib/        common.ps1 — config + SDK/Java env resolution + strictness defaults
            simui.ps1 — simulator menus and dialogs through Win32 messages
scenarios/  default.scenarios — named device-state configs
examples/   runnable example scripts
templates/  ciqkit.conf / scenarios.local templates
docs/       INSTALL · BEST_PRACTICES · SIMULATOR_CONTROL · TESTING · SCREENSHOTS · PUBLISHING · REFERENCES
.claude/skills/  ciq-dev · ciq-setup · ciq-sim-control (agent skills)
AGENTS.md   agent guide   ·   CONTRIBUTING.md   golden rule + checklist
```

## Using it with an AI agent

The skills in `.claude/skills/` teach an agent to bootstrap the environment and drive the
simulator (including reading screenshots back to verify a change). They are intentionally
lean — deep reference is in `docs/` and read only when needed, so the toolkit doesn't bloat
an agent's context.

## Requirements & scope

- **Windows 10 or 11**, with the built-in Windows PowerShell 5.1 or newer. For macOS, use the
  [original toolkit](https://github.com/bayville/garmin-connectiq-devkit) this is forked from.
- Connect IQ SDK (via SDK Manager), Java 11 or newer, a Garmin account for the SDK.
- This is a **dev+test toolkit**, not an app. Your watch face / app lives in its own repo
  and consumes this one.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md). The golden rule: **changing a script's behavior
requires updating its matching skill + docs in the same change, and verifying against a
real simulator.**

## License

MIT — see [LICENSE](LICENSE).
