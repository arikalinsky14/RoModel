--!strict
-- Shared type contracts. Units are meters unless noted.

-- meters
export type Vec3 = { x: number, y: number, z: number }
-- meters, floor plane
export type Vec2 = { x: number, z: number }
export type ZoneId = "kitchen" | "living" | "bath"
export type Category =
	"kitchen"
	| "dining"
	| "living"
	| "bath"
	| "light"
	| "decor"
	| "door"
	| "bedroom"
	| "laundry"
	| "closet"
	| "deck"
export type DoorKind = "hinged"
-- doorway: sits in a door cut (phase 5); ceiling: hangs from the ceiling plane (phase 6)
export type Mount = "floor" | "wall" | "surface" | "rug" | "doorway" | "ceiling"
export type PieceKind =
	"frame"
	| "door"
	| "handle"
	| "top"
	| "seat"
	| "cushion"
	| "leg"
	| "shelf"
	| "body"
	| "fixture"
	| "lamp"
	| "decor"
	| "arm"
export type PieceDef = {
	id: string,
	family: string, -- "cabinet" | "kitchen" | "appliance" | "bath" | "living" (the art script family that builds it)
	kind: PieceKind,
	size: Vec3, -- bounding box, meters
	sockets: { [string]: Vec3 }, -- offsets from this piece's origin (base centre)
	slot: string, -- "paint" | "wood" | "metal" | "stone" | "fabric" | "linen" | "glass" | "steel" | "porcelain"
	price: number, -- dollars
}
-- parts[1] is the root (no to/socket); others attach their origin to parts[to].sockets[socket].
-- `at` (phase 5) places the piece base centre at that item-frame offset instead: it replaces to and
-- socket on any part, and the root may carry it too (beds, doors: pieces drawn at their own spots).
export type RecipePart = { piece: string, to: number?, socket: string?, at: Vec3? }
-- color is hex "#RRGGBB", material is an Enum.Material name
-- materialId (optional) names a Materials entry that adds a texture when its MaterialVariant exists
-- transparency (optional, 0..1) is for glass and water; ghosts ignore it
export type Finish = { color: string, material: string, materialId: string?, transparency: number? }
-- finishes is keyed by slot
export type Swatch = { name: string, finishes: { [string]: Finish } }
-- Real light a catalog item casts (phase 6 decision 6); color is hex "#RRGGBB".
export type LightDef = { kind: "point" | "spot", range: number, brightness: number, color: string }
export type CatalogItem = {
	id: string,
	parts: { RecipePart },
	swatches: { Swatch },
	category: Category,
	name: string, -- one or two words, shown on press only
	mount: Mount?, -- omitted means floor
	topSwatches: { Swatch }?, -- optional alternate top finishes
	dated: boolean?, -- true for start-house originals: hidden from the drawer, refused by place and replace
	mountHeight: number?, -- metres, floor to item bottom; wall mounts only
	hostsDecor: boolean?, -- true when surface decor may sit on the item's top (task 5, see Recipe.mountInfo)
	footprint: Vec2?, -- metres; replaces the root piece's x and z when the root is not the whole item (beds, doors)
	doorKind: DoorKind?, -- doorway mounts only: how the slab moves ("hinged" now; other kinds may follow)
	light: LightDef?, -- lamps and ceiling lights: the light the viewed house shows (client only)
	fan: boolean?, -- ceiling mounts only: a ceiling fan, kept 0.45 m from walls instead of 0.3 m
	decorTop: TopRect?, -- item-local metres, y above the item base: the seat or mattress top decor may sit on; implies hostsDecor
	window: boolean?, -- wall mounts only: curtains, placed only centred on a window of an exterior wall (Grid.check)
	outdoor: ("only" | "also")?, -- phase 7: "only" is placeable on outdoor rooms only, "also" on outdoor and indoor rooms; omitted means indoor only
}
-- What placement rules read about an item (Recipe.mountInfo). top is in item-local metres from
-- the base centre; y is the top's height above the floor (mountHeight included).
export type TopRect = { cx: number, cz: number, sx: number, sz: number, y: number }
export type MountInfo = {
	mount: Mount,
	mountHeight: number,
	height: number,
	top: TopRect?,
	fan: boolean?,
	window: boolean?,
	outdoor: ("only" | "also")?, -- phase 7, from the catalog item
}
export type ResolvedPart = { piece: string, offset: Vec3, size: Vec3, slot: string }
export type Resolved = { parts: { ResolvedPart }, footprint: Vec2, height: number, price: number }
export type Condition = "good" | "worn" | "damaged" | "broken"
export type Flaw = "grime" | "scuff" | "water" | "crack" | "rot" | "sag" | "loose" | "stain"
export type PieceDamage = { part: number, cond: Condition, flaw: Flaw }
export type Tier = "keep" | "clean" | "repaint" | "refinish" | "reface" | "replace" | "remove"
export type Reno = {
	cleaned: boolean?,
	paint: string?, -- Palette.paints id
	finish: string?, -- Palette item or surface finish id
	front: string?, -- Palette.fronts id (items with fronts only)
	replaced: string?, -- surfaces only: Palette.surfaceReplace id
	pick: string?, -- server only (never in a snapshot): the wood option the player picked when replaced is "found_oak"
}
export type RoomRect = {
	id: string,
	name: string,
	min: Vec2,
	size: Vec2,
	category: Category?,
	outdoor: boolean?, -- phase 7: an outdoor room (the deck); takes only items with CatalogItem.outdoor
}
export type Placement = {
	id: string,
	itemId: string,
	swatch: number,
	cellX: number, -- grid point = Units.cellCorner of area cell (cellX, cellZ); footprints cover area cells
	cellZ: number,
	rot: number,
	wall: string?, -- back flush to this wall (decision 6); for a door item, the DoorDef id
	start: boolean?, -- true for the zone's starting items
	damage: { PieceDamage }?, -- starting damage by part index; unlisted parts are good
	reno: Reno?,
	replaces: string?, -- id of the starting item this one replaced
	surface: string?, -- id of the item a decor piece sits on
	topSwatch: number?, -- index into CatalogItem.topSwatches
	face: ("a" | "b")?, -- wall mounts: which face of the wall run (phase 5 decision 7)
}
-- A window or door cut into an exterior wall. along is metres from the wall's a end to the
-- opening centre, sill is the height of its bottom (0 for doors).
export type Opening = {
	kind: "window" | "door",
	along: number,
	width: number,
	sill: number,
	height: number,
	frosted: boolean?, -- windows only: obscured glass (the bath window), drawn paler and less see-through
}
-- inner-face segment, outward normal away from the owning room
export type Wall = {
	id: string,
	a: Vec2,
	b: Vec2,
	normal: Vec2,
	room: string,
	interior: boolean?,
	openings: { Opening }?,
	-- virtual wall of a house run face (HouseGeo): the run and face it stands on. The id is
	-- `<runId>/<face>/<roomId>/<startCell>` and changes with edits, so placements never store it;
	-- they keep `wall = <runId>` + `face` and Grid resolves the virtual wall inside a check.
	run: string?,
	face: ("a" | "b")?,
}
-- An open doorway (start or cut): where a door item stands. center is the middle of the doorway on
-- the run's mid plane, room metres; horizontal runs lie along x. width is the opening in metres
-- (casing included); rooms are the rooms on its two sides (nil sides left out).
-- `run` is the id of the wall run the doorway is cut in (the Wall_<run> model the client cuts away).
export type Doorway = {
	id: string,
	center: Vec2,
	horizontal: boolean,
	width: number,
	rooms: { string },
	run: string,
}
-- A floor region that stays free in front of an interior doorway (HouseGeo), room metres.
export type Clearance = { id: string, poly: { Vec2 } }
-- What a scope view knows about one surface: the room it belongs to (one per face piece or floor
-- piece) and its area in square metres, for scope checks and Budget.
export type SurfaceInfo = { room: string, area: number }
-- A surface's starting look and state; the snapshot's Surface adds an empty Reno.
export type StartSurface = {
	id: string, -- wall_<wallId>, floor_<seedId> (start patch), floor_strip_<runId> (strip patch) or ceiling_<patchId>
	kind: "wall" | "floor" | "ceiling",
	ref: string,
	color: string,
	material: string,
	materialId: string?, -- a Materials entry (its MaterialVariant) the start look wears, e.g. popcorn_ceiling
	cond: Condition,
	flaw: Flaw?,
}
export type ZoneDef = {
	id: string, -- data id of this zone definition (for example "test2")
	zoneId: ZoneId, -- round key the brief and Zones registry use
	reference: number, -- reference cost the round budget draws from
	icon: string, -- asset id string for the brief card, "" until art lands
	size: Vec2, -- bounding box of all rooms, zone-local
	rooms: { RoomRect },
	walls: { Wall },
	wallHeight: number,
	wallThickness: number, -- exterior
	interiorThickness: number,
	stubHeight: number,
	-- content (phase 2 task 10); optional so geometry-only zones still type-check
	budget: number?,
	startItems: { Placement }?,
	startSurfaces: { StartSurface }?,
	fixes: { FixDef }?,
	-- phase 5 scope views (Zones): room ids of the scope (decision 5a origins), nil = every room
	scopeRooms: { string }?,
	surfaceInfo: { [string]: SurfaceInfo }?,
	clearances: { Clearance }?, -- keep-clear strips in front of interior doorways
	doorways: { [string]: Doorway }?, -- open doorways by door id (HouseGeo), what door items stand in
}
export type Reason =
	"ok"
	| "bad_args"
	| "unknown_item"
	| "out_of_bounds"
	| "overlap"
	| "not_found"
	| "rate_limited"
	| "no_plot"
	| "nothing_to_undo"
	| "nothing_to_redo"
	| "locked"
	| "time_up"
	| "wrong_phase"
	| "own_house"
	| "out_of_scope"
	| "occupied"
	| "sealed"
	| "forbidden"
