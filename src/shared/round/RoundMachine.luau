--!strict
-- Pure round phase machine (phase 3 decisions 1, 6, 13). The clock is injected, so Lune
-- specs drive it with a fake. Order: lobby, brief, renovate, showcase, results, lobby.
--
-- Callers tick every heartbeat. A tick advances at most one phase. Only the lobby waits
-- on humans (endsAt 0 while nobody is in the server); later phases run out even with 0
-- humans because bots may be playing.
--
-- Showcase: when tick returns "showcase" the server must call beginShowcase right away.
-- Until then the showcase has 0 houses and ends at once on the next tick.

local RoundTuning = require("./RoundTuning")
local Types = require("../Types")

type Lengths = RoundTuning.Lengths
type RoundPhase = Types.RoundPhase
type ShowSlot = Types.ShowSlot

export type Machine = {
	tick: (self: Machine, humans: number) -> RoundPhase?,
	setLengths: (self: Machine, lengths: Lengths) -> (),
	phase: (self: Machine) -> RoundPhase,
	endsAt: (self: Machine) -> number,
	round: (self: Machine) -> number,
	beginShowcase: (self: Machine, slots: { number }, shuffle: (n: number) -> number) -> { ShowSlot },
	currentShow: (self: Machine, at: number) -> ShowSlot?,
	skip: (self: Machine) -> boolean,
	addTime: (self: Machine, seconds: number) -> boolean,
}

type Impl = Machine & {
	_now: () -> number,
	_lengths: Lengths,
	_phase: RoundPhase,
	_endsAt: number,
	_round: number,
	_showStart: number,
	_show: { ShowSlot },
}

local RoundMachine = {}
RoundMachine.__index = RoundMachine

local NEXT: { [RoundPhase]: RoundPhase } = {
	lobby = "brief",
	brief = "renovate",
	renovate = "showcase",
	showcase = "results",
	results = "lobby",
}

function RoundMachine.new(tuning: Lengths, now: () -> number): Machine
	local self: Impl = setmetatable({
		_now = now,
		_lengths = tuning,
		_phase = "lobby",
		_endsAt = 0,
		_round = 0,
		_showStart = 0,
		_show = {},
	}, RoundMachine) :: any
	return self
end

function RoundMachine.setLengths(self: Impl, lengths: Lengths)
	self._lengths = lengths
end

function RoundMachine.phase(self: Impl): RoundPhase
	return self._phase
end

function RoundMachine.endsAt(self: Impl): number
	return self._endsAt
end

function RoundMachine.round(self: Impl): number
	return self._round
end

function RoundMachine.tick(self: Impl, humans: number): RoundPhase?
	local t = self._now()
	local phase = self._phase
	if phase == "lobby" then
		if humans <= 0 then
			self._endsAt = 0
			return nil
		end
		if self._endsAt == 0 then
			self._endsAt = t + self._lengths.lobby
			return nil
		end
	end
	if self._endsAt == 0 or t < self._endsAt then
		return nil
	end

	local nextPhase = NEXT[phase]
	local L = self._lengths
	self._phase = nextPhase
	if nextPhase == "lobby" then
		self._endsAt = 0 -- waits for a human; the next tick starts the countdown
	elseif nextPhase == "brief" then
		self._round += 1
		self._endsAt = t + L.brief
	elseif nextPhase == "renovate" then
		self._endsAt = t + L.renovate
	elseif nextPhase == "showcase" then
		self._showStart = t
		self._show = {}
		self._endsAt = t -- 0 houses until beginShowcase
	else
		self._endsAt = t + L.results
	end
	return nextPhase
end

-- Debug: end the current phase now; the next tick advances. False while a lobby waits for a human
-- (endsAt 0), where there is nothing to cut short.
function RoundMachine.skip(self: Impl): boolean
	if self._endsAt == 0 then
		return false
	end
	self._endsAt = math.min(self._endsAt, self._now())
	return true
end

-- Debug: push the current phase end back. False while a lobby waits for a human.
function RoundMachine.addTime(self: Impl, seconds: number): boolean
	if self._endsAt == 0 or seconds ~= seconds or seconds == math.huge or seconds <= 0 then
		return false
	end
	self._endsAt += seconds
	return true
end

function RoundMachine.beginShowcase(self: Impl, slots: { number }, shuffle: (n: number) -> number): { ShowSlot }
	local order = table.clone(slots)
	for i = #order, 2, -1 do
		local j = shuffle(i)
		order[i], order[j] = order[j], order[i]
	end
	local L = self._lengths
	-- the first house starts after the lead (no houses, no lead: nothing to prepare)
	local start = self._showStart + (if #order > 0 then L.showcaseLead else 0)
	local show: { ShowSlot } = {}
	for i, slot in order do
		local startsAt = start + (i - 1) * L.showcasePerHouse
		table.insert(show, {
			slot = slot,
			startsAt = startsAt,
			afterAt = startsAt + L.showcaseBefore,
			unlockAt = startsAt + L.showcaseUnlock,
			endsAt = startsAt + L.showcasePerHouse,
		})
	end
	self._show = show
	self._endsAt = start + #order * L.showcasePerHouse
	return table.clone(show)
end

function RoundMachine.currentShow(self: Impl, at: number): ShowSlot?
	if self._phase ~= "showcase" then
		return nil
	end
	for _, s in self._show do
		if at >= s.startsAt and at < s.endsAt then
			return s
		end
	end
	return nil
end

return RoundMachine
