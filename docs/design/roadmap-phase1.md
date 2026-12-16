# Roadmap phase 1: Foundation (weeks 1 to 3)

Copied from the design doc's "Scope, roadmap and open questions" section and the
sections it touches, on 2026-12-16. The design doc stays the source of truth.

## Roadmap lines

- Rojo, Git and Studio link; dollhouse camera with wall cutaway.
- Tap to select, placement with undo, furniture assembler; phone and PC.
- **Gate A: placing furniture feels good on a phone.** If placement doesn't feel good on a
  phone by week 3, fix controls before anything else.

## Design doc sections this phase touches

### Camera: build in a dollhouse, not on foot

- During Renovate, the avatar steps aside and the camera switches to a 3/4 "dollhouse" view
  of the zone. As in The Sims' build mode, walls between the camera and the room drop to
  knee-high stubs and anything mounted on them (cabinets, shelves, art) goes with them; tall
  furniture blocking the view turns see-through. Everything returns as the camera moves on,
  with a quick fade rather than a pop.
- Touch: one finger on empty floor pans, pinch zooms, two-finger drag orbits all the way
  around the room, and quarter-turn buttons snap the view 90 degrees at a time. Mouse:
  right-drag orbits, middle-drag or WASD pans, scroll zooms.
- Room chips along the top jump the camera to each room in one tap. Under the hood, each wall
  segment knows which way it faces; the client cuts any wall that faces the camera and sits
  between it and the room's centre, using LocalTransparencyModifier and a stub swap, so the
  cutaway costs no network traffic.

### Selecting and acting

- Tap an object or surface to select it; it gets an outline and the tool belt fills with its
  actions. The belt sits in a fixed spot, never at the object, so a thumb never covers what it
  is changing.
- Long-press (touch) or hover (mouse) shows an object's condition and the reason for any
  locked option. No information is hover-only.
- Undo and redo are always on screen.

### Placing furniture

1. Tap an item in the catalog. A ghost appears in the middle of the view, already snapped to
   the floor grid.
2. Move it by dragging, or by tapping the spot where it should go. Arrow buttons nudge it one
   grid step.
3. Rotate with a button: tap for 90 degrees, hold for 15-degree steps. PC: R and Q/E.
4. Confirm with a large check button, or cancel with X. Placement happens on confirm, not on
   finger release. PC: click to place, Esc to cancel.

Smart snapping does the fine work: sofas back against walls, wall items attach to walls, rugs
centre under tables, and a red ghost plus a short reason shows when a spot is blocked.

### Layout rules

- Touch targets at least 44 points square with space between them.
- Primary actions in the bottom-right thumb zone (confirm, rotate, undo); the catalog drawer
  on the left. Nothing important in the top corners.
- ScreenGuis use `ScreenInsets = CoreUISafeInsets`.
- Scale, not pixels, plus text size limits.
- Switch layouts by `GuiService.ViewportDisplaySize` (Small, Medium, Large).
- Key hints only when `UserInputService.PreferredInput` reports keyboard and mouse; swap live.
- Landscape only for the first release.
- Light haptics on confirm.

### Furniture system (phase 1 part)

- Pieces are Blender Python scripts, rendered and checked, exported as FBX, with named
  sockets (DoorSocket, HandleSocket, TopSocket).
- Recipes are data: a frame plus parts and finishes. Price = sum of the pieces' prices.
  The catalog sells pre-made designs, each a fixed recipe, in a few colour options.
- The assembler is one Luau module that turns a recipe into a model, on the server for the
  real house and on the client for previews and thumbnails.
- Saves store recipes, not models.
- Build order: kitchen cabinets first as the test case.

### Technical architecture (phase 1 part)

- The server owns the truth. A client sends an intent; the server checks it, applies it and
  replicates the result. The client previews with the same shared math.
- Rate-limited remotes; the server recomputes every cost and checks every placement against
  the grid and collisions.
- Player plots sit far apart, with StreamingEnabled.

### UI palette used in phase 1

Plaster #F4EFE6 panels, Charcoal #2A2928 text and icons, Blueprint #2F5D8C selection,
Safety orange #E8743B confirm (charcoal on it), Brick #C0463C destructive and blocked.
12-point rounded corners, flat fills, Builder Sans.
