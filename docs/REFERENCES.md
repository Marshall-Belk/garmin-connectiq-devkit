# References

Official Garmin Connect IQ documentation and useful external material. Prefer the
official docs for anything version-specific (APIs, store rules, image sizes).

## Official Garmin

- **Connect IQ developer home** — https://developer.garmin.com/connect-iq/
- **Get the SDK / SDK Manager** — https://developer.garmin.com/connect-iq/sdk/
- **Connect IQ Basics** (first app, app types) — https://developer.garmin.com/connect-iq/connect-iq-basics/
- **Core Topics** (backgrounding, persistence, complications, etc.) — https://developer.garmin.com/connect-iq/core-topics/
- **Testing & Debugging** — https://developer.garmin.com/connect-iq/core-topics/debugging/
- **Unit testing** — https://developer.garmin.com/connect-iq/core-topics/unit-testing/
- **API docs (Toybox reference)** — https://developer.garmin.com/connect-iq/api-docs/
- **Programmer's Guide** — https://developer.garmin.com/downloads/connect-iq/resources/programmers-guide/
- **Device reference** (capabilities, resolutions, product IDs) — https://developer.garmin.com/connect-iq/reference-guides/devices-reference/
- **User Experience / design guidelines** — https://developer.garmin.com/connect-iq/user-experience-guidelines/
- **Store / publishing** — https://developer.garmin.com/connect-iq/submit-an-app/
- **Monkey C VS Code extension** — search "Monkey C" (publisher `garmin`) in the Marketplace.

## Watch-face specifics (if you build faces)

- Watch-face core topic — https://developer.garmin.com/connect-iq/core-topics/watch-faces/
- Always-on / AMOLED low-power and burn-in guidance is in the watch-face and
  user-experience docs above. Keep the always-on view sparse, shifted, and mostly black.

## In this repo

- [BEST_PRACTICES.md](BEST_PRACTICES.md) — Monkey C + Connect IQ best practices (typing,
  memory, power, AOD, resolution independence, localization).
- [SIMULATOR_CONTROL.md](SIMULATOR_CONTROL.md) — scripted simulator control (file-based
  vs UI-only), reverse-engineered.
- [PUBLISHING.md](PUBLISHING.md) — publish-readiness gate + manual checklist.
- [TESTING.md](TESTING.md) — unit tests + simulator scenario testing.
- [INSTALL.md](INSTALL.md) — environment setup.
- [SCREENSHOTS.md](SCREENSHOTS.md) — capturing frames.

> Garmin restructures its docs periodically. If a link 404s, start from
> https://developer.garmin.com/connect-iq/ and search.
