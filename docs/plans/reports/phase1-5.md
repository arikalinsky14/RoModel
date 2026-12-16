# Phase 1 task 5: Assembler and world transforms

Status: done. Files: `src/shared/furniture/Assembler.luau`, `src/shared/placement/World.luau`, this report.

## What changed
- `World.itemCFrame(origin, cellX, cellZ, rot)`: origin * translate(cell centre in studs) * Angles(0, Grid.angle(rot), 0). `origin` is room-local (0,0) on the floor surface.
- `World.toRoomLocal(origin, worldPos)`: PointToObjectSpace, converted to meters (x, z).
- `Assembler.build(itemId, swatchIndex, opts)`: errors on unknown item or swatch out of range (or missing slot). Per piece: clone `ReplicatedStorage.Assets.Pieces[pieceId]` (BasePart or Model, PivotTo offset in studs) else a box Part (centre = offset + half height). Colour via Color3.fromHex, material via Enum.Material[name] with SmoothPlastic fallback. All parts anchored. Ghost: CanCollide false, CanQuery false, CastShadow false, Transparency 0.5. Hitbox part (footprint by height, transparent, CanCollide false, CanQuery true unless ghost) is PrimaryPart with PivotOffset so the model pivot is the base centre. ModelStreamingMode = Atomic. Model is built at the origin; callers PivotTo(World.itemCFrame(...)).

## Tests
`bash scripts/check.sh --fix`: ALL CHECKS PASSED. Lune spec skipped as instructed.

## Eyeball in Studio (task 15)
1. Run `Assembler.build("<catalog id>", 1, {})` from a script, parent to workspace, PivotTo(CFrame.new(0, 5, 0)); the cabinet should sit with its bottom at the pivot, doors facing -Z.
2. Try swatch 2 and 3: colours and materials change per slot.
3. Build with `{ ghost = true }`: half transparent, no shadow, not clickable.
4. Bad itemId and swatch 99 each raise a clear error.
5. Select the model: PrimaryPart is Hitbox, covering the whole cabinet exactly.
6. For rot 0, 6, 12: `World.itemCFrame(origin, 4, 2, rot)` places the model; `World.toRoomLocal(origin, model:GetPivot().Position)` should return cell * 0.15 m.
7. After importing meshes into `ReplicatedStorage.Assets.Pieces`, rebuild: meshes replace boxes with no code change (pivot must be base centre).

## Concerns
- Hitbox CanQuery is false in ghost mode (brief says all parts).
- Cloned assets are not rescaled; they must be authored in studs-matching size.
