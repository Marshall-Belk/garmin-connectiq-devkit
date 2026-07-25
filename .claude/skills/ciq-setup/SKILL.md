---
name: ciq-setup
description: Bootstrap a Garmin Connect IQ / Monkey C development environment on macOS — install Java 17, the Connect IQ SDK (via SDK Manager), a signing developer key, and the VS Code Monkey C extension, then configure a project so it can build, test, and run in the simulator. Use when setting up Connect IQ development from scratch, when builds fail with "no active SDK"/"key not found", or when onboarding this toolkit to a new machine or project.
---

# Set up Connect IQ development (garmin-connectiq-devkit)

> **This skill drives the garmin-connectiq-devkit toolkit.** Get it once:
> `git clone https://github.com/bayville/garmin-connectiq-devkit && cd garmin-connectiq-devkit && ./install.sh`
> — that puts the `ciqkit` command on your PATH. Full detail:
> [INSTALL.md](https://github.com/bayville/garmin-connectiq-devkit/blob/main/docs/INSTALL.md).

Goal: get a machine from nothing to "can build a Monkey C app and run it in the simulator".

## Run the bootstrapper first

```sh
ciqkit setup
```

It is idempotent and automates what it can:
- **Java 17** — installs `openjdk@17` via Homebrew if missing.
- **Developer key** — generates a signing key at `~/.garmin/keys/developer_key.der`
  (outside any repo) if absent.
- **VS Code Monkey C extension** — installs `garmin.monkey-c` if the `code` CLI exists.
- **Verifies** the active SDK.

## The one manual step (Garmin login required)

The **SDK itself cannot be scripted** — Garmin gates the SDK Manager behind a free
account. When `setup.sh` reports no active SDK, tell the user to:

1. Download the **Connect IQ SDK Manager**: https://developer.garmin.com/connect-iq/sdk/
2. Run it, sign in with a Garmin account, accept the license.
3. Install the **latest Connect IQ SDK** and mark it **Active**.
4. In the **Devices** tab, install the device(s) the target project's `manifest.xml`
   lists (`<iq:product id="...">`).
5. Re-run `ciqkit setup`.

Do NOT ask the user for Garmin credentials or try to automate the login.

## Configure the project

Each Monkey C project needs a `ciqkit.conf` (copy the toolkit's `ciqkit.conf.example`) — or
rely on auto-detection (app name = dir name, devices parsed from `manifest.xml`). See
[README.md](https://github.com/bayville/garmin-connectiq-devkit/blob/main/README.md).

## Verify it works

```sh
cd <project>
ciqkit build          # expect BUILD SUCCESSFUL
ciqkit test           # expect PASSED (…failed=0, errors=0)
ciqkit sim launch     # app renders in the simulator
ciqkit check          # publish-readiness gate (strict L3)
```

Builds/tests/export use **strict type-check level 3 + warnings** by default, so a project
stays publish-ready from the start. `ciqkit check` runs the full gate (strict release build
for all devices → tests → `.iq` export). See
[PUBLISHING.md](https://github.com/bayville/garmin-connectiq-devkit/blob/main/docs/PUBLISHING.md).

## Governance (do not skip)

If you change `setup.sh` or the install flow, update this skill and `docs/INSTALL.md`
in the same change and re-verify on a real machine. See
[CONTRIBUTING.md](https://github.com/bayville/garmin-connectiq-devkit/blob/main/CONTRIBUTING.md).
