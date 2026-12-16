"""text_size_audit.py - finds text too small to read on phones: every window (and each of its tabs) and the HUD.

    python tools/text_size_audit.py                       # 844x390 and 667x375, every screen
    python tools/text_size_audit.py --size 667x375 Pets   # one size, some screens
    python tools/text_size_audit.py --min 12              # the smallest size that counts as readable (px, default 12)

Before running: a solo Play running (Test > Play), Studio in front, "Enable Studio as MCP server" on. It lays the UI
out as on the phone (the client's StudioScreenSize: the touch layout), finishes the tutorial and gives some crystals and
pets on the Studio save, turns the Christmas event on (this test server), then for each screen clicks its HUD button
(the mouse, so the touch layout stays), measures every visible text on every tab, and closes it again.

A text's size is what it is drawn at on that phone, in its pixels: TextSize times the UIScales above it, or for
TextScaled the largest size whose text fits its box (TextService, wrapped if it wraps), within its UITextSizeConstraint
(whose sizes are already screen pixels: the UIScales don't change them).
It prints, per screen, the texts under --min (path, size, text), any text that doesn't fit its box (cut off or spilling
over its neighbours: TextFits, or for TextScaled its minimum size bigger than what fits) and the smallest size seen, and exits non-zero if any are found. StudioScreenSize is cleared at the end.

The screen "Ladder" is the roulette reveal's luck ladder (RouletteView's climb): it plays the climb to ABSOLUTE ZERO!
(debug LadderClimb, no block breaks) laid out in a phone-sized rectangle (StudioRevealArea: the reveal sizes itself from
the camera, not StudioScreenSize), pins the reveal's clock on its last rung (StudioRevealAt) and measures every text
of the reveal (the ladder's seven words, the centre word, "1 in X"); it also counts the ladder's words drawn (all seven
must show on every phone).
"""
import argparse, json, os, re, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402

PREPARE = r'''
local me = game.Players.LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local w, h = string.match("%SIZE%", "^(%d+)x(%d+)$")
workspace:SetAttribute("StudioGamepad", nil)
workspace:SetAttribute("StudioScreenSize", Vector2.new(tonumber(w), tonumber(h)))
local function dbg(action, args)
	task.wait(0.3)
	return RS.DebugRequest:InvokeServer("Run", { Action = action, Target = me.UserId, Args = args or {}, Confirmed = true })
end
if not me:GetAttribute("TextAuditReady") then
	me:SetAttribute("TextAuditReady", true)
	dbg("SetTutorialStep", { Step = 6 })
	dbg("SetBlockLevel", { Level = 400 })
	dbg("AddCrystals", { Amount = 1e9 })
	dbg("SetBuilding", { Building = "HeatLamp", Count = 5, Upgrades = 0 })
	for _, creature in { "SnowBunny", "SealPup", "AuroraFox", "SpiritWhale", "FrostDragonHatchling", "GingerbreadPenguin" } do
		dbg("GivePet", { Creature = creature, Golden = "Off" })
	end
	dbg("ChristmasSwitch", { State = "On" })
	dbg("AdventPretendDay", { Day = 12 })
	dbg("SendHome")
end
task.wait(2)
return me.Name
'''

# The button that opens a screen (its full name, for the mouse), or a debug payout for the Welcome Back screen.
OPENER = r'''
local me = game.Players.LocalPlayer
local screen = "%SCREEN%"
local hud = me.PlayerGui.HUD.Root
if screen == "OfflineEarnings" then
	game:GetService("ReplicatedStorage").DebugRequest:InvokeServer("Run", { Action = "OfflineEarningsNow", Target = me.UserId, Args = { Seconds = 3600 }, Confirmed = true })
	task.wait(2)
	return "PAYOUT"
end
local button = if screen == "Settings" then hud:FindFirstChild("SettingsButton", true)
	elseif screen == "Luck" then hud:FindFirstChild("LuckButton", true) -- (the clover readout under the gear)
	else hud.Menu.Grid:FindFirstChild(screen .. "Button") or hud:FindFirstChild(screen .. "Button", true) -- (DAILY: the side column on phones)
return if button then button:GetFullName() else "NONE"
'''

