# framework.py - the building pipeline: every building is a module with five tier builders and five
# upgrade sets per tier, built on the approved v3 kit (same palette texture, bevels, detail pieces,
# weighted normals, separate glow meshes, named attachment points).
#
# Run headless (one building per Blender, so several can build in parallel):
#   blender -b --factory-startup --python tools/blender/buildings/run.py -- <BuildingId> [build] [render] [export]
# or inside the Blender MCP:
#   REPO = r"..."; BUILDING = "IceDrill"; STEPS = ("build", "render"); exec(open(REPO + r"\tools\blender\buildings\run.py").read())
#
# A building module (tools/blender/buildings/<BuildingId>.py) defines:
#   TIER_FNS = [scrappy, workshop, frosttech, enchanted, legendary]   each fn(b) -> atts
#       b is a Builder named <Id>T<n>; atts maps attachment names to 4x4 matrices (+Z = out)
#   UPGRADES(u, t, atts, b, fx)   adds upgrade u (1-5) in tier t's look (1-5) to Builder b, placed at the
#       tier's attachment points; fx gets particle stand-ins (render only)
#   AURA(atts, fx)                the Legendary's signature aura stand-in (render only)
#   TIER_Q (optional)             per-tier quality overrides like v3's
#
# Conventions (studs; Blender front -Y faces the ice; the game turns each station so its front faces the
# ice): the model stands on z = 0 centred on its pad; its footprint stays inside the pad (BuildingConfig
# Pad.Size); higher tiers grow taller, not wider. Standard attachment names: Work (the working part's
# mount, +Z pointing where it hits: toward the ice), Work2, Lamp1, Lamp2, Gear1, Gear2, Steam1, Steam2,
# Hit (where hit effects start), Trail, NamePlate, Aura (ground centre, +Z up), Top (the highest point),
# Crown (Legendary). Organic surfaces (Builder.add(..., organic=True)) get plain smooth normals; hard
# surfaces get weighted normals.
import os, math, json, re
import bpy, bmesh
from mathutils import Vector, Matrix

TOOLS = os.path.join(REPO, "tools", "blender")
OUT_ROOT = os.path.join(REPO, "store-assets", "buildings")
OUT = OUT_ROOT  # (v2/v3 code reads OUT)
BUNNY_BLEND = ""
_keep_mode = globals().get("MODE")
MODE = "none"
RENDER_TAG = "v4"
exec(open(os.path.join(TOOLS, "ice_drill_tiers_v3.py"), encoding="utf-8").read())
MODE = _keep_mode

THEMES = ["Scrappy", "Workshop", "Frost-tech", "Enchanted", "Legendary"]
BUDGET = {"Scrappy": 6000, "Workshop": 10000, "Frost-tech": 15000, "Enchanted": 20000, "Legendary": 30000}
MESH_LIMIT = 10000
STANDARD_ATTS = ("Work", "Lamp1", "Gear1", "Hit", "Trail", "NamePlate", "Aura", "Top")


# ---------- scenes: headless Blender has no window, so it builds in the default scene ----------

_fresh_scene_v2 = fresh_scene


def fresh_scene():
    if bpy.context.window:
        return _fresh_scene_v2()
    scene = bpy.context.scene
    scene.name = SCENE_NAME
    for obj in list(scene.collection.all_objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for coll in list(scene.collection.children_recursive):
        bpy.data.collections.remove(coll)
    return scene


# ---------- the config the game uses (pads, names, forms) ----------

def building_config():
    text = open(os.path.join(REPO, "src", "replicated", "BuildingConfig.luau"), encoding="utf-8").read()
    out = {}
    for m in re.finditer(r'\{ Id = "(\w+)", Name = "([^"]+)".*?Pad = \{ Index = (\d+), X = (-?\d+), Z = (-?\d+), Size = (\d+) \},\s*'
                         r'Stations = \{ (.*?) \},.*?LegendaryForm = "([^"]+)", SignatureAura = "([^"]+)"', text, re.S):
        out[m.group(1)] = {"Name": m.group(2), "Pad": int(m.group(6)), "Stations": re.findall(r'"([^"]*)"', m.group(7)),
                           "Legendary": m.group(8), "Aura": m.group(9)}
    return out


CONFIG = building_config()

import sys
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "buildings"))
import importlib, heights as HEIGHTS
importlib.reload(HEIGHTS)
PADS, PAD_OF, TIER_HEIGHTS = HEIGHTS.from_config(REPO)


