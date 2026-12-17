# Alpha roadmap: Phase 4, alpha content (weeks 9 to 10)

Copied from the alpha roadmap (Claude Doc "RoModel alpha roadmap", phase chart) and the design
doc (Claude Doc "Renovation game design doc"), read with the Docs connector on 2026-12-17. The
plan (`docs/plans/phase4.md`) and Ari's answers in it win where they differ.

- 1990s starter house with three zones: kitchen, living room, bathroom.
- About 40 catalog items from the Blender kit, each in a few colors.
- Wall, floor and finish materials from CC0 textures.

No gate follows this phase on the roadmap. Gate B (friends ask for a second round) was
deferred from phase 3 by Ari on 2026-12-17 ("not nearly playable, not enough furniture") and is
asked at the end of this phase.

## Design doc excerpts

### Houses and eras

## Houses, eras, required fixes and surprises
Launch with 3 houses, each split into 2 to 3 zones, each dated in a recognisable era so the "before" is funny and the "after" is satisfying.
House
Era signature
Zones

Ranch house
1970s: wood paneling, shag carpet, avocado appliances, harvest gold tile
Kitchen and dining; living room and den; bathroom and bedroom

Builder-grade colonial
1990s: honey oak cabinets, polished brass, beige carpet, popcorn ceiling
Kitchen and family room; primary suite

Faux-Tuscan townhouse
2000s: sponge-painted walls, dark cherry cabinets, speckled granite, wrought iron
Kitchen and living room; bathroom and bedroom

### Renovation actions (excerpt)

Fixes that feel like renovating, not clicking for cash
- Damage looks real, never flagged. A water stain on the ceiling, a sagging cabinet door, a cracked tile, a flickering light. No exclamation marks, sparkles or glowing "fix me" outlines.
- Required fixes arrive as an inspector's report: a short checklist with small icons, opened from the top bar. It reads as grown-up to older players and works as a picture checklist for younger ones.
- Every fix is a choice. The cheap repair works but stays visible (a patched tile, a painted-over stain); the proper fix costs more and disappears. Voters notice the difference.
- Looking pays. A stain under a window hints at a leak behind the wall, so careful players find problems before demolition reveals them the expensive way.
- Calm feedback. Real tool sounds and a short settle animation. No coin bursts, floating "+$" numbers, combo counters or screen shake.
Depth for older players, a ramp for younger ones
- Brief difficulty: Starter, Standard, Pro. Starter highlights damage, gives generous budgets and has few hidden problems. Pro has no highlights, tight budgets, hidden problems and clients with must-haves ("needs a home office").
- Servers match by level band, so veterans aren't stuck in Starter rounds and new players aren't crushed.
- Assists fade out. Damage highlighting is on for new players and switches off around level 5, with a settings toggle for anyone who wants it back.
How players tell the options apart at a glance
- Same order, same icons, everywhere. The tool belt always runs left to right from Keep to Replace, with Remove set apart at the end. Icons: sponge, roller, sander, cabinet door, crate, sledgehammer.
- A cost ramp in one hue. Tier buttons step from light to dark blueprint blue as cost rises, plus $ to $$$$ chips, so order reads without relying on colour alone. Remove is brick red because it is destructive.
- Price and consequence on every button. Each shows its exact cost, and the budget bar previews where it lands, including the points it would cost.
- Locked options show why, without words. The greyed button carries the damage icon; tapping it gives a small shake and lights up the tiers that would work. Players learn the rules by trying.
- Preview before paying. Choosing an option shows the result on the object as a ghost. Holding the compare button flips to the before state. Confirm or cancel.
- Different results look different. Repainted cabinets keep their dated knobs and raised panels; refaced ones get new doors and hardware. The visual gap between tiers is what tempts players to spend.
- Each tier has its own feedback. A roller swipe, sander dust, doors swapping out, a crate drop, a sledgehammer smash. Distinct sound and motion make the tiers feel different, not just cost different.
- Bulk apply. "Apply to all matching cabinets" and "paint the whole room" turn twelve taps into one, which matters most on a phone.
Surfaces use the same ladder. Walls: repaint, wallpaper (refinish), replace drywall. Floors: clean, refinish hardwood, replace with tile, plank or carpet. Fixtures: reglaze a tub (refinish) or replace it.

### Art direction (excerpt)

Stylized realism in the vein of Bloxburg and The Sims: real-world proportions and recognisable materials (wood grain, tile, fabric), with simplified shapes and no fine clutter. Furniture is mostly Roblox parts and simple meshes dressed with custom PBR materials, which keeps phones running smoothly and makes repainting or refinishing a simple material swap.
Before and after are lit differently. Dated houses use the era palette below, grime decals, dust particles and slightly dim, cool light. Renovated surfaces pick up warmer, brighter light the moment they are fixed, so every action visibly improves the room.
Curated swatch sets. Players paint from four style sets of matched colours, plus neutrals. Any combination within a set looks good, which protects beginners and keeps showcases attractive. More sets unlock with Cash.
Interface

### Furniture system

Furniture is never modelled as finished items. A small library of hand-built pieces snaps together by rule in the game, so variety comes from code and the art job shrinks to building pieces well once.
- Pieces are modelled by Claude as Blender Python scripts in the Bloxburg-like style, rendered and checked before export as FBX, each with named attachment sockets (DoorSocket, HandleSocket, TopSocket) so they snap together exactly. Each era gets its own kit: oak raised-panel doors for the 1990s house, flat slab doors for modern briefs.
- Recipes are data: an item is a frame plus its parts and finishes, for example base cabinet 60 cm + shaker door + brass bar handle + white quartz top. Compatibility tables say which fronts fit which frames. Price = the sum of the pieces' prices, scaled by size. Players never assemble pieces themselves: the catalog sells pre-made designs, each a fixed recipe, and each comes in a few colour options picked at purchase. Remove demolishes the whole item, while repaint, refinish and reface rework an existing item piece by piece.
- The assembler is one Luau module that turns a recipe into a model, on the server for the real house and on the client for previews and catalog thumbnails.
- Renovation tiers fall out for free. Repaint changes a piece's colour, refinish swaps its MaterialVariant, reface swaps the front pieces on the same frame, and replace loads a different recipe. Condition lives on each piece, so a cracked door is fixed by refacing and a worn countertop by refinishing.
- Saves store recipes, not models, which keeps saved builds small enough for lobby voting and replays.
- Build order: kitchen cabinets first as the test case (frames, 10 door styles, 8 handles, 5 tops), then tables and seating, then beds and storage. Lighting, rugs and decor are simple single pieces with finish options.
Who makes what. The guiding principle is that an LLM does as much of the work as possible.