# The screen's tabs and close button (full names), and whether it's open.
SHAPE = r'''
local me = game.Players.LocalPlayer
local gui = me.PlayerGui:FindFirstChild("%SCREEN%Window")
local panel = gui and gui:FindFirstChild("Panel", true)
local out = { Open = gui ~= nil and gui.Enabled and panel ~= nil and panel.Visible, Tabs = {}, Close = "", Odds = {} }
if out.Open then
	local strip = panel:FindFirstChild("Tabs", true)
	if strip then
		local tabs = {}
		for _, b in strip:GetChildren() do
			if b:IsA("GuiButton") and string.sub(b.Name, -3) == "Tab" and b.Visible then
				table.insert(tabs, b)
			end
		end
		table.sort(tabs, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
		for _, b in tabs do
			table.insert(out.Tabs, b:GetFullName())
		end
	end
	-- (a switch that changes what a window shows counts as one more tab: the Luck window's RARITIES / VARIANTS)
	local switch = panel:FindFirstChild("OddsSwitch", true)
	if switch then
		table.insert(out.Tabs, switch:GetFullName())
	end
	local close = panel:FindFirstChild("Close")
	out.Close = close and close:GetFullName() or ""
	-- (the odds panel, OddsPanel: every luck boost's ODDS button and the Mythic Blocks' INFO open it; each is measured)
	if panel:FindFirstChild("OddsPanel", true) then
		for _, b in panel:GetDescendants() do
			if b:IsA("GuiButton") and b.Visible and (b.Name == "OddsButton" or (string.match(b.Name, "^%a+Odds$") and b.Name ~= "CloseOdds")
				or (b.Name == "InfoButton" and string.find(b.Parent.Name, "^MythicBlock"))) then
				table.insert(out.Odds, b:GetFullName())
			end
		end
	end
end
return game:GetService("HttpService"):JSONEncode(out)
'''

# Every visible text in the screen's gui (the HUD: HUD's), the size it is drawn at, smallest first.
MEASURE = r'''
local TextService = game:GetService("TextService")
local me = game.Players.LocalPlayer
local screen = "%SCREEN%"
local gui = me.PlayerGui:FindFirstChild(if screen == "Hud" then "HUD" elseif screen == "Ladder" then "RouletteReveal" else screen .. "Window")
local limit = %MIN%
local function shown(item)
	local node = item
	while node and not node:IsA("ScreenGui") do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil and node.Enabled and item.AbsoluteSize.X > 2 and item.AbsoluteSize.Y > 2
end
local function scaleOf(item)
	local k, node = 1, item
	while node and not node:IsA("ScreenGui") do
		local s = node:FindFirstChildWhichIsA("UIScale")
		if s then
			k *= s.Scale
		end
		node = node.Parent
	end
	return k
end
-- -> the size it is drawn at, and whether it spills out of its box
local function drawnSize(label)
	local k = scaleOf(label)
	local constraint = label:FindFirstChildWhichIsA("UITextSizeConstraint")
	if not label.TextScaled then
		-- (a label that sizes itself to its text, AutomaticSize, can't spill: its TextFits misreads)
		return label.TextSize * k, not label.TextFits and label.AutomaticSize == Enum.AutomaticSize.None
	end
	local box = label.AbsoluteSize
	local width = if label.TextWrapped then box.X else 1e5
	local best = 1
	for size = 100, 1, -1 do
		local fits = TextService:GetTextSize(label.ContentText, size, label.Font, Vector2.new(width, 1e5))
		if fits.X <= box.X + 0.5 and fits.Y <= box.Y + 0.5 then
			best = size
			break
		end
	end
	local fits = best
	if constraint then
		-- (a constraint's sizes are screen pixels, after the UIScales: a MinTextSize of 18 draws 18 px however small
		-- the window is scaled, measured 2026-12-08)
		best = math.clamp(best, constraint.MinTextSize, constraint.MaxTextSize)
	end
	-- (a scaled label's TextFits judges it at TextSize, not the size drawn: it spills only when its minimum is bigger
	-- than the largest size that fits)
	return best, best > fits + 0.5
end
local small, smallest = {}, math.huge
if gui then
	for _, item in gui:GetDescendants() do
		if (item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox")) and shown(item)
			and string.find(item.ContentText, "%w") then
			local size, spills = drawnSize(item)
			smallest = math.min(smallest, size)
			if spills then
				local path = string.gsub(item:GetFullName(), "^.-PlayerGui%.", "")
				table.insert(small, { Path = path, Size = math.floor(size * 10 + 0.5) / 10, Text = "OVERFLOWS: " .. string.sub(item.ContentText, 1, 30) })
			elseif size < limit then
				local path = string.gsub(item:GetFullName(), "^.-PlayerGui%.", "")
				table.insert(small, { Path = path, Size = math.floor(size * 10 + 0.5) / 10, Text = string.sub(item.ContentText, 1, 40) })
			end
		end
	end
end
table.sort(small, function(a, b) return a.Size < b.Size end)
return game:GetService("HttpService"):JSONEncode({ Small = small, Smallest = if smallest == math.huge then 0 else smallest, Found = gui ~= nil })
'''

