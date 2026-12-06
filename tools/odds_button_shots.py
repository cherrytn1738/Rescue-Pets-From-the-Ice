"""odds_button_shots.py - review shots for the ODDS buttons and the odds panel (STORE_PASS_REPORT.md, part A): each luck
item's card with its ODDS button (the shop's Luck section, the Luck window's buy items), each odds panel (Lucky Ice, the
Luck Potion and Server Luck from the shop, the Luck Potion and Server Luck from the Luck window, the Mythic Block's and
Mythic Block x3's INFO), the panel scrolled to its end (the titles and the rounding note), and the full reveal's
subtitle above the bottom bar.

    python tools/odds_button_shots.py                                    # PC (Device Simulator hd_1080)
    python tools/odds_button_shots.py --tag phone_844x390 --screen 844x370
    python tools/odds_button_shots.py --tag phone_667x375 --screen 667x355

Needs a solo Play running at your plot (no window open), Studio in front. It sets StudioIgnoreOwnedPasses on the server
for the run (the developer's account owns Lucky Ice) and removes it at the end. Pictures go to
store-assets/visual-review/odds-button/<tag>_<shot>.jpg. Buttons are pressed by selecting them and pressing Return (in
the Device Simulator a mouse click lands on the wrong button).
"""
import argparse, base64, io, json, os, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402
from PIL import Image  # noqa: E402
from titles_shots import PRELUDE, REVEAL, FREE  # noqa: E402

OUT = os.path.join(os.path.dirname(HERE), "store-assets", "visual-review", "odds-button")
SHOP = "PlayerGui.ShopWindow.Root.Panel.Box.Content"
LUCK = "PlayerGui.LuckWindow.Root.Panel.Box.Content"
SHOP_BUTTON = "PlayerGui.HUD.Root.Menu.Grid.ShopButton"


def scroll_shop_to(key):
    # the shop's page scrolled so this card sits near the top
    return (f'local list = find("{SHOP}.List") local card = list and list:FindFirstChild("{key}") '
            'if card then list.CanvasPosition = Vector2.new(0, math.max(0, card.AbsolutePosition.Y - list.AbsolutePosition.Y '
            '+ list.CanvasPosition.Y - 40)) end task.wait(0.5) return ""')


# shot: (setup Luau returning GUI paths to press in order, after-Luau run once they're pressed)
SHOTS = {
    "shop_luck_cards": (f'return "{SHOP_BUTTON}"', scroll_shop_to("LuckyIce")),
    "shop_luckyice_odds": (f'return "{SHOP_BUTTON},{SHOP}.List.LuckyIce.OddsButton"', None),
    "shop_luckpotion_odds": (f'return "{SHOP_BUTTON},{SHOP}.List.LuckPotion.OddsButton"', None),
    "shop_serverluck_odds": (f'return "{SHOP_BUTTON},{SHOP}.List.ServerLuck.OddsButton"', None),
    "shop_serverluck_odds_end": (f'return "{SHOP_BUTTON},{SHOP}.List.ServerLuck.OddsButton"', "END"),
    "shop_mythic_cards": (f'return "{SHOP_BUTTON}"', scroll_shop_to("MythicBlock")),
    "shop_mythic_info": (f'return "{SHOP_BUTTON},{SHOP}.List.MythicBlock.InfoButton"', None),
    "shop_mythic_info_end": (f'return "{SHOP_BUTTON},{SHOP}.List.MythicBlock.InfoButton"', "END"),
    "shop_mythic3_info": (f'return "{SHOP_BUTTON},{SHOP}.List.MythicBlock3.InfoButton"', None),
    "luck_cards": ('me.PlayerScripts.LuckWindow.LuckPreview:Fire(nil, "Rarities") task.wait(1) return ""', None),
    "luck_luckpotion_odds": ('me.PlayerScripts.LuckWindow.LuckPreview:Fire(nil, "Rarities") task.wait(1) '
                             f'return "{LUCK}.Buy.LuckPotionOdds"', None),
    "luck_serverluck_odds": ('me.PlayerScripts.LuckWindow.LuckPreview:Fire(nil, "Rarities") task.wait(1) '
                             f'return "{LUCK}.Buy.ServerLuckOdds"', None),
    "luck_serverluck_odds_end": ('me.PlayerScripts.LuckWindow.LuckPreview:Fire(nil, "Rarities") task.wait(1) '
                                 f'return "{LUCK}.Buy.ServerLuckOdds"', "END"),
}
# the open odds panel's page scrolled to its end
SCROLL_END = ('for _, gui in me.PlayerGui:GetChildren() do local p = gui:FindFirstChild("OddsPanel", true) '
              'if p and p.Visible then local page = p.Card.Page page.CanvasPosition = Vector2.new(0, page.AbsoluteCanvasSize.Y) end end '
              'task.wait(0.4) return ""')
