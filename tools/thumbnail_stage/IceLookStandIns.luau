--[[
IceLookStandIns: what the stage's copy of IceBlockLook gets instead of the game's UIKit and Effects (both need a
player when they load, and Edit mode has none). build_stage.py points the copy's two requires here; the game's own
src/player/IceBlockLook.luau is unchanged. Only what a still block uses is here: no window is open, effects are full,
and the flying pieces' helpers (the stage draws its own burst) do the plain thing.
]]
local Workspace = game:GetService("Workspace")

local StandIns = {}

StandIns.UIKit = {
	AnyWindowOpen = function()
		return false
	end,
}

StandIns.Effects = {
	Reduced = function()
		return false
	end,
	Count = function(n: number)
		return n
	end,
	Folder = function()
		local folder = Workspace:FindFirstChild("ClientEffects") or Instance.new("Folder")
		folder.Name = "ClientEffects"
		folder.Parent = Workspace
		return folder
	end,
	DebrisGroup = function() end,
	Flying = function() end,
	Debris = function() end,
}

return StandIns
