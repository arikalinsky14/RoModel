--!strict
-- Shared type contracts. Units are meters unless noted.

export type Vec3 = { x: number, y: number, z: number }
export type Vec2 = { x: number, z: number }
export type PieceKind = "frame" | "door" | "handle" | "top"
export type PieceDef = {
	id: string,
	family: string,
	kind: PieceKind,
	size: Vec3,
	sockets: { [string]: Vec3 },
	slot: string,
	price: number,
}
export type RecipePart = { piece: string, to: number?, socket: string? }
export type Finish = { color: string, material: string }
export type Swatch = { name: string, finishes: { [string]: Finish } }
export type CatalogItem = { id: string, parts: { RecipePart }, swatches: { Swatch } }
export type ResolvedPart = { piece: string, offset: Vec3, size: Vec3, slot: string }
export type Resolved = { parts: { ResolvedPart }, footprint: Vec2, height: number, price: number }
export type Placement = {
	id: string,
	itemId: string,
	swatch: number,
	cellX: number,
	cellZ: number,
	rot: number,
}
export type Wall = { id: string, a: Vec2, b: Vec2, normal: Vec2 }
export type RoomDef = {
	id: string,
	size: Vec2,
	wallHeight: number,
	wallThickness: number,
	stubHeight: number,
	walls: { Wall },
}
export type Reason =
	"ok"
	| "bad_args"
	| "unknown_item"
	| "out_of_bounds"
	| "overlap"
	| "not_found"
	| "rate_limited"
	| "nothing_to_undo"
	| "nothing_to_redo"
export type Result = { ok: boolean, reason: Reason, id: string? }
export type Snapshot = { placements: { Placement }, canUndo: boolean, canRedo: boolean }

return {}
