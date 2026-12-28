#!/usr/bin/env python3
"""PROTOTYPE (throwaway), ticket 018: four Gallery Horology Liquid Glass icon variants.

Writes prototypes/018-icon/variants/<X>/AppIcon.icon bundles, renders them through
Apple's ictool (Gen 27 x 6 renditions, Gen 26 Default/Dark, small sizes), and the
contact sheet prototypes/018-liquid-glass-icon-prototype.html?variant=A|B|C|D reads them.

Run: python3 prototypes/018-icon/generate.py
"""
import json
import math
import shutil
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent
ICTOOL = "/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"
C = 512.0  # artboard center

GOLD = "#C4A15A"
GOLD_HI = "#F3DFA6"
GOLD_LO = "#8A6B2E"
VERMILION = "#C84B31"
SILVER_HI = "#F4F7FB"
SILVER_LO = "#9AA6B8"
FROST = "#CFE6FF"


def svg(body: str, defs: str = "") -> str:
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">'
        f"<defs>{defs}</defs>{body}</svg>"
    )


def polar(r: float, deg: float, cx: float = C, cy: float = C):
    a = math.radians(deg)
    return cx + r * math.sin(a), cy - r * math.cos(a)


def pts(points):
    return " ".join(f"{x:.2f},{y:.2f}" for x, y in points)


# 10:10 — the classic gallery pose. Hour hand at 10h10m, minute hand at 10m.
HOUR_DEG = (10 + 10 / 60) * 30 - 360  # -55
MINUTE_DEG = 60.0
SECOND_DEG = 168.0  # resting near 6h, out of the hands' way


def dauphine(length: float, width: float, deg: float, tail: float, waist: float = 0.18):
    """Faceted Dauphine hand as two half-polygons (lit and shaded facets)."""
    tip = polar(length, deg)
    back = polar(-tail, deg)
    left = polar(math.hypot(length * waist, width), deg - math.degrees(math.atan2(width, length * waist)))
    right = polar(math.hypot(length * waist, width), deg + math.degrees(math.atan2(width, length * waist)))
    return pts([back, left, tip]), pts([back, right, tip])


def keeper(x: float, y: float, s: float, ink: str, accent: str, face: str) -> str:
    """Temperature Keeper silhouette standing at (x, y) = his feet, s = figure height.

    Bundled keeper (the dial's 3..12 C outfit) reduced to sculptural masses:
    beanie with pom-pom, round head, scarf with a tail, A-line coat, two boots.
    Always upright, like the automaton on the dial.
    """
    u = s / 1.6  # local unit; figure spans roughly y in [-1.6, 0] units

    def P(px, py):
        return x + px * u, y + py * u

    coat = pts([P(-0.40, -0.78), P(-0.50, -0.06), P(0.50, -0.06), P(0.40, -0.78)])
    boots = (
        f'<ellipse cx="{P(-0.20, -0.03)[0]:.1f}" cy="{P(0, -0.03)[1]:.1f}" rx="{0.17 * u:.1f}" ry="{0.07 * u:.1f}" fill="{ink}"/>'
        f'<ellipse cx="{P(0.20, -0.03)[0]:.1f}" cy="{P(0, -0.03)[1]:.1f}" rx="{0.17 * u:.1f}" ry="{0.07 * u:.1f}" fill="{ink}"/>'
    )
    head_c = P(0, -1.06)
    beanie = (
        f'<path d="M{P(-0.30, -1.10)[0]:.1f},{P(0, -1.10)[1]:.1f} '
        f'A{0.30 * u:.1f},{0.30 * u:.1f} 0 0 1 {P(0.30, -1.10)[0]:.1f},{P(0, -1.10)[1]:.1f} Z" fill="{accent}"/>'
        f'<circle cx="{P(0, -1.44)[0]:.1f}" cy="{P(0, -1.44)[1]:.1f}" r="{0.09 * u:.1f}" fill="{accent}"/>'
    )
    scarf = (
        f'<rect x="{P(-0.36, -0.86)[0]:.1f}" y="{P(0, -0.86)[1]:.1f}" width="{0.72 * u:.1f}" height="{0.13 * u:.1f}" rx="{0.05 * u:.1f}" fill="{accent}"/>'
        f'<rect x="{P(0.12, -0.80)[0]:.1f}" y="{P(0, -0.80)[1]:.1f}" width="{0.13 * u:.1f}" height="{0.36 * u:.1f}" rx="{0.04 * u:.1f}" fill="{accent}"/>'
    )
    return (
        f'<polygon points="{coat}" fill="{ink}"/>'
        f"{boots}"
        f'<circle cx="{head_c[0]:.1f}" cy="{head_c[1]:.1f}" r="{0.26 * u:.1f}" fill="{face}"/>'
        f"{scarf}{beanie}"
    )


