"""titles_shots.py - review shots for titles and odds (TITLES_REPORT.md): reveals with a Common, a Rare and a Mythic
title (the full reveal held at its reveal moment through the client's StudioRevealAt; the quick one at its card), the
Luck window's three tabs, a luck boost's odds before purchase (the Luck window's SEE ODDS and the shop's ODDS), the
Pets window with titles (sorted by title), and the shop where paid random items are restricted.

    python tools/titles_shots.py                                    # PC (Device Simulator hd_1080)
    python tools/titles_shots.py reveal_common reveal_rare reveal_mythic --tag phone_667x375 --screen 667x355

Needs a solo Play running at your plot (no window open), Studio in front. Pictures go to
store-assets/visual-review/titles/<tag>_<shot>.jpg. Windows are opened by debug action or by selecting their button and
pressing Return (in the Device Simulator a mouse click lands on the wrong button).
"""
import argparse, base64, io, json, os, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402
from PIL import Image  # noqa: E402

OUT = os.path.join(os.path.dirname(HERE), "store-assets", "visual-review", "titles")

PRELUDE = r'''
local RS = game:GetService("ReplicatedStorage")
local me = game.Players.LocalPlayer
local GuiService = game:GetService("GuiService")
local function dbg(action, args)
	task.wait(0.3) -- (the debug menu takes one request every 0.1 s per player)
	local r = RS.DebugRequest:InvokeServer("Run", { Action = action, Target = me.UserId, Args = args or {}, Confirmed = true })
	return r and r.message or "?"
end
local function find(path)
	local node = me
	for step in string.gmatch(path, "[^%.]+") do
		node = node and node:FindFirstChild(step)
	end
	return node
end
local function openWindow()
	for _, gui in me.PlayerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled and gui.Name ~= "AdminWindow" and gui:FindFirstChild("Root") and gui.Root:FindFirstChild("Panel")
			and gui.Root.Panel:FindFirstChild("Close") then
			return gui.Root.Panel.Close
		end
	end
	return nil
end
'''

# a reveal: (creature, variant, title, version)
REVEALS = {
    "reveal_common": ("SnowBunny", "Normal", "Sleepy", "Quick"),
    "reveal_common_full": ("SealPup", "Normal", "Fluffy", "Full"),
    "reveal_rare": ("SealPup", "Frosted", "Royal", "Full"),
    "reveal_mythic": ("PolarBearCub", "Normal", "Divine", "Full"),
}
REVEAL = r'''
workspace:SetAttribute("StudioRevealAt", 0)
local reply = dbg("RevealReplay", { Creature = "%CREATURE%", Variant = "%VARIANT%", Title = "%TITLE%", Rung = "Real", Mode = "%MODE%", Luck = "Off" })
task.wait(0.8)
local RouletteRules = require(RS.RouletteRules)
local RouletteConfig = require(RS.RouletteConfig)
-- (the rules' 1 in X from the debug reply: the moment to hold is the reveal's own)
local number, word = string.match(reply, "the rules' 1 in ([%d,%.]+)%s*(%a*)%)$")
local scale = ({ quadrillion = 1e15, quintillion = 1e18, sextillion = 1e21 })[word or ""] or 1
local oneIn = number and tonumber((string.gsub(number, ",", ""))) * scale
local t
if "%MODE%" == "Quick" then
	local q = RouletteConfig.Quick
	t = q.Pop + q.Fill + 0.05
else
	local line = RouletteRules.Timeline(RouletteRules.LadderTier(oneIn))
	t = line.Reveal + RouletteConfig.Timing.Fill + 0.35
end
workspace:SetAttribute("StudioRevealAt", t)
task.wait(0.5)
return reply
'''
FREE = 'workspace:SetAttribute("StudioRevealAt", nil) task.wait(2.5) return "free"'

