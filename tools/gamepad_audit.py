"""gamepad_audit.py - checks that every window, tab and button can be reached with the gamepad's D-pad.

    python tools/gamepad_audit.py                    # every screen players see (not Debug or Admin)
    python tools/gamepad_audit.py Debug Admin        # the developer's windows, only when named
    python tools/gamepad_audit.py Shop Upgrades      # some
    python tools/gamepad_audit.py --size 1366x768    # lay the UI out as on that screen first (StudioScreenSize)

Before running: a solo Play running (Test > Play), Studio in front, "Enable Studio as MCP server" on. It sets
StudioGamepad (UIKit treats input as a gamepad's), finishes the tutorial and gives some crystals and pets on the
Studio save, turns the Christmas event on (debug, this test server: the ADVENT window), then for each screen:

  1. opens it the way a gamepad does: selects its HUD button and presses Return (A; Roblox's keyboard UI navigation
     uses the same selection engine as the D-pad, and MCP can't send real gamepad buttons),
  2. walks the selection round it with the arrow keys (the D-pad's moves) in a snake: up to the top, then row by row,
     and for a window with tabs, again on every tab (picked with Return),
  3. lists every visible, selectable control the walk never reached (a control inside a scroll list counts: the list
     scrolls to the selection), and
  4. closes it with B (ButtonB) and checks it closed.

It prints one line per screen and exits non-zero if anything was missed or didn't open or close. The Studio switches
it sets are cleared at the end (StudioGamepad, StudioScreenSize).
"""
import argparse, json, re, sys, time, os

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402

PREPARE = r'''
local me = game.Players.LocalPlayer
local RS = game:GetService("ReplicatedStorage")
workspace:SetAttribute("StudioGamepad", true)
local size = "%SIZE%"
local w, h = string.match(size, "^(%d+)x(%d+)$")
workspace:SetAttribute("StudioScreenSize", if w then Vector2.new(tonumber(w), tonumber(h)) else nil)
local function dbg(action, args)
	task.wait(0.3)
	return RS.DebugRequest:InvokeServer("Run", { Action = action, Target = me.UserId, Args = args or {}, Confirmed = true })
end
dbg("SetTutorialStep", { Step = 6 })
dbg("SetBlockLevel", { Level = 400 })
dbg("AddCrystals", { Amount = 1e9 })
dbg("SetBuilding", { Building = "HeatLamp", Count = 5, Upgrades = 0 }) -- (income, so the Welcome Back screen has a payout)
for _, creature in { "SnowBunny", "SealPup", "AuroraFox" } do
	dbg("GivePet", { Creature = creature, Golden = "Off" })
end
dbg("ChristmasSwitch", { State = "On" }) -- (the Christmas event: its ADVENT window and Settings switch are on screen)
dbg("AdventPretendDay", { Day = 12 })
dbg("SendHome")
task.wait(2)
return "ready"
'''

# Opens a screen's way in: selects its button (or runs a debug action) and starts the walk's log.
BEGIN = r'''
local GuiService = game:GetService("GuiService")
local me = game.Players.LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local screen = "%SCREEN%"
me:SetAttribute("GamepadAuditLog", "")
if not me:GetAttribute("GamepadAuditWatching") then
	me:SetAttribute("GamepadAuditWatching", true)
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		local s = GuiService.SelectedObject
		if s then
			me:SetAttribute("GamepadAuditLog", (me:GetAttribute("GamepadAuditLog") or "") .. "\n" .. s:GetFullName())
		end
	end)
end
local hud = me.PlayerGui.HUD.Root
local start
if screen == "Settings" then
	start = hud:FindFirstChild("SettingsButton", true)
elseif screen == "Luck" then
	start = hud:FindFirstChild("LuckButton", true) -- (the clover readout under the gear)
elseif screen == "OfflineEarnings" then
	RS.DebugRequest:InvokeServer("Run", { Action = "OfflineEarningsNow", Target = me.UserId, Args = { Seconds = 3600 }, Confirmed = true })
	task.wait(2)
	return "opened by a payout"
elseif screen == "Debug" then
	start = me.PlayerGui.DebugMenu:FindFirstChildWhichIsA("TextButton")
elseif screen == "Admin" then
	start = me.PlayerGui.AdminWindow:FindFirstChildWhichIsA("TextButton")
elseif screen == "Hud" then
	start = hud.Menu.Grid.BuildButton
else
	start = hud.Menu.Grid:FindFirstChild(screen .. "Button")
end
if not start then
	return "NO BUTTON"
end
GuiService.SelectedObject = start
return "selected " .. start.Name
'''

