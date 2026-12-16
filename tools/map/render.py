"""Top-down preview of layout.json in LoxFishing's own map style."""
from PIL import Image, ImageDraw, ImageFont
import math

S = 1.6  # pixels per stud
W = H = int(960 * S)
OX, OZ = 480, 480  # stud offset so (0,0) is centred

C = {
    "sea": (44, 128, 132), "sea_edge": (70, 160, 156), "foam": (236, 226, 200),
    "sand": (214, 176, 116), "low": (128, 140, 54), "mid": (112, 126, 48), "high": (92, 104, 40),
    "cliff": (122, 64, 44), "water": (52, 140, 140), "wood": (110, 70, 44), "tree": (176, 110, 60),
    "tree2": (150, 150, 60), "rock": (176, 166, 150), "ink": (40, 30, 24), "pin": (196, 72, 56),
    "paper": (241, 231, 207),
}

def px(p):
    return ((p[0] + OX) * S, (p[1] + OZ) * S)

def poly(d, ring, fill, outline=None, width=1):
    d.polygon([px(v) for v in ring], fill=fill, outline=outline, width=width)

def draw_polys(d, polys, fill, outline=None, width=2):
    for p in polys:
        poly(d, p["outer"], fill, outline, width)
        for h in p["holes"]:
            poly(d, h, C["sea"])

def draw(data, path):
    img = Image.new("RGB", (W, H), C["sea"])
    d = ImageDraw.Draw(img)
    # sea shading rings
    for t in data["tiers"]:
        if t["name"] == "low":
            for p in t["polys"]:
                d.polygon([px(v) for v in p["outer"]], outline=C["sea_edge"], width=int(26 * S))
    for t in data["tiers"]:
        fill = C["sand"] if t["material"] == "sand" else C[t["name"]]
        for p in t["polys"]:
            poly(d, p["outer"], fill, C["cliff"] if t["name"] != "beach" else C["foam"], 3)
    # holes (water) drawn after land
    for w in data["waters"]:
        for p in w["polys"]:
            poly(d, p["outer"], C["water"], C["foam"], 2)
    # islands inside water (holes in water polygons)
    for w in data["waters"]:
        for p in w["polys"]:
            for h in p["holes"]:
                poly(d, h, C["low"], C["cliff"], 2)
    for isl in data["islets"]:
        for p in isl:
            poly(d, p["outer"], C["low"], C["cliff"], 3)
    for r in data["rocks"]:
        x, y = px(r)
        d.ellipse([x - 8, y - 6, x + 8, y + 6], fill=C["rock"], outline=C["ink"])
    for line, w in data["piers"]:
        d.line([px(v) for v in line], fill=C["wood"], width=int(w * S))
    for a, b, w in data["bridges"]:
        d.line([px(a), px(b)], fill=C["wood"], width=int(w * S))
    for x, z, deg, w, a, b in data["ramps"]:
        cx, cy = px((x, z))
        r = math.radians(deg)
        dx, dy = math.sin(r), -math.cos(r)
        d.line([(cx - dx * 12, cy - dy * 12), (cx + dx * 12, cy + dy * 12)], fill=C["paper"], width=int(w * S * 0.6))
    for i, (x, z) in enumerate(data["trees"]):
        cx, cy = px((x, z))
        col = C["tree"] if i % 3 else C["tree2"]
        d.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill=col, outline=(90, 60, 40))
    for fx, fz in data["falls"]:
        cx, cy = px((fx, fz))
        d.rectangle([cx - 10, cy - 4, cx + 10, cy + 4], fill=C["foam"])
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22)
        small = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 18)
    except OSError:
        font = small = ImageFont.load_default()
    labels = {
        "spawn": "Spawn", "bait_shop": "Bait & Tackle", "general_store": "General store",
        "quest_board": "Quest board", "campfire": "Campfire",
    }
    for k, (x, z) in data["places"].items():
        if k not in labels:
            continue
        cx, cy = px((x, z))
        d.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill=C["pin"], outline=C["ink"], width=2)
        d.text((cx + 10, cy - 10), labels[k], fill=C["paper"], font=small, stroke_width=3, stroke_fill=C["ink"])
    area_labels = [((-60, -300), "The Heights"), ((120, 50), "Lox Lake"), ((-270, -10), "Hub"),
                   ((-250, 370), "Long Beach"), ((310, -40), "East Ridge"), ((-170, -285), "Spring"),
                   ((270, 210), "Outlet Creek"), ((60, -140), "Falls")]
    for (x, z), t in area_labels:
        cx, cy = px((x, z))
        d.text((cx, cy), t, fill=C["paper"], font=font, anchor="mm", stroke_width=3, stroke_fill=C["ink"])
    # scale bar: 100 studs
    x0, y0 = 40, H - 50
    d.line([(x0, y0), (x0 + 100 * S, y0)], fill=C["paper"], width=5)
    d.text((x0, y0 - 30), "100 studs (~6 s walk)", fill=C["paper"], font=small, stroke_width=3, stroke_fill=C["ink"])
    d.text((W - 40, 40), "LoxFishing island (draft)", fill=C["paper"], font=font, anchor="ra", stroke_width=3, stroke_fill=C["ink"])
    img.save(path)
