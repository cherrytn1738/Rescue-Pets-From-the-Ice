"""social_daily_shots.py - review pictures of the friend boost, invites, the daily calendar, the exclusive tools and the
offline reminder (docs/GAME_DESIGN.md "Friend boost and invites", "Daily rewards", "Offline reminder").

    python tools/social_daily_shots.py                          # PC: every shot below
    python tools/social_daily_shots.py --tag phone_844x390 --screen 844x370
    python tools/social_daily_shots.py --tag phone_667x375 --screen 667x355 daily_fresh daily_midweek

Needs a solo Play running at your plot, Studio in front (for the phones, the Device Simulator set to the phone in Edit
before Play; --screen sets StudioScreenSize to the viewport so the touch layout shows). Every shot drives the real UI
(the HUD's buttons clicked with the mouse) and the debug actions (calendar day, pretend friends, a simulated referral,
the reminder's preview). It changes the Studio save's calendar and exclusive tools (Studio store only). Pictures go to
store-assets/visual-review/social-daily/<tag>_<shot>.jpg; tools/contact_sheet.py makes SOCIAL_DAILY.png from them.
"""
import argparse, base64, io, json, os, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402
from PIL import Image  # noqa: E402

OUT = os.path.join(os.path.dirname(HERE), "store-assets", "visual-review", "social-daily")

PRELUDE = r'''
local RS = game:GetService("ReplicatedStorage")
local me = game.Players.LocalPlayer
local function dbg(action, args)
	task.wait(0.3) -- (the debug menu takes one request every 0.1 s per player)
	local r = RS.DebugRequest:InvokeServer("Run", { Action = action, Target = me.UserId, Args = args or {}, Confirmed = true })
	return r and r.message or "?"
end
local function closeWindows()
	for _, gui in me.PlayerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled and gui.Name ~= "AdminWindow" and gui:FindFirstChild("Root") and gui.Root:FindFirstChild("Panel")
			and gui.Root.Panel:FindFirstChild("Close") then
			local close = gui.Root.Panel.Close
			if close then
				return close:GetFullName()
			end
		end
	end
	return ""
end
'''

