# Monkey C & Connect IQ best practices

Recommendations for writing correct, efficient, publish-ready Connect IQ apps and watch
faces. Grounded in Garmin's official guidance (see [REFERENCES.md](REFERENCES.md)); consult
the official docs for anything version- or device-specific.

## Language (Monkey C)

- **Type-check at level 3 (strict).** This toolkit builds `-l 3 -w` by default. Add type
  annotations to declarations, parameters, and returns. Fix type errors — don't lower the
  level. Strict typing catches the majority of runtime crashes before they ship.
- **Handle null explicitly.** Many Garmin APIs return `null` (no HR, no weather, no
  activity yet). Use nullable types (`Type?`), check before use, and provide fallbacks.
  Level-3 typing enforces this.
- **Feature-detect optional APIs with `has`.** `if (System has :getDisplayMode) { … }` /
  `if (Toybox has :Weather) { … }`. Never assume an API exists on every device/firmware.
- **Respect the memory budget.** Watch faces and widgets have small heaps (often ~
  tens–hundreds of KB depending on device). Avoid large/there-forever allocations, release
  references you no longer need, and prefer `WeakReference` for back-pointers (e.g. a timer
  callback to a view) to avoid retain cycles. Check memory in the simulator (File → View
  Memory).
- **Don't allocate in hot paths.** Build fonts, transforms, arrays, and strings once and
  cache them; don't create them inside `onUpdate()`/draw.
- **Use `enum`/`const` and symbols** instead of magic numbers and stringly-typed keys.
- **Keep `(:test)` code out of production.** Put pure logic behind `(:test)` and assert on
  it; it's excluded from release builds.

## App structure

- **Lifecycle:** `AppBase` (app) → `View` + `InputDelegate` (screens). Do heavy init in
  `onLayout()`/`onShow()`, not per-frame. Clean up in `onHide()`/`onStop()`.
- **Resources over hardcoding:** keep strings, fonts, drawables, and layouts in
  `resources/`. Use **qualified resources** for per-device (`resources-<part>`), per-language
  (`resources-<lang>`), and per-setting variants instead of branching in code.
- **Settings & properties:** expose user options via `resources/settings/` +
  `Application.Properties`/`Storage`; read them through your data layer, not scattered
  through draw code. React in `onSettingsChanged()`.
- **Minimal permissions:** request only what you use in `manifest.xml`. Extra permissions
  slow Store review and reduce installs. Don't add Positioning/Comm just in case.

## Performance & power

- **`onUpdate()` is the hot path.** In it, do **not**: load resources, construct fonts or
  transforms, fetch weather/activity, or do expensive math. Consume pre-cached data only.
- **Poll sparingly.** Read sensors/activity/weather at a sensible cadence and cache; don't
  re-request every frame. Weather comes from Connect-cached data — no network permission
  needed.
- **Timers & background:** background services and temporal events are tightly limited
  (run time, frequency, memory). Keep them short and infrequent; do UI work in the view.
- **Draw only what changed where the platform allows**, but see the watch-face AMOLED note
  below before reaching for partial updates.

## Watch faces specifically

- **Power states:** high power calls `onUpdate()` ~1×/second; low power ~1×/minute. Select
  the renderer in `onEnterSleep()`/`onExitSleep()`.
- **MIP vs AMOLED:** `onPartialUpdate()` (once-per-second seconds hand in low power) is for
  **MIP** displays. **AMOLED devices must not use it** — use a proper always-on design.
- **Always-On Display (AOD)** must be a separate, sparse composition: predominantly black,
  minimal dim content, **shifted each minute** to prevent burn-in, no permanent bright
  border/large filled areas, and within Garmin's luminance/pixel budget. Validate with the
  simulator's **Screen Heat Map** and display-mode toggle.
- **Keep the active and AOD renderers separate** — don't branch a single draw path.

## Graphics & display robustness

- **Resolution/shape independence:** derive geometry from `dc.getWidth()`/`getHeight()`
  and a scale factor; support round/semi-round/rectangular and multiple sizes. Never
  hardcode one resolution.
- **Color depth varies per device** — check the device reference; some are 64-color, some
  full color. Test your palette on target devices.
- **Use `BufferedBitmap`/layers** for expensive static composition you can reuse, mindful
  of memory.
- **Anti-aliasing** where supported improves arcs/curves; feature-detect it.

## Localization & internationalization

