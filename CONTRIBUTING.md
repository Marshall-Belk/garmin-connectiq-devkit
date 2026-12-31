# Contributing

Thanks for improving **garmin-connectiq-devkit**. This project pairs executable
tooling with agent skills, so it has one non-negotiable rule.

## The golden rule: tools and skills change together

The scripts and the skills in `.claude/skills/` are a **matched pair**. A skill that
describes behavior the script no longer has is worse than no skill at all — an agent
will confidently do the wrong thing.

**Every change to script behavior MUST, in the same pull request:**

1. **Update the affected skill(s).** If you touch `scripts/simctl.ps1` or `lib/simui.ps1` (commands, flags,
   output, scenario format), update `.claude/skills/ciq-sim-control/SKILL.md`. If you
   touch `scripts/setup.ps1` or the install flow, update `.claude/skills/ciq-setup/SKILL.md`
   and `docs/INSTALL.md`.
2. **Update the docs** that describe it (`docs/*.md`, `README.md`, `--help` text).
3. **Verify against a real simulator.** Not a dry run — actually launch the sim, run the
   changed command, and confirm the result (a screenshot for anything visual). Note in
   the PR what you ran and paste the outcome.
4. **Keep it deterministic-first.** New capabilities should work as plain scripts/config
   without an AI in the loop. AI orchestration is a layer on top, never a requirement.

A PR that changes a command without touching its skill will be rejected.

## Verification checklist (paste into your PR)

```
[ ] Built a target project:            ciqkit build                -> BUILD SUCCESSFUL
[ ] Ran unit tests:                    ciqkit test                 -> PASSED (…errors=0)
[ ] Exercised the changed command in a running simulator
[ ] Captured a screenshot if behavior is visual
[ ] Updated the matching skill(s) in .claude/skills/
[ ] Updated docs/ and --help text
[ ] No hardcoded paths, usernames, keys, or personal data (grep before commit)
```

## Guardrails

- **Never commit** developer keys (`*.der`/`*.pem`), build output (`bin/`, `*.prg`,
  `*.iq`), test output, screenshots, or a real `ciqkit.conf`. `.gitignore` covers these — keep it that
  way.
- **No hardcoded absolute paths or usernames.** Use `$HOME`, `$env:APPDATA`
  and the `CIQKIT_*` variables.
- **Respect the simulator control model** (`docs/SIMULATOR_CONTROL.md`): file-based state
  via `simulator.ini`; UI automation only for weather + display mode. If you discover a
  file/command path for those, document the evidence and update the doc.
- **Windows-first.** This fork targets Windows and must keep working on the built-in Windows
  PowerShell 5.1; keep platform assumptions explicit and guarded.

## Scope

This is a dev+test toolkit, not a watch-face project. Example apps or watch-face code
belong in their own repos that consume this toolkit.
