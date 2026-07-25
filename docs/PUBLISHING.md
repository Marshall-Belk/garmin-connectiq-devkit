# Publishing a Connect IQ app (readiness)

Garmin's Store submission expects a clean, strictly-typed, tested app. This toolkit
enforces the mechanical parts from day one so you don't accumulate type/lint debt and
scramble at submit time.

## Enforced automatically

Every build/test/export goes through **strict type checking (level 3) with warnings**
(`monkeyc -l 3 -w`) — the strictest of Garmin's type-check levels (0/1 gradual, 2
informative, 3 strict). Because it's the default, type errors surface on the very first
build, not months later.

Run the full gate any time:

```sh
scripts/check.sh
```

It fails on the first problem and covers:

1. **Strict RELEASE build for every device** in `CIQKIT_DEVICES` (type-check L3 + warnings).
2. **Unit tests** — must report `failed=0, errors=0`.
3. **Store package export** — produces `bin/<App>.iq`.

Tune strictness via env if ever needed (defaults are the strict values):
`CIQKIT_TYPECHECK=3`, `CIQKIT_WARN=on`.

## Still your responsibility (not automatable)

`check.sh` gets the code publish-clean; these remain manual:

- **Minimal permissions.** Only request what you use (`manifest.xml`). Extra permissions
  slow review and deter installs.
- **Store assets.** App icon, screenshots (use `examples/store-screenshots.sh`), a clear
  description, and category. Check current image size/format rules in the Garmin docs.
- **Localization.** Keep string IDs in parity across every `resources*/strings`.
- **On-device soak.** Sideload the release build to real hardware and wear it — the
  simulator won't catch every power/sensor/nullable-API edge.
- **Versioning.** Bump the version in `manifest.xml` for each submission.
- **Review the guidelines.** See [REFERENCES.md](REFERENCES.md) → "Store / publishing".

## Suggested workflow

```sh
# during development
scripts/build.sh            # strict build (fast feedback on types)
scripts/test.sh

# before every submission
scripts/check.sh            # the gate
examples/store-screenshots.sh
# then: on-device soak, bump version, upload the .iq
```

## CI note

`check.sh` is CI-friendly (it exits non-zero on failure), but the Connect IQ SDK needs a
Garmin-account download and the simulator needs a GUI session, so it runs on a
self-hosted/interactive macOS runner rather than a stock cloud runner.
