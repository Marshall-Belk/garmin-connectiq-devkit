# Install — Connect IQ development on macOS

From nothing to "can build a Monkey C app and run it in the simulator." Most of this is
automated by [`scripts/setup.sh`](../scripts/setup.sh); one step needs a Garmin login.

## Prerequisites

- **macOS** (Apple Silicon or Intel). Simulator control here is macOS-specific.
- **Homebrew** — https://brew.sh (for Java; optional if you install a JDK yourself).
- A free **Garmin account** (for the SDK Manager download).

## 1. Run the bootstrapper

```sh
git clone <this-repo> garmin-connectiq-devkit
cd garmin-connectiq-devkit
./scripts/setup.sh
```

It installs/verifies:

- **Java 17** (`brew install openjdk@17`) — required by `monkeyc`/`monkeydo`.
- A **developer signing key** at `~/.garmin/keys/developer_key.der` (kept outside any
  repo). Back this up: Garmin ties app updates to it.
- The **VS Code Monkey C extension** (`garmin.monkey-c`) if the `code` CLI is present.

## 2. Install the SDK (manual — Garmin login required)

The SDK cannot be scripted. When `setup.sh` says there's no active SDK:

1. Download the **Connect IQ SDK Manager**: https://developer.garmin.com/connect-iq/sdk/
2. Run it, sign in, accept the license.
3. Install the **latest Connect IQ SDK** and mark it **Active**.
4. In the **Devices** tab, install every device your project's `manifest.xml` targets
   (`<iq:product id="...">`, e.g. `venu445mm`).
5. Re-run `./scripts/setup.sh` to confirm.

The active SDK is recorded at
`~/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg`; the toolkit reads it
automatically.

## 3. Point the toolkit at your project

Two options:

- **Auto-detect:** run the scripts from inside your project dir. App name defaults to the
  directory name; devices are parsed from `manifest.xml`.
- **Explicit:** copy `ciqkit.conf.example` → `ciqkit.conf` in your project root and set
  `CIQKIT_APP`, `CIQKIT_DEVICES`, etc. (see the file for all options).

## 4. Verify

```sh
cd <your-project>
/path/to/garmin-connectiq-devkit/scripts/build.sh     # BUILD SUCCESSFUL
/path/to/garmin-connectiq-devkit/scripts/test.sh      # PASSED (…errors=0)
/path/to/garmin-connectiq-devkit/scripts/simctl.sh launch
```

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| `no active Connect IQ SDK` | Finish step 2, mark an SDK Active, re-run `setup.sh`. |
| `developer key not found` | Re-run `setup.sh`, or set `CIQKIT_DEV_KEY` to your `.der`. |
| `no jungle at …/monkey.jungle` | Set `CIQKIT_JUNGLE` in `ciqkit.conf`. |
| Build can't find a device | Install that device in the SDK Manager's Devices tab. |
| `[UI]`/screenshot commands fail | Grant the terminal **Accessibility** permission. |
