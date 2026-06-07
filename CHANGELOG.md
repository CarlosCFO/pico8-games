# Changelog

Format: [Keep a Changelog](https://keepachangelog.com/).
Versioning: SemVer, per project (engine + each game). See `docs/ROADMAP.md`.

## [Unreleased]

### Added
- **S0** — monorepo scaffold and LUMINARY engine skeletons (`core`, `fx`, `audio`, `save`, `debug`).
- Build pipeline stub (`tools/build.sh`, shrinko8).
- Project docs: foundation plan, roadmap, audio brief.
- Repo hygiene: README, LICENSE (MIT), `.gitignore`.
- Pre-refactor baselines imported: `games/toms/toms.p8`, `games/alefstar/alefstar.p8`.
### S1 — Tom's build pipeline
- shrinko8 wired up (`tools/build.sh toms`).
- Baseline budget: 3771 tokens (46%), 8267 chars, 3763 compressed.
- Tagged `toms-v0.1.0-alpha`.