REVEALS = {"reveal_rare_sub": ("SealPup", "Frosted", "Royal", "Full")}


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("shots", nargs="*", default=list(SHOTS) + list(REVEALS))
    parser.add_argument("--tag", default="pc")
    parser.add_argument("--screen", default="", help="WxH: the client's StudioScreenSize (a phone's viewport)")
    args = parser.parse_args()
    os.makedirs(OUT, exist_ok=True)
    mcp = StudioMcp()
    studios = json.loads(mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
    sid = next(s["id"] for s in studios if s.get("mode") == "Play")

    def luau(code, wait=120, where="Client"):
        return str(mcp.call("execute_luau", {"code": (PRELUDE if where == "Client" else "") + code, "datamodel_type": where,
                                             "studio_id": sid}, wait)).strip('"')

    def key(code):
        mcp.call("user_keyboard_input", {"datamodel_type": "Client", "studio_id": sid, "actions": [{"action": "keyPress", "key_code": code}]}, 60)

    def press(path):
        # (select it and press Return, the keyboard's A: no mouse)
        found = luau(f'local node = find("{path}") if not node then return "missing" end GuiService.SelectedObject = node task.wait(0.2) return "ok"')
        if found != "ok":
            print("not found:", path, flush=True)
            return
        key("Return")
        time.sleep(0.9)

    def close_windows():
        for _ in range(3):
            if luau('local c = openWindow() if c then GuiService.SelectedObject = c return "close" end return "none"') != "close":
                break
            key("Return")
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

    luau('workspace:SetAttribute("StudioIgnoreOwnedPasses", true) return "ok"', where="Server")
    if args.screen:
        w, h = args.screen.split("x")
        luau(f'workspace:SetAttribute("StudioScreenSize", Vector2.new({w}, {h})) task.wait(1) return "screen"')
    time.sleep(1.5)
    for shot in args.shots:
        close_windows()
        if shot in REVEALS:
            creature, variant, title, mode = REVEALS[shot]
            reply = luau(REVEAL.replace("%CREATURE%", creature).replace("%VARIANT%", variant).replace("%TITLE%", title).replace("%MODE%", mode))
            print(shot, reply, flush=True)
            capture(f"{args.tag}_{shot}")
            luau(FREE)
            continue
        setup, after = SHOTS[shot]
        for path in [p for p in luau(setup).split(",") if p]:
            press(path)
        if after == "END":
            luau(SCROLL_END)
        elif after:
            luau(after)
        luau('GuiService.SelectedObject = nil task.wait(0.4) return ""')
        capture(f"{args.tag}_{shot}")
    close_windows()
    luau('workspace:SetAttribute("StudioRevealAt", nil) workspace:SetAttribute("StudioScreenSize", nil) return "clean"')
    luau('workspace:SetAttribute("StudioIgnoreOwnedPasses", nil) return "ok"', where="Server")


if __name__ == "__main__":
    main()