# ---------- growing a tier to its height (docs: "Height grows fast with each tier") ----------

def mesh_points(objs):
    return {o.name: [tuple(o.matrix_world @ v.co) for v in o.data.vertices] for o in objs if o.type == "MESH"}


def grow_tier(bid, t, station, others, atts, standins=(), module=None, b=None):
    """Grows tier t of a building to its height: everything above its base scales uniformly about the base's
    top centre (the base keeps its pad size), capped by the room on the plot (heights.py). station: the
    station's mesh objects; others: its upgrade sets' mesh objects; standins: the render-only FX and aura
    stand-ins (they grow too but don't use up room: they're particles in game); atts: its attachment frames
    (changed in place). Returns the growth record for the manifest."""
    meshes = mesh_points(station)
    base_top, (cx, cy), base = HEIGHTS.split_base(meshes)
    top = max(v[2] for vs in meshes.values() for v in vs)
    slack = base_top + HEIGHTS.BASE_SLACK
    grows = [o for o in station if o.name not in base]
    for o in others:
        vs = [o.matrix_world @ v.co for v in o.data.vertices]
        if vs and max(v.z for v in vs) > slack:
            grows.append(o)
    outline = HEIGHTS.hull([(p.x, p.y) for o in grows for p in (o.matrix_world @ v.co for v in o.data.vertices)])
    for o in standins:
        vs = [o.matrix_world @ v.co for v in o.data.vertices]
        if vs and max(v.z for v in vs) > slack:
            grows.append(o)
    index = PAD_OF[bid]
    target = TIER_HEIGHTS[index][t - 1]
    scale, reached = HEIGHTS.best_scale(PADS[index], HEIGHTS.neighbours(PADS, index), base_top, top, target, outline, (cx, cy))
    # a building whose tiers keep an approved growth (module GROW_SCALE: {tier: scale}) after a piece that set its top
    # was moved out of the tier (the crane's boom, added after growth by AFTER_GROW): the same scale, the tier's height
    fixed = (module or {}).get("GROW_SCALE", {}).get(t)
    if fixed:
        scale, reached = fixed, target
    # no room to grow all the way: a building with a PEDESTAL stands its grown character on a tall, narrow
    # pedestal instead (the character keeps its approved shape; the pedestal makes up the height)
    lift = target - reached if module and "PEDESTAL" in module and b is not None and reached < target - 0.3 else 0.0
    m = growth_matrix(scale, (cx, cy), base_top, lift)
    # upgrade pieces standing on the floor (lamps, glowing rocks; a glow mesh goes with its solid one) aren't lifted;
    # on a pedestal building they grow where they stand, so they stay on the plinth at their attachment points
    def family(o):
        return o.name[:-4] if o.name.endswith("Glow") else o.name

    family_points = {}
    for o in others:
        family_points.setdefault(family(o), []).extend(o.matrix_world @ v.co for v in o.data.vertices)
    feet = {}
    for key, vs in family_points.items():
        feet[key] = Vector(((min(v.x for v in vs) + max(v.x for v in vs)) / 2, (min(v.y for v in vs) + max(v.y for v in vs)) / 2, min(v.z for v in vs)))
    on_floor = {o for o in others if o in grows and feet[family(o)].z < base_top + 0.15}
    m_floor = growth_matrix(scale, (cx, cy), base_top)
    for o in grows:
        mo = m
        if o in on_floor:
            mo = m_floor
            if lift:
                foot = feet[family(o)]
                mo = Matrix.Translation(foot) @ Matrix.Diagonal((scale, scale, scale, 1.0)) @ Matrix.Translation(-foot)
        o.data.transform(o.matrix_world.inverted() @ mo @ o.matrix_world)
        o.data.update()
    for name, frame_ in list(atts.items()):
        if frame_.to_translation().z > slack:
            moved = frame_.copy()
            moved.translation = m @ frame_.to_translation()
            atts[name] = moved
    if lift:
        raise_on_pedestal(module, t, b, [o for o in grows if o not in standins and o not in on_floor], base_top, lift, m)
        reached += lift
    print("%s T%d grows x%.2f: top %.1f -> %.1f (target %d)%s%s" % (bid, t, scale, top, reached, target,
          "  on a %.1f-stud pedestal" % lift if lift else "", "  SHORT: no room" if reached < target - 0.3 else ""))
    return {"scale": round(scale, 4), "baseTop": round(base_top, 3), "centre": [round(cx, 3), round(cy, 3)], "top": round(reached, 2),
            "target": target, "short": reached < target - 0.3, "lift": round(lift, 3),
            "base": sorted(n.replace("%sT%d" % (bid, t), "") for n in base)}


