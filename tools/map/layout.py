"""LoxFishing island layout: the single source for the top-down map preview
(layout.png) and the Studio builder data (layout.json).

Units are studs. x = east, z = south (Roblox axes). Heights are the walkable
surface Y. Shapes are drawn as rough polygons, rounded, then simplified so the
3D build gets a faceted low-poly outline.
"""
import json, math, sys
from shapely.geometry import Polygon, LineString, Point, MultiPolygon, mapping
from shapely.ops import unary_union

SEA = 0.0
H = {"beach": 2.0, "low": 8.0, "mid": 16.0, "high": 26.0}
WATER = {"lake": 3.0, "creek": 3.0, "spring": 23.0, "pond_low": 6.0, "pond_high": 24.0}

import random as _r
_noise = _r.Random(7)

def rough(g, step=26, amp=9):
    """Break straight edges into irregular facets (deterministic)."""
    if g.is_empty or not isinstance(g, Polygon):
        return g
    ring = g.exterior.segmentize(step)
    pts = list(ring.coords)[:-1]
    out = []
    n = len(pts)
    for i, (x, z) in enumerate(pts):
        ax, az = pts[i - 1]
        bx, bz = pts[(i + 1) % n]
        nx, nz = (bz - az), -(bx - ax)
        l = math.hypot(nx, nz) or 1
        k = _noise.uniform(-amp, amp)
        out.append((x + nx / l * k, z + nz / l * k))
    p = Polygon(out).buffer(0).buffer(-4, join_style=2).buffer(4, join_style=2)
    if not isinstance(p, Polygon):
        p = max(p.geoms, key=lambda q: q.area)
    return p

def soft(poly, r=14, tol=5, amp=None):
    """Round, roughen, then re-facet so edges read as chunky low-poly."""
    g = Polygon(poly).buffer(r, join_style=1).buffer(-r * 2, join_style=1).buffer(r, join_style=1)
    g = rough(g, step=max(14, r * 1.6), amp=amp if amp is not None else max(3, r * 0.55))
    return g.simplify(tol * 0.6, preserve_topology=True)

def river(points, width, tol=3):
    return LineString(points).buffer(width / 2, cap_style=1, join_style=1).simplify(tol)

# --- Land -----------------------------------------------------------------
island = soft([
    (-330, -330), (-140, -372), (60, -380), (250, -352), (372, -270), (402, -120),
    (380, 40), (392, 170), (330, 286), (210, 330), (70, 318), (-60, 340),
    (-210, 322), (-330, 262), (-392, 140), (-372, -20), (-402, -170),
], r=22, tol=6)

high = soft([
    (-300, -312), (-120, -350), (60, -356), (230, -330), (340, -258), (360, -150),
    (240, -170), (150, -130), (60, -150), (-20, -110), (-120, -150), (-230, -120),
    (-330, -150), (-350, -250),
], r=16, tol=5)

mid_west = soft([
    (-360, -110), (-250, -96), (-180, -40), (-150, 60), (-190, 150), (-290, 190),
    (-370, 120), (-350, 0),
], r=14, tol=5)

mid_east = soft([
    (300, -150), (370, -110), (365, 30), (330, 110), (270, 90), (250, -40),
], r=12, tol=5)

# Beaches: a sand shelf around parts of the coast.
shelf = island.buffer(34, join_style=1).simplify(6).difference(island)
beach_zones = [
    Polygon([(-420, 120), (-140, 120), (-40, 420), (-420, 420)]),   # south-west long beach
    Polygon([(40, 250), (260, 250), (260, 420), (40, 420)]),       # south cove
    Polygon([(-470, -260), (-370, -260), (-370, 60), (-470, 60)]),  # west strip
]
beach = unary_union([shelf.intersection(z) for z in beach_zones]).buffer(0)

# --- Water carved into the land ---------------------------------------------
lake = soft([
    (20, -60), (130, -90), (230, -60), (250, 40), (210, 140), (110, 170),
    (20, 130), (-20, 40),
], r=16, tol=5)
lake_islet = soft([(110, 20), (150, 10), (160, 50), (120, 62)], r=6, tol=3)

# River: spring on the heights -> waterfall over the cliff -> lake.
river_high = river([(-170, -265), (-110, -230), (-40, -230), (20, -190), (60, -150)], 22)
spring = soft([(-215, -300), (-160, -310), (-140, -270), (-190, -240), (-225, -260)], r=8, tol=3)
river_low = river([(60, -150), (80, -100), (95, -70)], 26)
# Creek: lake outlet south-east to the sea.
creek = river([(200, 120), (250, 180), (290, 250), (320, 300), (345, 350)], 26)

pond_w = soft([(-90, 150), (-40, 140), (-20, 190), (-70, 215), (-110, 190)], r=8, tol=3)
pond_h = soft([(170, -280), (230, -290), (250, -250), (200, -225), (160, -245)], r=8, tol=3)

def carve(g, *holes):
    for hole in holes:
        g = g.difference(hole)
    return g.buffer(0)

lake_w = carve(lake, lake_islet)
water_low = unary_union([lake_w, river_low.difference(high), creek.intersection(island.buffer(40))])
land_low = carve(island, water_low, pond_w)
land_high = carve(high.intersection(island), river_high, spring, pond_h)
# Small raised knolls break up the lowland (one step up, walkable around).
knolls = [soft(k, r=8, tol=3) for k in [
    [(-60, 40), (-10, 30), (0, 80), (-50, 95), (-80, 70)],
    [(-120, 230), (-70, 240), (-60, 280), (-110, 290)],
    [(60, 230), (120, 220), (130, 260), (80, 280), (50, 265)],
    [(-110, -60), (-60, -70), (-40, -30), (-90, -15)],
    [(300, 180), (340, 170), (350, 220), (310, 230)],
    [(190, -110), (240, -115), (250, -90), (200, -80)],
]]
land_mid = carve(unary_union([mid_west, mid_east] + knolls).intersection(island).difference(high), water_low, pond_w)

