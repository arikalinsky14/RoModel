--!strict
-- Dollar formatting for the UI. Pure, so Lune can test it.

local Money = {}

-- "$1,880". Rounds half away from zero to whole dollars; negatives read "-$1,200".
function Money.format(n: number): string
	local abs = math.floor(math.abs(n) + 0.5)
	local digits = tostring(abs)
	local out = ""
	local len = #digits
	for i = 1, len do
		out ..= string.sub(digits, i, i)
		local left = len - i
		if left > 0 and left % 3 == 0 then
			out ..= ","
		end
	end
	local sign = if n < 0 and abs > 0 then "-" else ""
	return sign .. "$" .. out
end

return Money