-- id is the placement acted on
export type Result = { ok: boolean, reason: Reason, id: string? }
export type Surface = {
	id: string,
	kind: "wall" | "floor" | "ceiling",
	ref: string, -- wall id or room id (ceiling: the patch id)
	cond: Condition,
	flaw: Flaw?,
	reno: Reno,
}
-- icon: "door" | "counter" | "floor" | "ceiling" | "stain"; part set for item fixes
export type FixDef = { id: string, target: string, part: number?, icon: string }
export type FixStatus = { id: string, done: boolean }
-- label and good are added by the server for the owner's own snapshot (the reveal notice).
export type Revealed = { id: string, target: string, cost: number, label: string?, good: boolean? }
export type Snapshot = {
	placements: { Placement },
	surfaces: { Surface },
	canUndo: boolean,
	canRedo: boolean,
	spent: number,
	budget: number,
	fixes: { FixStatus },
	revealed: { Revealed },
	missed: { string }?, -- locked house only: hidden good finds never revealed (surprise ids)
	locked: boolean,
	walls: WallEdits, -- phase 5: the player's wall edits (public: it is the player's own house)
	-- start looks of surfaces the wall edits created (ids the start house lacks), for the preview
	startExtra: { StartSurface }?,
}

-- Phase 5: cells, houses and scopes. Cells are 0.15 m (Units.GRID), indexed from the house origin.
export type Cell = { x: number, z: number } -- integer cell indices
export type CellKind = "floor" | "wall" | "door"
-- cells inclusive, axis aligned
export type RunDef = { id: string, a: Cell, b: Cell, loadBearing: boolean? }
-- An outdoor seed (phase 7: the deck) names a room that lies beside the grid instead of inside it:
-- `rect` is its cells (inclusive, north of the grid, z >= cells.z) and `cell` is any cell of it.
-- Outdoor rooms have no walls, no ceiling and are never touched by wall edits.
export type RoomSeed = {
	id: string,
	name: string,
	category: Category?,
	cell: Cell,
	outdoor: boolean?,
	rect: CellRect?,
}
export type ScopeId = ZoneId
export type ScopeDef = {
	scopeId: ScopeId,
	seeds: { string }, -- room seed ids
	reference: number,
	icon: string,
	fixes: { FixDef },
}
-- metres, house coordinates (x east from the house origin, z north; z < 0 is the street side)
export type LotRect = { x: number, z: number, w: number, d: number }
-- metres. houseX is the house origin's offset from the lot's west edge; garage and deck are
-- exterior footprints (no interior rooms), phase 5 task 3.
export type LotDef = {
	width: number,
	depth: number,
	frontYard: number,
	houseX: number?,
	garage: LotRect?,
	deck: LotRect?,
}
export type HouseDef = {
	id: string,
	cells: Cell, -- grid size in cells
	runs: { RunDef },
	exterior: { Wall },
	seeds: { RoomSeed },
	wallHeight: number,
	stubHeight: number,
	wallThickness: number, -- exterior walls, metres
	interiorThickness: number, -- interior runs, metres (one cell)
	defaultScope: ScopeId, -- the scope a geometry only view of the house reports as its zoneId
	startItems: { Placement },
	startSurfaces: { StartSurface },
	doors: { DoorDef }, -- start doorways, with ids so they can be closed
	scopes: { [ScopeId]: ScopeDef },
	lot: LotDef,
}
-- A doorway cut in a run. at = cell offset from the run's a end to the door's first cell;
-- width is in cells (6 = 0.9 metres for player cuts). Runs have a <= b on the varying axis
-- (the server normalises added runs).
export type DoorDef = { id: string, run: string, at: number, width: number }
export type WallEdits = {
	removed: { [string]: boolean },
	added: { RunDef },
	doors: { DoorDef },
	closed: { [string]: boolean },
}
export type CellRect = { x0: number, z0: number, x1: number, z1: number } -- inclusive cells
-- cells holds Units.cellKey values
-- origins: sorted seed ids of the start rooms the cells came from (decision 5a)
export type RoomInfo = {
	id: string,
	seeds: { string },
	origins: { string },
	cells: { number },
	rects: { CellRect },
	outdoor: boolean?, -- phase 7: an outdoor seed room (no ceiling, no walls)
}
-- One floor surface in one room. id is the patch id, or `<patchId>@<roomId>` when the patch
-- spans several rooms.
export type FloorPiece = { patch: string, id: string, rects: { CellRect }, outdoor: boolean? }

