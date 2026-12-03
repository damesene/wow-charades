# Contributing

- `tests/harness.lua` runs the automated checks against a mocked WoW API: `lua5.1 tests/harness.lua` from the repository root. It loads the addon's files as `Charades.toc` lists them, then the cases in `tests/cases/` in the order it lists them. The mock is `tests/mock.lua`; what the cases share (`check`, `log`, `popup`, `ed`, ...) is global there on purpose. A new check goes into the case file of its area; a case file can use up to 200 locals of its own.
- Releases: push an annotated tag like `v1-5-0`; GitHub Actions packages the addon and uploads it (see `.github/workflows/release.yml`).
