# Inside headless Blender (tools/pets/build_mythic.py): the library, then the creature file, which ends with its export.
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
os.environ.setdefault("RPFI_REPO", os.path.abspath(os.path.join(HERE, "..", "..", "..")))
cid = os.environ["MYTHIC_ID"]
ns = {"__file__": os.path.join(HERE, "mythiclib.py"), "__name__": "mythiclib"}
exec(open(os.path.join(HERE, "mythiclib.py"), encoding="utf-8").read(), ns)
ns["RENDER"] = os.environ.get("MYTHIC_RENDER", "1") == "1"
ns["OUT"] = os.path.join(os.environ["RPFI_REPO"], "store-assets", "creatures", cid)
ns["__file__"] = os.path.join(HERE, cid + ".py")
exec(open(os.path.join(HERE, cid + ".py"), encoding="utf-8").read(), ns)
print("MYTHIC_DONE", cid)
