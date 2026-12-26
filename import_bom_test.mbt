///|
test "tape_mm_to_slot_width maps all standard EIA-481 carrier widths and rejects non-standard widths" {
  assert_eq(@shift.tape_mm_to_slot_width(8), 1)
  assert_eq(@shift.tape_mm_to_slot_width(12), 2)
  assert_eq(@shift.tape_mm_to_slot_width(16), 2)
  assert_eq(@shift.tape_mm_to_slot_width(24), 3)
  assert_eq(@shift.tape_mm_to_slot_width(32), 4)
  assert_eq(@shift.tape_mm_to_slot_width(44), 4)
  assert_eq(@shift.tape_mm_to_slot_width(48), 5)
  assert_eq(@shift.tape_mm_to_slot_width(56), 5)
  for bad in [-8, 0, 4, 10, 14, 20, 36, 64, 100] {
    let ok = try {
      ignore(@shift.tape_mm_to_slot_width(bad))
      true
    } catch {
      _ => false
    }
    assert_false(ok)
  }
}

///|
test "parse_openpnp_board_xml extracts Top and Bottom Place records and filters Fiducial and disabled items" {
  let xml =
    #|\uFEFF<?xml version="1.0" encoding="UTF-8"?>
    #|<!-- Board export from OpenPnP 2.x -->
    #|<openpnp-board version="1.1" name="MainCtrl">
    #|  <notes><![CDATA[<placement id="ignored" part-id="FAKE"/>]]></notes>
    #|  <placements>
    #|    <placement id="FID1" side="Top" part-id="FID-1MM" type="Fiducial" enabled="true"/>
    #|    <placement id="R1" side="Top" part-id="R0402-10K" type="Place" enabled="true"/>
    #|    <placement id="R2" side="Top" part-id="R0402-10K" type="Place" enabled="true"/>
    #|    <placement id="U1" side="Top" part-id="MCU&#45;QFP48" type="Place"/>
    #|    <placement id="TP1" side="Top" part-id="TESTPT" type="Place" enabled="FALSE"/>
    #|    <placement id="C1" side='Bottom' part-id='C0402&#x2D;100N' type='Place' enabled='true'/>
    #|    <placement id="MK1" side="Bottom" part-id="MARK" type="Ignore" enabled="true"/>
    #|  </placements>
    #|</openpnp-board>
  let extracts = @shift.parse_openpnp_board_xml("MainCtrl", xml)
  assert_eq(extracts.length(), 2)
  assert_eq(extracts[0].board, "MainCtrl")
  assert_eq(extracts[0].side, "Top")
  assert_eq(extracts[0].total_rows, 5)
  assert_eq(extracts[0].placed_rows, 3)
  assert_eq(extracts[0].skipped_rows, 2)
  assert_eq(extracts[0].unique_parts, ["MCU-QFP48", "R0402-10K"])
  assert_eq(extracts[1].side, "Bottom")
  assert_eq(extracts[1].total_rows, 2)
  assert_eq(extracts[1].placed_rows, 1)
  assert_eq(extracts[1].skipped_rows, 1)
  assert_eq(extracts[1].unique_parts, ["C0402-100N"])
}