def growth_matrix(scale, centre, base_top, lift=0.0):
    """Scales about the base's top centre, then lifts by `lift` (the pedestal's height)."""
    c = Vector((centre[0], centre[1], base_top))
    return Matrix.Translation((0, 0, lift)) @ Matrix.Translation(c) @ Matrix.Diagonal((scale, scale, scale, 1.0)) @ Matrix.Translation(-c)


def floor_outline(objs, z0, z1):
    """The convex outline (x, y) of every vertex of objs between heights z0 and z1: what stands on a deck at z0."""
    pts = [(p.x, p.y) for o in objs for p in (o.matrix_world @ v.co for v in o.data.vertices) if z0 <= p.z <= z1]
    return HEIGHTS.hull(pts)


def prism(outline, z0, z1, inset=0.0, min_edge=0.9):
    """A bmesh: a convex outline (x, y) extruded from z0 to z1, pulled in toward its middle by inset (a deck)."""
    kept = [outline[0]]
    for p in outline[1:]:  # (a coarser outline: fewer triangles)
        if math.hypot(p[0] - kept[-1][0], p[1] - kept[-1][1]) >= min_edge:
            kept.append(p)
    outline = kept
    cx = sum(p[0] for p in outline) / len(outline)
    cy = sum(p[1] for p in outline) / len(outline)
    pts = []
    for x, y in outline:
        d = Vector((x - cx, y - cy))
        k = max(0.0, d.length - inset) / d.length if d.length > 1e-6 else 0.0
        pts.append((cx + d.x * k, cy + d.y * k))
    bm = bmesh.new()
    bottom = [bm.verts.new((x, y, z0)) for x, y in pts]
    top = [bm.verts.new((x, y, z1)) for x, y in pts]
    bm.faces.new(top)
    bm.faces.new(list(reversed(bottom)))
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    return bm


def grown_part(info, role):
    """The lifted mesh of one role (e.g. "Head") in a pedestal's info."""
    return next(o for o in info["grown"] if o.name.endswith(role) and not o.name.endswith("Glow"))


def points_of(obj):
    return [obj.matrix_world @ v.co for v in obj.data.vertices]


def raise_on_pedestal(module, t, b, grown, base_top, lift, m):
    """Adds the building's pedestal (module PEDESTAL(t, b, info)) to Builder b and finishes it into b.made.
    info: bottom (the base top), top (where the lifted character's floor now is), matrix (the growth: a point
    of the tier as modelled -> where it stands now) and grown (the lifted meshes, station and upgrades)."""
    module["PEDESTAL"](t, b, {"bottom": base_top, "top": base_top + lift, "lift": lift, "matrix": m, "grown": grown})
    b.finish()