def metal_defs(idp: str, hi: str, lo: str) -> str:
    return (
        f'<linearGradient id="{idp}L" x1="0" y1="0" x2="1" y2="1">'
        f'<stop offset="0" stop-color="{hi}"/><stop offset="1" stop-color="{lo}"/></linearGradient>'
        f'<linearGradient id="{idp}D" x1="1" y1="0" x2="0" y2="1">'
        f'<stop offset="0" stop-color="{lo}"/><stop offset="1" stop-color="{hi}" stop-opacity="0.85"/></linearGradient>'
    )


def hands_svg(hour_len, hour_w, min_len, min_w, keeper_scale, metal=("hand", GOLD_HI, GOLD_LO), with_keeper=True):
    idp, hi, lo = metal
    defs = metal_defs(idp, hi, lo)
    h1, h2 = dauphine(hour_len, hour_w, HOUR_DEG, tail=hour_len * 0.16)
    m1, m2 = dauphine(min_len, min_w, MINUTE_DEG, tail=min_len * 0.13)
    body = (
        f'<polygon points="{m1}" fill="url(#{idp}L)"/><polygon points="{m2}" fill="url(#{idp}D)"/>'
        f'<polygon points="{h1}" fill="url(#{idp}L)"/><polygon points="{h2}" fill="url(#{idp}D)"/>'
    )
    if with_keeper:
        tx, ty = polar(hour_len * 0.98, HOUR_DEG)
        defs += ('<linearGradient id="coat" x1="0" y1="0" x2="1" y2="1">'
                 '<stop offset="0" stop-color="#8DBBF2"/><stop offset="1" stop-color="#3E74C4"/></linearGradient>')
        body += keeper(tx, ty + 6, keeper_scale, ink="url(#coat)", accent=VERMILION, face="#E8BE98")
    return svg(body, defs)


def second_svg(length, width, counter_r, ring=False):
    tip = polar(length, SECOND_DEG)
    back = polar(-length * 0.28, SECOND_DEG)
    cw = polar(-length * 0.22, SECOND_DEG)
    l1 = polar(width, SECOND_DEG - 90)
    l2 = polar(width, SECOND_DEG + 90)
    shaft = pts([(l1[0] - C + back[0], l1[1] - C + back[1]), (l1[0] - C + tip[0], l1[1] - C + tip[1]),
                 (l2[0] - C + tip[0], l2[1] - C + tip[1]), (l2[0] - C + back[0], l2[1] - C + back[1])])
    counter = (
        f'<circle cx="{cw[0]:.1f}" cy="{cw[1]:.1f}" r="{counter_r:.1f}" fill="none" stroke="{VERMILION}" stroke-width="{width * 1.6:.1f}"/>'
        if ring else f'<circle cx="{cw[0]:.1f}" cy="{cw[1]:.1f}" r="{counter_r:.1f}" fill="{VERMILION}"/>'
    )
    body = (
        f'<polygon points="{shaft}" fill="{VERMILION}"/>{counter}'
        f'<circle cx="{C}" cy="{C}" r="{width * 4.2:.1f}" fill="{VERMILION}"/>'
        f'<circle cx="{C}" cy="{C}" r="{width * 1.8:.1f}" fill="{GOLD_HI}"/>'
    )
    return svg(body)


def batons(r_out, r_in, w, cardinal_scale=1.35, only_cardinal=False, color="url(#bat)"):
    defs = f'<linearGradient id="bat" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{SILVER_HI}"/><stop offset="1" stop-color="{SILVER_LO}"/></linearGradient>'
    out = []
    for h in range(12):
        if only_cardinal and h % 3:
            continue
        deg = h * 30
        big = h % 3 == 0
        rin = r_in - (r_out - r_in) * (cardinal_scale - 1) if big else r_in
        ww = w * (1.5 if big else 1.0)
        a, b = polar(r_out, deg), polar(rin, deg)
        out.append(f'<line x1="{a[0]:.1f}" y1="{a[1]:.1f}" x2="{b[0]:.1f}" y2="{b[1]:.1f}" stroke="{color}" stroke-width="{ww:.1f}" stroke-linecap="round"/>')
    return svg("".join(out), defs)