# What the screen shows now: its gui's visible, selectable controls, its tabs, and whether it's open.
STATE = r'''
local GuiService = game:GetService("GuiService")
local me = game.Players.LocalPlayer
local screen = "%SCREEN%"
local guiName = ({ Debug = "DebugMenu", Admin = "AdminWindow", Hud = "" })[screen] or (screen .. "Window")
local gui = me.PlayerGui:FindFirstChild(guiName)
local function shown(item)
	local node = item
	while node and not node:IsA("ScreenGui") do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil and node.Enabled and item.AbsoluteSize.X > 1 and item.AbsoluteSize.Y > 1
end
local function controls(root)
	local list = {}
	for _, item in root:GetDescendants() do
		if (item:IsA("GuiButton") or item:IsA("TextBox")) and item.Selectable and shown(item) then
			table.insert(list, item:GetFullName())
		end
	end
	return list
end
local result = { Controls = {}, Tabs = {}, Open = false }
if screen == "Hud" then
	for _, g in me.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and (g.Name == "HUD" or g.Name == "ShatterOffer" or g.Name == "IceComet"
			or g.Name == "DebugMenu" or g.Name == "AdminWindow") then
			for _, path in controls(g) do
				table.insert(result.Controls, path)
			end
		end
	end
	result.Open = true
elseif gui then
	local panel = gui:FindFirstChild("Panel", true)
	result.Open = gui.Enabled and panel ~= nil and panel.Visible
	if result.Open then
		result.Controls = controls(panel)
		local strip = panel:FindFirstChild("Tabs", true)
		if strip then
			local tabs = {}
			for _, b in strip:GetChildren() do
				if b:IsA("GuiButton") and string.sub(b.Name, -3) == "Tab" then
					table.insert(tabs, b)
				end
			end
			table.sort(tabs, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
			for _, b in tabs do
				table.insert(result.Tabs, b:GetFullName())
			end
		end
	end
end
local s = GuiService.SelectedObject
result.Selected = s and s:GetFullName() or ""
result.SelectedInside = s ~= nil and gui ~= nil and s:IsDescendantOf(gui)
result.Log = me:GetAttribute("GamepadAuditLog") or ""
result.Viewport = tostring(workspace.CurrentCamera.ViewportSize)
return game:GetService("HttpService"):JSONEncode(result)
'''

SELECT = r'''
local path = "%PATH%"
local node = game
for name in string.gmatch(path, "[^%.]+") do
	node = node and node:FindFirstChild(name)
end
game.Players.LocalPlayer:SetAttribute("GamepadAuditLog", "")
game:GetService("GuiService").SelectedObject = node
return node and "ok" or "missing"
'''

LOG = r'''
return "LOG:" .. (game.Players.LocalPlayer:GetAttribute("GamepadAuditLog") or "")
'''

CLEANUP = r'''
workspace:SetAttribute("StudioGamepad", nil)
workspace:SetAttribute("StudioScreenSize", nil)
game:GetService("GuiService").SelectedObject = nil
return "cleared"
'''

SCREENS = ["Hud", "Build", "Upgrades", "Pets", "Book", "Rebirth", "Shop", "Daily", "Codes", "Advent", "Settings", "Luck", "OfflineEarnings"]
DEVELOPER_SCREENS = ["Debug", "Admin"]  # (players never see them: checked only when named)
CHUNK = 6  # D-pad presses sent at once on a line; the line stops at the first chunk the selection didn't follow to its end


def keys(*codes, wait=170):
    actions = []
    for code in codes:
        actions += [{"action": "keyPress", "key_code": code}, {"action": "wait", "wait_time_ms": wait}]
    return actions


