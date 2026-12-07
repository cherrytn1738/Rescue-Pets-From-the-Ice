"""build_stage.py - builds the THUMBNAIL STAGE: a separate local place (never published) with everything for store
thumbnails laid out on a props shelf, and installs the "Thumbnail Stage" Studio plugin (tools/thumbnail_stage/README.md).

    python tools/thumbnail_stage/build_stage.py            # the whole build (the game place open in Studio, the stage closed)
    python tools/thumbnail_stage/build_stage.py plugin     # only (re)install the plugin
    python tools/thumbnail_stage/build_stage.py capture [OUT.png]   # the stage's current view at 1920x1080 (the
                                                                    # shelf's signs, name plates and BillboardGuis hidden)
    python tools/thumbnail_stage/build_stage.py example    # set up the example scene in the open stage
    (with the stage open: kit, layout, step <names>, patch, save; see the README)

The game place is only READ: it must be open in Studio (Edit mode, "Enable Studio as MCP server" on) and complete
(ServerStorage.ToolTemplates has Tool1-Tool20; otherwise the build stops). Its template folders are copied out with
SerializationService (nothing is added to it, it is never saved). Then:
  1. the base place is built with Rojo (stage.project.json: the game's own modules from src/, StageKit, a stand-in
     EventService) into Documents/RobloxProjects/ThumbnailStage/ThumbnailStage.rbxl (an older stage is kept as
     ThumbnailStage.<date>.rbxl first);
  2. the plugin is built into Studio's local Plugins folder (ThumbnailStage.rbxmx);
  3. a second Studio opens the stage, the templates are copied into it, StageKit.Build lays out the world and the
     props shelf, sets up the example scene, and the stage (only the stage) is saved to its file.
Nothing is uploaded or published.
"""
import base64, datetime, glob, json, os, shutil, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from run_specs import StudioMcp  # noqa: E402

STAGE_DIR = os.path.join(os.path.expanduser("~"), "Documents", "RobloxProjects", "ThumbnailStage")
STAGE_FILE = os.path.join(STAGE_DIR, "ThumbnailStage.rbxl")
CACHE = os.path.join(STAGE_DIR, "templates")  # the copied template folders (.rbxm), outside the repo
PLUGINS = os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Plugins")
PLUGIN_FILE = os.path.join(PLUGINS, "ThumbnailStage.rbxmx")

# what is copied from the game place (its path there): into the stage's ServerStorage.ThumbnailStage.Templates (not
# ReplicatedStorage: that is the game's Rojo project's, and a Rojo connection would remove them; StageKit copies the
# three the game's modules look up into ReplicatedStorage itself)
TEMPLATES = [
    "ServerStorage.PetTemplates",        # the four giants
    "ServerStorage.IceTemplates",        # the ice kit
    "ServerStorage.ChristmasTemplates",  # the decorations, the Present Block's bow and tag
    "ServerStorage.ToolTemplates",
    "ServerStorage.PlotTemplates",
    "ServerStorage.PlazaTemplates",
    "Workspace.Scenery",                 # the snowy pines
]

B64 = r'''
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function encode(b)
	local n = buffer.len(b)
	local out = buffer.create(math.ceil(n / 3) * 4)
	local codes = {}
	for i = 1, 64 do codes[i - 1] = string.byte(ALPHABET, i) end
	local o = 0
	for i = 0, n - 1, 3 do
		local a = buffer.readu8(b, i)
		local c1 = if i + 1 < n then buffer.readu8(b, i + 1) else 0
		local c2 = if i + 2 < n then buffer.readu8(b, i + 2) else 0
		local v = a * 65536 + c1 * 256 + c2
		buffer.writeu8(out, o, codes[bit32.extract(v, 18, 6)])
		buffer.writeu8(out, o + 1, codes[bit32.extract(v, 12, 6)])
		buffer.writeu8(out, o + 2, if i + 1 < n then codes[bit32.extract(v, 6, 6)] else 61)
		buffer.writeu8(out, o + 3, if i + 2 < n then codes[bit32.extract(v, 0, 6)] else 61)
		o += 4
	end
	return buffer.tostring(out)
end
local function decode(s)
	local values = {}
	for i = 1, 64 do values[string.byte(ALPHABET, i)] = i - 1 end
	local pad = if string.sub(s, -2) == "==" then 2 elseif string.sub(s, -1) == "=" then 1 else 0
	local n = #s // 4 * 3 - pad
	local out = buffer.create(n)
	local o = 0
	for i = 1, #s, 4 do
		local a, b, c, d = string.byte(s, i, i + 3)
		local v = values[a] * 262144 + values[b] * 4096 + (values[c] or 0) * 64 + (values[d] or 0)
		if o < n then buffer.writeu8(out, o, bit32.extract(v, 16, 8)) end
		if o + 1 < n then buffer.writeu8(out, o + 1, bit32.extract(v, 8, 8)) end
		if o + 2 < n then buffer.writeu8(out, o + 2, bit32.extract(v, 0, 8)) end
		o += 3
	end
	return out
end
'''