def sun_glow(x, y, r):
    defs = (
        f'<radialGradient id="sg" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#FFD98A" stop-opacity="0.95"/>'
        f'<stop offset="0.35" stop-color="#E8A04A" stop-opacity="0.45"/><stop offset="1" stop-color="#C84B31" stop-opacity="0"/></radialGradient>'
    )
    return svg(f'<circle cx="{x}" cy="{y}" r="{r}" fill="url(#sg)"/>', defs)


def crescent(x, y, r, phase_dx, color_hi=SILVER_HI, color_lo=SILVER_LO, idp="mn"):
    defs = (
        f'<linearGradient id="{idp}" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{color_hi}"/><stop offset="1" stop-color="{color_lo}"/></linearGradient>'
        f'<mask id="{idp}m"><rect width="1024" height="1024" fill="white"/><circle cx="{x + phase_dx}" cy="{y - phase_dx * 0.35}" r="{r * 0.92}" fill="black"/></mask>'
    )
    return svg(f'<circle cx="{x}" cy="{y}" r="{r}" fill="url(#{idp})" mask="url(#{idp}m)"/>', defs)


def stars(seed_pts, r=3.2):
    return "".join(f'<circle cx="{x}" cy="{y}" r="{rr * r}" fill="#FFFFFF" fill-opacity="{o}"/>' for x, y, rr, o in seed_pts)


STAR_FIELD = [(250, 210, 1.0, 0.9), (330, 150, 0.7, 0.7), (700, 180, 0.8, 0.8), (790, 290, 1.1, 0.85), (610, 120, 0.6, 0.6),
              (180, 330, 0.6, 0.6), (850, 420, 0.7, 0.55), (430, 230, 0.5, 0.5), (560, 260, 0.6, 0.55), (140, 470, 0.5, 0.45)]


# --- shared Liquid Glass tuning -----------------------------------------------------------

def twilight_fill(top, bottom, dark_top, dark_bottom):
    return [
        {"value": {"linear-gradient": [top, bottom], "orientation": {"start": {"x": 0.5, "y": 0.0}, "stop": {"x": 0.5, "y": 1.0}}}},
        {"appearance": "dark", "value": {"linear-gradient": [dark_top, dark_bottom], "orientation": {"start": {"x": 0.5, "y": 0.0}, "stop": {"x": 0.5, "y": 1.0}}}},
    ]


LUME = "display-p3:0.84,0.95,1.0,1.0"
TINT_HI = "extended-gray:0.96,1.0"
TINT_MID = "extended-gray:0.72,1.0"
TINT_LO = "extended-gray:0.48,1.0"


def layer(name, image, glass=True, dark=None, tinted=None, opacity=None, blend=None, hidden_tinted=False):
    out = {"name": name, "image-name": image, "glass": glass}
    if dark or tinted:
        spec = [{"value": "automatic"}]
        if dark:
            spec.append({"appearance": "dark", "value": {"solid": dark}})
        if tinted:
            spec.append({"appearance": "tinted", "value": {"solid": tinted}})
        out["fill-specializations"] = spec
    if opacity is not None:
        out["opacity"] = opacity
    if blend:
        out["blend-mode"] = blend
    if hidden_tinted:
        out["hidden-specializations"] = [{"value": False}, {"appearance": "tinted", "value": True}]
    return out


def group(name, layers, lighting="individual", specular="automatic", translucency=None, blur=None,
          refract=None, shadow=("neutral", 0.5), dark_specular=None):
    g = {"name": name, "layers": layers, "lighting": lighting}
    if dark_specular:
        g["specular-specializations"] = [{"value": specular}, {"appearance": "dark", "value": dark_specular}]
    else:
        g["specular"] = specular
    if translucency is not None:
        g["translucency"] = {"enabled": True, "value": translucency}
    if blur is not None:
        g["blur-material"] = blur
    if refract:
        g["refractivity"] = {"enabled": True, "strength": refract[0], "depth": refract[1]}
    if shadow:
        g["shadow"] = {"kind": shadow[0], "opacity": shadow[1]}
    return g


