# Examples

Runnable, copy-pasteable scripts that show how to use the toolkit. Run each from your
Monkey C **project** directory (or set `CIQKIT_PROJECT=/path/to/project`), pointing at
this repo's scripts. They only use documented `ciqkit` commands, so they double as
living documentation. The two that take sets of pictures save them in the project's
[screenshot folder](../docs/SCREENSHOTS.md).

| Script | What it does |
|--------|--------------|
| [`smoke-test.ps1`](smoke-test.ps1) | Build → unit test → launch → screenshot. A one-shot "is everything wired up?" check. |
| [`battery-sweep.ps1`](battery-sweep.ps1) | Screenshot the app at several battery levels (and charging). Deterministic, no AI. |
| [`store-screenshots.ps1`](store-screenshots.ps1) | Capture a curated set of listing/marketing frames. Edit the `$shots` list to taste. |

Run one like this (Windows blocks unsigned scripts unless you allow it for that one run):

```powershell
powershell -ExecutionPolicy Bypass -File ..\garmin-connectiq-devkit\examples\smoke-test.ps1
```

All of these are just thin loops over `ciqkit sim` — read them, copy them, and
make your own. For a quick visual matrix of every named config, you don't even need a
script:

```powershell
ciqkit sim gallery all
```

Templates for project files live in [`../templates/`](../templates).
