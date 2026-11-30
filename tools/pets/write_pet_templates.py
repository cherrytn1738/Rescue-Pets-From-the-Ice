"""write_pet_templates.py - writes tools/studio/build_pet_templates.luau (GENERATED) from the big pets' manifests
(store-assets/creatures/<Id>/<Id>_manifest.json, tools/pets/build_mythic.py) and their uploads
(store-assets/creatures/upload_manifest.json: the FBX asset ids, group 921449746). Run that script in Studio in Edit
mode, then save the place: it builds ServerStorage.PetTemplates.<Id> (PetService copies them to ReplicatedStorage).

    python tools/pets/write_pet_templates.py
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CREATURES = os.path.join(ROOT, "store-assets", "creatures")
IDS = ["FrostDragonHatchling", "SnowPhoenix", "AuroraFox", "SpiritWhale"]


def v3(p):
    return "Vector3.new(%.4f, %.4f, %.4f)" % tuple(p)


def main():
    uploads = json.load(open(os.path.join(CREATURES, "upload_manifest.json"), encoding="utf-8"))["assets"]
    rows = []
    for cid in IDS:
        m = json.load(open(os.path.join(CREATURES, cid, cid + "_manifest.json"), encoding="utf-8"))
        asset = uploads["%s/fbx/%s.fbx" % (cid, cid)]["assetId"]
        far_asset = uploads["%s/fbx/%s_Far.fbx" % (cid, cid)]["assetId"]
        far = json.load(open(os.path.join(CREATURES, cid, cid + "_far.json"), encoding="utf-8"))
        m["parts"] = m["parts"] + far["parts"]
        bones = ", ".join('{ "%s", %s, %s }' % (b["name"], '"%s"' % b["parent"] if b["parent"] else "nil", v3(b["head"])) for b in m["bones"])
        parts = ", ".join('["%s"] = %s' % (p["name"], v3(p["centre"])) for p in m["parts"])
        glow = ", ".join('%s = "%s"' % (k, v) for k, v in m["glow"].items())
        rows.append('\t{ Id = "%s", Asset = %s, FarAsset = %s, Flying = %s, Height = %.3f, Triangles = %d, FarTriangles = %d, FurGlow = %.2f,\n\t\tGlow = { %s },\n\t\tBones = { %s },\n\t\tParts = { %s } },' % (
            cid, asset, far_asset, "true" if m["flying"] else "false", m["size"][1], m["trianglesNormal"], far["triangles"], m.get("furGlow", 0.0), glow, bones, parts))
    body = open(os.path.join(ROOT, "tools", "studio", "build_pet_templates.template.luau"), encoding="utf-8").read()
    out = body.replace("--PETS--", "\n".join(rows))
    path = os.path.join(ROOT, "tools", "studio", "build_pet_templates.luau")
    open(path, "w", encoding="utf-8", newline="\n").write(out)
    print("wrote", os.path.relpath(path, ROOT), "with", len(rows), "pets")


if __name__ == "__main__":
    main()