# --- variants -----------------------------------------------------------------------------

def variant_a():
    """Observatory Enamel: closest to the app's dial. Enamel twilight, gilded horizon, sun glow at
    the horizon, silver crescent, slim baton ring, gold Dauphine hands + Keeper."""
    sky = svg(
        stars(STAR_FIELD)
        + f'<path d="M84,600 A428,428 0 0 1 940,600" fill="none" stroke="{GOLD}" stroke-width="5" stroke-opacity="0.9"/>',
    )
    assets = {
        "sky_details.svg": sky,
        "sun_glow.svg": sun_glow(760, 610, 190),
        "moon.svg": crescent(650, 300, 62, 32),
        "batons.svg": batons(430, 370, 20),
        "hands.svg": hands_svg(270, 34, 400, 26, keeper_scale=118),
        "second.svg": second_svg(400, 7, 24),
    }
    groups = [
        group("Second", [layer("Second", "second.svg", tinted=TINT_HI)], specular="inside", shadow=("layer-color", 0.4)),
        group("Hands", [layer("Hands", "hands.svg", dark=LUME, tinted=TINT_HI)], specular="automatic", translucency=0.15,
              refract=(0.35, 0.3), shadow=("neutral", 0.55), dark_specular="inside"),
        group("Celestial", [layer("Moon", "moon.svg", tinted=TINT_MID), layer("Batons", "batons.svg", dark=LUME, tinted=TINT_MID)],
              lighting="combined", translucency=0.3, shadow=("neutral", 0.35)),
        group("Sky", [layer("SkyDetails", "sky_details.svg", glass=False, tinted=TINT_LO, opacity=0.9),
                      layer("SunGlow", "sun_glow.svg", glass=False, hidden_tinted=True)], specular="off", shadow=None),
    ]
    fill = twilight_fill("display-p3:0.19,0.20,0.47,1.0", "display-p3:0.035,0.035,0.10,1.0",
                         "display-p3:0.05,0.05,0.12,1.0", "display-p3:0.0,0.0,0.02,1.0")
    return "Observatory Enamel", assets, groups, fill


def variant_b():
    """Smoked Crystal Ring: one fat floating glass torus is the hero; sun and moon become jewel orbs
    set into the ring; hands are short and stout inside it."""
    ring = svg(
        f'<circle cx="{C}" cy="{C}" r="352" fill="none" stroke="url(#rg)" stroke-width="92"/>',
        '<linearGradient id="rg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#8F9BC9"/><stop offset="0.5" stop-color="#3B4377"/><stop offset="1" stop-color="#1B1F42"/></linearGradient>',
    )
    jewels = svg(
        '<circle cx="263" cy="263" r="62" fill="url(#sun)"/>'
        '<circle cx="761" cy="761" r="54" fill="url(#mo)"/>',
        '<radialGradient id="sun" cx="0.35" cy="0.35" r="0.75"><stop offset="0" stop-color="#FFE7A8"/><stop offset="0.6" stop-color="#E9A043"/><stop offset="1" stop-color="#B5562A"/></radialGradient>'
        f'<radialGradient id="mo" cx="0.35" cy="0.35" r="0.75"><stop offset="0" stop-color="{SILVER_HI}"/><stop offset="1" stop-color="#7C879C"/></radialGradient>',
    )
    ticks = batons(338, 300, 12, cardinal_scale=1.0, color="#E8ECF6")
    assets = {
        "ring.svg": ring,
        "jewels.svg": jewels,
        "ticks.svg": ticks,
        "hands.svg": hands_svg(200, 40, 280, 30, keeper_scale=104),
        "second.svg": second_svg(290, 8, 20, ring=True),
    }
    groups = [
        group("Hands", [layer("Second", "second.svg", tinted=TINT_HI), layer("Hands", "hands.svg", dark=LUME, tinted=TINT_HI)],
              specular="inside", translucency=0.1, refract=(0.3, 0.25), shadow=("neutral", 0.55), dark_specular="inside"),
        group("Jewels", [layer("Jewels", "jewels.svg", tinted=TINT_HI)], specular="outside", translucency=0.2,
              refract=(0.6, 0.6), shadow=("layer-color", 0.5)),
        group("Ring", [layer("Ticks", "ticks.svg", dark=LUME, tinted=TINT_MID), layer("Ring", "ring.svg", tinted=TINT_LO)],
              lighting="combined", specular="outside", translucency=0.55, blur=0.5, refract=(0.75, 0.7), shadow=("neutral", 0.45)),
    ]
    fill = twilight_fill("display-p3:0.11,0.12,0.30,1.0", "display-p3:0.02,0.02,0.06,1.0",
                         "display-p3:0.03,0.03,0.08,1.0", "display-p3:0.0,0.0,0.015,1.0")
    return "Smoked Crystal Ring", assets, groups, fill


