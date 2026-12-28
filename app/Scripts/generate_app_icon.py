#!/usr/bin/env python3
"""Generate PangmiClock's Liquid Glass AppIcon.icon bundle (Celestial Orrery).

Outputs app/Resources/AppIcon.icon/{icon.json,Assets/*.svg} and validates it
against Apple's Icon Composer CLI (`ictool --export-intermediate-representation`).

Usage:
    python3 app/Scripts/generate_app_icon.py
"""
import json
import math
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

APP_DIR = Path(__file__).resolve().parent.parent
BUNDLE = APP_DIR / "Resources" / "AppIcon.icon"
ICTOOL = "/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"

C = 512.0  # 1024x1024 iOS/iPadOS artboard center

GOLD = "#C4A15A"
GOLD_HI = "#F3DFA6"
GOLD_LO = "#8A6B2E"
VERMILION = "#C84B31"
SILVER_HI = "#F4F7FB"
SILVER_LO = "#9AA6B8"
FROST = "#CFE6FF"

LUME = "display-p3:0.84,0.95,1.0,1.0"
TINT_HI = "extended-gray:0.96,1.0"
TINT_MID = "extended-gray:0.72,1.0"
TINT_LO = "extended-gray:0.48,1.0"

# Classic gallery 10:10 pose; second hand parked clear near 6h.
HOUR_DEG = (10 + 10 / 60) * 30 - 360  # -55 deg
MINUTE_DEG = 60.0
SECOND_DEG = 168.0


def svg(body: str, defs: str = "") -> str:
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">'
        f"<defs>{defs}</defs>{body}</svg>\n"
    )


def polar(r: float, deg: float, cx: float = C, cy: float = C):
    a = math.radians(deg)
    return cx + r * math.sin(a), cy - r * math.cos(a)


def pts(points) -> str:
    return " ".join(f"{x:.2f},{y:.2f}" for x, y in points)


def annulus_path(r_outer: float, r_inner: float, cx: float = C, cy: float = C) -> str:
    """Filled annular ring (evenodd winding) so solid dark/tinted overrides never flood the center."""
    return (
        f"M{cx - r_outer:.2f},{cy:.2f} "
        f"A{r_outer:.2f},{r_outer:.2f} 0 1,0 {cx + r_outer:.2f},{cy:.2f} "
        f"A{r_outer:.2f},{r_outer:.2f} 0 1,0 {cx - r_outer:.2f},{cy:.2f} Z "
        f"M{cx - r_inner:.2f},{cy:.2f} "
        f"A{r_inner:.2f},{r_inner:.2f} 0 1,1 {cx + r_inner:.2f},{cy:.2f} "
        f"A{r_inner:.2f},{r_inner:.2f} 0 1,1 {cx - r_inner:.2f},{cy:.2f} Z"
    )


