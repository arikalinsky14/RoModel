--!strict
-- Reports what an Open Cloud Luau Execution server looks like, so later specs know what they
-- can rely on. Only "runs on a server" is asserted; the rest is printed to the task logs.
local T = require(script.Parent.Parent.T)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

return function(t: T.Api)
	t.test("runs on a Roblox server", function()
		t.ok(RunService:IsServer(), "RunService:IsServer()")
	end)

	t.test("reports the session", function()
		-- Main.server.luau creates the remotes. If they exist, place scripts ran on their own.
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		print(
			string.format(
				"ENV isRunning=%s placeScriptsRan=%s players=%d placeVersion=%d",
				tostring(RunService:IsRunning()),
				tostring(remotes ~= nil),
				#Players:GetPlayers(),
				game.PlaceVersion
			)
		)
	end)
end
