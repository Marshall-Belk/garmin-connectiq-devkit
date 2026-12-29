# Install — Connect IQ development on Windows

From nothing to "can build a Monkey C app and run it in the simulator." Most of this is
automated by [`ciqkit setup`](../scripts/setup.ps1); one step needs a Garmin login.

## Prerequisites

- **Windows 10 or 11.** The scripts run on the built-in Windows PowerShell 5.1.
- **winget** (included with Windows; for Java, optional if you install a JDK yourself).
- **Git for Windows** — also supplies the `openssl` that generates a signing key.
- A free **Garmin account** (for the SDK Manager download).

## 1. Run the bootstrapper

```powershell
git clone -b windows-update https://github.com/Marshall-Belk/garmin-connectiq-devkit
cd garmin-connectiq-devkit
.\install.cmd     # puts `ciqkit` on your PATH; re-runnable, no admin rights
# open a NEW terminal so it sees the updated PATH, then:
ciqkit setup
```

`install.cmd` writes a small `ciqkit.cmd` launcher into `%USERPROFILE%\.local\bin` (override
with `CIQKIT_BINDIR`) and adds that folder to your user `Path`. You can skip it and call
`ciqkit.cmd` by its full path, but `ciqkit` is what the skills and docs assume.

**Why `.cmd` launchers?** Windows blocks unsigned `.ps1` files by default. The launcher allows
them for that one process, so you never have to loosen the policy for the whole PC.

It installs/verifies:

- **Java 11 or newer** — required by `monkeyc`/`monkeydo`. If it is missing, setup installs
  Microsoft OpenJDK 17 with `winget`.
- A **developer signing key** at `%USERPROFILE%\.garmin\keys\developer_key.der` (kept
  outside any repo). Back this up: Garmin ties app updates to it. **Already have a key?** Copy it
  there first, or set `CIQKIT_DEV_KEY`, so setup doesn't generate a second one.
- The **VS Code Monkey C extension** (`garmin.monkey-c`) if the `code` CLI is present.

## 2. Install the SDK (manual — Garmin login required)

The SDK cannot be scripted. When `ciqkit setup` says there's no active SDK:

1. Download the **Connect IQ SDK Manager**: https://developer.garmin.com/connect-iq/sdk/
2. Run it, sign in, accept the license.
3. Install the **latest Connect IQ SDK** and mark it **Active**.
4. In the **Devices** tab, install every device your project's `manifest.xml` targets
   (`<iq:product id="...">`, e.g. `venu445mm`).
5. Re-run `ciqkit setup` to confirm.

The active SDK is recorded at
`%APPDATA%\Garmin\ConnectIQ\current-sdk.cfg`; the toolkit reads it
automatically.

## 3. Point the toolkit at your project

Two options:

- **Auto-detect:** run the scripts from inside your project dir. App name defaults to the
  directory name; devices are parsed from `manifest.xml`.
- **Explicit:** copy `ciqkit.conf.example` → `ciqkit.conf` in your project root and set
  `CIQKIT_APP`, `CIQKIT_DEVICES`, etc. (see the file for all options).

## 4. Verify

```powershell
cd <your-project>
ciqkit build          # BUILD SUCCESSFUL
ciqkit test           # PASSED (…errors=0)
ciqkit sim launch
```

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| `no active Connect IQ SDK` | Finish step 2, mark an SDK Active, re-run `ciqkit setup`. |
| `developer key not found` | Re-run `ciqkit setup`, or set `CIQKIT_DEV_KEY` to your `.der`. |
| `no jungle at …/monkey.jungle` | Set `CIQKIT_JUNGLE` in `ciqkit.conf`. |
| Build can't find a device | Install that device in the SDK Manager's Devices tab. |
| `ciqkit` is not recognized | Open a new terminal, or re-run `install.cmd`. |
| `running scripts is disabled on this system` | Run `ciqkit` or `ciqkit.cmd`, not the `.ps1` directly. |
| `[UI]`/screenshot commands fail | Close any open simulator dialog. If the simulator runs as administrator, so must the terminal. |
