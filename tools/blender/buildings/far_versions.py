"""far_versions.py - the far (low-detail) versions of the Legendary stations, for busy servers on phones.

    blender -b --factory-startup --python tools/blender/buildings/far_versions.py -- [BuildingId ...] [--tier 5] [--flat]

For each building it imports the station exactly as uploaded (store-assets/buildings/<Id>/fbx/<Id>_T<tier>.fbx), joins
its meshes into two (<Id>T<tier>Far: the body; <Id>T<tier>FarGlow: the "...Glow" meshes, Neon in game), decimates them
(about FAR_TRIANGLES for the body, GLOW_RATIO of the glow) and exports <Id>_T<tier>_Far.fbx in the same space and scale
as the station (so Studio's import lines it up with the station with the same x25 factor). Two draw calls and a few
thousand triangles instead of 20-40 meshes and 22-28k triangles. It also renders the full station beside its far
version, textured with the palette, at a size like the plaza's view (store-assets/buildings/<Id>/<Id>_T<tier>_Far.png),
and prints the triangle counts (FAR_RESULT lines).

In game: tools/upload_models.py (group 921449746), python tools/write_asset_ids.py (BuildingConfig.ModelIds[...].Far),
tools/studio/build_templates.luau (ServerStorage.BuildingTemplates.<Id>.T<tier>Far), save the place. BuildingEffects
shows it in place of another plot's station beyond EffectsConfig.Rules.FarDistance.
"""
import bpy, os, sys, math
from mathutils import Vector

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
OUT_ROOT = os.path.join(REPO, "store-assets", "buildings")
PALETTE = os.path.join(REPO, "assets", "textures", "BuildingPalette.png")
BUILDINGS = ["IcePickPost", "HeatLamp", "ChiselMill", "IceDrill", "WreckingCrane", "FlamethrowerTurret", "LavaPump", "SunMirrorTower"]
FAR_TRIANGLES = 3200  # the body's target
GLOW_RATIO = 0.4  # glow meshes are small: keep more of them (their silhouette is what shows at night)
MIN_GLOW = 120
MAX_GLOW = 1500  # (a dark tower glows a lot: its far version keeps at most this much glow)

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
TIER = 5
if "--tier" in argv:
    TIER = int(argv[argv.index("--tier") + 1])
    del argv[argv.index("--tier"):argv.index("--tier") + 2]
FLAT = "--flat" in argv  # flat shading on the far meshes (the faceted dark towers: smooth normals after decimating look paler)
if FLAT:
    argv.remove("--flat")
IDS = argv or BUILDINGS


def triangles(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_fbx(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path, axis_forward="-Z", axis_up="Y")
    return [o for o in bpy.data.objects if o not in before]


def bounds(objects):
    lo = Vector((math.inf,) * 3)
    hi = Vector((-math.inf,) * 3)
    for o in objects:
        for corner in o.bound_box:
            w = o.matrix_world @ Vector(corner)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    return lo, hi


def palette_material():
    material = bpy.data.materials.get("FarPalette") or bpy.data.materials.new("FarPalette")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    image = next((n for n in nodes if n.type == "TEX_IMAGE"), None) or nodes.new("ShaderNodeTexImage")
    image.image = bpy.data.images.load(PALETTE, check_existing=True)
    image.interpolation = "Closest"
    material.node_tree.links.new(image.outputs["Color"], bsdf.inputs["Base Color"])
    return material


def join(objects, name):
    """One mesh from these, transforms applied, one material (the palette), named `name` (object and data)."""
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    joined.name = name
    joined.data.name = name
    joined.data.materials.clear()
    joined.data.materials.append(palette_material())
    return joined


def decimate(obj, ratio):
    if ratio >= 1:
        return
    modifier = obj.modifiers.new("Decimate", "DECIMATE")
    modifier.decimate_type = "COLLAPSE"
    modifier.ratio = ratio
    modifier.use_collapse_triangulate = True
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def shade_flat(obj):
    """Every face flat-shaded, any custom normals dropped (what the faceted stations look like)."""
    for poly in obj.data.polygons:
        poly.use_smooth = False
    if obj.data.has_custom_normals:
        bpy.context.view_layer.objects.active = obj
        bpy.ops.mesh.customdata_custom_splitnormals_clear()


def export(objects, path):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    # (the same space and scale as the uploaded station: imported and exported with the same axes and units)
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, use_mesh_modifiers=True,
                             apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", global_scale=1.0,
                             axis_forward="-Z", axis_up="Y", add_leaf_bones=False, bake_anim=False)


