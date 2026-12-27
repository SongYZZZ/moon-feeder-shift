# Security & Resource Safety Policy (`SECURITY.md`)

`SongYZZZ/moon-feeder-shift` (`v0.3.0`) processes untrusted JSON shift definitions, operator action sheets, component reel ledgers, Pick-and-Place CSV tables, and OpenPnP `.board.xml` documents. The library enforces deterministic resource and arithmetic bounds across all four MoonBit backends (`native`, `js`, `wasm-gc`, `wasm`):

1. **Document Size & Nesting Caps**:
   - JSON and XML/CSV inputs exceeding `1,048,576` bytes / UTF-16 code units are rejected upfront before DOM construction (`wire.mbt`, `import_bom.mbt`, `cmd/shift/main.mbt`).
   - JSON container nesting depth is capped at `16` levels (`wire_depth.mbt`), and XML element nesting depth is capped at `32` levels (`import_bom.mbt`).
2. **XML XXE / Entity Expansion Rejection**:
   - `parse_openpnp_board_xml` is a pure MoonBit parser with zero external XML libraries and explicitly rejects `<!DOCTYPE` / `<!ENTITY` declarations to prevent XXE and entity-expansion attacks.
3. **Bounded Combinatorial Search & Checked Arithmetic**:
   - Rack dimensions (`slots` `1..64`, `feeders` `1..32`, `jobs` `1..64`, weights `1..100,000`), single-job arrangement catalogs (`<= 4,096`), DP states (`<= 50,000`), replay actions per step (`<= 64`), and explicit search `budget` (`1..2,000,000`) prevent combinatorial memory exhaustion.
   - `ktns` eviction scoring (`sequence.mbt`) and component reel consumption / splice totals (`bank_reel.mbt`) use checked 64-bit `Int64` arithmetic so extreme legal weights (`100,000`) and multi-reel demands cannot silently overflow.
4. **Zero C FFI in Core Library**:
   - The root package `SongYZZZ/moon-feeder-shift` depends solely on `moonbitlang/core` with zero C FFI, zero network calls, and zero filesystem access.
