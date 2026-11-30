"""mythiclib.py - the Legendary and Mythic pets: big, detailed stud-voxel creatures (the lihfolk-stud-voxel skill's
brick style, sized for pets), each exported as one light model.

Loaded by tools/pets/build_mythic.py inside headless Blender, then the creature file (tools/pets/mythic/<Id>.py)
runs against it. A creature is sculpted on a brick grid with signed-distance shapes (ellipsoids, capsule chains,
boxes, smooth unions), painted brick by brick (plates in several tones, seams, top light, highlights, glow) and
every brick belongs to one moving part (a "bone": body, head, wingL, tail2, ...).

Design coordinates: bricks, x right, y up, z back (the creature faces -z). Shapes built with mirror=True use |x|,
so they appear on both sides.

The export (one FBX, uploaded as group 921449746):
  <bone>            the part's bricks, vertex coloured, UVs for the stud overlay (one stud per 2 x 2 bricks, the
                    game's StudOverlay.png as a SurfaceAppearance)
  <bone>__Gold      the same shape in greys (the brick's brightness): the Golden look tints it gold, the
                    silhouette inside the ice tints it dark
  <bone>__Glow_<k>  the part's glowing bricks of glow colour k (Neon in game, no studs)
Faces between bricks of the same part are dropped and the rest merged into rectangles of one colour (greedy), so
a detailed creature stays a few thousand triangles. Faces between two parts are kept, so a moving joint shows no
hole.
Also written to store-assets/creatures/<Id>/: <Id>_manifest.json (the parts' joints in Roblox studs, sizes,
triangles, glow colours), <Id>.blend (the icon renderer's shape: a mesh <Id>, an armature <Id>Rig, actions
<Id>_Idle/_Hop/_Cheer) and renders (render/, sheet.png).
"""
import bpy, math, os, json
import numpy as np
from mathutils import Vector

REPO = os.environ.get("RPFI_REPO") or os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
STUD_PNG = os.path.join(REPO, "assets", "textures", "StudOverlay.png")
STUD_UV = 16.0  # bricks per UV unit: the overlay holds 8 x 8 studs, so one stud covers 2 x 2 bricks


def hx(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)


def lin(c):
    c = np.clip(c, 0, 1)
    return np.where(c > .04045, ((c + .055) / 1.055) ** 2.4, c / 12.92)


def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