DIRECTIONS = ["Down", "Right", "Up", "Left"]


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

    def press(self, actions):
        return self.mcp.call("user_keyboard_input", {"actions": actions, "datamodel_type": "Client", "studio_id": self.studio_id}, 120)

    def state(self, screen):
        text = self.luau(STATE.replace("%SCREEN%", screen))
        match = re.search(r"\{.*\}", text or "", re.S)
        return json.loads(match.group(0)) if match else {}

    def select(self, path):
        return self.luau(SELECT.replace("%PATH%", path.replace('"', "")))

    def line(self, node, direction, count):
        """Selects `node`, presses `direction` up to `count` times, and returns every control the selection passed
        through. The presses go CHUNK at a time: once a chunk moves the selection fewer times than it pressed, the line
        has ended (an edge), so the rest aren't pressed (a full count of presses on every line made the Shop's walk
        take longer than a run could)."""
        if "missing" in (self.select(node) or "missing"):
            return []
        passed, pressed = [], 0
        while pressed < count:
            chunk = min(CHUNK, count - pressed)
            self.press(keys(*([direction] * chunk), wait=100))
            pressed += chunk
            text = self.luau(LOG) or ""
            log = text.split("LOG:", 1)[1] if "LOG:" in text else ""
            passed = [n.strip() for n in log.split("\n") if n.strip()]
            if len(passed) - 1 < pressed:  # (the log starts with `node` itself)
                break
        return passed

    def walk(self, starts, wanted, inside):
        """Breadth first over D-pad moves: from every control reached, a line of presses each way (a control passed on a
        line going down needn't go down again). Stops once everything wanted is reached."""
        seen, queue = set(starts), list(starts)
        covered = {d: set() for d in DIRECTIONS}
        for _ in range(400):
            if not queue or wanted <= seen:
                break
            node = queue.pop(0)
            for direction in DIRECTIONS:
                if node in covered[direction] or wanted <= seen:
                    continue
                count = min(40, len(wanted) + 1) if direction in ("Down", "Up") else 2
                passed = self.line(node, direction, count)
                # every control on the line has been gone past this way, except the last one when the presses ran out
                # before the line ended (it may go on from there)
                ran_out = len(passed) - 1 >= count
                covered[direction].update(passed[:-1] if ran_out else passed)
                covered[direction].add(node)
                for n in passed:
                    if n not in seen and inside(n):
                        seen.add(n)
                        queue.append(n)
        return seen

    def run(self, screen):
        self.press(keys("ButtonB", wait=500))  # (close whatever is open first)
        began = self.luau(BEGIN.replace("%SCREEN%", screen))
        if "NO BUTTON" in (began or ""):
            return False, "no button to open it"
        if screen not in ("Hud", "OfflineEarnings"):
            self.press(keys("Return", wait=900))  # A
        first = self.state(screen)
        if not first.get("Open"):
            return False, "didn't open"
        opened_on = None
        if screen != "Hud" and not first.get("SelectedInside"):
            opened_on = "nothing selected on opening" if not first.get("Selected") else "opened with the selection outside it: " + first["Selected"]
        wanted, reached = set(first["Controls"]), set()
        start = first.get("Selected") or (first["Controls"][0] if first["Controls"] else "")
        window = start.split(".Root.")[0] if ".Root." in start else start.rsplit(".", 2)[0]
        inside = (lambda n: True) if screen == "Hud" else (lambda n: n.startswith(window))
        tabs = first.get("Tabs") or [None]
        for tab in tabs:
            if tab:
                self.select(tab)
                self.press(keys("Return", wait=700))  # A on the tab
            now = self.state(screen)
            here = set(now.get("Controls", []))
            wanted |= here
            reached |= self.walk([tab or start], here, inside)
        missed = sorted(wanted - reached)
        # close with B (the HUD stays)
        closed = True
        if screen != "Hud":
            self.press(keys("ButtonB", wait=700))
            closed = not self.state(screen).get("Open")
        short = lambda p: re.sub(r"^Players\.[^.]+\.PlayerGui\.", "", p)
        problems = []
        if opened_on:
            problems.append(opened_on)
        if missed:
            problems.append(f"{len(missed)} never reached: " + ", ".join(short(p) for p in missed[:12]) + (" ..." if len(missed) > 12 else ""))
        if not closed:
            problems.append("B didn't close it")
        detail = f"{len(wanted)} controls, {len(tabs) if tabs != [None] else 0} tabs"
        return not problems, detail + ("; " + "; ".join(problems) if problems else "")


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("screens", nargs="*", help=f"screens to check (default: all of {', '.join(SCREENS)}; also {', '.join(DEVELOPER_SCREENS)})")
    parser.add_argument("--size", default="", help="lay the UI out as on this screen (e.g. 1366x768)")
    parser.add_argument("--studio", help="the Studio id (default: the one in Play)")
    parser.add_argument("--keep", action="store_true", help="don't clear the Studio switches at the end")
    args = parser.parse_args()
    audit = Audit(args.studio)
    print(audit.luau(PREPARE.replace("%SIZE%", args.size)))
    failed = 0
    try:
        for screen in args.screens or SCREENS:
            try:
                ok, detail = audit.run(screen)
            except Exception as e:  # keep going
                ok, detail = False, f"error: {e}"
            failed += 0 if ok else 1
            print(f"  {'ok  ' if ok else 'FAIL'} {screen}: {detail}", flush=True)
            time.sleep(0.5)
    finally:
        if not args.keep:
            print(audit.luau(CLEANUP))
    print(f"{failed} screen(s) with problems")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