# The luck ladder: the climb to ABSOLUTE ZERO!, its clock pinned on the last rung; -> the ladder's words drawn
LADDER = r'''
local me = game.Players.LocalPlayer
local RS = game:GetService("ReplicatedStorage")
workspace:SetAttribute("StudioRevealAt", nil)
-- (the reveal lays itself out from the camera's viewport, not StudioScreenSize: its own switch StudioRevealArea lays the
-- card, its texts and the ladder out in a phone-sized rectangle, so they are drawn at the phone's pixel sizes)
local w, h = string.match("%SIZE%", "^(%d+)x(%d+)$")
workspace:SetAttribute("StudioRevealArea", Rect.new(0, 0, tonumber(w), tonumber(h)))
task.wait(0.5)
RS.DebugRequest:InvokeServer("Run", { Action = "LadderClimb", Target = me.UserId, Args = { Rung = "7", Sounds = "Chosen", Reduced = "Off" }, Confirmed = true })
task.wait(0.3)
workspace:SetAttribute("StudioRevealAt", 3.5)
task.wait(0.6)
local gui = me.PlayerGui:FindFirstChild("RouletteReveal")
local words = 0
for _, item in (gui and gui:GetDescendants() or {}) do
	if item:IsA("TextLabel") and string.match(item.Name, "^Word%d$") and item.Visible and item.AbsoluteSize.X > 2 then
		words += 1
	end
end
return tostring(words)
'''

LADDER_END = r'''
workspace:SetAttribute("StudioRevealAt", nil)
workspace:SetAttribute("StudioRevealArea", nil)
return "ok"
'''

CLEANUP = r'''
workspace:SetAttribute("StudioRevealAt", nil)
workspace:SetAttribute("StudioRevealArea", nil)
workspace:SetAttribute("StudioScreenSize", nil)
game.Players.LocalPlayer:SetAttribute("TextAuditReady", nil)
return "cleared"
'''

SCREENS = ["Hud", "Build", "Upgrades", "Pets", "Book", "Rebirth", "Shop", "Daily", "Codes", "Advent", "Settings", "Luck", "OfflineEarnings", "Ladder"]


def parse(text):
    match = re.search(r"\{.*\}", text or "", re.S)
    return json.loads(match.group(0)) if match else {}