def render_pair(full, far, path):
    """The full station (left) beside its far version (right), textured, small: about how big it is from the plaza."""
    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_WORKBENCH"
    except TypeError:
        scene.render.engine = "BLENDER_WORKBENCH_NEXT"
    shading = scene.display.shading
    shading.light = "STUDIO"
    shading.color_type = "TEXTURE"
    material = palette_material()
    for o in full:
        o.data.materials.clear()
        o.data.materials.append(material)
    bpy.context.view_layer.update()
    lo, hi = bounds(full)
    width = hi.x - lo.x
    far_lo, _ = bounds(far)
    for o in far:
        o.matrix_world.translation.x += (hi.x - far_lo.x) + width * 0.25
    bpy.context.view_layer.update()
    lo2, hi2 = bounds(full + far)
    centre = (lo2 + hi2) / 2
    size = max(hi2.x - lo2.x, hi2.z - lo2.z)
    camera_data = bpy.data.cameras.new("FarCamera")
    camera_data.type = "ORTHO"
    w, h = 520, 300
    span_x, span_z = hi2.x - lo2.x, hi2.z - lo2.z
    camera_data.ortho_scale = max(span_x, span_z * w / h) * 1.12
    camera = bpy.data.objects.new("FarCamera", camera_data)
    scene.collection.objects.link(camera)
    direction = Vector((0.3, -1.0, 0.25)).normalized()
    camera.location = centre + direction * size * 3
    camera.rotation_euler = (centre - camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = camera
    scene.render.resolution_x, scene.render.resolution_y = w, h
    camera_data.sensor_fit = "HORIZONTAL"
    world = bpy.data.worlds.get("FarSky") or bpy.data.worlds.new("FarSky")
    world.use_nodes = True
    next(n for n in world.node_tree.nodes if n.type == "BACKGROUND").inputs["Color"].default_value = (0.55, 0.68, 0.82, 1)
    scene.world = world
    shading.background_type = "WORLD"
    camera_data.clip_end = size * 10
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


for bid in IDS:
    clear()
    source = os.path.join(OUT_ROOT, bid, "fbx", "%s_T%d.fbx" % (bid, TIER))
    meshes = [o for o in import_fbx(source) if o.type == "MESH"]
    full_triangles = sum(triangles(o) for o in meshes)
    full_lo, full_hi = bounds(meshes)
    # copies to join (the originals stay for the side-by-side render)
    body, glow = [], []
    for o in meshes:
        copy = o.copy()
        copy.data = o.data.copy()
        bpy.context.scene.collection.objects.link(copy)
        (glow if o.name.split(".")[0].endswith("Glow") else body).append(copy)
    far = []
    body_obj = join(body, "%sT%dFar" % (bid, TIER))
    decimate(body_obj, FAR_TRIANGLES / max(triangles(body_obj), 1))
    if FLAT:
        shade_flat(body_obj)
    far.append(body_obj)
    if glow:
        glow_obj = join(glow, "%sT%dFarGlow" % (bid, TIER))
        glow_tris = triangles(glow_obj)
        decimate(glow_obj, min(max(GLOW_RATIO, MIN_GLOW / max(glow_tris, 1)), MAX_GLOW / max(glow_tris, 1)))
        far.append(glow_obj)
    out = os.path.join(OUT_ROOT, bid, "fbx", "%s_T%d_Far.fbx" % (bid, TIER))
    export(far, out)
    far_lo, far_hi = bounds(far)
    counts = {o.name: triangles(o) for o in far}
    # check the round trip: the exported far version, imported again, sits where the station does
    clear()
    check = [o for o in import_fbx(source) if o.type == "MESH"]
    src_lo, src_hi = bounds(check)
    again = [o for o in import_fbx(out) if o.type == "MESH"]
    again_lo, again_hi = bounds(again)
    drift = max((src_lo - again_lo).length, (src_hi - again_hi).length)
    render_pair(check, again, os.path.join(OUT_ROOT, bid, "%s_T%d_Far.png" % (bid, TIER)))
    print("FAR_RESULT %s T%d full %d tris in %d meshes -> far %s (total %d); bounds drift %.3f" % (
        bid, TIER, full_triangles, len(meshes), counts, sum(counts.values()), drift))