# ---------- organic vs hard surfaces ----------

_part_init, _part_take, _part_finish = Part.__init__, Part.take, Part.finish


def _init(self, name, glow=False):
    _part_init(self, name, glow)
    self.organic = set()


def _take(self, piece, swatch, matrix=Matrix(), bevel=0.0, organic=False):
    before = len(self.bm.verts)
    _part_take(self, piece, swatch, matrix, bevel)
    if organic:
        self.organic.update(range(before, len(self.bm.verts)))


def _add(self, pieces, matrix=Matrix(), organic=False):
    for bm, swatch, bevel, glow in pieces:
        if glow and not self.glow:
            raise ValueError("glow piece added to a non-glow part %s: use split()" % self.name)
        self.take(bm, swatch, matrix, bevel, organic)


def _finish(self, coll, materials):
    total = len(self.bm.verts)
    organic = set(self.organic)
    obj = _part_finish(self, coll, materials)
    if organic:
        hard = [i for i in range(total) if i not in organic]
        group = obj.vertex_groups.new(name="Hard")
        if hard:
            group.add(hard, 1.0, "REPLACE")
        mod = obj.modifiers.get("WeightedNormal")
        if mod:
            mod.vertex_group = "Hard"  # organic vertices keep plain smooth normals
    return obj


Part.__init__, Part.take, Part.add, Part.finish = _init, _take, _add, _finish
_builder_add = Builder.add


def _builder_add_organic(self, role, pieces, matrix=Matrix(), organic=False):
    solid, glow = split(pieces)
    for group, is_glow in ((solid, False), (glow, True)):
        if group:
            key = self.name + role + ("Glow" if is_glow else "")
            self.parts.setdefault(key, Part(key, is_glow)).add(group, matrix, organic)


Builder.add = _builder_add_organic


# ---------- shared upgrade pieces in each tier's look ----------

def tier_lamp(t, glow_swatch=None):
    """The 2nd upgrade's light in tier t's look: a lantern, a brass warning lamp, a glowing gem in a
    setting, a floating gem in a rune ring, an aurora beacon in gold."""
    if t == 1:
        return lantern_v3("LampYellow", "Iron")
    if t == 2:
        return warning_lamp(0.32, glow_swatch or "Amber", "Brass", "Iron")
    if t == 3:
        return gem_setting(0.22, glow_swatch or "AuroraCyan", "SteelLight", 6)
    if t == 4:
        pieces = cut_gem(0.26, glow_swatch or "MagicPink")
        for bm, *_ in pieces:
            bm.transform(M((0, 0, 0.45)))
        pieces += trim_ring(0.4, 0.45, "RuneViolet", True, minor=0.04, segments=16)
        return pieces
    return warning_lamp(0.4, glow_swatch or "AuroraGreen", "Gold", "Gunmetal")


def tier_puff(t, radius=0.35):
    """A steam or sparkle puff stand-in (particles in game) for renders."""
    pieces = []
    swatch = {1: "StoneLight", 2: "SnowWhite", 3: "FrostLight", 4: "MagicPink", 5: "Gold"}[t]
    for dx, dz, r in ((0.0, 0.4, 0.3), (0.2, 0.95, 0.42), (-0.15, 1.6, 0.55)):
        puff = bmesh.new()
        blob(puff, (dx, 0, dz), (r * radius / 0.35,) * 3, 1)
        pieces.append((puff, swatch, 0.0, t >= 4))
    return pieces