CHUNK = 60_000  # base64 characters per MCP call (an answer much over 100k characters comes back cut)


class Studio:
    def __init__(self):
        self.mcp = StudioMcp()

    def studios(self):
        for _ in range(20):
            studios = json.loads(self.mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
            if studios:
                return studios
            time.sleep(1)
        return []

    def luau(self, sid, code, wait=300):
        out = self.mcp.call("execute_luau", {"code": code, "datamodel_type": "Edit", "studio_id": sid}, wait)
        if out.startswith("TOOL ERROR"):
            raise SystemExit(f"Studio error: {out[:2000]}")
        return out.strip().strip('"')


def is_stage(s):
    return "ThumbnailStage" in (s.get("file") or "") or "ThumbnailStage" in (s.get("name") or "")


def find_game(st):
    """The open game place: not the stage, in Edit, with ToolTemplates Tool1-Tool20 (else the build stops)."""
    candidates = [s for s in st.studios() if not is_stage(s) and s.get("mode") == "Edit"]
    if not candidates:
        raise SystemExit("Open the game place in Studio (Edit mode) first: the stage is built from its templates.")
    check = r'''
local tt = game:GetService("ServerStorage"):FindFirstChild("ToolTemplates")
local missing = {}
for i = 1, 20 do if not (tt and tt:FindFirstChild("Tool" .. i)) then table.insert(missing, "Tool" .. i) end end
return #missing == 0 and "complete" or ("missing " .. table.concat(missing, ","))
'''
    report = []
    for s in candidates:
        result = st.luau(s["id"], check, 60)
        report.append(f"{s['name']} ({s.get('file')}): {result}")
        if result == "complete":
            print(f"game place: {s['name']} ({s.get('file')}): ToolTemplates has Tool1-Tool20", flush=True)
            return s
    raise SystemExit("STOP: no open place has the complete templates (ToolTemplates Tool1-Tool20):\n  " + "\n  ".join(report))


def extract(st, game):
    """Copies each template folder out of the game place (SerializationService; read only) into CACHE/<name>.rbxm."""
    os.makedirs(CACHE, exist_ok=True)
    for path in TEMPLATES:
        name = path.split(".")[-1]
        service, child = path.split(".")
        head = st.luau(game["id"], B64 + f'''
local source = game:GetService("{service}"):FindFirstChild("{child}")
if not source then return "MISSING" end
local b = game:GetService("SerializationService"):SerializeInstancesAsync({{ source }})
_G.ThumbStageExport = encode(b)
return tostring(#_G.ThumbStageExport)
''')
        if head == "MISSING":
            raise SystemExit(f"STOP: the game place has no {path}")
        total = int(head)
        parts = []
        for start in range(0, total, CHUNK):
            part = st.luau(game["id"], f"return string.sub(_G.ThumbStageExport, {start + 1}, {start + CHUNK})")
            if len(part) != min(CHUNK, total - start):
                raise SystemExit(f"{name}: a chunk came back {len(part)} characters long, not {min(CHUNK, total - start)}")
            parts.append(part)
        st.luau(game["id"], "_G.ThumbStageExport = nil return 'ok'")
        data = "".join(parts)
        if len(data) != total:
            raise SystemExit(f"{name}: got {len(data)} of {total} characters")
        with open(os.path.join(CACHE, name + ".rbxm"), "wb") as f:
            f.write(base64.b64decode(data))
        print(f"copied {path}: {total * 3 // 4 // 1024} KB", flush=True)


def rojo(project, out):
    subprocess.run(["rojo", "build", os.path.join(HERE, project), "-o", out], check=True, cwd=ROOT)


def install_plugin():
    os.makedirs(PLUGINS, exist_ok=True)
    rojo("plugin.project.json", PLUGIN_FILE)
    print(f"plugin: {PLUGIN_FILE}", flush=True)


def studio_exe():
    found = glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Versions\*\RobloxStudioBeta.exe"))
    if not found:
        raise SystemExit("Roblox Studio isn't installed in %LOCALAPPDATA%\\Roblox\\Versions")
    return max(found, key=os.path.getmtime)


def open_stage(st):
    if any(is_stage(s) for s in st.studios()):
        raise SystemExit("The stage is open in Studio: close it (save it first if you want to keep a scene), then rebuild.")
    os.makedirs(STAGE_DIR, exist_ok=True)
    if os.path.exists(STAGE_FILE):
        keep = os.path.join(STAGE_DIR, f"ThumbnailStage.{datetime.datetime.now():%Y-%m-%d_%H%M}.rbxl")
        shutil.copy2(STAGE_FILE, keep)
        print(f"the old stage kept as {keep}", flush=True)
    rojo("stage.project.json", STAGE_FILE)
    subprocess.Popen([studio_exe(), STAGE_FILE])
    print("opening the stage in Studio...", flush=True)
    for _ in range(120):
        time.sleep(3)
        stage = next((s for s in st.studios() if is_stage(s) and s.get("mode") == "Edit"), None)
        if stage:
            time.sleep(5)  # (its plugins finish loading)
            return stage
    raise SystemExit("the stage didn't show up in Studio's MCP list within 6 minutes")


def stage_studio(st):
    stage = next((s for s in st.studios() if is_stage(s) and s.get("mode") == "Edit"), None)
    if not stage:
        raise SystemExit("open the stage (ThumbnailStage.rbxl) in Studio first")
    return stage


def import_templates(st, stage):
    for path in TEMPLATES:
        name = path.split(".")[-1]
        data = base64.b64encode(open(os.path.join(CACHE, name + ".rbxm"), "rb").read()).decode()
        st.luau(stage["id"], "_G.ThumbStageImport = {} return 'ok'")
        for start in range(0, len(data), CHUNK):
            st.luau(stage["id"], f'table.insert(_G.ThumbStageImport, "{data[start:start + CHUNK]}") return "ok"')
        result = st.luau(stage["id"], B64 + f'''
local b = decode(table.concat(_G.ThumbStageImport))
_G.ThumbStageImport = nil
local home = game:GetService("ServerStorage").ThumbnailStage
local parent = home:FindFirstChild("Templates") or Instance.new("Folder")
parent.Name = "Templates"
parent.Parent = home
local old = parent:FindFirstChild("{name}")
if old then old:Destroy() end
local list = game:GetService("SerializationService"):DeserializeInstancesAsync(b)
for _, x in list do x.Parent = parent end
return "{name}: " .. #list .. " root, " .. #list[1]:GetDescendants() .. " descendants"
''')
        print("imported", result, flush=True)


def set_module(st, stage, name, source):
    """Writes a ModuleScript's source in the stage's ServerStorage.ThumbnailStage.Game (made if missing)."""
    assert "]==]" not in source
    st.luau(stage["id"], f'''
local folder = game:GetService("ServerStorage").ThumbnailStage.Game
local m = folder:FindFirstChild("{name}") or Instance.new("ModuleScript")
m.Name = "{name}"
m.Source = [==[{source}]==]
m.Parent = folder
return #m.Source
''')


def patch_modules(st, stage):
    """The stage's copy of IceBlockLook (the real block look) loads without a player: its two client-only requires,
    UIKit and Effects, point at IceLookStandIns (the game's src/player/IceBlockLook.luau is untouched)."""
    set_module(st, stage, "IceLookStandIns", open(os.path.join(HERE, "IceLookStandIns.luau"), encoding="utf-8").read())
    source = open(os.path.join(ROOT, "src", "player", "IceBlockLook.luau"), encoding="utf-8").read()
    swaps = [("local UIKit = require(ReplicatedStorage.UIKit)", "local UIKit = require(script.Parent.IceLookStandIns).UIKit -- (thumbnail stage)"),
             ("local Effects = require(script.Parent.Effects)", "local Effects = require(script.Parent.IceLookStandIns).Effects -- (thumbnail stage)")]
    for old, new in swaps:
        if old not in source:
            raise SystemExit(f"IceBlockLook changed: '{old}' is gone; update build_stage.patch_modules")
        source = source.replace(old, new)
    set_module(st, stage, "IceBlockLook", source)
    print("IceBlockLook: the stage's copy loads without a player", flush=True)


def smug_face_module(st, stage):
    """The smug face drawn for the Titan thumbnail (compose_titan_player.draw_face), 256 px, run-length coded into the
    module ThumbnailStage.SmugFace: the plugin paints it into an EditableImage (nothing uploaded)."""
    sys.path.insert(0, os.path.join(ROOT, "store-assets", "launch", "thumb_parts"))
    from compose_titan_player import draw_face  # noqa: E402
    from PIL import Image
    face = draw_face(1024).resize((256, 256), Image.LANCZOS)
    pixels = face.load()
    # each pixel: alpha 0-15 and white or ink (one byte: 'a'+alpha*2+white) -> runs "<char><count>,"
    runs, last, count = [], None, 0
    for y in range(256):
        for x in range(256):
            r, g, b, a = pixels[x, y]
            code = chr(ord("A") + (round(a / 17) * 2) + (1 if r > 128 else 0))
            if code == last:
                count += 1
            else:
                if last:
                    runs.append(f"{last}{count}")
                last, count = code, 1
    runs.append(f"{last}{count}")
    source = "-- the smug face (compose_titan_player.draw_face), 256x256, run-length coded: written by build_stage.py\nreturn \"" + "".join(runs) + "\"\n"
    st.luau(stage["id"], f'''
local folder = game:GetService("ServerStorage").ThumbnailStage
local m = folder:FindFirstChild("SmugFace") or Instance.new("ModuleScript")
m.Name = "SmugFace"
m.Source = [==[{source}]==]
m.Parent = folder
return #m.Source
''')
    print(f"smug face: {len(source)} characters", flush=True)


def layout(st, stage, steps=None):
    for step in steps or ["world", "avatars", "pets", "ice", "tools", "scenery", "finish"]:
        out = st.luau(stage["id"], f'''
local copy = game:GetService("ServerStorage").ThumbnailStage.StageKit:Clone()
copy.Parent = game:GetService("ServerStorage")
local StageKit = require(copy)
copy:Destroy()
return StageKit.Build("{step}")
''', 600)
        print(f"{step}: {out}", flush=True)


def save(st, stage):
    scripts = st.luau(stage["id"], 'return #game:GetService("ServerScriptService"):GetChildren() + #game:GetService("StarterPlayer").StarterPlayerScripts:GetChildren()')
    if scripts != "0":
        raise SystemExit("NOT saved: the game's scripts are in the stage (Rojo was connected to it). Close the stage "
                         "without saving, keep Rojo disconnected there, and rebuild.")
    out = st.mcp.call("save_place", {"studio_id": stage["id"]}, 300)
    print("save:", out, flush=True)
    if "Saved" not in out and "NotNeeded" not in out:
        raise SystemExit("the stage wasn't saved: " + out)


# Hides every shelf sign and name plate (the shelf's Label and RowSign parts) and every BillboardGui in the Workspace
# for the capture, remembering each one's state in an attribute; SHOW_LABELS puts them back exactly.
HIDE_LABELS = r'''
local shelf = workspace:FindFirstChild("ThumbnailStage") and workspace.ThumbnailStage:FindFirstChild("Shelf")
local n = 0
for _, d in (shelf and shelf:GetDescendants() or {}) do
	if d:IsA("BasePart") and (d.Name == "Label" or d.Name == "RowSign") and d:GetAttribute("CaptureHidden") == nil then
		d:SetAttribute("CaptureHidden", d.Transparency)
		d.Transparency = 1
		n += 1
	end
end
for _, d in workspace:GetDescendants() do
	local plateGui = d:IsA("SurfaceGui") and d.Parent and d.Parent:GetAttribute("CaptureHidden") ~= nil
	if (d:IsA("BillboardGui") or plateGui) and d:GetAttribute("CaptureHidden") == nil then
		d:SetAttribute("CaptureHidden", d.Enabled)
		d.Enabled = false
		n += 1
	end
end
return tostring(n)
'''
SHOW_LABELS = r'''
local n = 0
for _, d in workspace:GetDescendants() do
	local was = d:GetAttribute("CaptureHidden")
	if was ~= nil then
		if d:IsA("BasePart") then d.Transparency = was else d.Enabled = was end
		d:SetAttribute("CaptureHidden", nil)
		n += 1
	end
end
return tostring(n)
'''


def capture(st, stage, out):
    print(f"labels hidden: {st.luau(stage['id'], HIDE_LABELS)}", flush=True)
    try:
        _capture(st, stage, out)
    finally:
        print(f"labels shown again: {st.luau(stage['id'], SHOW_LABELS)}", flush=True)


def _capture(st, stage, out):
    import io
    from PIL import Image
    st.luau(stage["id"], r'''
local svc = game:GetService("StudioDeviceSimulatorService")
pcall(function()
	if svc:GetDeviceAsync() ~= "hd_1080" then svc:SetDeviceAsync("hd_1080") task.wait(0.3) end
	svc:SetScalingModeAsync(Enum.DeviceSimulatorScalingMode.ActualResolution)
	task.wait(0.5)
end)
game:GetService("Selection"):Set({})
return "ok"
''')
    subprocess.run(["powershell", "-NoProfile", "-Command",
                    "(New-Object -ComObject WScript.Shell).AppActivate((Get-Process RobloxStudioBeta | Where-Object MainWindowTitle -like '*ThumbnailStage*')[0].Id)"],
                   capture_output=True)
    time.sleep(1.5)
    result = st.mcp.request("tools/call", {"name": "screen_capture", "arguments": {"capture_id": "stage", "studio_id": stage["id"]}}, 120)
    png = next((base64.b64decode(i["data"]) for i in result.get("content", []) if i.get("type") == "image"), None)
    if png is None:
        raise SystemExit(f"no image: {result}")
    image = Image.open(io.BytesIO(png)).convert("RGB")
    image.save(out)
    print(f"{out}: {image.size[0]}x{image.size[1]}" + ("" if image.size == (1920, 1080) else "  (NOT 1920x1080: is Studio in front?)"))
    st.luau(stage["id"], r'''
local svc = game:GetService("StudioDeviceSimulatorService")
pcall(function() svc:SetScalingModeAsync(Enum.DeviceSimulatorScalingMode.FitToWindow) end)
pcall(function() svc:StopSimulationAsync() end)
return "ok"
''')


def main():
    step = sys.argv[1] if len(sys.argv) > 1 else "all"
    if step == "plugin":
        install_plugin()
        return
    st = Studio()
    if step == "capture":
        capture(st, stage_studio(st), sys.argv[2] if len(sys.argv) > 2 else os.path.join(STAGE_DIR, "capture.png"))
        return
    if step == "layout":  # (re-lay the shelf in the open stage, then save it)
        stage = stage_studio(st)
        layout(st, stage)
        save(st, stage)
        return
    if step == "kit":  # (StageKit.luau's changes into the open stage, without a rebuild; save with "save")
        stage = stage_studio(st)
        source = open(os.path.join(HERE, "StageKit.luau"), encoding="utf-8").read()
        assert "]==]" not in source
        print(st.luau(stage["id"], f'local m = game:GetService("ServerStorage").ThumbnailStage.StageKit m.Source = [==[{source}]==] return #m.Source'))
        return
    if step == "step":  # one layout step in the open stage: world, avatars, pets, ice, tools, scenery, finish
        stage = stage_studio(st)
        layout(st, stage, sys.argv[2:])
        return
    if step == "example":  # the example scene in the open stage (then "capture"); Reset Scene undoes it
        layout(st, stage_studio(st), ["example"])
        return
    if step == "patch":
        patch_modules(st, stage_studio(st))
        return
    if step == "save":
        save(st, stage_studio(st))
        return
    if step != "all":
        raise SystemExit(__doc__)
    game = find_game(st)
    extract(st, game)
    install_plugin()
    stage = open_stage(st)
    import_templates(st, stage)
    patch_modules(st, stage)
    smug_face_module(st, stage)
    layout(st, stage)
    layout(st, stage, ["example"])  # (the stage opens on the example scene; Reset Scene clears it)
    save(st, stage)
    print(f"done: {STAGE_FILE}")


if __name__ == "__main__":
    main()
