///|
fn main {
  let xml =
    #|<?xml version="1.0" encoding="UTF-8"?>
    #|<openpnp-board version="1.1">
    #|  <placements>
    #|    <placement id="FID1" side="Top" part-id="FID" type="Fiducial" enabled="true"/>
    #|    <placement id="R1" side="Top" part-id="R0402-10K" type="Place" enabled="true"/>
    #|    <placement id="C1" side="Top" part-id="C0402-100N" type="Place" enabled="true"/>
    #|    <placement id="U1" side="Top" part-id="QFP48-MCU" type="Place" enabled="true"/>
    #|    <placement id="TP1" side="Top" part-id="TP" type="Place" enabled="false"/>
    #|    <placement id="C2" side="Bottom" part-id="C0402-100N" type="Place" enabled="true"/>
    #|    <placement id="U2" side="Bottom" part-id="SOIC8-FLASH" type="Place" enabled="true"/>
    #|  </placements>
    #|</openpnp-board>
  let csv =
    #|Designator,Val,Package,Layer,Mount
    #|R10,10K,R0402,Top,SMD
    #|C10,100N,C0402,Top,SMD
    #|J2,CONN-PWR,HDR2,Top,SMD
    #|H1,HOLE,M3,Top,DNP
  let catalog_raw =
    #|[
    #|  {"part_id":"R0402-10K","feeder_id":"F_R10K","tape_mm":8,"load":2,"unload":1},
    #|  {"part_id":"C0402-100N","feeder_id":"F_C100N","tape_mm":8,"load":2,"unload":1},
    #|  {"part_id":"QFP48-MCU","feeder_id":"F_MCU","tape_mm":24,"load":7,"unload":4},
    #|  {"part_id":"SOIC8-FLASH","feeder_id":"F_FLASH","tape_mm":12,"load":4,"unload":2},
    #|  {"part_id":"HDR2-CONN-PWR","feeder_id":"F_PWR","tape_mm":16,"load":5,"unload":3}
    #|]
  let extracts = try {
    let b1 = @shift.parse_openpnp_board_xml("SensorHub", xml)
    let b2 = @shift.parse_pnp_csv("PowerAux", csv)
    [..b1, ..b2]
  } catch {
    _ => abort("failed to parse OpenPnP XML or PnP CSV")
  }
  let catalog = @shift.decode_catalog(catalog_raw) catch {
    _ => abort("failed to decode catalog")
  }
  let bundle = @shift.build_shift_from_extracts(7, [], extracts, catalog~) catch {
    _ => abort("failed to build shift from BOM extracts")
  }
  let roundtrip = @shift.decode_shift(
    @shift.encode_shift(bundle.shift).stringify(),
  ) catch {
    _ => abort("encode_shift roundtrip failed")
  }
  let seq = @shift.optimize_sequence(roundtrip, precedences=bundle.precedences) catch {
    _ => abort("sequence optimization failed")
  }
  let plan = seq.plan.unwrap()
  let reordered = @shift.reorder_shift(roundtrip, seq.order) catch {
    _ => abort("reorder_shift failed")
  }
  let check = @shift.verify(reordered, plan) catch {
    _ => abort("verify failed")
  }
  guard seq.status == "optimal" &&
    bundle.boards.length() == 3 &&
    bundle.precedences.length() == 1 &&
    check.cost == seq.best_cost else {
    abort("unexpected BOM ingestion or sequence result")
  }
  println(
    "boards=\{bundle.boards.length()} feeders=\{roundtrip.feeders.length()} best_cost=\{plan.cost} replay=ok",
  )
}