class Creature:
    def __init__(self, cid, lo, hi, palette, glow, seed=7, res=1.0):
        """lo, hi: the grid's corners in design units (keep one empty brick all round). palette: hex tones every
        solid brick snaps to (so neighbouring bricks merge). glow: { key: hex } glow colours. res: a brick's size in
        design units (above 1: coarser bricks, fewer triangles, the same design)."""
        self.id = cid
        # the far version (MYTHIC_LOD=1): the same design on bricks MYTHIC_RES_MUL times bigger, a fraction of the
        # triangles, for other players' big pets far away
        self.lod = os.environ.get("MYTHIC_LOD") == "1"
        self.res = float(res) * (float(os.environ.get("MYTHIC_RES_MUL", "1")) if self.lod else 1.0)
        self.lo = np.array(lo, float)
        n = np.ceil((np.array(hi, float) - self.lo) / self.res).astype(int)
        self.n = tuple(int(v) for v in n)
        self.cx = [self.lo[k] + (.5 + np.arange(n[k])) * self.res for k in range(3)]
        self.X, self.Y, self.Z = np.meshgrid(*[c.astype(np.float32) for c in self.cx], indexing="ij")
        self.AX = np.abs(self.X)
        self.col = np.zeros(self.n + (3,), np.float32)
        self.kind = np.zeros(self.n, np.int16)       # 0 empty, 1 solid, 2+ glow (2 + index in glow keys)
        self.bone = np.zeros(self.n, np.int16)
        self.pid = np.zeros(self.n, np.int32)        # plate ids: seams darken where two plates meet
        self.lvl = np.zeros(self.n, np.float32)      # plate height: the lower plate's edge gets the seam
        self.keep = np.zeros(self.n, bool)           # no top-light shading (glow-lit faces, bellies)
        self.palette = [hx(h) for h in palette]
        self.glow_keys = list(glow)
        self.glow_rgb = {k: hx(v) for k, v in glow.items()}
        self.bones = []                               # (name, parent, head xyz in bricks)
        self.rng = np.random.RandomState(seed)
        self._pid = 10

    # ---- parts ----
    def bone_(self, name, parent, head):
        self.bones.append((name, parent, tuple(float(v) for v in head)))
        return len(self.bones) - 1

    def b(self, name):
        return next(i for i, bn in enumerate(self.bones) if bn[0] == name)

    def newpid(self):
        self._pid += 1
        return self._pid

    # ---- painting ----
    def put(self, m, rgb, bone, p=0, l=0.0, keep=False):
        """Solid bricks: rgb is one colour, or an array of colours for the masked bricks."""
        bi = self.b(bone) if isinstance(bone, str) else bone
        self.col[m] = rgb
        self.kind[m] = 1
        self.bone[m] = bi
        self.pid[m] = p
        self.lvl[m] = l
        self.keep[m] = keep
        return m

    def paint(self, m, rgb, p=None, l=None, keep=None):
        """Recolours solid bricks already there (markings, plates, highlights); their part stays."""
        m = m & (self.kind == 1)
        self.col[m] = rgb
        if p is not None:
            self.pid[m] = p
        if l is not None:
            self.lvl[m] = l
        if keep is not None:
            self.keep[m] = keep
        return m

    def glow(self, m, key, bone=None):
        """Glowing bricks; bone None keeps each brick's part (glow painted onto a surface)."""
        if bone is None:
            m = m & (self.kind > 0)
        else:
            self.bone[m] = self.b(bone) if isinstance(bone, str) else bone
        self.kind[m] = 2 + self.glow_keys.index(key)
        self.col[m] = self.glow_rgb[key]
        self.keep[m] = True
        return m

    def cut(self, m):
        self.kind[m] = 0

    def put2(self, m, rgb, boneL, boneR, **kw):
        """A mirrored shape split onto two parts: +x bricks to boneL, the rest to boneR."""
        self.put(m & (self.X > 0), rgb, boneL, **kw)
        self.put(m & (self.X <= 0), rgb, boneR, **kw)
        return m

    def glow2(self, m, key, boneL, boneR):
        self.glow(m & (self.X > 0), key, boneL)
        self.glow(m & (self.X <= 0), key, boneR)

    def shell(self, depth=2, mask=None):
        """Solid bricks within `depth` bricks of the surface (an empty neighbour)."""
        solid = self.kind > 0 if mask is None else mask
        inner = solid.copy()
        for _ in range(depth):
            e = inner.copy()
            for ax in range(3):
                for s in (1, -1):
                    e &= np.roll(inner, s, axis=ax)
            inner = e
        return solid & ~inner

    def surface(self):
        """Solid bricks with an empty neighbour (what shows)."""
        return self.shell(1)

    def crystal_tones(self, m, base, tip, tones):
        """Colours a crystal by its faces: the four sides in tones[0..3] (light from the top-left), the tip tones[4]."""
        a = np.array(base, float)
        b = np.array(tip, float)
        ax = (b - a) / np.linalg.norm(b - a)
        P = np.stack([self.AX - a[0] if True else self.X, self.Y - a[1], self.Z - a[2]], -1)
        t = (P @ ax) / np.linalg.norm(b - a)
        up = np.array((0, 1.0, 0)) if abs(ax[1]) < .9 else np.array((1.0, 0, 0))
        u = np.cross(ax, up)
        u /= np.linalg.norm(u)
        v = np.cross(ax, u)
        pu, pv = P @ u, P @ v
        side = np.where(np.abs(pu) > np.abs(pv), np.where(pu > 0, 0, 1), np.where(pv > 0, 2, 3))
        cols = np.array(tones)[np.where(t > .72, 4, side)]
        mm = m & (self.kind == 1)
        self.col[mm] = cols[mm]
        self.pid[mm] = self.newpid()
        self.lvl[mm] = 3
        self.keep[mm] = True

    # ---- shapes (signed distance, bricks; mirror = both sides via |x|) ----
    def _x(self, mirror):
        return self.AX if mirror else self.X

    def ell(self, c, r, mirror=True):
        X = self._x(mirror)
        px, py, pz = (X - c[0]) / r[0], (self.Y - c[1]) / r[1], (self.Z - c[2]) / r[2]
        k0 = np.sqrt(px * px + py * py + pz * pz)
        k1 = np.sqrt((px / r[0]) ** 2 + (py / r[1]) ** 2 + (pz / r[2]) ** 2) + 1e-9
        return k0 * (k0 - 1) / k1

    def cap(self, a, b, ra, rb, mirror=True):
        X = self._x(mirror)
        a = np.array(a, float)
        b = np.array(b, float)
        ab = b - a
        t = np.clip(((X - a[0]) * ab[0] + (self.Y - a[1]) * ab[1] + (self.Z - a[2]) * ab[2]) / max(ab.dot(ab), 1e-9), 0, 1)
        d = np.sqrt((X - a[0] - ab[0] * t) ** 2 + (self.Y - a[1] - ab[1] * t) ** 2 + (self.Z - a[2] - ab[2] * t) ** 2)
        return d - (ra + (rb - ra) * t)

    def chain_d(self, pts, radii, mirror=True):
        d = np.full(self.n, 1e9, np.float32)
        for i in range(len(pts) - 1):
            d = np.minimum(d, self.cap(pts[i], pts[i + 1], radii[i], radii[i + 1], mirror))
        return d

    def chain(self, pts, radii, mirror=True):
        return self.chain_d(pts, radii, mirror) <= 0

    def box(self, x0, x1, y0, y1, z0, z1, mirror=True):
        X = self._x(mirror)
        return (X > x0) & (X < x1) & (self.Y > y0) & (self.Y < y1) & (self.Z > z0) & (self.Z < z1)

    def tri(self, A, Bp, C, thick=1.3, scallop=0.0, mirror=True):
        """A thin slab filling the triangle A, B, C (a wing membrane). scallop > 0 curves the edge B-C inward between
        B and C (finger tips joined by a scalloped trailing edge). Returns (mask, t, a): t = 0 at A to 1 at the edge,
        a = 0 at B to 1 at C."""
        X = self._x(mirror)
        if self.lod:
            thick = max(thick, self.res * 1.05)  # (coarse bricks: a thin slab must still be one brick thick)
        A = np.array(A, float)
        Bv = np.array(Bp, float)
        Cv = np.array(C, float)
        e1, e2 = Bv - A, Cv - A
        nr = np.cross(e1, e2)
        nr /= np.linalg.norm(nr)
        G = np.array([[e1 @ e1, e1 @ e2], [e1 @ e2, e2 @ e2]])
        Gi = np.linalg.inv(G)
        P = np.stack([X - A[0], self.Y - A[1], self.Z - A[2]], -1)
        dist = P @ nr
        b = np.stack([P @ e1, P @ e2], -1) @ Gi.T
        u, v = b[..., 0], b[..., 1]
        tt = u + v
        a = np.where(tt > 1e-6, v / np.maximum(tt, 1e-6), 0)
        lim = 1 - scallop * np.sin(np.pi * a) ** 2
        m = (np.abs(dist) < thick / 2) & (u >= -.02) & (v >= -.02) & (tt <= lim)
        return m, tt, a

    def spike(self, base, tip, r, mirror=True):
        """A cone from base (radius r) to a point at tip."""
        return self.cap(base, tip, r, 0.15, mirror) <= 0

    def facet(self, base, tip, r, sides=4, mirror=True):
        """A faceted crystal: a square-section pyramid prism (sides 4) from base to tip, radius r."""
        X = self._x(mirror)
        a = np.array(base, float)
        b = np.array(tip, float)
        ax = b - a
        L = np.linalg.norm(ax)
        ax /= L
        up = np.array((0, 1.0, 0)) if abs(ax[1]) < .9 else np.array((1.0, 0, 0))
        u = np.cross(ax, up)
        u /= np.linalg.norm(u)
        v = np.cross(ax, u)
        P = np.stack([X - a[0], self.Y - a[1], self.Z - a[2]], -1)
        t = P @ ax
        pu = np.abs(P @ u)
        pv = np.abs(P @ v)
        rr = r * np.clip(1 - np.maximum(t / L - .55, 0) / .45, 0, 1)  # straight for 55%, then a point
        return (t > 0) & (t < L) & (pu + pv < rr * 1.25) & (np.maximum(pu, pv) < rr)

    def plates(self, shell, tones, count=300, lift=0.0, spread=None):
        """Voronoi plates over a shell mask: each plate one of the tones (plates read as separate shaded blocks)."""
        idx = np.argwhere(shell)
        if not len(idx):
            return np.zeros(self.n, np.int32) - 1
        P = np.stack([self.cx[0][idx[:, 0]], self.cx[1][idx[:, 1]], self.cx[2][idx[:, 2]]], 1)
        lo, hi = P.min(0), P.max(0)
        seeds = self.rng.uniform(lo, hi, (count, 3))
        near = np.zeros(len(P), np.int32)
        for s in range(0, len(P), 20000):
            q = P[s:s + 20000]
            near[s:s + 20000] = np.argmin(((q[:, None, :] - seeds[None]) ** 2).sum(-1), 1)
        cell = np.full(self.n, -1, np.int32)
        cell[tuple(idx.T)] = near
        tone = self.rng.randint(0, len(tones), count)
        ids = np.array([self.newpid() for _ in range(count)])
        up = self.rng.rand(count) < .45
        m = shell
        self.col[m] = np.array(tones)[tone[cell[m]]]
        self.pid[m] = ids[cell[m]]
        self.lvl[m] = up[cell[m]] * 1.0 + lift
        return cell

    # ---- finishing ----
    def finish(self, top_light=(.80, 1.12), seam=.62, highlight=None, under=None):
        """Seams where plates meet, light from above, then every solid brick snaps to the palette. highlight: a
        brighter top on every ledge (nothing above); under: a darker brick under every overhang (nothing below), so
        the shapes read with strong light and shadow."""
        solid = self.kind == 1
        dark = np.zeros(self.n, bool)
        for ax in range(3):
            for s in (1, -1):
                np_ = np.roll(self.pid, s, axis=ax)
                nl = np.roll(self.lvl, s, axis=ax)
                dark |= (self.pid > 0) & (np_ > 0) & (np_ != self.pid) & ((nl > self.lvl) | ((nl == self.lvl) & (np_ > self.pid)))
        self.col[dark & solid & ~self.keep] *= seam
        ys = self.Y[solid]
        y0, y1 = (ys.min(), ys.max()) if len(ys) else (0, 1)
        f = np.clip(top_light[0] + (top_light[1] - top_light[0]) * (self.Y - y0) / max(y1 - y0, 1), 0.5, 1.4)
        self.col *= np.where(self.keep, 1.0, f)[..., None]
        # brighter top faces where a brick has nothing above it (a highlight rim on every ledge)
        if highlight:
            above = np.roll(self.kind, -1, axis=1) == 0
            self.col[solid & above & ~self.keep] *= highlight
        if under:
            below = np.roll(self.kind, 1, axis=1) == 0
            self.col[solid & below & ~self.keep] *= under
        self.col = np.clip(self.col, 0, 1)
        pal = np.array(self.palette)
        cs = self.col[solid]
        d = ((cs[:, None, :] - pal[None]) ** 2).sum(-1)
        self.col[solid] = pal[np.argmin(d, 1)]
        self.pal_index = np.full(self.n, -1, np.int32)
        self.pal_index[solid] = np.argmin(d, 1)
        if os.environ.get("MYTHIC_FLAT") == "1":  # (a test: one colour, so the triangles are the shape's alone)
            self.pal_index[solid] = 0
        print("PALETTE %d tones, %d used; %d solid, %d glow bricks" % (len(pal), len(np.unique(np.argmin(d, 1))), solid.sum(), (self.kind >= 2).sum()))

    # ---- meshing ----
    def _faces(self, mask_fn, ids, bone_i):
        """Greedy rectangles of one id over the exposed faces of the bricks mask_fn selects."""
        quads = []  # (corners 4x3 in bricks, id, uv 4x2, normal axis/sign)
        kind, bone = self.kind, self.bone
        if getattr(self, "_near", None) is None:  # faces between two parts: only near the surface (a joint moving a
            self._near = self.shell(3)            # little shows them; deep inside an overlap they never show)
        for ax in range(3):
            u, v = (ax + 1) % 3, (ax + 2) % 3
            for s in (1, -1):
                nk = np.roll(kind, -s, axis=ax)
                nb = np.roll(bone, -s, axis=ax)
                exposed = mask_fn & ((nk == 0) | ((nb != bone_i) & self._near) | ((kind >= 2) & (nk != kind) & (nk >= 2)))
                for i in np.where(exposed.any(axis=tuple(k for k in range(3) if k != ax)))[0]:
                    sl = [slice(None)] * 3
                    sl[ax] = i
                    e = exposed[tuple(sl)]
                    g = np.where(e, ids[tuple(sl)], -1)
                    if ax == 1:          # the 2D slice's axes are (u, v) in index order (0, 2): put u first
                        g = g.T          # slice axes are (x, z); u = z, v = x
                    elif ax == 0:
                        pass             # slice axes (y, z) = (u, v)
                    else:
                        pass             # slice axes (x, y) = (u, v)
                    for (a0, b0, ha, wb, c) in greedy(g):
                        plane = self.lo[ax] + (i + (1 if s > 0 else 0)) * self.res
                        corners = []
                        for du, dv in ((0, 0), (1, 0), (1, 1), (0, 1)):
                            p = [0.0, 0.0, 0.0]
                            p[ax] = plane
                            p[u] = self.lo[u] + (a0 + du * ha) * self.res
                            p[v] = self.lo[v] + (b0 + dv * wb) * self.res
                            corners.append(p)
                        if s < 0:
                            corners = corners[::-1]
                        quads.append((np.array(corners), c, ax, u, v))
        return quads

    def bounds(self):
        idx = np.argwhere(self.kind > 0)
        mn = self.lo + idx.min(0) * self.res
        mx = self.lo + (idx.max(0) + 1) * self.res
        return mn, mx

    def export(self, target, out_dir, flying=False, render=True, size_axes=("y", "z")):
        """target: the pet's size in studs at rarity scale 1 (the game scales it): the biggest of its height and
        length (size_axes) is this many studs."""
        os.makedirs(out_dir, exist_ok=True)
        mn, mx = self.bounds()
        ext = mx - mn
        size_b = max(ext[{"x": 0, "y": 1, "z": 2}[a]] for a in size_axes)
        s = target / size_b
        ox, oy, oz = 0.0, mn[1], (mn[2] + mx[2]) / 2  # the root: centre of the footprint, at the lowest brick

        def to_blender(p):  # design bricks -> Blender studs (x, -?): Blender = (x, z, y): front -z -> -Y
            p = np.asarray(p, float)
            return np.stack([(p[..., 0] - ox) * s, (p[..., 2] - oz) * s, (p[..., 1] - oy) * s], -1)

        def to_roblox(p):  # what the FBX import gives: Roblox = (-Bx, Bz, By)
            b = to_blender(p)
            return [float(-b[0]), float(b[2]), float(b[1])]

        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        for m in list(bpy.data.meshes):
            bpy.data.meshes.remove(m)
        mat_brick, mat_gold, mat_glow = materials(self)
        if self.lod:
            return self._export_far(target, size_b, to_blender, to_roblox, mat_brick, out_dir)
        lum = lambda c: 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
        ids_solid = np.where(self.kind == 1, self.pal_index, -1)
        objs, parts, tris_n = [], [], 0
        for bi, (bname, parent, head) in enumerate(self.bones):
            mine = self.bone == bi
            solid = mine & (self.kind == 1)
            if solid.any():
                quads = self._faces(solid, ids_solid, bi)
            if solid.any() and quads:
                cols = [self.palette[q[1]] for q in quads]
                ob = make_mesh(bname, quads, cols, to_blender, mat_brick, res=self.res)
                greys = [np.full(3, np.clip(.32 + .85 * lum(c), 0, 1), np.float32) for c in cols]
                obg = make_mesh(bname + "__Gold", quads, greys, to_blender, mat_gold, res=self.res)
                objs += [ob, obg]
                tris_n += 2 * len(quads)
                parts.append(dict(name=bname, set="Normal", bone=bname, tris=2 * len(quads), centre=centre_of(ob)))
                parts.append(dict(name=bname + "__Gold", set="Gold", bone=bname, tris=2 * len(quads), centre=centre_of(obg)))
            for gi, key in enumerate(self.glow_keys):
                gm = mine & (self.kind == 2 + gi)
                if not gm.any():
                    continue
                ids = np.where(gm, 0, -1)
                quads = self._faces(gm, ids, bi)
                if not quads:  # (glow bricks buried inside the part: nothing shows)
                    continue
                ob = make_mesh("%s__Glow_%s" % (bname, key), quads, [np.ones(3, np.float32)] * len(quads), to_blender, mat_glow[key], uv=False)
                objs.append(ob)
                tris_n += 2 * len(quads)
                parts.append(dict(name=ob.name, set="Glow", bone=bname, glow=key, tris=2 * len(quads), centre=centre_of(ob)))
        manifest = dict(
            id=self.id, studsPerBrick=s, size=[float(v * s) for v in (ext[0], ext[1], ext[2])], target=target, flying=flying,
            trianglesNormal=int(sum(p["tris"] for p in parts if p["set"] != "Gold")),
            glow={k: "%02x%02x%02x" % tuple(int(round(c * 255)) for c in self.glow_rgb[k]) for k in self.glow_keys},
            bones=[dict(name=n, parent=p, head=to_roblox(h)) for n, p, h in self.bones],
            parts=parts,
            furGlow=float(getattr(self, "fur_glow", 0.0)),
        )
        for p in manifest["parts"]:
            p["centre"] = [float(-p["centre"][0]), float(p["centre"][2]), float(p["centre"][1])]  # Roblox
        # the FBX: every part, one file (1 Blender unit = 1 stud; Roblox imports it at 100x, the template script
        # scales it back)
        fbx_dir = os.path.join(out_dir, "fbx")
        os.makedirs(fbx_dir, exist_ok=True)
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.export_scene.fbx(filepath=os.path.join(fbx_dir, self.id + ".fbx"), use_selection=True, object_types={"MESH"},
                                 use_mesh_modifiers=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                                 axis_forward="-Z", axis_up="Y", add_leaf_bones=False, bake_anim=False, colors_type="SRGB")
        json.dump(manifest, open(os.path.join(out_dir, self.id + "_manifest.json"), "w"), indent=1)
        print("MYTHIC_EXPORT %s: %d parts, %d triangles (normal look), size %.2f x %.2f x %.2f studs" % (
            self.id, len(parts), manifest["trianglesNormal"], *manifest["size"]))
        icon_blend(self, objs, out_dir)
        if render:
            render_views(self, [o for o in objs if not o.name.endswith("__Gold")], out_dir)
        return manifest


