# AI Usage Disclosure (`AI_USAGE.md`)

`SongYZZZ/moon-feeder-shift` (`v0.3.0`) was developed with AI-assisted coding and documentation under deterministic, multi-oracle engineering verification:

- **Scope of AI Assistance**: implementing MoonBit optimization/verification modules (`solve.mbt`, `sequence.mbt`, `repair_analysis.mbt`, `bank_reel.mbt`, `import_bom.mbt`), unit/property/boundary tests, runnable examples, Python exhaustive/Z3 verification scripts, and technical documentation.
- **Independent Correctness Verification**:
  1. **4-Target Compiler & Test Verification**: `moon fmt --check`, `moon check --target all --deny-warn`, `moon test --target all --deny-warn`, and `moon test --target all --release --deny-warn` (**118/118** tests on `native`, `js`, `wasm-gc`, and `wasm`) plus 7 runnable examples across all 4 targets on `moonc v1.0.0-rc3+59b6157b9`.
  2. **Independent Exhaustive & SMT Solver Oracles**: `scripts/oracle.py` exhaustively verifies 259 rack instances and 28 topological/family/repair suites; `scripts/reference.py` proves global optimality against Microsoft Research **Z3 `4.15.4`** on regression fixtures and real OpenPnP `EAT001` / `pnp-test` boards.
  3. **Independent State-Machine Replay**: Every plan emitted by `solve`, `quick`, `ktns`, `greedy`, `optimize_sequence`, `sequence_shift`, `repair_plan`, `cluster_families`, and `plan_bank_split` is independently replayed from the initial rack state by `verify`.
- **Provenance & Licensing**: All 39 `.mbt` files are original pure MoonBit code licensed under the standard MIT License (`LICENSE`). No third-party source code was copied into this repository.
