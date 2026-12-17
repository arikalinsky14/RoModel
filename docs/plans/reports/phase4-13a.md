# Phase 4 task 13 part A: window and door openings (code side)

Status: done. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes. Not tested in Studio (none here).

## What changed
- `Types.Opening` and `Wall.openings` (kind, along from the wall's a end, width, sill, height).
- `src/shared/zones/Openings.luau` (new, pure): `pieces` splits a wall into rectangles around openings (column, below sill, above head), `region` is the keep-clear rectangle in front of an opening.
- Zones: kitchen K_N window (along 2.7, 1.2 wide, sill 1.05) and D_E window (2.1, 1.5, sill 0.9); living L_S picture window (2.85, 2.1, sill 0.6), L_W window (2.25, 1.2, sill 0.9), front door on E_S (along 1.2 from x 5.85, so x 6.6 to 7.5, 2.0 high); bath B_W window (1.2, 0.6, sill 1.35). ZoneSurprises labels untouched.
- `Grid.check`: wall items cannot overlap an opening's rect (along and height) on their wall; floor items cannot stand in a door's 0.8 m swing; at a window only items taller than the sill are blocked, and only within 0.1 m of the wall. Rugs and surface decor are exempt. Reported as "overlap" with other id "opening". PlaceMath needed no change (it calls Grid.check).
- `ZoneCheck`: openings only on exterior walls, kind known, positive size, doors have sill 0, inside the wall with at least 0.05 m of wall left at each end and between openings, sill + height within wall height.
- `RoomBuilder`: wall pieces from `Openings.pieces`. Largest piece is `Full`, others `Full_2`..; stub pieces `Stub`, `Stub_2`.. (a door cuts the stub, a high window does not). All carry the wall SurfaceId. Trim parts (attribute `Trim`, no SurfaceId, CanQuery off): frame bars in almond, window glass (Glass material, Transparency 0.6), and a closed honey oak door slab. Wall model gets `MidX`/`MidZ` attributes (face midpoint, same value the old code derived).
- Cutaway: reads MidX/MidZ, and fades `Full_n`, `Stub_n` and `Trim` parts with their wall. SelectionController treats every `Full*` as the cut wall; BeforeView hides every `Stub*`.

## Specs
`tests/shared/Openings.spec.luau` (pieces, wall item and floor item rules for doors and windows, every zone's start items clear openings, front door position, ZoneCheck failures). `Grid.spec` wall-item tests moved from cell 20 and 24 to 8 and 12 on K_N because the new kitchen window covers the old cells.

## Notes and concerns
- Window glass is not in the SurfaceId set, so selection rays and paint skip it; CanQuery is also off.
- RevealEffect blotches only land on the `Full` piece of a wall with openings (the largest one), not on `Full_n`. Fine for K_W (no openings); revisit if a mold wall gets a window.
- The kitchen sink is on K_S, not under the K_N window (as in the phase 4 task 4 report); the window follows the design doc on K_N.
- Frame and glass thicknesses and colours are my picks. Unverified visually.
- Touched outside the list: Cutaway, SelectionController, BeforeView, Grid.spec.
