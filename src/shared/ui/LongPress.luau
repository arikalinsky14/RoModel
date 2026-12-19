--!strict
-- State of one touch long press (show a name without picking). The caller owns the timer: press
-- gives a token, fire(token) is called HOLD seconds later. Pure.

local LongPress = {}

LongPress.HOLD = 0.4
LongPress.SLOP = 10 -- pixels of travel that turn a press into a scroll

export type LongPress = {
	press: (x: number, y: number) -> number,
	-- true when the press is still down and still: show the name now
	fire: (token: number) -> boolean,
	-- true when this movement cancelled the press
	move: (x: number, y: number) -> boolean,
	cancel: () -> (),
	-- true once after a long press: the tap that follows it must not pick
	consumeTap: () -> boolean,
}

function LongPress.new(): LongPress
	local token = 0
	local down = false
	local held = false
	local startX, startY = 0, 0
	return {
		press = function(x: number, y: number): number
			token += 1
			down, held = true, false
			startX, startY = x, y
			return token
		end,
		fire = function(t: number): boolean
			if t ~= token or not down then
				return false
			end
			held = true
			return true
		end,
		move = function(x: number, y: number): boolean
			if not down or held then
				return false
			end
			if (x - startX) ^ 2 + (y - startY) ^ 2 <= LongPress.SLOP ^ 2 then
				return false
			end
			token += 1
			down = false
			return true
		end,
		-- the release: the pending timer dies, a finished hold still swallows its tap
		cancel = function()
			token += 1
			down = false
		end,
		consumeTap = function(): boolean
			local was = held
			held = false
			return was
		end,
	}
end

return LongPress