class Audit:
    def __init__(self, studio_id):
        self.mcp = StudioMcp()
        self.studio_id = studio_id
        if not self.studio_id:
            studios = json.loads(self.mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
            playing = [s for s in studios if s.get("mode") == "Play"]
            if not playing:
                sys.exit("No Studio in Play: start a solo Play first.")
            self.studio_id = playing[0]["id"]

    def luau(self, code):
        return self.mcp.call("execute_luau", {"code": code, "datamodel_type": "Client", "studio_id": self.studio_id}, 180)

    def click(self, path):
        # (a single click sometimes doesn't register on a kit button: down, a short wait, up)
        self.mcp.call("user_mouse_input", {"actions": [
            {"action": "moveTo", "instance_path": path}, {"action": "wait", "wait_time_ms": 200},
            {"action": "mouseButtonDown", "mouse_button": "left"}, {"action": "wait", "wait_time_ms": 120},
            {"action": "mouseButtonUp", "mouse_button": "left"}, {"action": "wait", "wait_time_ms": 900}],
            "datamodel_type": "Client", "studio_id": self.studio_id}, 60)

    def measure(self, screen, minimum):
        return parse(self.luau(MEASURE.replace("%SCREEN%", screen).replace("%MIN%", str(minimum))))

    def run(self, screen, minimum):
        """-> [(where, measure result)]"""
        if screen == "Hud":
            return [("HUD", self.measure("Hud", minimum))]
        if screen == "Ladder":
            words = (self.luau(LADDER.replace("%SIZE%", self.size)) or "").strip().strip('"')
            result = self.measure("Ladder", minimum)
            self.luau(LADDER_END)
            time.sleep(4)  # (the reveal plays out)
            if words != "7":
                result.setdefault("Small", []).append({"Path": "RouletteReveal ladder", "Size": 0, "Text": f"only {words} of the 7 rung words drawn"})
            return [("the climb's last rung", result)]
        opener = (self.luau(OPENER.replace("%SCREEN%", screen)) or "").strip().strip('"')
        if opener == "NONE":
            return [("no button", {"Small": [], "Smallest": 0, "Found": False})]
        if opener != "PAYOUT":
            self.click(opener)
        shape = parse(self.luau(SHAPE.replace("%SCREEN%", screen)))
        if not shape.get("Open"):
            return [("didn't open", {"Small": [], "Smallest": 0, "Found": False})]
        results = []
        tabs = shape.get("Tabs") or []
        if not tabs:
            results.append(("", self.measure(screen, minimum)))
        for tab in tabs:
            self.click(tab)
            results.append((tab.rsplit(".", 1)[-1], self.measure(screen, minimum)))
        for button in shape.get("Odds") or []:
            # (selected and pressed with Return: the shop's page scrolls to a selected card)
            self.luau(f'local node = game for step in string.gmatch("{button}", "[^%.]+") do node = node and node:FindFirstChild(step) end '
                      'game:GetService("GuiService").SelectedObject = node task.wait(0.2) return "ok"')
            self.mcp.call("user_keyboard_input", {"datamodel_type": "Client", "studio_id": self.studio_id,
                                                  "actions": [{"action": "keyPress", "key_code": "Return"}]}, 60)
            time.sleep(0.9)
            name = button.split(".")[-2] + "." + button.split(".")[-1]
            results.append(("odds panel: " + name, self.measure(screen, minimum)))
            # (closed with its own X, so the panel lets go of B)
            self.luau('for _, p in game.Players.LocalPlayer.PlayerGui:GetDescendants() do if p.Name == "OddsPanel" and p.Visible then '
                      'game:GetService("GuiService").SelectedObject = p.Card.CloseOdds end end task.wait(0.2) return "ok"')
            self.mcp.call("user_keyboard_input", {"datamodel_type": "Client", "studio_id": self.studio_id,
                                                  "actions": [{"action": "keyPress", "key_code": "Return"}]}, 60)
            time.sleep(0.6)
            self.luau('game:GetService("GuiService").SelectedObject = nil return "ok"')
        if shape.get("Close"):
            self.click(shape["Close"])
        return results


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("screens", nargs="*", help=f"screens to check (default: all of {', '.join(SCREENS)})")
    parser.add_argument("--size", action="append", default=[], help="phone sizes (default: 844x390 and 667x375)")
    parser.add_argument("--min", type=float, default=12, help="the smallest readable size, in the phone's pixels")
    parser.add_argument("--studio", help="the Studio id (default: the one in Play)")
    args = parser.parse_args()
    audit = Audit(args.studio)
    under = 0
    try:
        for size in args.size or ["844x390", "667x375"]:
            print(f"== {size} (readable from {args.min:g} px)", flush=True)
            audit.size = size
            audit.luau(PREPARE.replace("%SIZE%", size))
            time.sleep(1.5)
            for screen in args.screens or SCREENS:
                try:
                    for where, result in audit.run(screen, args.min):
                        small = result.get("Small") or []
                        under += len(small)
                        label = f"{screen} {where}".strip()
                        print(f"  {'ok  ' if not small else 'SMALL'} {label}: smallest {result.get('Smallest', 0):.1f} px", flush=True)
                        for item in small:
                            print(f"        {item['Size']:>5} px  {item['Path']}  \"{item['Text']}\"")
                except Exception as e:  # keep going
                    print(f"  FAIL {screen}: {e}", flush=True)
                time.sleep(0.4)
    finally:
        print(audit.luau(CLEANUP))
    print(f"{under} text(s) under {args.min:g} px or overflowing")
    return 1 if under else 0


if __name__ == "__main__":
    sys.exit(main())