def capsule_el(a, b, half_w: float, fill: str, opacity: float = 1.0) -> str:
    """Filled rounded baton as a rotated <rect rx> (always convex, safe under solid fill overrides)."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    length = math.hypot(dx, dy)
    cx, cy = (a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5
    ang = math.degrees(math.atan2(dy, dx))
    op = f' fill-opacity="{opacity}"' if opacity < 1.0 else ""
    return (
        f'<rect x="{cx - length * 0.5 - half_w:.2f}" y="{cy - half_w:.2f}" '
        f'width="{length + 2 * half_w:.2f}" height="{2 * half_w:.2f}" rx="{half_w:.2f}" '
        f'fill="{fill}"{op} transform="rotate({ang:.2f} {cx:.2f} {cy:.2f})"/>'
    )


def dauphine(length: float, width: float, deg: float, tail: float, waist: float = 0.18):
    """Faceted Dauphine hand split into lit and shaded half-polygons."""
    tip = polar(length, deg)
    back = polar(-tail, deg)
    half_angle = math.degrees(math.atan2(width, length * waist))
    waist_r = math.hypot(length * waist, width)
    left = polar(waist_r, deg - half_angle)
    right = polar(waist_r, deg + half_angle)
    return pts([back, left, tip]), pts([back, right, tip])


def keeper_svg_group(x: float, y: float, height: float) -> str:
    """Upright Temperature Keeper automaton standing at (x, y) on the 10h Hour Hand tip."""
    u = height / 1.65

    def P(px: float, py: float):
        return x + px * u, y + py * u

    coat = pts([P(-0.42, -0.76), P(-0.52, -0.08), P(0.52, -0.08), P(0.42, -0.76)])
    boots = (
        f'<ellipse cx="{P(-0.22, -0.03)[0]:.1f}" cy="{P(0, -0.03)[1]:.1f}" rx="{0.17 * u:.1f}" ry="{0.075 * u:.1f}" fill="url(#coat)"/>'
        f'<ellipse cx="{P(0.22, -0.03)[0]:.1f}" cy="{P(0, -0.03)[1]:.1f}" rx="{0.17 * u:.1f}" ry="{0.075 * u:.1f}" fill="url(#coat)"/>'
    )
    head = P(0, -1.08)
    beanie = (
        f'<path d="M{P(-0.33, -1.14)[0]:.1f},{P(0, -1.14)[1]:.1f} '
        f'A{0.33 * u:.1f},{0.33 * u:.1f} 0 0 1 {P(0.33, -1.14)[0]:.1f},{P(0, -1.14)[1]:.1f} Z" fill="{VERMILION}"/>'
        f'<circle cx="{P(0, -1.52)[0]:.1f}" cy="{P(0, -1.52)[1]:.1f}" r="{0.105 * u:.1f}" fill="{VERMILION}"/>'
    )
    scarf = (
        f'<rect x="{P(-0.39, -0.87)[0]:.1f}" y="{P(0, -0.87)[1]:.1f}" width="{0.78 * u:.1f}" height="{0.14 * u:.1f}" rx="{0.06 * u:.1f}" fill="{VERMILION}"/>'
        f'<rect x="{P(0.13, -0.80)[0]:.1f}" y="{P(0, -0.80)[1]:.1f}" width="{0.14 * u:.1f}" height="{0.38 * u:.1f}" rx="{0.05 * u:.1f}" fill="{VERMILION}"/>'
    )
    return (
        f'<polygon points="{coat}" fill="url(#coat)"/>'
        f"{boots}"
        f'<circle cx="{head[0]:.1f}" cy="{head[1]:.1f}" r="{0.27 * u:.1f}" fill="#EAC19A"/>'
        f"{scarf}{beanie}"
    )


def build_assets() -> dict[str, str]:
    # 1. Orbit rings, cardinal/hour ticks, and pearl lunar track (all filled paths)
    ring_defs = (
        f'<linearGradient id="og" x1="0" y1="0" x2="1" y2="1">'
        f'<stop offset="0" stop-color="{GOLD_HI}"/><stop offset="0.5" stop-color="{GOLD}"/><stop offset="1" stop-color="{GOLD_LO}"/></linearGradient>'
        f'<linearGradient id="ig" x1="0" y1="0" x2="1" y2="1">'
        f'<stop offset="0" stop-color="{FROST}" stop-opacity="0.85"/><stop offset="1" stop-color="{SILVER_LO}" stop-opacity="0.55"/></linearGradient>'
    )
    outer_ring = f'<path d="{annulus_path(430, 417)}" fill="url(#og)" fill-rule="evenodd"/>'
    inner_ring = f'<path d="{annulus_path(186, 179)}" fill="url(#ig)" fill-rule="evenodd"/>'

    ticks = []
    for h in range(12):
        if h in (4, 5):  # leave open space around the Sun orb at 128 deg
            continue
        cardinal = (h % 3 == 0)
        a, b = polar(414.0, h * 30), polar(374.0 if cardinal else 390.0, h * 30)
        ticks.append(capsule_el(a, b, 6.5 if cardinal else 3.8, "url(#og)", 0.95 if cardinal else 0.65))

    pearls = []
    for i in range(48):
        deg = i * 7.5
        if (218 <= deg <= 246) or (295 <= deg <= 326):  # clearance behind Moon and Keeper
            continue
        px, py = polar(308, deg)
        pearls.append(f'<circle cx="{px:.2f}" cy="{py:.2f}" r="4.8" fill="{SILVER_HI}" fill-opacity="0.82"/>')

    orbits_svg = svg(outer_ring + "".join(ticks) + "".join(pearls) + inner_ring, ring_defs)

    # 2. Celestial bodies & Sky Dome accents
    sx, sy = polar(423, 128)
    mx, my = polar(308, 232)
    sun_svg = svg(
        f'<circle cx="{sx:.1f}" cy="{sy:.1f}" r="60" fill="url(#sun)"/>',
        '<radialGradient id="sun" cx="0.34" cy="0.32" r="0.72">'
        '<stop offset="0" stop-color="#FFF0BC"/><stop offset="0.52" stop-color="#EBA344"/>'
        '<stop offset="1" stop-color="#B04D24"/></radialGradient>',
    )
    moon_defs = (
        f'<linearGradient id="mn" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{SILVER_HI}"/><stop offset="1" stop-color="{SILVER_LO}"/></linearGradient>'
        f'<mask id="mnm"><rect width="1024" height="1024" fill="white"/><circle cx="{mx + 26:.1f}" cy="{my - 26 * 0.35:.1f}" r="{50 * 0.92:.1f}" fill="black"/></mask>'
    )
    moon_svg = svg(f'<circle cx="{mx:.1f}" cy="{my:.1f}" r="50" fill="url(#mn)" mask="url(#mnm)"/>', moon_defs)

    halo_defs = (
        '<radialGradient id="sg" cx="0.5" cy="0.5" r="0.5">'
        '<stop offset="0" stop-color="#FFD98A" stop-opacity="0.95"/>'
        '<stop offset="0.35" stop-color="#E8A04A" stop-opacity="0.45"/>'
        '<stop offset="1" stop-color="#C84B31" stop-opacity="0"/></radialGradient>'
    )
    halo_svg = svg(f'<circle cx="{sx:.1f}" cy="{sy:.1f}" r="185" fill="url(#sg)"/>', halo_defs)

    star_pts = [
        (220, 195, 1.0, 0.85), (355, 138, 0.7, 0.65), (695, 175, 0.85, 0.8),
        (815, 315, 1.05, 0.8), (600, 118, 0.6, 0.55), (165, 355, 0.65, 0.55),
        (845, 455, 0.65, 0.5), (440, 215, 0.5, 0.45),
    ]
    stars_svg = svg("".join(f'<circle cx="{x}" cy="{y}" r="{rr * 3.2:.2f}" fill="#FFFFFF" fill-opacity="{o}"/>' for x, y, rr, o in star_pts))

    # 3. Main Hands + cobalt Thermal Spine + 1.4x Temperature Keeper
    hand_defs = (
        f'<linearGradient id="hdL" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{GOLD_HI}"/><stop offset="1" stop-color="{GOLD_LO}"/></linearGradient>'
        f'<linearGradient id="hdD" x1="1" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{GOLD_LO}"/><stop offset="1" stop-color="{GOLD_HI}" stop-opacity="0.85"/></linearGradient>'
        '<linearGradient id="coat" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#8DBBF2"/><stop offset="1" stop-color="#3B72C4"/></linearGradient>'
        '<linearGradient id="spine" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#7CB8F5"/><stop offset="1" stop-color="#4A8FE7"/></linearGradient>'
    )
    h_len, h_w = 242.0, 36.0
    m_len, m_w = 368.0, 27.0
    h1, h2 = dauphine(h_len, h_w, HOUR_DEG, tail=h_len * 0.17)
    m1, m2 = dauphine(m_len, m_w, MINUTE_DEG, tail=m_len * 0.14)
    spines = (
        capsule_el(polar(m_len * 0.16, MINUTE_DEG), polar(m_len * 0.82, MINUTE_DEG), 4.5, "url(#spine)")
        + capsule_el(polar(h_len * 0.18, HOUR_DEG), polar(h_len * 0.78, HOUR_DEG), 5.5, "url(#spine)")
    )
    kx, ky = polar(h_len * 0.96, HOUR_DEG)
    hands_svg = svg(
        f'<polygon points="{m1}" fill="url(#hdL)"/><polygon points="{m2}" fill="url(#hdD)"/>'
        f'<polygon points="{h1}" fill="url(#hdL)"/><polygon points="{h2}" fill="url(#hdD)"/>'
        + spines
        + keeper_svg_group(kx, ky + 6, 156.0),
        hand_defs,
    )

    # 4. Vermilion Weather Second Hand + center pinion
    sec_len, sec_w, cw_r = 372.0, 7.5, 22.0
    tip = polar(sec_len, SECOND_DEG)
    back = polar(-sec_len * 0.28, SECOND_DEG)
    cw = polar(-sec_len * 0.22, SECOND_DEG)
    l1 = polar(sec_w, SECOND_DEG - 90)
    l2 = polar(sec_w, SECOND_DEG + 90)
    shaft = pts([
        (l1[0] - C + back[0], l1[1] - C + back[1]),
        (l1[0] - C + tip[0], l1[1] - C + tip[1]),
        (l2[0] - C + tip[0], l2[1] - C + tip[1]),
        (l2[0] - C + back[0], l2[1] - C + back[1]),
    ])
    second_svg = svg(
        f'<polygon points="{shaft}" fill="{VERMILION}"/>'
        f'<circle cx="{cw[0]:.1f}" cy="{cw[1]:.1f}" r="{cw_r:.1f}" fill="{VERMILION}"/>'
        f'<circle cx="{C}" cy="{C}" r="{sec_w * 4.2:.1f}" fill="{VERMILION}"/>'
        f'<circle cx="{C}" cy="{C}" r="{sec_w * 1.8:.1f}" fill="{GOLD_HI}"/>'
    )

    return {
        "orbits.svg": orbits_svg,
        "sun_body.svg": sun_svg,
        "moon.svg": moon_svg,
        "sun_halo.svg": halo_svg,
        "stars.svg": stars_svg,
        "hands.svg": hands_svg,
        "second.svg": second_svg,
    }


def build_icon_json() -> dict:
    return {
        "color-space-for-untagged-svg-colors": "display-p3",
        "fill-specializations": [
            {
                "value": {
                    "linear-gradient": [
                        "display-p3:0.13,0.17,0.39,1.0",
                        "display-p3:0.02,0.03,0.08,1.0",
                    ],
                    "orientation": {
                        "start": {"x": 0.5, "y": 0.0},
                        "stop": {"x": 0.5, "y": 1.0},
                    },
                }
            },
            {
                "appearance": "dark",
                "value": {
                    "linear-gradient": [
                        "display-p3:0.035,0.04,0.10,1.0",
                        "display-p3:0.0,0.0,0.02,1.0",
                    ],
                    "orientation": {
                        "start": {"x": 0.5, "y": 0.0},
                        "stop": {"x": 0.5, "y": 1.0},
                    },
                },
            },
        ],
        "groups": [
            {
                "name": "Hands",
                "lighting": "individual",
                "specular-specializations": [
                    {"value": "automatic"},
                    {"appearance": "dark", "value": "inside"},
                ],
                "translucency": {"enabled": True, "value": 0.14},
                "refractivity": {"enabled": True, "strength": 0.35, "depth": 0.3},
                "shadow": {"kind": "neutral", "opacity": 0.55},
                "layers": [
                    {
                        "name": "Second",
                        "image-name": "second.svg",
                        "glass": True,
                        "fill-specializations": [
                            {"value": "automatic"},
                            {"appearance": "tinted", "value": {"solid": TINT_HI}},
                        ],
                    },
                    {
                        "name": "Hands",
                        "image-name": "hands.svg",
                        "glass": True,
                        "fill-specializations": [
                            {"value": "automatic"},
                            {"appearance": "dark", "value": {"solid": LUME}},
                            {"appearance": "tinted", "value": {"solid": TINT_HI}},
                        ],
                    },
                ],
            },
            {
                "name": "Bodies",
                "lighting": "individual",
                "specular": "outside",
                "translucency": {"enabled": True, "value": 0.12},
                "refractivity": {"enabled": True, "strength": 0.55, "depth": 0.5},
                "shadow": {"kind": "layer-color", "opacity": 0.5},
                "layers": [
                    {
                        "name": "Sun",
                        "image-name": "sun_body.svg",
                        "glass": True,
                        "fill-specializations": [
                            {"value": "automatic"},
                            {"appearance": "tinted", "value": {"solid": TINT_HI}},
                        ],
                    },
                    {
                        "name": "Moon",
                        "image-name": "moon.svg",
                        "glass": True,
                        "fill-specializations": [
                            {"value": "automatic"},
                            {"appearance": "tinted", "value": {"solid": TINT_MID}},
                        ],
                    },
                ],
            },
            {
                "name": "Orbits",
                "lighting": "combined",
                "specular": "automatic",
                "translucency": {"enabled": True, "value": 0.32},
                "refractivity": {"enabled": True, "strength": 0.4, "depth": 0.38},
                "shadow": {"kind": "neutral", "opacity": 0.35},
                "layers": [
                    {
                        "name": "Orbits",
                        "image-name": "orbits.svg",
                        "glass": True,
                        "fill-specializations": [
                            {"value": "automatic"},
                            {"appearance": "dark", "value": {"solid": LUME}},
                            {"appearance": "tinted", "value": {"solid": TINT_LO}},
                        ],
                    }
                ],
            },
            {
                "name": "Sky",
                "lighting": "individual",
                "specular": "off",
                "layers": [
                    {
                        "name": "Stars",
                        "image-name": "stars.svg",
                        "glass": False,
                        "opacity": 0.85,
                        "hidden-specializations": [
                            {"value": False},
                            {"appearance": "tinted", "value": True},
                        ],
                    },
                    {
                        "name": "Halo",
                        "image-name": "sun_halo.svg",
                        "glass": False,
                        "hidden-specializations": [
                            {"value": False},
                            {"appearance": "tinted", "value": True},
                        ],
                    },
                ],
            },
        ],
        "supported-platforms": {"squares": ["iOS"]},
    }


def main() -> int:
    shutil.rmtree(BUNDLE, ignore_errors=True)
    assets_dir = BUNDLE / "Assets"
    assets_dir.mkdir(parents=True)

    for name, content in build_assets().items():
        (assets_dir / name).write_text(content, encoding="utf-8")
    (BUNDLE / "icon.json").write_text(json.dumps(build_icon_json(), indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {BUNDLE}")

    if Path(ICTOOL).exists():
        with tempfile.TemporaryDirectory() as tmp:
            proc = subprocess.run(
                [ICTOOL, str(BUNDLE), "--export-intermediate-representation", "--output-directory", tmp, "--platform", "iOS"],
                capture_output=True,
                text=True,
            )
            if proc.returncode != 0:
                print(proc.stderr or proc.stdout, file=sys.stderr)
                return proc.returncode
            out = proc.stdout.strip()
            if out:
                parsed = json.loads(out)
                diags = parsed.get("diagnostics", [])
                if diags:
                    print(f"ictool diagnostics: {diags}", file=sys.stderr)
                    return 1
            print("ictool IR validation: 0 diagnostics")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