def variant_c():
    """Sculptural Relief: oversized hands are the whole composition, running off-dial;
    a single twilight crescent sweep stands in for the Sky Dome; four cardinal batons only."""
    sweep = svg(
        f'<path d="M140,760 A420,420 0 0 1 884,300" fill="none" stroke="url(#sw)" stroke-width="64" stroke-linecap="round"/>',
        f'<linearGradient id="sw" x1="0" y1="1" x2="1" y2="0"><stop offset="0" stop-color="{VERMILION}"/><stop offset="0.45" stop-color="#E8A04A"/><stop offset="1" stop-color="{FROST}"/></linearGradient>',
    )
    assets = {
        "sweep.svg": sweep,
        "cardinals.svg": batons(450, 380, 26, cardinal_scale=1.0, only_cardinal=True),
        "hands.svg": hands_svg(330, 62, 470, 46, keeper_scale=150),
        "second.svg": second_svg(440, 9, 30),
    }
    groups = [
        group("Second", [layer("Second", "second.svg", tinted=TINT_HI)], specular="inside", shadow=("layer-color", 0.45)),
        group("Hands", [layer("Hands", "hands.svg", dark=LUME, tinted=TINT_HI)], specular="outside", translucency=0.2,
              refract=(0.55, 0.55), shadow=("neutral", 0.6)),
        group("Sweep", [layer("Cardinals", "cardinals.svg", dark=LUME, tinted=TINT_MID), layer("Sweep", "sweep.svg", tinted=TINT_LO)],
              lighting="individual", translucency=0.35, refract=(0.4, 0.35), shadow=("layer-color", 0.4)),
    ]
    fill = twilight_fill("display-p3:0.26,0.20,0.45,1.0", "display-p3:0.05,0.04,0.10,1.0",
                         "display-p3:0.06,0.05,0.12,1.0", "display-p3:0.0,0.0,0.02,1.0")
    return "Sculptural Relief", assets, groups, fill


def annulus_path(r_outer: float, r_inner: float, cx: float = C, cy: float = C) -> str:
    """Filled annular ring using evenodd winding (avoids Gen 26 Dark stroke-fill flood)."""
    return (
        f"M{cx - r_outer:.2f},{cy:.2f} "
        f"A{r_outer:.2f},{r_outer:.2f} 0 1,0 {cx + r_outer:.2f},{cy:.2f} "
        f"A{r_outer:.2f},{r_outer:.2f} 0 1,0 {cx - r_outer:.2f},{cy:.2f} Z "
        f"M{cx - r_inner:.2f},{cy:.2f} "
        f"A{r_inner:.2f},{r_inner:.2f} 0 1,1 {cx + r_inner:.2f},{cy:.2f} "
        f"A{r_inner:.2f},{r_inner:.2f} 0 1,1 {cx - r_inner:.2f},{cy:.2f} Z"
    )


