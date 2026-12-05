"""capture.py - saves a Studio Play capture from a camera position for the odds thumbnails.
    python store-assets/launch/thumb_parts/capture.py NAME cx cy cz lx ly lz
"""
import base64, io, json, os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from run_specs import StudioMcp  # noqa: E402
from PIL import Image  # noqa: E402

name = sys.argv[1]
cam = [float(v) for v in sys.argv[2:5]]
look = [float(v) for v in sys.argv[5:8]]
mcp = StudioMcp()
studios = json.loads(mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
sid = next(s["id"] for s in studios if s.get("mode") == "Play")
result = mcp.request("tools/call", {"name": "screen_capture", "arguments": {"capture_id": name, "studio_id": sid,
    "camera_position": cam, "look_at_position": look}}, 120)
png = next((base64.b64decode(i["data"]) for i in result.get("content", []) if i.get("type") == "image"), None)
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), name + ".png")
Image.open(io.BytesIO(png)).convert("RGB").save(out)
print(out, Image.open(out).size)
