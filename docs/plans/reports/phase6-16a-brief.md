# Phase 6 task 16a brief: Ari's taste check notes (2026-12-19 13:27 UTC)

Owner: luau-implementer. Review: reviewer. Report: docs/plans/reports/phase6-16a.md.
Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`. Commit per item.

Ari's words, then the Opus decision per item.

1. "When scrolling, the transition from dollhouse to the view with the roof is a little jagged, not smooth. Allow
   further zooms or anything so the camera doesn't jump." Decision: make zoom one continuous blend. Between the
   eye-mode enter distance and a few metres above it, interpolate camera height, pitch and focus smoothly with zoom
   (no snap at EYE_ENTER/EYE_LEAVE); let the wheel/pinch zoom further in and out with eased steps. Ceilings and roof
   fade in/out with the blend (LocalTransparencyModifier ramp) instead of popping. Keep the hysteresis behaviour, keep
   the mode table rows true. Pure camera maths in CameraMath with specs.
2. "Light comes through the ceiling in overhead view rarely but then corrects itself." Find the order problem: likely
   ceilings/roof shown before CastShadow is set, a shadow map one frame behind, or the roof hidden (RoofGuard) while
   ceilings are hidden in the overhead. Make the order shadow first, visibility second; and in the tour overhead keep
   the toured house's ceilings casting shadows while hidden if the engine allows (CastShadow is independent of
   LocalTransparencyModifier: check in code comments and say what you assumed). Report the cause you believe.
3. "Reface/refinish menu: put a little X at the bottom right to close without doing anything (reads as a menu exit
   better than the old keep)." Add a small close X at the bottom right of the option picker (OptionPicker and any
   reface/refinish sheet); it closes with no change. Touch first, 44 pt target on phone. No text.
4. "Hovering over items (ceiling types, finishes in replace) should always give their name, and have a mobile
   equivalent." Every option chip/card in pickers shows its name on hover (mouse) and on press-and-hold (touch, about
   0.35 s, name shows while held, release without action cancels). A name label only, one line, no paragraphs (hard
   rule 3). Use PreferredInput. Cover ceiling textures, finishes, replace materials, colours.
5. "Popcorn options look good. They should really be a default you switch away from; nobody in their right mind should
   choose them." Popcorn stays as the start finish and stays offered, but it is dated: voters (BotVoter) dock a
   popcorn ceiling in a scope room as a dated choice (same size as other dated-item terms, capped), the design score
   treats a popcorn ceiling like other dated items, and bots never choose it (already true, keep the spec). Put popcorn
   last in the refinish list. Specs.
6. "The walk-through doesn't go into the whole room deep enough; views blocked by an open door." Stand points go
   deeper into each room (aim at the room centre and the far wall, not hugging the door side), and swung door leaves
   must not block the camera: swing each leaf to the side away from the walk (the side of the door the camera is not
   on), or hide the leaf locally while the camera is within about 1.5 m of it. Live-input specs via TourPlan.inputs.
7. "Some rotating dollhouse views have the roof in the frame." In the showcase overhead/orbit shots, hide the toured
   house's roof (RoofGuard) the whole time the dollhouse view is up, and keep neighbouring roofs out of frame by
   limiting the orbit pitch/radius so the toured house fills the frame. Spec TourShot framing.

Not in this task: "maybe the loading screen should have some walk-throughs of the house inside" (backlog, later).
