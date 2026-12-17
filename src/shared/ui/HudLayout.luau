--!strict
-- Pure HUD sizes and edge anchors, shared by the plain Hud, the React bars and the belt maths.
-- Everything hugs the safe-area edges. Small (phones in landscape, see Viewport) shrinks to about
-- 80 percent of Big but never below the 44 px touch floor.
local HudLayout = {}

HudLayout.MIN_TOUCH = 44
HudLayout.LABEL_H = 14 -- cost label height, drawn inside the belt button column above the face
HudLayout.KEYCAP_ROOM = 22 -- key label hanging under undo and redo
HudLayout.CONFIRM_RATIO = 1.6 -- Confirm against a normal button

function HudLayout.margin(small: boolean): number
	return if small then 8 else 12
end

-- A normal tappable button: undo, redo, gear, catalog, rotate, X and the belt buttons.
function HudLayout.button(small: boolean): number
	return if small then HudLayout.MIN_TOUCH else 56
end

function HudLayout.gap(small: boolean): number
	return if small then 6 else 10
end

-- The one large button.
function HudLayout.confirm(small: boolean): number
	return math.floor(HudLayout.button(small) * HudLayout.CONFIRM_RATIO + 0.5)
end

-- X offset of the gear: after undo and redo along the top-left edge.
function HudLayout.gearLeft(small: boolean): number
	local b, g = HudLayout.button(small), HudLayout.gap(small)
	return HudLayout.margin(small) + 2 * (b + g)
end

-- Right edge of the catalog button, which sits at the margin.
function HudLayout.catalogRight(small: boolean): number
	return HudLayout.margin(small) + HudLayout.button(small)
end

-- X of the belt and the option picker: the catalog button's right edge plus the gap. Hud and
-- ToolBelt both derive from this one number, each with the same Viewport.isSmall class.
function HudLayout.beltLeft(small: boolean): number
	return HudLayout.catalogRight(small) + HudLayout.gap(small)
end

-- Distance from the bottom edge to the bottom of the belt buttons: they sit on the safe edge.
-- Cost labels sit above the button face, never below it.
function HudLayout.beltBottom(small: boolean): number
	return HudLayout.margin(small)
end

-- Width of the bottom-right action cluster from the right edge: edge offset (margin by default), rotate, X, Confirm.
function HudLayout.clusterWidth(small: boolean, edge: number?): number
	local g = HudLayout.gap(small)
	return (edge or HudLayout.margin(small)) + 2 * HudLayout.button(small) + HudLayout.confirm(small) + 2 * g
end

-- Vertical room the top-left history row takes, from the top edge.
function HudLayout.topRowBottom(small: boolean): number
	return HudLayout.margin(small) + HudLayout.button(small) + HudLayout.gap(small)
end

-- Top of the open catalog drawer: under the undo and redo row and the key labels hanging below
-- it, so the drawer never covers Ctrl Z and Ctrl Y.
function HudLayout.drawerTop(small: boolean): number
	return HudLayout.topRowBottom(small) + HudLayout.KEYCAP_ROOM
end

return HudLayout