def hit_standin(t, swatch=None):
    """The 4th upgrade's hit burst stand-in (particles in game): chips and sparks."""
    pieces = []
    chip = {1: "PineLight", 2: "IceBlue", 3: "IceBlue", 4: "RuneGlow", 5: "Gold"}[t]
    for k in range(7):
        a = k * 2.4
        c = bmesh.new()
        blob(c, (0.6 * math.cos(a), 0.6 * math.sin(a), 0.3 + 0.2 * k), (0.16, 0.12, 0.2), 1, rotation=(a, 0.5 * k, 0))
        pieces.append((c, chip, 0.0, False))
    for k in range(5):
        a = k * 1.2 + 0.4
        s = bmesh.new()
        cylinder(s, (0.35 * math.cos(a), 0.35 * math.sin(a), 0.2), 0.05, 0.6, 4, direction=(math.cos(a), math.sin(a), 1.3), top=0.0)
        pieces.append((s, swatch or ("CrystalCyan" if t >= 3 else "LampYellow"), 0.0, True))
    return pieces


def masterwork_extras(atts, b, fx):
    """Every Masterwork: the name plate, and a golden sparkle aura stand-in."""
    if "NamePlate" in atts:
        b.add("NamePlate", place(name_plate(2.6, 0.55, "PineLight", "Gold"), atts["NamePlate"]))
    sparkles = []
    centre = atts.get("Aura", Matrix()).to_translation()
    for k in range(10):
        a = k * 2.2
        s = bmesh.new()
        lathe(s, [(0, -0.2), (0.08, 0), (0, 0.2)], 4, M((centre.x + 3.2 * math.cos(a), centre.y + 3.2 * math.sin(a), 2.0 + 0.8 * (k % 5))))
        sparkles.append((faceted(s), "LampYellow", 0.0, True))
    fx.add("Sparkles", sparkles)


# ---------- building one station ----------

def counts(objs):
    return [(o.name, sum(len(p.vertices) - 2 for p in o.data.polygons)) for o in objs if o.type == "MESH"]


def footprint(objs):
    lo, hi = bounds_of(objs)
    return lo, hi


def dark_glow_material(bid, objs):
    """A dark tower's glow meshes (names ending "Glow") get a copy of the glow material on the tower's own palette,
    assets/textures/dark-palettes/<Id>.png (tools/make_dark_palettes.py: its accent), as build_templates.luau does in
    game. Nothing happens for a building without one."""
    path = os.path.join(REPO, "assets", "textures", "dark-palettes", bid + ".png")
    if not os.path.exists(path):
        return 0
    name = "DarkPalette_" + bid
    image = bpy.data.images.get(name)
    if image is None:
        image = bpy.data.images.load(path)
        image.name = name
    mat = bpy.data.materials.get("DarkGlow_" + bid)
    if mat is None:
        mat = palette_materials(bpy.data.images.get("BuildingPalette") or image)["BuildingPaletteGlow"].copy()
        mat.name = "DarkGlow_" + bid
        next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE").image = image
    done = 0
    for o in objs:
        if o.type == "MESH" and o.name.endswith("Glow"):
            o.data.materials.clear()
            o.data.materials.append(mat)
            done += 1
    return done


