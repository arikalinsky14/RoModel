--!strict
-- Plain state store: get, set(patch), subscribe. No Roblox globals, so Lune can test it.
-- The client keeps one instance in src/client/ui/UiStore.luau.

export type Store<T> = {
	get: () -> T,
	set: (patch: { [string]: any }) -> (),
	subscribe: (fn: (T) -> ()) -> () -> (),
}

local Store = {}

-- True when both are the same value, or both are tables whose own entries are the same values.
function Store.shallowEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for k, v in a do
		if b[k] ~= v then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

-- set merges the patch into a fresh copy of the state; a nil value in the patch is ignored,
-- so clear an optional field with Store.CLEAR. Subscribers run only when something changed.
Store.CLEAR = {}

function Store.new<T>(initial: T): Store<T>
	local state: any = table.freeze(table.clone(initial :: any))
	local listeners: { [number]: (T) -> () } = {}
	local nextId = 0

	local self = {} :: Store<T>
	self.get = function(): T
		return state
	end
	self.set = function(patch: { [string]: any })
		local nextState: any = table.clone(state)
		local changed = false
		for k, v in patch do
			if v == Store.CLEAR then
				v = nil
			end
			if nextState[k] ~= v then
				nextState[k] = v
				changed = true
			end
		end
		if not changed then
			return
		end
		table.freeze(nextState)
		state = nextState
		local snapshot: { (T) -> () } = {}
		for _, fn in listeners do
			table.insert(snapshot, fn)
		end
		for _, fn in snapshot do
			fn(state)
		end
	end
	self.subscribe = function(fn: (T) -> ()): () -> ()
		nextId += 1
		local id = nextId
		listeners[id] = fn
		return function()
			listeners[id] = nil
		end
	end
	return self
end

return Store