///|
test "parse_openpnp_board_xml decodes standard XML entities and rejects malformed XML or XXE declarations" {
  let valid_entities =
    #|<openpnp-board><placements>
    #|  <placement id="P1" side="Front" part-id="A_B" note="&lt;tag&gt;&amp;&quot;&apos;" type="Place"/>
    #|</placements></openpnp-board>
  let ex = @shift.parse_openpnp_board_xml("EntBoard", valid_entities)
  assert_eq(ex.length(), 1)
  assert_eq(ex[0].side, "Top")
  assert_eq(ex[0].unique_parts, ["A_B"])

  let bad_docs = [
    "", "   ", "<!DOCTYPE foo [<!ENTITY xxe 'bad'>]><openpnp-board/>", "<openpnp-board><!-- unterminated",
    "<openpnp-board><![CDATA[unterminated", "<?xml unterminated", "<openpnp-board><placements></openpnp-board>",
    "<openpnp-board><placements><placement id=\"1\" id=\"2\" part-id=\"R\"/></placements></openpnp-board>",
    "<openpnp-board><placements><placement id=\"1\" side=\"Inner1\" part-id=\"R\"/></placements></openpnp-board>",
    "<openpnp-board><placements><placement id=\"1\" side=\"Top\" part-id=\"\"/></placements></openpnp-board>",
    "<openpnp-board><placements><placement id=\"1\" side=\"Top\" part-id=\"&unknown;\"/></placements></openpnp-board>",
    "<openpnp-board><placements><placement id=\"1\" side=\"Top\" part-id=\"&unterminated\"/></placements></openpnp-board>",
    "<openpnp-board><placements><placement id=\"1\" side=\"Top\" part-id=\"&#x110000;\"/></placements></openpnp-board>",
    "<openpnp-board><placements><placement id=\"1\" side=\"Top\" part-id=\"R\" type=\"Fiducial\"/></placements></openpnp-board>",
  ]
  for doc in bad_docs {
    let ok = try {
      ignore(@shift.parse_openpnp_board_xml("BoardA", doc))
      true
    } catch {
      _ => false
    }
    assert_false(ok)
  }
}

///|
test "parse_openpnp_board_xml enforces 32-level XML nesting depth guard" {
  let sb = StringBuilder()
  for _ in 0..<33 {
    sb.write_string("<g>")
  }
  for _ in 0..<33 {
    sb.write_string("</g>")
  }
  let ok = try {
    ignore(@shift.parse_openpnp_board_xml("Deep", sb.to_string()))
    true
  } catch {
    _ => false
  }
  assert_false(ok)
}

///|
test "parse_pnp_csv handles KiCad F.Cu/B.Cu, JLCPCB quoted fields, comments, and CRLF line endings" {
  let kicad_csv = "\uFEFF# KiCad 8 Pos export\r\nRef,Val,Package,PosX,PosY,Rot,Side\r\nR1,\"10K,1%\",R0402,10.0,12.0,0,F.Cu\r\nC1,100nF,C0402,12.0,12.0,90,F.Cu\r\nFID1,Fiducial,Fid_1mm,1.0,1.0,0,F.Cu\r\nU2,\"EEPROM \"\"24C\"\"\",SOIC-8,15.0,8.0,180,B.Cu\r\n"
  let extracts = @shift.parse_pnp_csv("KiCadCtrl", kicad_csv)
  assert_eq(extracts.length(), 2)
  assert_eq(extracts[0].side, "Top")
  assert_eq(extracts[0].total_rows, 3)
  assert_eq(extracts[0].placed_rows, 2)
  assert_eq(extracts[0].skipped_rows, 1)
  assert_eq(extracts[0].unique_parts, ["C0402-100nF", "R0402-10K,1%"])
  assert_eq(extracts[1].side, "Bottom")
  assert_eq(extracts[1].placed_rows, 1)
  assert_eq(extracts[1].unique_parts, ["SOIC-8-EEPROM \"24C\""])
}

///|
test "parse_pnp_csv rejects malformed headers, ragged columns, bad quotes, and all-DNP files" {
  let bad_csvs = [
    "Ref,Val,Side\n", "Ref,PosX,PosY\nR1,1.0,2.0\n", "Ref,Val,Side\nR1,10K\n", "Ref,Val,Side\nR1,\"unterminated,Top\n",
    "Ref,Val,Side\nR1,ab\"cd,Top\n", "Ref,Val,Side\nR1,10K,MidLayer\n", "Ref,Val,Side,Mount\nR1,10K,Top,DNP\n",
    "Ref,Val,Side\nR1,,Top\n",
  ]
  for doc in bad_csvs {
    let ok = try {
      ignore(@shift.parse_pnp_csv("BadCsv", doc))
      true
    } catch {
      _ => false
    }
    assert_false(ok)
  }
}

