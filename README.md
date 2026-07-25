# garmin-connectiq-devkit

**A macOS toolkit for developing and _testing_ Garmin Connect IQ (Monkey C) apps —
including deterministic, scriptable control of the Connect IQ simulator.**

Clone it, run one setup script, and you get: a bootstrapped SDK/Java/key/VS Code
environment, thin `build` / `test` / `export` wrappers for any Monkey C project, and
`simctl` — a command-line driver that puts the simulator into any device state (battery,
charging, Do Not Disturb, notifications, weather, always-on/AOD, …), runs reusable test
scenarios, and captures screenshots. It works as **plain scripts and config files** (no
AI required); an AI agent is an optional layer that adds orchestration and reads the
screenshots back.

> Why it exists: simulator device-state is normally set by hand through menus. This
> toolkit reverse-engineered what the simulator persists, so almost everything can be set
> from a file — making watch-face/app testing repeatable, automatable, and agent-friendly.

## What you get

- **One-command setup** — Java 17, a signing developer key, the VS Code Monkey C
  extension, and SDK verification (`scripts/setup.sh`).
- **Project-agnostic build/test/export** — auto-detects app name + devices from your
  `manifest.xml`, or configure via `ciqkit.conf`.
- **`simctl` simulator control** — file-based device state (no UI), plus UI automation for
  the two states that have no file (weather + display mode), plus screenshots.
- **Reusable configs + a gallery runner** — name device states once, then `scenario` or
  `gallery all` them into a screenshot folder to eyeball differences.
- **Publish-ready from day one** — every build/test/export uses Garmin's strict
  type-check level 3 + warnings, and `scripts/check.sh` runs the full submission gate
  (strict release build for all devices → tests → `.iq` export). No type/lint debt to
  clean up later. See [docs/PUBLISHING.md](docs/PUBLISHING.md).
- **Agent skills** — `ciq-setup` and `ciq-sim-control` so an AI agent knows how to use all
  of the above, with a strict rule that scripts and skills change together.

## Quickstart

```sh
git clone https://github.com/bayville/garmin-connectiq-devkit
cd garmin-connectiq-devkit
./install.sh          # puts the `ciqkit` command on your PATH (~/.local/bin)
ciqkit setup          # installs Java/key/extension; guides the SDK install

# then, from your Monkey C project directory:
ciqkit build                          # BUILD SUCCESSFUL
ciqkit sim launch                     # runs in the simulator
ciqkit sim set battery=15 charging=on # deterministic device state
ciqkit sim shot                       # face-only PNG
```

> Prefer not to install? Every command also works as the script directly, e.g.
> `/path/to/garmin-connectiq-devkit/scripts/simctl.sh launch`.

The SDK itself needs a free Garmin account (the SDK Manager download can't be scripted) —
`setup.sh` walks you through that one manual step. See [docs/INSTALL.md](docs/INSTALL.md).

## Configure your project

Zero-config works if you run the scripts from your project dir: the app name defaults to
the directory name and devices are read from `manifest.xml`. To be explicit, copy
[`ciqkit.conf.example`](ciqkit.conf.example) → `ciqkit.conf` in your project root:

```sh
# CIQKIT_APP="MyWatchFace"
# CIQKIT_DEVICES="venu441mm venu445mm"
# CIQKIT_DEV_KEY="$HOME/.garmin/keys/developer_key.der"
```

## `ciqkit sim` at a glance

```sh
ciqkit sim launch | reload
ciqkit sim set battery=15 charging=on dnd=on notify=3   # file-based, deterministic
ciqkit sim display aod                                   # [UI] high|aod|off
ciqkit sim weather --avail on --cond Rain --temp 9       # [UI]
ciqkit sim shot [path]
ciqkit sim scenario <name> | list | gallery all
ciqkit test [device]
```

`set` keys: `battery charging days dnd notify alarms sleep time units colorshift
training wifi ble`. Weather and display-mode/AOD are the only states that require UI
automation (macOS Accessibility permission) — everything else is a file edit. The
"why" and full evidence: [docs/SIMULATOR_CONTROL.md](docs/SIMULATOR_CONTROL.md).

## Reusable configs & automation

Named device states live in [`scenarios/default.scenarios`](scenarios/default.scenarios)
(and a project's own `scenarios.local`). Run one, or run them all into a screenshot folder
with an `index.md`:

```sh
ciqkit sim scenario low-battery
ciqkit sim gallery all
```

Runnable examples (smoke test, battery sweep, store screenshots) are in
[`examples/`](examples/); project file templates are in [`templates/`](templates/).

## Repository layout

```
ciqkit      single CLI entry point (install.sh puts it on your PATH)
install.sh  symlink ciqkit into ~/.local/bin
scripts/    setup, build, test, export, check (preflight gate), simctl (the CLI)
lib/        common.sh — config + SDK/Java env resolution + strictness defaults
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

- **macOS** (the simulator control is macOS-specific today).
- Connect IQ SDK (via SDK Manager), Java 17, a Garmin account for the SDK.
- This is a **dev+test toolkit**, not an app. Your watch face / app lives in its own repo
  and consumes this one.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md). The golden rule: **changing a script's behavior
requires updating its matching skill + docs in the same change, and verifying against a
real simulator.**

## License

MIT — see [LICENSE](LICENSE).
