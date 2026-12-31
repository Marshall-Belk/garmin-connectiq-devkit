# AGENTS.md — guide for AI agents working in this repo

This was a macOS toolkit. We will be making updates to convert all functionality to Windows. Automatically substitute macOS functions with the equivalent in Windows

**garmin-connectiq-devkit** is a Windows toolkit for developing and **testing** Garmin
Connect IQ (Monkey C) apps: environment bootstrap, build/test/export wrappers, and —
the core value — **deterministic, scriptable control of the Connect IQ simulator** with
optional AI orchestration on top.

## What to reach for

| Task | Use |
|------|-----|
| Write / change Monkey C code, watch faces | skill `ciq-dev` (routes to build/test/check) |
| Set up SDK / Java / key / extension | `ciqkit setup` · skill `ciq-setup` |
| Build / test / export a project | `ciqkit build` · `ciqkit test` · `ciqkit export` |
| Publish-readiness gate (strict L3 build + tests + export) | `ciqkit check` · [docs/PUBLISHING.md](docs/PUBLISHING.md) |
| Drive the simulator, screenshots | `ciqkit sim` · skill `ciq-sim-control` |
| Reusable device configs | `scenarios/default.scenarios`, project `scenarios.local` |
| Runnable examples | `examples/` |

Read [`docs/SIMULATOR_CONTROL.md`](docs/SIMULATOR_CONTROL.md) before touching simulator
control — it documents exactly what is file-controllable vs UI-only, with evidence.

## Operating principles

1. **Deterministic first.** Everything works as plain scripts + config files without an
   AI. Agents orchestrate and interpret (e.g. read screenshots); they are never required.
2. **File-based over UI.** Device state goes through `simulator.ini` (no UI). Only weather
   and display-mode/AOD need UI automation — proven, not a shortcut.
3. **Prove visual claims.** After a render-affecting change, screenshot and actually look.
4. **No secrets, no hardcoded paths.** `$HOME`, `$env:APPDATA` and `CIQKIT_*` only. Never commit keys,
   `bin/`, test output, screenshots, or a real `ciqkit.conf`.

## Windows notes

- Scripts are PowerShell and must run on **Windows PowerShell 5.1**: plain ASCII source, no
  `&&`, `??` or ternaries. Run them through `ciqkit`, which handles the execution policy.
- SDK tools are `.bat` files, and `monkeydo.bat` takes `/t` and `/a`, not `-t` and `-a`.
- Menus and dialogs go through `lib/simui.ps1` (Win32 messages). Don't add mouse or
  keyboard simulation: it needs window focus and breaks when someone uses the PC.

## The golden rule

**Changing a script's behavior REQUIRES updating its matching skill + docs in the same
change, and verifying against a real simulator.** Full policy and PR checklist:
[`CONTRIBUTING.md`](CONTRIBUTING.md). Skills that drift from the scripts are treated as
bugs.
