# Task 14 report: Cabinet piece kit in Blender

Files: art/cabinet/pieces.py, art/cabinet/preview.py, art/tools/tricount.py, art/out/cabinet/*.fbx (12), art/out/cabinet/preview.png.
Final render: art/out/cabinet/preview.png (Cycles CPU, 24 samples, 1024 px, Standard view transform). Rounds used: 3 (round 1 workbench 512, round 2 workbench 1024 with framing changes, round 3 Cycles; the first Cycles frame was overexposed, so the lights were lowered before the final).

Regenerate: `blender --background --python art/cabinet/pieces.py -- art/out`, preview: `blender --background --python art/cabinet/preview.py -- art/out/cabinet/preview.png 1024 cycles`.

## Export frame
- Front check: exported a test mesh with a spike on Blender -Y and parsed the binary FBX. With the brief's axis_forward='-Z' the front lands on file +Z (wrong). With axis_forward='Z', axis_up='Y' and bake_space_transform=True the spike is at file z = -17.9 and the node rotation is zero, so the front faces Roblox -Z. The exports use 'Z'. This deviates from the brief's '-Z' on purpose.
- Scale: apply_unit_scale=True with global_scale = 0.01/0.28, so vertex values in the file are metres / 0.28 (stud numbers, 0.1 m becomes 0.357). Plain 1/0.28 with apply_unit_scale gave 357 per metre.
- The result is a proper rotation, so Blender +X becomes file -X. All pieces are x-symmetric, so nothing changes.
- Bounding boxes are checked in code against pieces.json (size within 2 mm, centred in x and depth, bottom at 0); all 12 pass. Handles are centred in x and z at their socket, with the bbox bottom at y = 0 (the assembler's pivot rule).
- One material per piece, named by slot (paint, wood, metal, stone). Flat colours only; brass vs black and laminate vs quartz differ only by colour. Flat shading.

## Triangle counts
| piece | tris |
|---|---|
| frame_base60 | 308 |
| frame_base90 | 352 |
| door_raised_45 | 232 |
| door_raised_60 | 232 |
| door_shaker_45 | 220 |
| door_shaker_60 | 220 |
| knob_brass | 168 |
| pull_bar_black | 132 |
| top_laminate_60 | 108 |
| top_laminate_90 | 108 |
| top_quartz_60 | 44 |
| top_quartz_90 | 44 |

| catalog item | tris |
|---|---|
| cab_base60_oak | 816 |
| cab_base90_oak | 1260 |
| cab_base60_shaker | 704 |
| cab_base90_shaker | 1100 |

Max per mesh 352, max per item 1260. tricount.py runs inside blender (as check.sh calls it), imports each FBX and counts loop triangles; exits 0.

## Fixes during rounds
- pull_bar_black posts were off centre in z (bbox 32.5 mm instead of 35); fixed, bbox now exact.
- Preview camera pulled back and lights lowered.

## Concerns
- The pull bar overshoots the door. pull_bar_black is 0.16 m tall with its bottom at the socket y (0.6 in the door frame), so it reaches 0.76 on a 0.72 door and sticks 4 cm above the door top, over the top rail (visible in the render). Fix by changing the pull socket y in Pieces.luau to about 0.52 (bar centred on 0.6), or let the assembler centre handles vertically, then rerun the dump. The brass knobs are fine.
- No wood grain texture (flat slot colour), so grain direction is not shown.
- Not imported into Studio; that is task 15.