# shot: (setup Luau on the client, returning a GUI path to click or ""; seconds to wait after the click; camera:
# None, or "hand" for a close look at the tool in hand)
SHOTS = {
    "daily_fresh": ('dbg("DailyReset", { Tools = "On" }) dbg("VideoLook", { Look = "PinkDusk" }) task.wait(1) dbg("DailyOpen") task.wait(1) return ""', 1.2, None),
    "daily_midweek": ('dbg("DailyReset", { Tools = "On" }) dbg("DailySetDay", { Day = 4, Weeks = 0 }) task.wait(1) dbg("DailyOpen") task.wait(1) return ""', 1.2, None),
    "daily_day7_ready": ('dbg("DailyReset", { Tools = "On" }) dbg("DailySetDay", { Day = 7, Weeks = 0 }) task.wait(1) dbg("DailyOpen") task.wait(1) return ""', 1.2, None),
    "daily_week2": ('dbg("DailySetDay", { Day = 6, Weeks = 1 }) task.wait(1) dbg("DailyOpen") task.wait(1) return ""', 1.2, None),
    "day6_moment": ('dbg("DailyReset", { Tools = "On" }) dbg("DailySetDay", { Day = 6, Weeks = 0 }) task.wait(1) dbg("DailyOpen") task.wait(1) return "CLAIM"', 2.6, None),
    "day7_moment": ('dbg("DailySetDay", { Day = 7, Weeks = 0 }) task.wait(1) dbg("DailyOpen") task.wait(1) return "CLAIM"', 2.6, None),
    "tools_tab": ('return "UPGRADES,TOOLS"', 1.0, None),
    "scythe_day": ('RS.EquipTool:InvokeServer("AuroraScythe") dbg("VideoLook", { Look = "Day" }) task.wait(2.5) return ""', 0.5, "hand"),
    "scythe_night": ('dbg("VideoLook", { Look = "Night" }) task.wait(2.5) return ""', 0.5, "hand"),
    "twinblade_night": ('RS.EquipTool:InvokeServer("FrostfangTwinblade") task.wait(2.5) return ""', 0.5, "hand"),
    "twinblade_day": ('dbg("VideoLook", { Look = "Day" }) task.wait(2.5) return ""', 0.5, "hand"),
    "friends_chip": ('dbg("VideoLook", { Look = "PinkDusk" }) dbg("PretendFriends", { Friends = 2 }) task.wait(1.5) return ""', 0.3, None),
    "referral_welcome": ('dbg("PretendFriends", { Friends = -1 }) task.spawn(dbg, "SimulateReferral", { Role = "Invitee", Where = "Offline", Cooldown = "Off" }) task.wait(1.6) return ""', 0.2, None),
    "referral_joined": ('task.wait(4) dbg("ResetReferrals") task.spawn(dbg, "SimulateReferral", { Role = "Inviter", Where = "Online", Cooldown = "Off" }) task.wait(2.2) return ""', 0.2, None),
    "offline_reminder": ('task.wait(4) dbg("OfflineReminderPreview", { Seconds = 20 }) task.wait(1.2) return ""', 0.2, None),
}
CLICK = {
    "DAILY": "LocalPlayer.PlayerGui.HUD.Root.Menu.Grid.DailyButton",
    "CLAIM": "LocalPlayer.PlayerGui.DailyWindow.Root.Panel.Box.Content.ClaimButton",
    "UPGRADES": "LocalPlayer.PlayerGui.HUD.Root.Menu.Grid.UpgradesButton",
    "TOOLS": "LocalPlayer.PlayerGui.UpgradesWindow.Root.Panel.Box.Content.Tabs.ToolsTab",
}
HAND = r'''
local root = me.Character.HumanoidRootPart
local p = root.Position + Vector3.new(0, 0.8, 0)
-- (from the tool's side, a little ahead: the blade faces the way you look, so from the front it's edge-on)
local cam = p + root.CFrame.RightVector * 9 + root.CFrame.LookVector * 3.5 + Vector3.new(0, 2.6, 0)
return string.format("%.3f,%.3f,%.3f,%.3f,%.3f,%.3f", cam.X, cam.Y, cam.Z, p.X, p.Y + 1.8, p.Z)
'''


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("shots", nargs="*", default=list(SHOTS))
    parser.add_argument("--tag", default="pc")
    parser.add_argument("--screen", default="", help="WxH: the client's StudioScreenSize (a phone's viewport)")
    args = parser.parse_args()
    os.makedirs(OUT, exist_ok=True)
    mcp = StudioMcp()
    studios = json.loads(mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
    sid = next(s["id"] for s in studios if s.get("mode") == "Play")

    def luau(code, wait=120):
        return str(mcp.call("execute_luau", {"code": PRELUDE + code, "datamodel_type": "Client", "studio_id": sid}, wait)).strip('"')

    # Clicks a GUI object at its centre, in user_mouse_input's coordinates (below the top bar): an instance_path click
    # lands off by the top bar's height in the Device Simulator, so the point is worked out from its box here.
    WHERE = r'''
local node = game
for step in string.gmatch("%PATH%", "[^%.]+") do
	node = if step == "LocalPlayer" then game.Players.LocalPlayer elseif node == game then game:GetService(step) else node:FindFirstChild(step)
	if not node then return "" end
end
local gui = node:FindFirstAncestorOfClass("ScreenGui")
local centre = node.AbsolutePosition + node.AbsoluteSize / 2
local inset = game:GetService("GuiService"):GetGuiInset()
if gui and gui.IgnoreGuiInset then centre -= inset end
return string.format("%d,%d", centre.X, centre.Y)
'''

    def click(path):
        where = str(mcp.call("execute_luau", {"code": WHERE.replace("%PATH%", path), "datamodel_type": "Client", "studio_id": sid}, 60)).strip('"')
        if "," not in where:
            print("not found:", path, flush=True)
            return
        x, y = (int(v) for v in where.split(","))
        mcp.call("user_mouse_input", {"datamodel_type": "Client", "studio_id": sid, "actions": [
            {"action": "moveTo", "x": x, "y": y}, {"action": "wait", "wait_time_ms": 120},
            {"action": "mouseButtonDown", "mouse_button": "left"}, {"action": "wait", "wait_time_ms": 100},
            {"action": "mouseButtonUp", "mouse_button": "left"}]}, 60)

    def capture(name, camera=None):
        arguments = {"capture_id": name, "studio_id": sid}
        if camera:
            arguments["camera_position"], arguments["look_at_position"] = camera[:3], camera[3:]
        result = mcp.request("tools/call", {"name": "screen_capture", "arguments": arguments}, 120)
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
        setup, wait, camera = SHOTS[shot]
        for _ in range(3):
            path = luau(f'local p = closeWindows() if p ~= "" then return "CLOSE:" .. p end return "none"')
            if not path.startswith("CLOSE:"):
                break
            # (B closes any window: select its close button and press Return, no mouse)
            luau(f'game:GetService("GuiService").SelectedObject = me.PlayerGui.{path[6:].split(".PlayerGui.")[1]} return "sel"')
            mcp.call("user_keyboard_input", {"datamodel_type": "Client", "studio_id": sid, "actions": [{"action": "keyPress", "key_code": "Return"}]}, 60)
            time.sleep(0.8)
        clicks = luau(setup)
        for step in [c for c in clicks.split(",") if c in CLICK]:
            time.sleep(0.4)
            if step == "CLAIM":
                # (no mouse: the Device Simulator maps clicks wrongly; select CLAIM and press Return, the keyboard's A)
                luau('game:GetService("GuiService").SelectedObject = me.PlayerGui.DailyWindow.Root.Panel.Box.Content.ClaimButton return "selected"')
                mcp.call("user_keyboard_input", {"datamodel_type": "Client", "studio_id": sid, "actions": [{"action": "keyPress", "key_code": "Return"}]}, 60)
            else:
                click(CLICK[step])
        time.sleep(wait)
        view = None
        if camera == "hand":
            view = [float(x) for x in luau(HAND).split(",")]
        capture(f"{args.tag}_{shot}", view)
    luau('dbg("PretendFriends", { Friends = -1 }) dbg("OfflineReminderPreview", { Seconds = 0 }) dbg("VideoLook", { Look = "PinkDusk" }) '
         'workspace:SetAttribute("StudioScreenSize", nil) return "clean"')


if __name__ == "__main__":
    main()