def build_building(module, bid):
    """Builds the five tiers, their upgrade sets and the Legendary aura stand-in into scene B_<Id>.
    Returns the manifest dict (also written to store-assets/buildings/<Id>/<Id>_manifest.json)."""
    global MATERIALS, SCENE_NAME
    SCENE_NAME = "B_" + bid
    scene = fresh_scene()
    palette_path = os.path.join(REPO, "assets", "textures", "BuildingPalette.png")
    image = bpy.data.images.get("BuildingPalette")
    if image is None:
        image = bpy.data.images.load(palette_path) if os.path.exists(palette_path) else write_palette(palette_path)
        image.name = "BuildingPalette"
    MATERIALS = palette_materials(image)
    pad = CONFIG[bid]["Pad"]
    manifest = {"id": bid, "name": CONFIG[bid]["Name"], "pad": pad, "tiers": []}
    tier_q = module.get("TIER_Q", {})
    fns = module["TIER_FNS"]
    for t, fn in enumerate(fns, start=1):
        theme = THEMES[t - 1]
        Q.update({"round": 1.0, "minor": 1.0, "corner": 2, "edge": 2, "bevel": 2, "tiny": 0.6})
        Q.update(tier_q.get(theme, {}))
        coll = coll_in(scene, "%s %s" % (bid, theme))
        b = Builder("%sT%d" % (bid, t), coll)
        atts = fn(b)
        b.finish()
        for name in STANDARD_ATTS:
            if name not in atts:
                print("WARNING %s tier %d has no %s attachment" % (bid, t, name))
        # the upgrade sets: one Builder per upgrade, in this tier's look
        ucoll = coll_in(scene, "%s %s Upgrades" % (bid, theme))
        fx = Builder("%sT%dFx" % (bid, t), ucoll)
        upgrades, ubs = [], {}
        for u in range(1, 6):
            ub = Builder("%sT%dU%d" % (bid, t, u), ucoll)
            module["UPGRADES"](u, t, atts, ub, fx)
            if u == 5 and t == 5:
                masterwork_extras(atts, ub, fx)
            ub.finish()
            upgrades.append({"upgrade": u, "meshes": counts(ub.made)})
            ub.root.parent = b.root
            ubs[u] = ub
        fx.finish()
        fx.root.parent = b.root
        for obj in fx.made:
            obj["fx"] = True
        if t == 5:  # the signature aura: its own group, shown in the line-up without the upgrade effects
            aura = Builder("%sT%dAura" % (bid, t), ucoll)
            module["AURA"](atts, aura)
            aura.finish()
            aura.root.parent = b.root
            for obj in aura.made:
                obj["aura"] = True
        others = [o for u in range(1, 6) for ur in [bpy.data.objects.get("%sT%dU%d" % (bid, t, u))] if ur for o in ur.children if o.type == "MESH"]
        standins = list(fx.made) + (list(aura.made) if t == 5 else [])
        growth = grow_tier(bid, t, list(b.made), others, atts, standins, module, b)
        # pieces added after growth at their real size (module AFTER_GROW(t, b, atts, ubs, fx, growth): the crane's long
        # boom, which reaches out over the plot to the ice, and what hangs from it)
        if "AFTER_GROW" in module:
            module["AFTER_GROW"](t, b, atts, ubs, fx, growth)
            b.finish()
            for u, ub in ubs.items():
                ub.finish()
                upgrades[u - 1]["meshes"] = counts(ub.made)
            fx.finish()
            for obj in fx.made:
                obj["fx"] = True
        attach(b, atts)
        bpy.context.view_layer.update()
        lo, hi = bounds_of(b.made)
        base_objs = [o for o in b.made if o.name.replace("%sT%d" % (bid, t), "") in growth["base"]]
        blo, bhi = bounds_of(base_objs)
        half = pad / 2 + 0.01
        # fits: the base on its pad, and everything above it in its room on the plot (but the roles in the module's
        # ROOM_SKIP, which reach out of it on purpose: the crane's boom and what hangs from it, never collidable)
        skip = set(module.get("ROOM_SKIP", ()))
        roomed = [o for o in b.made if o.name.replace("%sT%d" % (bid, t), "") not in skip]
        room = [HEIGHTS.to_plot(PADS[PAD_OF[bid]], p.x, p.y) for o in roomed for p in (o.matrix_world @ v.co for v in o.data.vertices)]
        fits = -half <= blo.x and bhi.x <= half and -half <= blo.y and bhi.y <= half and HEIGHTS.room_ok(PADS[PAD_OF[bid]], HEIGHTS.neighbours(PADS, PAD_OF[bid]), HEIGHTS.hull(room))
        manifest["tiers"].append({
            "tier": t, "theme": theme, "form": CONFIG[bid]["Stations"][t - 1],
            "meshes": counts(b.made), "upgrades": upgrades, "fx": counts(fx.made),
            "size": [round(hi.x - lo.x, 2), round(hi.y - lo.y, 2), round(hi.z - lo.z, 2)],
            "fitsPad": fits, "growth": growth, "attachments": {name: roblox_frame(m) for name, m in atts.items()},
        })
        total = sum(n for _, n in counts(b.made))
        biggest = max(counts(b.made), key=lambda m: m[1])
        print("%s T%d %-10s %3d meshes %6d tris (budget %d) largest %s %d  size %.1f x %.1f x %.1f  pad %d %s" % (
            bid, t, theme, len(b.made), total, BUDGET[theme], biggest[0], biggest[1], hi.x - lo.x, hi.y - lo.y, hi.z - lo.z, pad,
            "fits" if fits else "DOES NOT FIT"))
        for name, tris in counts(b.made) + [m for up in upgrades for m in up["meshes"]]:
            if tris > MESH_LIMIT:
                print("WARNING mesh over %d: %s %d" % (MESH_LIMIT, name, tris))
    # a dark tower's glow in its own accent, as in game (its tier-5 station, upgrade sets and stand-ins)
    dark_glow_material(bid, [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith(bid + "T5")])
    rig, avatar, _ = reference(coll_in(scene, "Reference"))
    REFERENCE[bid] = (rig, avatar)
    out = os.path.join(OUT_ROOT, bid)
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, bid + "_manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=1)
    return manifest


