--[[
SocialConfig: the friend boost and invite referrals (docs/GAME_DESIGN.md, "Friend boost and invites"). Every number
here; the rules are SocialRules (pure, tests/Social.spec.luau), the server SocialService.

 - FriendBoost: +PerFriend crystals for each of your Roblox friends in the same server, counting at most MaxFriends.
 - Referral: a brand-new player who joins from a friend's invite (Player:GetJoinData().ReferredByPlayerId) gets a
   welcome Luck Potion (WelcomePotionSeconds); the friend who invited them gets +BonusPerReferral crystals forever for
   each, counting at most MaxReferrals, plus a Luck Potion (PotionSeconds) each. At most one counted per inviter every
   CooldownSeconds, and at most MaxPending waiting in an offline inviter's saved record.
]]
local SocialConfig = {}

SocialConfig.FriendBoost = {
	PerFriend = 0.10, -- +10% crystals a friend here
	MaxFriends = 5, -- (+50% at most)
}

SocialConfig.Referral = {
	BonusPerReferral = 0.05, -- +5% crystals forever a referral
	MaxReferrals = 5, -- (+25% at most)
	PotionSeconds = 15 * 60, -- the inviter's Luck Potion, each referral
	WelcomePotionSeconds = 15 * 60, -- the new player's welcome Luck Potion
	CooldownSeconds = 10 * 60, -- at most one referral counted per inviter in this time
	MaxPending = 10, -- referrals waiting in a saved record for the inviter's next visit
	MaxIds = 50, -- invitees remembered per inviter (one referral each, ever)
}

return SocialConfig