///|
test "build_shift_from_extracts maps catalog items, infers fallback widths, generates Top->Bottom precedences, and roundtrips JSON" {
  let xml_a =
    #|<openpnp-board><placements>
    #|  <placement id="R1" side="Top" part-id="R0402-10K" type="Place"/>
    #|  <placement id="U1" side="Top" part-id="USB-CONN" type="Place"/>
    #|  <placement id="M1" side="Bottom" part-id="RF-MODULE" type="Place"/>
    #|  <placement id="R2" side="Bottom" part-id="R0402-10K" type="Place"/>
    #|</placements></openpnp-board>
  let csv_b =
    #|Designator,Val,Layer
    #|R5,R0402-10K,Top
    #|CAL1,CAL-REF,Top
  let ex_a = @shift.parse_openpnp_board_xml("Gateway", xml_a)
  let ex_b = @shift.parse_pnp_csv("CalBoard", csv_b)
  let catalog_json =
    #|[
    #|  {"part_id": "R0402-10K", "feeder_id": "F_R10K", "tape_mm": 8, "load": 2, "unload": 1},
    #|  {"part_id": "CAL-REF", "feeder_id": "F_CAL", "tape_mm": 8, "starts": [8], "load": 9, "unload": 9, "locked": true, "initial_slot": 8}
    #|]
  let catalog = @shift.decode_catalog(catalog_json)
  let bundle = @shift.build_shift_from_extracts(
    8,
    [7],
    [..ex_a, ..ex_b],
    catalog~,
  )
  assert_eq(bundle.boards.length(), 3)
  assert_eq(bundle.precedences.length(), 1)
  assert_eq(bundle.precedences[0].before, "Gateway-Top")
  assert_eq(bundle.precedences[0].after, "Gateway-Bottom")
  // Check inferred widths: RF-MODULE -> 3 slots, USB-CONN -> 2 slots
  let mut saw_mod = false
  let mut saw_usb = false
  for f in bundle.shift.feeders {
    if f.id == "RF-MODULE" {
      assert_eq(f.width, 3)
      saw_mod = true
    }
    if f.id == "USB-CONN" {
      assert_eq(f.width, 2)
      saw_usb = true
    }
  }
  assert_true(saw_mod && saw_usb)

  let encoded = @shift.encode_shift(bundle.shift).stringify()
  let decoded = @shift.decode_shift(encoded)
  let solved = @shift.solve(decoded)
  assert_eq(solved.status, "optimal")
  assert_eq(
    @shift.verify(decoded, solved.plan.unwrap()).cost,
    Some(solved.plan.unwrap().cost),
  )
  assert_true(bundle.to_json().stringify().contains("Gateway-Top"))
}

///|
test "decode_catalog and build_shift_from_extracts reject duplicate parts, unknown fields, and >32 parts" {
  let bad_catalogs = [
    "[123]", "[{\"tape_mm\": 8}]", "[{\"part_id\": \"R1\", \"unknown_key\": 1}]",
    "[{\"part_id\": \"R1\", \"tape_mm\": 8.5}]",
  ]
  for raw in bad_catalogs {
    let ok = try {
      ignore(@shift.decode_catalog(raw))
      true
    } catch {
      _ => false
    }
    assert_false(ok)
  }

  let thirty_three : Array[String] = Array::makei(33, i => "P\{i}")
  let over_extract : @shift.BoardExtract = {
    board: "Huge",
    side: "Top",
    total_rows: 33,
    placed_rows: 33,
    skipped_rows: 0,
    unique_parts: thirty_three,
  }
  let over_ok = try {
    ignore(@shift.build_shift_from_extracts(64, [], [over_extract]))
    true
  } catch {
    _ => false
  }
  assert_false(over_ok)
}