def roblox_frame(m):
    """An attachment as the game reads it: position and its +Z (out) and +Y axes, on Roblox's axes
    (Blender x, y, z -> Roblox -x, z, y), relative to the model's pivot (the pad centre on the ground)."""
    p, z, y = m.to_translation(), m.to_3x3().col[2], m.to_3x3().col[1]
    r = lambda v: [round(-v.x, 3), round(v.z, 3), round(v.y, 3)]
    return {"position": r(p), "out": r(z), "up": r(y)}


# ---------- renders ----------

REFERENCE = {}  # [building id] = (pet rig, avatar root), the objects this build made


def reference_of(bid):
    if bid in REFERENCE:
        return REFERENCE[bid]
    scene = bpy.data.scenes["B_" + bid]
    objs = list(scene.collection.all_objects)
    rig = next(o for o in objs if o.type == "ARMATURE")
    avatar = next(o for o in objs if o.name.startswith("AvatarStandIn") and o.parent is None)
    return rig, avatar


def roots_of(bid):
    return [bpy.data.objects["%sT%d" % (bid, t)] for t in range(1, 6)]


def show_tier(root, upgrades=False, fx=False, aura=False):
    for o in tree(root):
        is_upgrade = re.search(r"T\dU\d", o.name) is not None
        is_fx = "Fx" in o.name or o.get("fx")
        is_aura = o.get("aura") is not None or re.search(r"T\dAura$", o.name) is not None
        on = (not is_upgrade or upgrades) and (not is_fx or fx) and (not is_aura or aura)
        o.hide_render = not on
        o.hide_set(not on)


def render_lineup(bid, path, aura=True):
    scene = bpy.data.scenes["B_" + bid]
    if bpy.context.window:
        bpy.context.window.scene = scene
    cam = scene.camera if scene.camera and scene.camera.name.startswith("StyleCam") else stage(scene)
    roots = roots_of(bid)
    rig, avatar = reference_of(bid)
    x, gap, labels = 0.0, 2.2, []
    for t, root in enumerate(roots, start=1):
        show_tier(root, aura=(aura and t == 5))
        root.location = (0, 0, 0)
        root.rotation_euler = (0, 0, math.radians(-22))
        bpy.context.view_layer.update()
        lo, hi = bounds_of([o for o in tree(root) if o.type == "MESH" and not o.hide_render])
        root.location = (x - lo.x, 0, 0)
        labels.append(label(scene, THEMES[t - 1], (x + (hi.x - lo.x) / 2, -15.0, 0.95), 0.62))
        x += (hi.x - lo.x) + gap
    rig.location, avatar.location = (x + 0.8, 0, 0), (x + 4.4, 0, 0)
    labels.append(label(scene, "pet 3 studs", (x + 0.8, -15.0, 0.6), 0.45))
    labels.append(label(scene, "avatar 5.5 studs", (x + 4.4, -15.0, 0.6), 0.45))
    bpy.context.view_layer.update()
    vis = [o for r in roots for o in tree(r) if o.type == "MESH" and not o.hide_render]
    lo, hi = bounds_of(vis)
    width = x + 6.0
    height = hi.z
    ortho(cam, (width / 2 - 0.8, 0, height * 0.42 + 0.6), 14, max(width + 2.0, height * 2.75 + 2))
    shoot(scene, path, 3000, 1100)
    for lab in labels:
        bpy.data.objects.remove(lab, do_unlink=True)
    for root in roots:
        root.location, root.rotation_euler = (0, 0, 0), (0, 0, 0)
        show_tier(root, upgrades=True, fx=True, aura=True)


