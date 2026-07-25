# Examples

Runnable, copy-pasteable scripts that show how to use the toolkit. Run each from your
Monkey C **project** directory (or set `CIQKIT_PROJECT=/path/to/project`), pointing at
this repo's scripts. They only use documented `simctl` commands, so they double as
living documentation.

| Script | What it does |
|--------|--------------|
| [`smoke-test.sh`](smoke-test.sh) | Build → unit test → launch → screenshot. A one-shot "is everything wired up?" check. |
| [`battery-sweep.sh`](battery-sweep.sh) | Screenshot the app at several battery levels (and charging). Deterministic, no AI. |
| [`store-screenshots.sh`](store-screenshots.sh) | Capture a curated set of listing/marketing frames. Edit the `shots` list to taste. |

All of these are just thin loops over `scripts/simctl.sh` — read them, copy them, and
make your own. For a quick visual matrix of every named config, you don't even need a
script:

```sh
../garmin-connectiq-devkit/scripts/simctl.sh gallery all
```

Templates for project files live in [`../templates/`](../templates).