-- Phase 3: round loop. Tables crossing remotes are arrays or have only string keys.
export type RoundPhase = "lobby" | "brief" | "renovate" | "showcase" | "results"
export type BudgetTier = "tight" | "standard" | "generous"
export type Brief = {
	client: string, -- RoundBrief client id, e.g. "first_buyers"
	style: { string }, -- two RoundBrief style ids
	tier: BudgetTier,
	budget: number, -- whole dollars, multiple of 500
	zone: ZoneId,
}
-- times are server time (workspace:GetServerTimeNow base)
export type ShowSlot = {
	slot: number,
	startsAt: number,
	afterAt: number, -- before view ends
	unlockAt: number, -- voting opens
	endsAt: number,
}
export type ReceiptLineLite = {
	kind: "Design" | "OverBudget" | "UnderBudget" | "UnfixedFix",
	points: number,
	stars: number?,
	percent: number?,
	fixId: string?,
}
export type ResultRow = {
	slot: number,
	name: string,
	stars: number, -- adjusted, one decimal
	votes: number, -- counted votes
	receipt: { lines: { ReceiptLineLite }, final: number },
	rank: number, -- 1 is best
}
export type RoundPublic = {
	round: number, -- counts up from 1
	phase: RoundPhase,
	startsAt: number, -- server time the phase began
	endsAt: number, -- server time; 0 while the lobby waits for a human
	brief: Brief?, -- from brief onward
	houseCount: number?, -- brief and renovate: how many houses play; no slots or names (blind voting)
	show: { ShowSlot }?, -- showcase only, in tour order
	results: { ResultRow }?, -- results only, in rank order
	humans: { string }?, -- lobby only: display names of everyone who has joined
}

return {}