def _export_far(self, target, size_b, to_blender, to_roblox, mat_brick, out_dir):
    """The far version: each part's solid and glowing bricks as one vertex-coloured mesh <part>__Far, no grey twin,
    no studs (they don't show from far away). <Id>_Far.fbx and <Id>_far.json (the meshes' centres)."""
    objs, parts = [], []
    ids = np.where(self.kind == 1, self.pal_index, -1)
    glow_ids = len(self.palette) + np.maximum(self.kind - 2, 0)
    ids = np.where(self.kind >= 2, glow_ids, ids)
    colours = list(self.palette) + [self.glow_rgb[k] for k in self.glow_keys]
    for bi, (bname, parent, head) in enumerate(self.bones):
        mine = (self.bone == bi) & (self.kind > 0)
        if not mine.any():
            continue
        quads = self._faces(mine, ids, bi)
        if not quads:
            continue
        ob = make_mesh(bname + "__Far", quads, [colours[q[1]] for q in quads], to_blender, mat_brick, uv=False, res=self.res)
        objs.append(ob)
        c = centre_of(ob)
        parts.append(dict(name=ob.name, bone=bname, tris=2 * len(quads), centre=[float(-c[0]), float(c[2]), float(c[1])]))
    fbx_dir = os.path.join(out_dir, "fbx")
    os.makedirs(fbx_dir, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=os.path.join(fbx_dir, self.id + "_Far.fbx"), use_selection=True, object_types={"MESH"},
                             use_mesh_modifiers=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             axis_forward="-Z", axis_up="Y", add_leaf_bones=False, bake_anim=False, colors_type="SRGB")
    far = dict(id=self.id, triangles=int(sum(p["tris"] for p in parts)), parts=parts)
    json.dump(far, open(os.path.join(out_dir, self.id + "_far.json"), "w"), indent=1)
    print("MYTHIC_EXPORT %s far: %d parts, %d triangles" % (self.id, len(parts), far["triangles"]))
    return far


