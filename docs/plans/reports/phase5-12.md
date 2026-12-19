# Phase 5 task 12: exterior textures

Baked with `art/materials/bake_exterior.py` (numpy, reuses helpers from `art/materials/bake.py`), run through `scripts/blender.sh`. Same style as phase 4: 512x512 8-bit RGB PNG, greyscale and light (mean 0.72 to 0.87) so the part Color tints them, periodic noise and integer cell layouts so they tile. Seeds are fixed, reruns give identical hashes. Output in `art/out/materials/` using the phase 4 naming (`<id>.png`, `<id>_n.png`, OpenGL normals), which `scripts/upload_materials.py` already finds. Nothing uploaded and nothing wired: the uploader takes its id list from `mat()` rows in `src/shared/reno/Materials.luau`, so task 13 or the Luau step must add these rows (with Enum base and studsPerTile below) before upload. Contact sheet: `/mnt/project-files/phase5-renders/exterior.png` (swatches tinted with the HouseBuilder colours, one tile each).

| map | files | size | tile (studs / metres) | base Enum | HouseBuilder parts |
|---|---|---|---|---|---|
| siding_vinyl | .png + _n.png | 512 | 6 / 1.68 (16 laps, about 0.105 m each) | Plastic fallback, SmoothPlastic | house exterior wall pieces (the SIDING parts, `place` in wall build) and garage WallW/WallE/Front* |
| shingle_asphalt | .png + _n.png | 512 | 6 / 1.68 (8 courses of 0.21 m, 8 tabs, half-tab offset) | SmoothPlastic or Slate | hip roof Slope* and Corner*/Hip* plates (ROOF_COLOR) |
| lawn_grass | .png | 512 | 8 / 2.24 | Grass | Lawn |
| concrete_drive | .png | 512 | 10 / 2.8, one slab per tile with control joints on the tile edge | Concrete | Driveway, also Path and Sidewalk (joints will read at 2.8 m spacing) |
| asphalt_street | .png | 512 | 12 / 3.36 | Asphalt | Street |
| fence_cedar | .png | 512 | 8 / 2.24 (16 vertical boards of 0.14 m, grain vertical) | WoodPlanks | FenceW, FenceE, FenceN (and S/front pieces) |
| deck_boards | .png | 512 | 8 / 2.24 (16 boards of 0.14 m, grain along tile x, staggered butt joints) | WoodPlanks | Deck |

Notes
- Part Color stays the HouseBuilder colour (SIDING 205,196,176; ROOF 86,78,74; LAWN 104,138,78; CONCRETE 176,174,168; ASPHALT 68,68,72; FENCE 150,112,78; DECK 140,104,72); the maps carry only value variation. Roof is deliberately darker/grainier (mean 0.67) for weathered grey-brown.
- Shingle courses are 0.21 m, chunkier than real 0.13 m, to stay legible on phones.
- Fence/deck grain direction depends on each Part face UV; check on the real fence and deck faces after wiring, and swap the map if a face runs the wrong way. Horizontal laps in siding have the same dependence.
- First real upload must still confirm Decal vs Image id and normal green channel (open item from phase 4 task 13b).
- Check: `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes (all steps).
- Files: art/materials/bake_exterior.py, art/out/materials/{siding_vinyl,shingle_asphalt,lawn_grass,concrete_drive,asphalt_street,fence_cedar,deck_boards}.png, siding_vinyl_n.png, shingle_asphalt_n.png.