def filled_capsule_el(a, b, half_w: float, fill: str, opacity: float = 1.0) -> str:
    """Filled rounded baton using a rotated <rect rx> (always convex, zero arc-sweep bugs)."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    L = math.hypot(dx, dy)
    cx, cy = (a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5
    ang = math.degrees(math.atan2(dy, dx))
    op = f' fill-opacity="{opacity}"' if opacity < 1.0 else ""
    return (
        f'<rect x="{cx - L * 0.5 - half_w:.2f}" y="{cy - half_w:.2f}" '
        f'width="{L + 2 * half_w:.2f}" height="{2 * half_w:.2f}" rx="{half_w:.2f}" '
        f'fill="{fill}"{op} transform="rotate({ang:.2f} {cx:.2f} {cy:.2f})"/>'
    )


def keeper_refined(x: float, y: float, s: float, coat_fill: str, accent: str, face: str, mono_cutout: bool = False) -> str:
    """Enlarged (~1.4x) Temperature Keeper with clean silhouette separation for small sizes & Dark/Mono."""
    u = s / 1.65

    def P(px, py):
        return x + px * u, y + py * u

    # Slight breathing gaps between hat/head/coat keep his silhouette readable even under flat Lume/Tinted fills
    coat = pts([P(-0.42, -0.76), P(-0.52, -0.08), P(0.52, -0.08), P(0.42, -0.76)])
    boots = (
        f'<ellipse cx="{P(-0.22, -0.03)[0]:.1f}" cy="{P(0, -0.03)[1]:.1f}" rx="{0.17 * u:.1f}" ry="{0.075 * u:.1f}" fill="{coat_fill}"/>'
        f'<ellipse cx="{P(0.22, -0.03)[0]:.1f}" cy="{P(0, -0.03)[1]:.1f}" rx="{0.17 * u:.1f}" ry="{0.075 * u:.1f}" fill="{coat_fill}"/>'
    )
    head_c = P(0, -1.08)
    beanie = (
        f'<path d="M{P(-0.33, -1.14)[0]:.1f},{P(0, -1.14)[1]:.1f} '
        f'A{0.33 * u:.1f},{0.33 * u:.1f} 0 0 1 {P(0.33, -1.14)[0]:.1f},{P(0, -1.14)[1]:.1f} Z" fill="{accent}"/>'
        f'<circle cx="{P(0, -1.52)[0]:.1f}" cy="{P(0, -1.52)[1]:.1f}" r="{0.105 * u:.1f}" fill="{accent}"/>'
    )
    scarf = (
        f'<rect x="{P(-0.39, -0.87)[0]:.1f}" y="{P(0, -0.87)[1]:.1f}" width="{0.78 * u:.1f}" height="{0.14 * u:.1f}" rx="{0.06 * u:.1f}" fill="{accent}"/>'
        f'<rect x="{P(0.13, -0.80)[0]:.1f}" y="{P(0, -0.80)[1]:.1f}" width="{0.14 * u:.1f}" height="{0.38 * u:.1f}" rx="{0.05 * u:.1f}" fill="{accent}"/>'
    )
    if mono_cutout:
        return (
            f'<polygon points="{coat}" fill="{coat_fill}"/>{boots}'
            f'<circle cx="{head_c[0]:.1f}" cy="{head_c[1]:.1f}" r="{0.26 * u:.1f}" fill="{face}"/>'
            f'{beanie}'
        )
    return (
        f'<polygon points="{coat}" fill="{coat_fill}"/>'
        f"{boots}"
        f'<circle cx="{head_c[0]:.1f}" cy="{head_c[1]:.1f}" r="{0.27 * u:.1f}" fill="{face}"/>'
        f"{scarf}{beanie}"
    )


def variant_d():
    """Celestial Orrery (refined): concentric filled-path glass orbit rings with cardinal
    degree ticks, pearl lunar orbit, jewel Sun & silver crescent Moon, faceted gold hands
    with subtle Thermal Spine, and 1.4x Temperature Keeper perched at 10h."""
    # Filled annular rings + pearl dots + cardinal degree ticks (zero strokes -> zero Gen 26 Dark flood!)
    ring_defs = (
        f'<linearGradient id="og" x1="0" y1="0" x2="1" y2="1">'
        f'<stop offset="0" stop-color="{GOLD_HI}"/><stop offset="0.5" stop-color="{GOLD}"/><stop offset="1" stop-color="{GOLD_LO}"/></linearGradient>'
        f'<linearGradient id="ig" x1="0" y1="0" x2="1" y2="1">'
        f'<stop offset="0" stop-color="{FROST}" stop-opacity="0.85"/><stop offset="1" stop-color="{SILVER_LO}" stop-opacity="0.55"/></linearGradient>'
    )
    outer_ring = f'<path d="{annulus_path(430, 417)}" fill="url(#og)" fill-rule="evenodd"/>'
    inner_ring = f'<path d="{annulus_path(186, 179)}" fill="url(#ig)" fill-rule="evenodd"/>'
    # 12 delicate hour ticks nested inside the outer ecliptic ring (cardinals slightly bolder)
    ticks = []
    for h in range(12):
        deg = h * 30
        if h in (4, 5):  # leave breathing space right where the Sun sits (~128 deg)
            continue
        cardinal = (h % 3 == 0)
        r_out = 414.0
        r_in = 374.0 if cardinal else 390.0
        hw = 6.5 if cardinal else 3.8
        a, b = polar(r_out, deg), polar(r_in, deg)
        ticks.append(filled_capsule_el(a, b, hw, "url(#og)", 0.95 if cardinal else 0.65))
    # 48 crisp pearl dots on the lunar orbit (r=308), skipping behind Moon (~232 deg) and Keeper (~305 deg)
    pearls = []
    for i in range(48):
        deg = i * 7.5
        if (218 <= deg <= 246) or (295 <= deg <= 326):
            continue
        px, py = polar(308, deg)
        pearls.append(f'<circle cx="{px:.2f}" cy="{py:.2f}" r="4.8" fill="{SILVER_HI}" fill-opacity="0.82"/>')

    orbits_svg = svg(outer_ring + "".join(ticks) + "".join(pearls) + inner_ring, ring_defs)

    # Celestial bodies riding their orbits
    sx, sy = polar(423, 128)
    mx, my = polar(308, 232)
    sun_svg = svg(
        f'<circle cx="{sx:.1f}" cy="{sy:.1f}" r="60" fill="url(#sun)"/>',
        '<radialGradient id="sun" cx="0.34" cy="0.32" r="0.72">'
        '<stop offset="0" stop-color="#FFF0BC"/><stop offset="0.52" stop-color="#EBA344"/>'
        '<stop offset="1" stop-color="#B04D24"/></radialGradient>',
    )
    moon_svg = crescent(mx, my, 50, 26)
    stars_svg = svg(stars([(220, 195, 1.0, 0.85), (355, 138, 0.7, 0.65), (695, 175, 0.85, 0.8),
                           (815, 315, 1.05, 0.8), (600, 118, 0.6, 0.55), (165, 355, 0.65, 0.55),
                           (845, 455, 0.65, 0.5), (440, 215, 0.5, 0.45)]))

    # Hands + subtle Thermal Spine + 1.4x Temperature Keeper (~156px) perched cleanly on the 10h tip
    hand_defs = (
        metal_defs("hd", GOLD_HI, GOLD_LO)
        + '<linearGradient id="coat" x1="0" y1="0" x2="1" y2="1">'
          '<stop offset="0" stop-color="#8DBBF2"/><stop offset="1" stop-color="#3B72C4"/></linearGradient>'
        + '<linearGradient id="spine" x1="0" y1="0" x2="1" y2="1">'
          '<stop offset="0" stop-color="#7CB8F5"/><stop offset="1" stop-color="#4A8FE7"/></linearGradient>'
    )
    h_len, h_w = 242.0, 36.0
    m_len, m_w = 368.0, 27.0
    h1, h2 = dauphine(h_len, h_w, HOUR_DEG, tail=h_len * 0.17)
    m1, m2 = dauphine(m_len, m_w, MINUTE_DEG, tail=m_len * 0.14)
    # Narrow Thermal Spine inlay along minute and hour hand centerlines
    hs_a, hs_b = polar(h_len * 0.18, HOUR_DEG), polar(h_len * 0.78, HOUR_DEG)
    ms_a, ms_b = polar(m_len * 0.16, MINUTE_DEG), polar(m_len * 0.82, MINUTE_DEG)
    spines = (
        filled_capsule_el(ms_a, ms_b, 4.5, "url(#spine)")
        + filled_capsule_el(hs_a, hs_b, 5.5, "url(#spine)")
    )
    kx, ky = polar(h_len * 0.96, HOUR_DEG)
    hands_body = (
        f'<polygon points="{m1}" fill="url(#hdL)"/><polygon points="{m2}" fill="url(#hdD)"/>'
        f'<polygon points="{h1}" fill="url(#hdL)"/><polygon points="{h2}" fill="url(#hdD)"/>'
        + spines
        + keeper_refined(kx, ky + 6, 156.0, coat_fill="url(#coat)", accent=VERMILION, face="#EAC19A")
    )
    # Separate Dark/Mono Keeper-aware hands SVG so his scarf/head stays crisp in Lume and Tinted too
    hands_svg_default = svg(hands_body, hand_defs)

    assets = {
        "orbits.svg": orbits_svg,
        "sun_body.svg": sun_svg,
        "moon.svg": moon_svg,
        "sun_halo.svg": sun_glow(sx, sy, 185),
        "stars.svg": stars_svg,
        "hands.svg": hands_svg_default,
        "second.svg": second_svg(372, 7.5, 22),
    }
    groups = [
        group("Hands", [layer("Second", "second.svg", tinted=TINT_HI), layer("Hands", "hands.svg", dark=LUME, tinted=TINT_HI)],
              specular="automatic", translucency=0.14, refract=(0.35, 0.3), shadow=("neutral", 0.55), dark_specular="inside"),
        group("Bodies", [layer("Sun", "sun_body.svg", tinted=TINT_HI), layer("Moon", "moon.svg", tinted=TINT_MID)],
              specular="outside", translucency=0.12, refract=(0.55, 0.5), shadow=("layer-color", 0.5)),
        group("Orbits", [layer("Orbits", "orbits.svg", dark=LUME, tinted=TINT_LO)], lighting="combined",
              translucency=0.32, refract=(0.4, 0.38), shadow=("neutral", 0.35)),
        group("Sky", [layer("Stars", "stars.svg", glass=False, hidden_tinted=True, opacity=0.85),
                      layer("Halo", "sun_halo.svg", glass=False, hidden_tinted=True)], specular="off", shadow=None),
    ]
    fill = twilight_fill("display-p3:0.13,0.17,0.39,1.0", "display-p3:0.02,0.03,0.08,1.0",
                         "display-p3:0.035,0.04,0.10,1.0", "display-p3:0.0,0.0,0.02,1.0")
    return "Celestial Orrery", assets, groups, fill


VARIANTS = {"A": variant_a, "B": variant_b, "C": variant_c, "D": variant_d}

RENDERS = [
    # (file stem, rendition, generation, points, scale)
    *[(f"g27_{r}", r, 27, 512, 2) for r in ("Default", "Dark", "ClearLight", "ClearDark", "TintedLight", "TintedDark")],
    ("g26_Default", "Default", 26, 512, 2),
    ("g26_Dark", "Dark", 26, 512, 2),
    *[(f"g27_{r}_{pt}pt", r, 27, pt, 3) for r in ("Default", "Dark") for pt in (60, 40, 29)],
]


def build(key):
    name, assets, groups, fill = VARIANTS[key]()
    vdir = ROOT / "variants" / key
    shutil.rmtree(vdir, ignore_errors=True)
    bundle = vdir / "AppIcon.icon"
    (bundle / "Assets").mkdir(parents=True)
    for fname, content in assets.items():
        (bundle / "Assets" / fname).write_text(content)
    doc = {
        "color-space-for-untagged-svg-colors": "display-p3",
        "fill-specializations": fill,
        "groups": groups,
        "supported-platforms": {"squares": ["iOS"]},
    }
    (bundle / "icon.json").write_text(json.dumps(doc, indent=2))

    ir = subprocess.run([ICTOOL, str(bundle), "--export-intermediate-representation", "--output-directory",
                         str(vdir / "ir"), "--platform", "iOS"], capture_output=True, text=True)
    shutil.rmtree(vdir / "ir", ignore_errors=True)
    diagnostics = ir.stdout.strip()

    renders = vdir / "renders"
    renders.mkdir()

    def render(spec):
        stem, rend, gen, pt, scale = spec
        cmd = [ICTOOL, str(bundle), "--export-image", "--output-file", str(renders / f"{stem}.png"), "--platform", "iOS",
               "--rendition", rend, "--width", str(pt), "--height", str(pt), "--scale", str(scale),
               "--design-generation", str(gen)]
        if rend.startswith("Tinted"):
            cmd += ["--tint-color", "0.58", "--tint-strength", "0.75"]
        r = subprocess.run(cmd, capture_output=True, text=True)
        return stem, r.returncode, (r.stderr or r.stdout).strip()

    with ThreadPoolExecutor(6) as pool:
        results = list(pool.map(render, RENDERS))
    failures = [(s, e) for s, rc, e in results if rc != 0]
    return key, name, diagnostics, failures


if __name__ == "__main__":
    manifest = {}
    for key in VARIANTS:
        k, name, diag, failures = build(key)
        manifest[k] = {"name": name, "diagnostics": diag, "failures": failures}
        print(k, name, "| diagnostics:", diag.replace("\n", " ")[:200], "| failures:", failures)
    (ROOT / "manifest.json").write_text(json.dumps(manifest, indent=2))