Creature._export_far = _export_far


def greedy(g):
    """Rectangles of equal non-negative ids in a 2D int array: (row, col, rows, cols, id)."""
    H, W = g.shape
    used = np.zeros((H, W), bool)
    out = []
    for i in range(H):
        row = g[i]
        if (row < 0).all():
            continue
        j = 0
        while j < W:
            c = row[j]
            if c < 0 or used[i, j]:
                j += 1
                continue
            w = 1
            while j + w < W and row[j + w] == c and not used[i, j + w]:
                w += 1
            h = 1
            while i + h < H and (g[i + h, j:j + w] == c).all() and not used[i + h, j:j + w].any():
                h += 1
            used[i:i + h, j:j + w] = True
            out.append((i, j, h, w, int(c)))
            j += w
    return out


def make_mesh(name, quads, cols, to_blender, mat, uv=True, res=1.0):
    verts, faces, vcol, uvs = [], [], [], []
    for k, (corners, cid, ax, u, v) in enumerate(quads):
        bv = to_blender(corners)
        verts.extend(bv.tolist())
        faces.append((4 * k + 3, 4 * k + 2, 4 * k + 1, 4 * k))  # (the design -> Blender axis swap mirrors: flip)
        c = lin(cols[k])
        vcol.extend([(*c, 1.0)] * 4)
        if uv:
            uvs.extend([(p[u] / (STUD_UV * res), p[v] / (STUD_UV * res)) for p in corners])
        else:
            uvs.extend([(0.0, 0.0)] * 4)
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    ca.data.foreach_set("color", np.array(vcol, np.float32).ravel())
    me.color_attributes.active_color = ca
    me.color_attributes.render_color_index = 0
    ul = me.uv_layers.new(name="UVMap")
    li = np.zeros(len(me.loops), np.int64)
    me.loops.foreach_get("vertex_index", li)
    ul.data.foreach_set("uv", np.array(uvs, np.float32)[li].ravel())
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def centre_of(ob):
    vs = np.array([v.co[:] for v in ob.data.vertices])
    return [float(x) for x in (vs.min(0) + vs.max(0)) / 2]