def render_masterwork(bid, path, eye=(0.78, -1.0, 0.5), lens=50):
    """The Legendary tier with every upgrade (the Masterwork), three-quarter, with the pet and avatar."""
    scene = bpy.data.scenes["B_" + bid]
    cam = scene.camera
    roots = roots_of(bid)
    for root in roots:
        visible(tree(root), False)
    root = roots[4]
    visible(tree(root), True)
    show_tier(root, upgrades=True, fx=True, aura=True)
    root.location, root.rotation_euler = (0, 0, 0), (0, 0, 0)
    bpy.context.view_layer.update()
    lo, hi = bounds_of([o for o in tree(root) if o.type == "MESH" and not o.hide_render])
    rig, avatar = reference_of(bid)
    rig.location, avatar.location = (hi.x + 1.8, -0.5, 0), (hi.x + 4.4, 0.5, 0)
    hi = Vector((hi.x + 5.8, hi.y, max(hi.z, 5.5)))
    centre = (lo + hi) / 2
    size = max(hi.x - lo.x, hi.z - lo.z, hi.y - lo.y)
    persp(cam, centre + Vector((0.4, 0, -0.6)), centre + Vector(eye).normalized() * size * 2.25, lens)
    shoot(scene, path, 1800, 1400)
    for r in roots:
        visible(tree(r), True)


# ---------- export ----------

def export_building(bid, tiers=(1, 2, 3, 4, 5)):
    """FBX per tier (the station) and per tier's upgrade sets, ready for tools/upload_models.py. Exported at
    a quarter scale (EXPORT_SCALE), so Studio's import arrives at 25x, not 100x: a grown tier's meshes can be
    over 20 studs, and Roblox caps a part at 2048 studs on each axis. tiers: only these (run.py's export5 step
    exports the Legendary alone, so unchanged tiers aren't uploaded again)."""
    global EXPORT_SCALE
    EXPORT_SCALE = 0.25
    out = os.path.join(OUT_ROOT, bid, "fbx")
    for t in tiers:
        too_long = [o.name for o in bpy.data.objects["%sT%d" % (bid, t)].children if o.type == "MESH" and max(o.dimensions) * EXPORT_SCALE * 100 > 2048 * 0.98]
        if too_long:
            raise ValueError("over Roblox's 2048-stud part limit at the x25 import: %s" % too_long)
        root = bpy.data.objects["%sT%d" % (bid, t)]
        station = [o for o in root.children if o.type == "MESH"]
        ups = [o for u in range(1, 6) for ur in [bpy.data.objects.get("%sT%dU%d" % (bid, t, u))] if ur for o in ur.children if o.type == "MESH"]
        for objs, path in ((station, os.path.join(out, "%s_T%d.fbx" % (bid, t))), (ups, os.path.join(out, "%s_T%d_Upgrades.fbx" % (bid, t)))):
            if objs:
                visible(objs, True)
                export_fbx(objs, path)