# other shots: setup Luau, returning a comma list of GUI paths (under LocalPlayer) to select and press Return on, in order
SHOTS = {
    "luck_rarities": 'me.PlayerScripts.LuckWindow.LuckPreview:Fire(nil, "Rarities") task.wait(1) return ""',
    "luck_variants": 'me.PlayerScripts.LuckWindow.LuckPreview:Fire(nil, "Variants") task.wait(1) return ""',
    "luck_titles": 'me.PlayerScripts.LuckWindow.LuckPreview:Fire(nil, "Titles") task.wait(1) return ""',
    "luck_seeodds_serverluck": 'me.PlayerScripts.LuckWindow.LuckPreview:Fire("ServerLuck", "Titles") task.wait(1) return ""',
    "shop_serverluck_odds": 'return "PlayerGui.HUD.Root.Menu.Grid.ShopButton,PlayerGui.ShopWindow.Root.Panel.Box.Content.List.ServerLuck.InfoButton"',
    "shop_mythic_info": 'return "PlayerGui.HUD.Root.Menu.Grid.ShopButton,PlayerGui.ShopWindow.Root.Panel.Box.Content.List.MythicBlock.InfoButton"',
    "pets_titles": (
        'for _, t in { { "SealPup", "Frosted", "Royal" }, { "PolarBearCub", "Normal", "Divine" }, { "PolarBearCub", "Normal", "Ancient" },'
        ' { "ArcticFoxKit", "Crystal", "Sleepy" }, { "MiniYeti", "Normal", "Heroic" } } do'
        ' dbg("GiveVariantPet", { Creature = t[1], Variant = t[2], Title = t[3], Golden = "Off" }) end'
        ' task.wait(0.6) return "PlayerGui.HUD.Root.Menu.Grid.PetsButton,PlayerGui.PetsWindow.Root.Panel.Box.Content.TitleSort"'),
    "shop_restricted": 'dbg("PaidRandomRestricted", { State = "On" }) task.wait(2) return "PlayerGui.HUD.Root.Menu.Grid.ShopButton"',
}
SCROLL_TO_LUCK = 'local list = find("PlayerGui.ShopWindow.Root.Panel.Box.Content.List") if list then list.CanvasPosition = Vector2.new(0, list.AbsoluteCanvasSize.Y) end task.wait(0.5) return ""'


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("shots", nargs="*", default=list(REVEALS) + list(SHOTS))
    parser.add_argument("--tag", default="pc")
    parser.add_argument("--screen", default="", help="WxH: the client's StudioScreenSize (a phone's viewport)")
    args = parser.parse_args()
    os.makedirs(OUT, exist_ok=True)
    mcp = StudioMcp()
    studios = json.loads(mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
    sid = next(s["id"] for s in studios if s.get("mode") == "Play")

    def luau(code, wait=120):
        return str(mcp.call("execute_luau", {"code": PRELUDE + code, "datamodel_type": "Client", "studio_id": sid}, wait)).strip('"')

    def press(path):
        # (select it and press Return, the keyboard's A: no mouse)
        found = luau(f'local node = find("{path}") if not node then return "missing" end GuiService.SelectedObject = node task.wait(0.2) return "ok"')
        if found != "ok":
            print("not found:", path, flush=True)
            return
        mcp.call("user_keyboard_input", {"datamodel_type": "Client", "studio_id": sid, "actions": [{"action": "keyPress", "key_code": "Return"}]}, 60)
        time.sleep(0.9)

    def close_windows():
        for _ in range(3):
            if luau('local c = openWindow() if c then GuiService.SelectedObject = c return "close" end return "none"') != "close":
                break
            mcp.call("user_keyboard_input", {"datamodel_type": "Client", "studio_id": sid, "actions": [{"action": "keyPress", "key_code": "Return"}]}, 60)
            time.sleep(0.8)
        luau('GuiService.SelectedObject = nil return ""')

    def capture(name):
        result = mcp.request("tools/call", {"name": "screen_capture", "arguments": {"capture_id": name, "studio_id": sid}}, 120)
        png = next((base64.b64decode(i["data"]) for i in result.get("content", []) if i.get("type") == "image"), None)
        if png:
            Image.open(io.BytesIO(png)).convert("RGB").save(os.path.join(OUT, name + ".jpg"), quality=88)
            print("saved", name, flush=True)
        else:
            print("NO IMAGE", name, flush=True)

    if args.screen:
        w, h = args.screen.split("x")
        luau(f'workspace:SetAttribute("StudioScreenSize", Vector2.new({w}, {h})) task.wait(1) return "screen"')
    for shot in args.shots:
        close_windows()
        if shot in REVEALS:
            creature, variant, title, mode = REVEALS[shot]
            reply = luau(REVEAL.replace("%CREATURE%", creature).replace("%VARIANT%", variant).replace("%TITLE%", title).replace("%MODE%", mode))
            print(shot, reply, flush=True)
            capture(f"{args.tag}_{shot}")
            luau(FREE)
            continue
        paths = luau(SHOTS[shot])
        for path in [p for p in paths.split(",") if p]:
            press(path)
        if shot == "shop_restricted":
            luau(SCROLL_TO_LUCK)
        if shot in ("shop_serverluck_odds", "shop_mythic_info"):
            # (the odds are below the description: scroll the INFO panel to them)
            luau('local s = find("PlayerGui.ShopWindow.Root.Panel.Box.Content.InfoPanel.TextScroll") if s then s.CanvasPosition = Vector2.new(0, '
                 + ('150' if shot == "shop_serverluck_odds" else '2000') + ') end task.wait(0.3) return ""')
        luau('GuiService.SelectedObject = nil task.wait(0.4) return ""')
        capture(f"{args.tag}_{shot}")
        if shot == "shop_restricted":
            luau('dbg("PaidRandomRestricted", { State = "Off" }) return ""')
    close_windows()
    luau('workspace:SetAttribute("StudioRevealAt", nil) workspace:SetAttribute("StudioScreenSize", nil) return "clean"')


if __name__ == "__main__":
    main()