def materials(cr):
    """Preview materials like the game's look: the vertex colour, the stud overlay laid over it by its alpha (the
    SurfaceAppearance Overlay mode); glow is emissive."""
    img = bpy.data.images.load(STUD_PNG, check_existing=True)
    img.colorspace_settings.name = "sRGB"

    def brick(name, glow_fur=0.0):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        bs = next(nd for nd in nt.nodes if nd.type == "BSDF_PRINCIPLED")
        at = nt.nodes.new("ShaderNodeAttribute")
        at.attribute_name = "Col"
        tx = nt.nodes.new("ShaderNodeTexImage")
        tx.image = img
        tx.interpolation = "Linear"
        mx = nt.nodes.new("ShaderNodeMix")
        mx.data_type = "RGBA"
        nt.links.new(tx.outputs["Alpha"], mx.inputs["Factor"])
        nt.links.new(at.outputs["Color"], mx.inputs[6])
        nt.links.new(tx.outputs["Color"], mx.inputs[7])
        nt.links.new(mx.outputs[2], bs.inputs["Base Color"])
        bs.inputs["Roughness"].default_value = .55
        if glow_fur:  # (the pet's FurGlow: in game its surface glows a little in its own colours, so the preview does too)
            nt.links.new(mx.outputs[2], bs.inputs["Emission Color"])
            bs.inputs["Emission Strength"].default_value = glow_fur
        return m

    glows = {}
    for k in cr.glow_keys:
        g = bpy.data.materials.new("Glow_" + k)
        g.use_nodes = True
        b2 = next(nd for nd in g.node_tree.nodes if nd.type == "BSDF_PRINCIPLED")
        c = (*lin(cr.glow_rgb[k]), 1)
        b2.inputs["Base Color"].default_value = c
        b2.inputs["Emission Color"].default_value = c
        b2.inputs["Emission Strength"].default_value = 1.5  # (strong enough to glow, weak enough to keep its colour)
        g.diffuse_color = c
        glows[k] = g
    return brick("Brick", .6 * float(getattr(cr, "fur_glow", 0.0))), brick("BrickGold"), glows


