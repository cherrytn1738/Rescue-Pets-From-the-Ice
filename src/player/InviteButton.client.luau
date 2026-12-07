--[[
InviteButton: the HUD menu's INVITE button and the referral banners (docs/GAME_DESIGN.md, "Friend boost and invites";
SocialService on the server).

INVITE opens Roblox's own invite prompt (SocialService:PromptGameInvite). It shows only while Roblox lets this player
send invites (CanSendGameInviteAsync: checked on joining and again every few minutes; a failed check hides it).
Sending invites is never rewarded: only a brand-new player who really joins from one counts (the server decides).
Banners: "Welcome!" for a new player who joined from a friend's invite (GameEvent "ReferralWelcome"), and
"<friend> joined from your invite!" for the friend who invited them (GameEvent "ReferralJoined").
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local UIKit = require(ReplicatedStorage.UIKit)
local Banners = require(script.Parent:WaitForChild("Banners"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local RECHECK_SECONDS = 180
local PINK = Color3.fromRGB(255, 190, 235)

local player = Players.LocalPlayer
-- (by name anywhere in the HUD: on touch screens it lives in the column on the right, not the menu)
local button = UIKit.MenuButton("Invite")

-- the friend boost line's green "+" (HUD.client) does the same
local plus = player:WaitForChild("PlayerGui"):WaitForChild("HUD"):WaitForChild("Root"):WaitForChild("FriendBoost"):WaitForChild("InvitePlus") :: GuiButton

local function canInvite(): boolean
	local ok, allowed = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
	return ok and allowed == true
end

local function invite()
	if not canInvite() then
		button.Visible = false
		plus.Visible = false
		return
	end
	UIKit.PlaySound("Click")
	local ok, err = pcall(SocialService.PromptGameInvite, SocialService, player)
	if not ok then
		warn("[Invite] the invite prompt failed: " .. tostring(err))
	end
end
button.Activated:Connect(invite)
plus.Activated:Connect(invite)

task.spawn(function()
	while true do
		local allowed = canInvite()
		button.Visible = allowed
		plus.Visible = allowed
		task.wait(RECHECK_SECONDS)
	end
end)

ClientState.Event("ReferralWelcome", function(payload)
	local minutes = tonumber(payload.Minutes) or 15
	local from = if type(payload.From) == "string" then payload.From else "Your friend"
	Banners.Big("Welcome! Your friend invited you", `From {from}: a {minutes}-min Luck Potion!`, PINK, 4.5, nil, {
		Image = UIKit.IconImage("Friends"), WaitForWindows = true,
	})
end)

ClientState.Event("ReferralJoined", function(payload)
	local name = if type(payload.Name) == "string" then payload.Name else "A friend"
	local bonus = tonumber(payload.Bonus) or 5
	local minutes = tonumber(payload.Minutes) or 15
	Banners.Big(`{name} joined from your invite!`, `+{bonus}% crystals forever + {minutes}-min Luck`, PINK, 4.5, nil, {
		Image = UIKit.IconImage("Friends"), WaitForWindows = true,
	})
end)
