--!strict
-- The wall tool's slice of the mode table (phase 5 decision 16). Pure: no Roblox globals.
--
--   off      (idle, or another mode owns the screen)
--   tool     the wall tool is on, nothing selected
--   selected a wall face or doorway is selected, with its action buttons
--   drawing  a ghost run is being drawn (a new wall, or a move of the selected run)
--   door     a ghost doorway slides along the selected run
--
-- Every state remembers where "back" goes: X, Backspace, a still right click or a tap on the wall
-- tool steps back one level, and the last step lands on idle (off). A confirm ends in idle.

export type Mode = "off" | "tool" | "selected" | "drawing" | "door"
export type State = { mode: Mode, back: Mode }

local WallMode = {}

function WallMode.off(): State
	return { mode = "off", back = "off" }
end

local function backOf(mode: Mode): Mode
	if mode == "selected" then
		return "tool"
	end
	return "off"
end

-- idle, placing or a tool armed: the wall tool button ends that mode and turns the tool on.
function WallMode.enter(_: State): State
	return { mode = "tool", back = "off" }
end

-- A tap on the wall tool, X, Backspace or a still right click: one step back.
function WallMode.back(s: State): State
	if s.mode == "off" then
		return s
	end
	local m = s.back
	return { mode = m, back = backOf(m) }
end

-- A tap on a wall face or doorway (tool or selected).
function WallMode.select(s: State): State
	if s.mode == "tool" or s.mode == "selected" then
		return { mode = "selected", back = "tool" }
	end
	return s
end

-- A tap on the floor with something selected drops the selection (stays in the tool).
function WallMode.deselect(s: State): State
	if s.mode == "selected" then
		return { mode = "tool", back = "off" }
	end
	return s
end

-- Press and drag on the floor. From a selection it drops the selection and draws a new wall.
function WallMode.draw(s: State): State
	if s.mode == "tool" or s.mode == "selected" then
		return { mode = "drawing", back = "tool" }
	end
	return s
end

-- Move on a selected wall: the old run is hidden and a new one is drawn.
function WallMode.move(s: State): State
	if s.mode == "selected" then
		return { mode = "drawing", back = "selected" }
	end
	return s
end

-- Cut door on a selected wall.
function WallMode.cutDoor(s: State): State
	if s.mode == "selected" then
		return { mode = "door", back = "selected" }
	end
	return s
end

-- Confirm accepted by the server, or the phase left renovate: idle.
function WallMode.finish(_: State): State
	return WallMode.off()
end

-- A remove or close that the server accepted: the wall is gone, the tool stays on.
function WallMode.done(s: State): State
	if s.mode == "off" then
		return s
	end
	return { mode = "tool", back = "off" }
end

function WallMode.active(s: State): boolean
	return s.mode ~= "off"
end

return WallMode