def icon_blend(cr, objs, out_dir):
    """<Id>.blend for tools/icons/render_icons.py: one joined mesh <Id> (normal look + glow), an armature <Id>Rig
    with an Armature modifier, and one-frame actions Idle, Hop, Cheer."""
    keep = [o for o in objs if not o.name.endswith("__Gold")]
    copies = []
    for o in keep:
        c = o.copy()
        c.data = o.data.copy()
        bpy.context.scene.collection.objects.link(c)
        copies.append(c)
    bpy.ops.object.select_all(action="DESELECT")
    for c in copies:
        c.select_set(True)
    bpy.context.view_layer.objects.active = copies[0]
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = cr.id
    joined.data.name = cr.id
    arm = bpy.data.armatures.new(cr.id + "Rig")
    rig = bpy.data.objects.new(cr.id + "Rig", arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.edit_bones.new("root")
    eb.head, eb.tail = (0, 0, 0), (0, 0, 1)
    bpy.ops.object.mode_set(mode="OBJECT")
    mod = joined.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    joined.parent = rig
    for clip in ("Idle", "Hop", "Cheer"):
        act = bpy.data.actions.new("%s_%s" % (cr.id, clip))
        act.use_fake_user = True
        rig.animation_data_create()
        rig.animation_data.action = act
        rig.keyframe_insert("location", frame=0)
        rig.animation_data.action = None
    path = os.path.join(out_dir, cr.id + ".blend")
    # (the icons' bright studio light needs less of the fur glow, or the colours wash out to pastel)
    lit = [(b, b.inputs["Emission Strength"].default_value) for m in bpy.data.materials if m.name.startswith("Brick") and m.node_tree
           for b in m.node_tree.nodes if b.type == "BSDF_PRINCIPLED" and b.inputs["Emission Strength"].default_value > 0]
    for b, v in lit:
        b.inputs["Emission Strength"].default_value = v * .3
    bpy.ops.wm.save_as_mainfile(filepath=path, copy=True)
    for b, v in lit:
        b.inputs["Emission Strength"].default_value = v
    # leave the scene as it was: the copies go
    bpy.data.objects.remove(joined, do_unlink=True)
    bpy.data.objects.remove(rig, do_unlink=True)


def render_views(cr, objs, out_dir, views=(("front", 0, 6), ("three_quarter", 35, 14), ("side", 90, 4), ("back", 160, 18), ("top", 20, 60))):
    sc = bpy.context.scene
    for o in sc.objects:  # (the grey twins sit exactly on the coloured parts: only the normal look renders)
        if o.name.endswith("__Gold"):
            o.hide_render = True
    engines = bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items.keys()
    sc.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else "BLENDER_EEVEE_NEXT"
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x = sc.render.resolution_y = 900
    sc.world = sc.world or bpy.data.worlds.new("W")
    sc.world.use_nodes = False
    sc.world.color = (.62, .72, .86)
    sc.render.film_transparent = True
    for nm, e, rot, an in (("Sun", 2.4, (48, 0, -28), 12), ("FillL", .75, (65, 0, -95), 40), ("FillR", .6, (65, 0, 95), 40), ("Back", .8, (60, 0, 175), 30)):
        L = bpy.data.objects.new(nm, bpy.data.lights.new(nm, "SUN"))
        sc.collection.objects.link(L)
        L.data.energy = e
        L.data.angle = math.radians(an)
        L.rotation_euler = tuple(math.radians(v) for v in rot)
    me = bpy.data.meshes.new("Ground")
    g = 400
    me.from_pydata([(-g, -g, -.02), (g, -g, -.02), (g, g, -.02), (-g, g, -.02)], [], [(0, 1, 2, 3)])
    ground = bpy.data.objects.new("Ground", me)
    sc.collection.objects.link(ground)
    gm = bpy.data.materials.new("Snow")
    gm.use_nodes = True
    next(nd for nd in gm.node_tree.nodes if nd.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (.85, .9, .97, 1)
    me.materials.append(gm)
    # a 5-stud avatar stand-in for scale
    dm = bpy.data.meshes.new("Avatar")
    w, d, h = 2, 1, 5
    dm.from_pydata([(-w / 2, -d / 2, 0), (w / 2, -d / 2, 0), (w / 2, d / 2, 0), (-w / 2, d / 2, 0), (-w / 2, -d / 2, h), (w / 2, -d / 2, h), (w / 2, d / 2, h), (-w / 2, d / 2, h)], [],
                   [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)])
    av = bpy.data.objects.new("Avatar", dm)
    sc.collection.objects.link(av)
    am = bpy.data.materials.new("AvatarMat")
    am.use_nodes = True
    next(nd for nd in am.node_tree.nodes if nd.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (.9, .35, .2, 1)
    dm.materials.append(am)
    pts = np.concatenate([np.array([v.co[:] for v in o.data.vertices]) for o in objs])
    span = pts.max(0) - pts.min(0)
    av.location = (pts.max(0)[0] + 2.5, 0, 0)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.lens = 60
    rdir = os.path.join(out_dir, "render")
    os.makedirs(rdir, exist_ok=True)
    centre = (pts.max(0) + pts.min(0)) / 2
    radius = np.linalg.norm(span) / 2
    files = []
    for name, az, el in views:
        av.hide_render = name != "front"
        dv = Vector((math.cos(math.radians(el)) * math.sin(math.radians(az)), -math.cos(math.radians(el)) * math.cos(math.radians(az)), math.sin(math.radians(el))))
        dist = radius / math.tan(math.radians(18 * 36 / cam.data.lens)) * .78
        target = Vector(centre)
        cam.location = target + dv * dist
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        p = os.path.join(rdir, "%s_%s.png" % (cr.id, name))
        sc.render.filepath = p
        bpy.ops.render.render(write_still=True)
        files.append(p)
    # the face close-up (face.png): the head's parts from the front three-quarter, on a sky background
    fb = getattr(cr, "face_bones", ("head", "jaw"))
    fo = [o for o in objs if o.name.split("__")[0] in fb]
    if fo:
        av.hide_render = True
        fp = np.concatenate([np.array([v.co[:] for v in o.data.vertices]) for o in fo])
        fc = (fp.max(0) + fp.min(0)) / 2
        fr = np.linalg.norm(fp.max(0) - fp.min(0)) / 2
        az, el = getattr(cr, "face_view", (30, 12))
        dv = Vector((math.cos(math.radians(el)) * math.sin(math.radians(az)), -math.cos(math.radians(el)) * math.cos(math.radians(az)), math.sin(math.radians(el))))
        target = Vector(fc)
        cam.location = target + dv * (fr / math.tan(math.radians(18 * 36 / cam.data.lens)) * .78)
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        fpath = os.path.join(out_dir, "face.png")
        sc.render.filepath = fpath
        bpy.ops.render.render(write_still=True)
        # onto a pale winter sky (the sheet's background)
        img = bpy.data.images.load(fpath, check_existing=False)
        w, h = img.size
        px = np.array(img.pixels[:], np.float32).reshape(h, w, 4)
        t = np.linspace(1, 0, h)[:, None]  # (pixel rows run bottom to top)
        sky = np.stack([(150 + 70 * t) / 255 + 0 * px[..., 0], (185 + 50 * t) / 255 + 0 * px[..., 0], (230 + 20 * t) / 255 + 0 * px[..., 0]], -1)
        a = px[..., 3:4]
        px[..., :3] = px[..., :3] * a + sky * (1 - a)
        px[..., 3] = 1
        img.pixels = px.ravel()
        img.save()
    print("RENDERED", len(files))
