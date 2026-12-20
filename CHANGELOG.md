# Changelog

## 0.1.4 · 2026-12-20

- Normalize packaged archive text files (including `LICENSE`) to LF so byte-level SHA-256 verification matches identically across Windows packaging and Linux CI consumers.

## 0.1.3 · 2026-12-20

- Upgrade official acceptance and CI verification toolchain to `moon 0.1.20261207` / `moonc v1.0.0-rc2+ca74ebe6d` (`hustcer/setup-moonbit@v1.27`), while preserving compatibility with `1.0.0-rc1+3c0520448`.
- Accept `-h` / `help` and `-v` / `-V` / `version` CLI flags alongside `--help` and `--version`, and add subpackage documentation for `cmd/shift` and `examples/api_plan`.
- Expand `boundary_test.mbt` to 42 tests per backend (`native`, `js`, `wasm-gc`, `wasm`), covering closed-interval `budget` (`1..2000000`), job index, identifier length (`1..48`), weight (`1..100000`), maximum scale (`64` slots, `32` feeders, `64` jobs), and all `verify` finding codes.
- Add 8-column `docs/CONFORMANCE.md`, 9-column `docs/REQUIREMENTS_TRACEABILITY.md`, 20-section `docs/ACCEPTANCE_REPORT.md`, and CI `LICENSE` SHA-256 + `registry-install` consumer verification.

## 0.1.2 · 2026-12-11

- Report infeasibility and catalog limits distinctly in the greedy CLI and expose a structured `greedy_outcome` API.
- Preserve input diagnostics and accept an optional UTF-8 BOM in CLI documents.
- Verify both rack endpoints through the public API and run an API consumer example on all four supported backends.
- Pin the acceptance workflow to MoonBit 1.0 RC1. Verify Debug and Release builds, CLI replay, license text and package contents.

## 0.1.1 · 2026-12-03

- Keep the schema 1 JSON fields and public traits across MoonBit 0.10.16 and 1.0 RC.
- Use explicit I/O traits and preserve the document nesting limit on both compiler versions.

## 0.1.0 · 2026-12-03

- Validate schema 1 shift files and operation sheets.
- Plan fixed-order feeder changes with optimal, quick and per-job greedy strategies.
- Explain conflicts between required feeders under fixed rack constraints.
- Replay operator sheets independently and render verified action lists.
- Include three reproducible scenarios and cross-check results by exhaustive enumeration.
