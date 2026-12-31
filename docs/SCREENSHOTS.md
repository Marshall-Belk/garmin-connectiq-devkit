# Screenshots

The simulator's `File → Save Screen Capture` writes a **face-only PNG** (the round/rect
display, no device bezel), which is ideal for READMEs, store listings, and visual review.
`ciqkit sim shot`
drives it.

## One-off

```powershell
ciqkit sim shot                       # -> bin/screenshots/shot-<timestamp>.png
ciqkit sim shot bin/screenshots/x.png # explicit path
```

Without a path, pictures go to `CIQKIT_SHOT_DIR` if it is set, else `CIQKIT_TEST_DIR/pictures`,
else `bin/screenshots`. `scenario`, `gallery` and the example scripts follow the same rule.

The path may be relative (to your CWD) or absolute. After capturing, open/READ the PNG to
inspect it.

## A set (deterministic)

```powershell
ciqkit sim scenario charging          # applies a config + screenshots it
ciqkit sim gallery all                # all scenarios -> one folder + index.md
powershell -ExecutionPolicy Bypass -File <toolkit>\examples\store-screenshots.ps1                # a curated marketing set (editable)
```

## Store listing frames

`examples/store-screenshots.ps1` captures a curated, repeatable set. Edit its `$shots` list
to present your app the way you want (hero, charging, notifications, night, …). Because
each frame is set via `simulator.ini`, the set is identical every run — good for updating
a listing after a visual change.

For the two states with no file — **weather** and **AOD** — add `[UI]` frames (the script
has commented examples).

## Requirements & notes

- `shot` uses UI automation (the File menu) but needs no special permission, and the simulator
  window doesn't have to be in front.
- If `shot` errors, close any dialog that is open in the simulator and try again. If the
  simulator runs as administrator, the terminal must too.
- Store submission has its own image-size/format rules — check the current Connect IQ
  developer docs ([REFERENCES.md](REFERENCES.md)); this toolkit produces the raw frames,
  not the final resized assets.
