## Agent skills

### Issue tracker

Issues and specs live in GitHub Issues on `lzheng152/Schoolgameproject` (via `gh` CLI). See `docs/agents/issue-tracker.md`.

### Triage labels

Default five canonical roles (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context layout (`GLOSSARY.md` + `docs/adr/` at the repo root, created lazily). See `docs/agents/domain.md`.

### Verification & standards

- Run `powershell -ExecutionPolicy Bypass -File .\tools\check.ps1` (add `-Suite <pattern>` for fast single-suite TDD loops, `-Screenshots` for visual capture) to verify static checks and the headless Godot test suite.
- Review changes against `CODING_STANDARDS.md`.
- See `docs/agents/map-and-sim-notes.md` when placing new homestead NPCs/structures or navigating `scripts/sim/`.