# --- Places, paths and props -------------------------------------------------
spawn = (-260, 40)
places = {
    "spawn": spawn,
    "bait_shop": (-235, 15),
    "general_store": (-300, 95),
    "quest_board": (-230, 55),
    "campfire": (-205, 110),
    "lighthouse_rock": (395, 330),  # rocky islet beacon, not a lighthouse
}

# Ramps connect tiers: (x, z, dir_degrees(0=north,90=east), width, from_tier, to_tier)
ramps = [
    (-150, 80, 90, 18, "mid", "low"),      # hub east steps
    (-230, 182, 180, 18, "mid", "low"),    # hub south steps
    (-300, -120, 0, 16, "mid", "high"),    # hub to heights (west)
    (-60, -118, 0, 16, "low", "high"),     # centre to heights
    (250, -165, 0, 16, "low", "high"),     # east to heights
    (290, 20, 270, 16, "mid", "low"),      # east ridge
    (-200, 300, 180, 30, "low", "beach"),  # south beach
    (140, 300, 180, 26, "low", "beach"),   # cove
    (-385, -80, 270, 18, "mid", "beach"),  # west strip
]

bridges = [
    ((-40, -250), (-40, -208), 10),   # heights river
    ((20, -212), (40, -170), 10),
    ((225, 175), (275, 150), 10),     # creek near lake
    ((285, 270), (330, 245), 10),     # creek lower
]

piers = [
    # polyline from shore out to sea, width
    ([(-120, 352), (-120, 470), (-60, 470)], 10),
    ([(150, 336), (150, 430)], 8),
]

islets = [soft([(360, 300), (410, 290), (430, 340), (380, 360)], r=8, tol=3),
          soft([(-440, 300), (-410, 290), (-400, 320), (-430, 330)], r=6, tol=3)]
rocks = [(-160, 400), (-60, 420), (260, 410), (430, 120), (440, -60), (-450, -120), (-440, 60),
         (40, -420), (-200, -420), (300, -400), (210, 20), (130, 30)]

# Forest: tree points scattered on the heights and along edges.
import random
rng = random.Random(20261216)
trees = []
def scatter(region, n, min_gap=16, avoid=()):
    minx, minz, maxx, maxz = region.bounds
    tries = 0
    while n > 0 and tries < n * 80:
        tries += 1
        p = (rng.uniform(minx, maxx), rng.uniform(minz, maxz))
        pt = Point(p)
        if not region.buffer(-6).contains(pt):
            continue
        if any(pt.distance(a) < 0 for a in avoid) or any(a.contains(pt) for a in avoid):
            continue
        if any((p[0]-t[0])**2 + (p[1]-t[1])**2 < min_gap**2 for t in trees):
            continue
        trees.append(p)
        n -= 1

hub_clear = Point(-250, 60).buffer(80)
paths_area = unary_union([LineString([(-180, 60), (40, 210), (150, 260)]).buffer(14),
                          LineString([(-60, -118), (-60, 40)]).buffer(12)])
scatter(land_high, 150, 20, avoid=(Point(-60, -118).buffer(20),))
scatter(land_low, 90, 22, avoid=(hub_clear, paths_area, Point(-200, 300).buffer(30)))
scatter(land_mid, 25, 20, avoid=(hub_clear,))

zones = {
    "ocean": "sea",
    "lake": "lake + river below the falls + creek",
    "river": "heights river + spring",
    "pond": "ponds",
}

def polys(g):
    if g.is_empty:
        return []
    if isinstance(g, Polygon):
        g = [g]
    else:
        g = [p for p in getattr(g, "geoms", []) if isinstance(p, Polygon)]
    out = []
    for p in g:
        if p.area < 40:
            continue
        out.append({"outer": [list(map(lambda v: round(v, 1), c)) for c in p.exterior.coords[:-1]],
                    "holes": [[list(map(lambda v: round(v, 1), c)) for c in r.coords[:-1]] for r in p.interiors]})
    return out

data = {
    "sea": SEA,
    "tiers": [
        {"name": "beach", "height": H["beach"], "polys": polys(beach.difference(island)), "material": "sand"},
        {"name": "low", "height": H["low"], "polys": polys(land_low), "material": "grass"},
        {"name": "mid", "height": H["mid"], "polys": polys(land_mid), "material": "grass"},
        {"name": "high", "height": H["high"], "polys": polys(land_high), "material": "grass"},
    ],
    "waters": [
        {"zone": "lake", "level": WATER["lake"], "polys": polys(water_low)},
        {"zone": "river", "level": WATER["spring"], "polys": polys(unary_union([river_high, spring]).intersection(high))},
        {"zone": "pond", "level": WATER["pond_low"], "polys": polys(pond_w)},
        {"zone": "pond", "level": WATER["pond_high"], "polys": polys(pond_h)},
    ],
    "islets": [polys(i) for i in islets],
    "rocks": rocks,
    "ramps": ramps,
    "bridges": bridges,
    "piers": piers,
    "places": places,
    "trees": [[round(a, 1), round(b, 1)] for a, b in trees],
    "falls": [(60, -150)],
}

if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    json.dump(data, open(f"{out}/layout.json", "w"))
    globals_ = dict(island=island, high=high, beach=beach, land_low=land_low, land_mid=land_mid,
                    land_high=land_high, water_low=water_low, river_high=river_high, spring=spring,
                    pond_w=pond_w, pond_h=pond_h, islets=islets)
    import render
    render.draw(data, f"{out}/layout.png")
    print("trees", len(trees))
