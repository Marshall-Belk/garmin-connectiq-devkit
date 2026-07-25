# Screenshots

The simulator's `File → Save Screen Capture` writes a **face-only PNG** (the round/rect
display, no device bezel), which is ideal for READMEs, store listings, and visual review.
`simctl` drives it.

## One-off

```sh
scripts/simctl.sh shot                       # -> bin/screenshots/shot-<timestamp>.png
scripts/simctl.sh shot bin/screenshots/x.png # explicit path
```

The path may be relative (to your CWD) or absolute. After capturing, open/READ the PNG to
inspect it.

## A set (deterministic)

```sh
scripts/simctl.sh scenario charging          # applies a config + screenshots it
scripts/simctl.sh gallery all                # all scenarios -> one folder + index.md
examples/store-screenshots.sh                # a curated marketing set (editable)
```

## Store listing frames

`examples/store-screenshots.sh` captures a curated, repeatable set. Edit its `shots` list
to present your app the way you want (hero, charging, notifications, night, …). Because
each frame is set via `simulator.ini`, the set is identical every run — good for updating
a listing after a visual change.

For the two states with no file — **weather** and **AOD** — add `[UI]` frames (the script
has commented examples). Those need macOS Accessibility permission.

## Requirements & notes

- `shot` uses UI automation (the File menu) but needs **no** Screen Recording permission.
- If `shot` errors, grant the terminal **Accessibility** permission (System Settings →
  Privacy & Security → Accessibility) and make sure no modal dialog is open.
- Store submission has its own image-size/format rules — check the current Connect IQ
  developer docs ([REFERENCES.md](REFERENCES.md)); this toolkit produces the raw frames,
  not the final resized assets.