- Keep **string IDs in parity** across every `resources*/strings` (e.g. `strings/` and
  `resources-<lang>/strings/`). A missing ID in one locale is a defect.
- Respect **device unit and format prefs**: 12/24-hour, °C/°F, distance units,
  first-day-of-week. Read them from `System.getDeviceSettings()`; don't assume.

## Robustness checklist

- Nullable APIs handled (HR, weather, activity, sensors) with fallbacks.
- Optional APIs guarded with `has`.
- Unit/format prefs honored (12/24h, C/F, units).
- Multiple resolutions/shapes render correctly.
- No resource/font/transform allocation in `onUpdate()`.
- AOD (if a watch face) sparse, shifted, black, no partial update on AMOLED.
- Minimal permissions.
- String-ID parity across locales.

## Testing & shipping

- Unit-test pure logic (`ciqkit test`); mock `Dc` for draw/AOD coverage
  ([TESTING.md](TESTING.md)).
- Reproduce device states deterministically in the simulator
  ([SIMULATOR_CONTROL.md](SIMULATOR_CONTROL.md)); screenshot visual changes.
- Run `ciqkit check` (strict release build all devices + tests + `.iq`) before every
  submission, then the manual list in [PUBLISHING.md](PUBLISHING.md) — including an
  **on-device soak** on real hardware, which the simulator can't fully replace.

## Common pitfalls (learned the hard way)

Concrete bugs that are easy to introduce and easy to miss — worth a grep before shipping.

- **`native` is a reserved keyword.** So are the type/qualifier words. Don't name a local
  `native` (or `var`, `method`, …); the compiler's error points at a mismatched brace far
  away, not the real line. If a brace error makes no sense, look for a keyword used as an
  identifier.
- **Hourly forecast: know the tradeoff between `forecastTime` and `clock.hour + i`.**
  `Weather.getHourlyForecast()` entries are keyed by their own `forecastTime`, and the first
  entry is often the *next* top-of-hour — so labeling by `forecastTime`
  (`Gregorian.info(item.forecastTime, FORMAT_SHORT).hour`) is the *accurate* choice. But if
  the forecast data can be misaligned with the displayed clock (stale data, or the simulator,
  where forecast times don't track the set clock), those labels read as confusing hours
  unrelated to the time on screen. Clock-relative labels (`clock.hour + i`) always look right
  next to the clock, at the cost of a possible one-hour label/temperature skew. Pick per your
  priority — we chose clock-relative for a watch face because the confusion was worse than the
  skew.
- **`Float.format("%.0f")` renders `"-0"`** for values in `(-0.5, 0)`. Normalize (`if
  (s.equals("-0")) { s = "0"; }`) before display — temperatures near zero otherwise show `-0°`.
- **Weather condition: `getCurrentConditions()` can be null or stale; forecast entries have
  their own `condition`.** Prefer current, fall back to `forecast[0].condition`. Note the
  simulator's Weather editor only sets the *current* condition — it can't vary per-hour
  forecast conditions, so test icon changes via the current condition.
- **Don't call `ActivityMonitor.getInfo()` / `System.getSystemStats()` per widget in the
  draw path.** In the once-per-second high-power path, fetch each once per `onUpdate` and
  pass the snapshot down. It's easy to accidentally call `getInfo()` inside a per-metric loop.
- **Guard `System.getDisplayMode()` with `System has :getDisplayMode`** everywhere, including
  in the AOD renderer — not just the main view. An unguarded call is a latent crash if the
  product list ever widens.
- **AOD: draw a large time as a hollow OUTLINE, not filled.** On AMOLED only lit pixels cost
  power, so outline the time (draw the glyph offset 8× in a dim color, then overdraw the
  interior in black) — you get a big, legible always-on time that stays under the luminance
  budget. Keep the AOD view sparse, predominantly black, and shifted every minute (use
  genuinely coprime shift periods so the position doesn't silently repeat).
- **Centering tinted SVG icons: normalize by native size.** Icon SVGs often have different
  `width`/viewBox sizes, so a fixed pixel offset mis-centers them at different scales.
  Compute the scale from each icon's native size and center via the `AffineTransform`.
- **PowerShell 5.1 (toolkit scripts): `2>&1` on a program turns its stderr into errors**, and
  under `$ErrorActionPreference = 'Stop'` the first one ends the script. `monkeyc` writes plain
  warnings to stderr, so a good build looks like a crash. Use `Invoke-CiqTool` from
  `lib/common.ps1`, then check `$LASTEXITCODE`.
