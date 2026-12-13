#!/usr/bin/env python3
"""Reproducible zero-dependency pixel-art (32x32 PNG) and retro SFX (WAV) generator
for Echoes of the Wild.

Run from the repository root:
    py tools/generate_assets.py
"""

from __future__ import annotations

import argparse
import math
import os
import struct
import wave
import zlib
from pathlib import Path
from typing import Dict, List, Tuple

Color = Tuple[int, int, int, int]

ROOT = Path(__file__).resolve().parent.parent
TILES_DIR = ROOT / "assets" / "tiles"
SPRITES_DIR = ROOT / "assets" / "sprites"
AUDIO_DIR = ROOT / "assets" / "audio"

TILE_SIZE = 32


# ---------------------------------------------------------------------------
# Minimal pure-Python RGBA PNG encoder
# ---------------------------------------------------------------------------

def _png_chunk(chunk_type: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(chunk_type + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + chunk_type + data + struct.pack(">I", crc)


def write_png(path: Path, width: int, height: int, pixels: List[List[Color]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    raw = bytearray()
    for y in range(height):
        raw.append(0)  # filter type 0 (None)
        row = pixels[y]
        for x in range(width):
            r, g, b, a = row[x]
            raw.extend((r, g, b, a))

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), level=9)
    png_bytes = (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", idat)
        + _png_chunk(b"IEND", b"")
    )
    path.write_bytes(png_bytes)


def make_canvas(bg: Color = (0, 0, 0, 0), size: int = TILE_SIZE) -> List[List[Color]]:
    return [[bg for _ in range(size)] for _ in range(size)]


def set_px(canvas: List[List[Color]], x: int, y: int, color: Color) -> None:
    if 0 <= y < len(canvas) and 0 <= x < len(canvas[0]):
        canvas[y][x] = color


def fill_rect(canvas: List[List[Color]], x0: int, y0: int, w: int, h: int, color: Color) -> None:
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            set_px(canvas, x, y, color)


def fill_circle(canvas: List[List[Color]], cx: float, cy: float, r: float, color: Color) -> None:
    r2 = r * r
    for y in range(len(canvas)):
        for x in range(len(canvas[0])):
            dx = x + 0.5 - cx
            dy = y + 0.5 - cy
            if dx * dx + dy * dy <= r2:
                canvas[y][x] = color


def deterministic_hash(x: int, y: int, salt: int) -> int:
    n = (x * 374761393 + y * 668265263 + salt * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return (n ^ (n >> 16)) & 0xFFFFFFFF


def add_dither(canvas: List[List[Color]], colors: List[Color], salt: int, chance_pct: int = 25) -> None:
    for y in range(len(canvas)):
        for x in range(len(canvas[0])):
            h = deterministic_hash(x, y, salt)
            if (h % 100) < chance_pct:
                canvas[y][x] = colors[(h >> 8) % len(colors)]


# ---------------------------------------------------------------------------
# 32x32 Tile Generators
# ---------------------------------------------------------------------------

def gen_grass() -> List[List[Color]]:
    c = make_canvas((78, 134, 62, 255))
    add_dither(c, [(68, 122, 54, 255), (88, 146, 70, 255), (72, 128, 58, 255)], salt=11, chance_pct=30)
    # Small grass blades
    for bx, by in [(5, 7), (14, 12), (23, 6), (9, 22), (20, 25), (27, 17)]:
        set_px(c, bx, by, (108, 166, 82, 255))
        set_px(c, bx, by + 1, (58, 108, 46, 255))
    return c


def gen_meadow_flower() -> List[List[Color]]:
    c = gen_grass()
    flowers = [
        (8, 9, (242, 214, 78, 255)),
        (21, 14, (235, 118, 132, 255)),
        (13, 24, (245, 245, 232, 255)),
    ]
    for fx, fy, petal in flowers:
        set_px(c, fx, fy - 1, petal)
        set_px(c, fx, fy + 1, petal)
        set_px(c, fx - 1, fy, petal)
        set_px(c, fx + 1, fy, petal)
        set_px(c, fx, fy, (250, 185, 52, 255))
    return c


def gen_forest_floor() -> List[List[Color]]:
    c = make_canvas((56, 104, 52, 255))
    add_dither(c, [(48, 92, 46, 255), (66, 116, 58, 255), (84, 74, 52, 255)], salt=23, chance_pct=28)
    return c


def gen_wild_mushroom() -> List[List[Color]]:
    c = gen_forest_floor()
    # Two cozy spotted woodland mushrooms on forest floor
    mushrooms = [(10, 17, 4), (21, 22, 3)]
    for mx, my, r in mushrooms:
        # Stem
        fill_rect(c, mx - 1, my, 3, 5, (238, 228, 205, 255))
        fill_rect(c, mx + 1, my, 1, 5, (205, 192, 168, 255))
        # Red cap
        fill_circle(c, mx + 0.5, my - 1.5, float(r), (206, 62, 54, 255))
        # White spots
        set_px(c, mx - 1, my - 2, (248, 244, 232, 255))
        set_px(c, mx + 2, my - 1, (248, 244, 232, 255))
        set_px(c, mx, my - 3, (248, 244, 232, 255))
    return c


def gen_tree() -> List[List[Color]]:
    c = gen_forest_floor()
    # Trunk
    fill_rect(c, 13, 18, 6, 11, (96, 62, 38, 255))
    fill_rect(c, 14, 18, 2, 11, (118, 78, 48, 255))
    # Canopy shadow + layers
    fill_circle(c, 16, 15, 11.5, (30, 68, 34, 255))
    fill_circle(c, 16, 13, 10.2, (44, 98, 46, 255))
    fill_circle(c, 14, 11, 7.5, (62, 128, 56, 255))
    fill_circle(c, 12, 9, 4.0, (86, 152, 72, 255))
    return c


def gen_water() -> List[List[Color]]:
    c = make_canvas((44, 106, 168, 255))
    add_dither(c, [(38, 96, 156, 255), (54, 120, 182, 255)], salt=31, chance_pct=25)
    # Ripples
    for rx, ry, length in [(4, 7, 7), (17, 13, 8), (7, 21, 9), (19, 26, 6)]:
        for i in range(length):
            set_px(c, rx + i, ry, (118, 184, 226, 255))
    return c


def gen_highland_ground() -> List[List[Color]]:
    c = make_canvas((124, 118, 108, 255))
    add_dither(c, [(112, 106, 96, 255), (138, 132, 120, 255), (102, 98, 90, 255)], salt=41, chance_pct=34)
    # Subtle stone speckles
    for sx, sy in [(6, 8), (19, 10), (11, 22), (24, 24)]:
        fill_rect(c, sx, sy, 2, 2, (152, 146, 134, 255))
    return c


def gen_highland_ridge() -> List[List[Color]]:
    c = make_canvas((148, 142, 130, 255))
    add_dither(c, [(136, 130, 118, 255), (164, 158, 144, 255)], salt=47, chance_pct=30)
    # Top highlight & bottom cliff bevel to communicate elevation clearly
    fill_rect(c, 0, 0, 32, 2, (186, 180, 166, 255))
    fill_rect(c, 0, 28, 32, 4, (86, 80, 74, 255))
    fill_rect(c, 0, 26, 32, 2, (110, 104, 96, 255))
    return c


def gen_rock_wall() -> List[List[Color]]:
    c = make_canvas((78, 74, 72, 255))
    add_dither(c, [(66, 62, 60, 255), (92, 88, 84, 255)], salt=53, chance_pct=35)
    # Faceted boulder look
    fill_rect(c, 3, 4, 26, 22, (98, 94, 90, 255))
    fill_rect(c, 5, 5, 22, 6, (124, 120, 114, 255))
    fill_rect(c, 3, 24, 26, 4, (54, 50, 50, 255))
    # Crack
    for i in range(6):
        set_px(c, 14 + (i // 2), 10 + i, (48, 44, 44, 255))
    return c


def gen_ore_vein() -> List[List[Color]]:
    c = gen_rock_wall()
    # Copper/iron metallic glints embedded in rock
    vein_spots = [(9, 10), (10, 11), (11, 10), (20, 15), (21, 16), (19, 16), (12, 20), (13, 21)]
    for vx, vy in vein_spots:
        fill_rect(c, vx, vy, 2, 2, (198, 128, 72, 255))
        set_px(c, vx, vy, (238, 178, 118, 255))
    return c


def gen_homestead_dirt() -> List[List[Color]]:
    c = make_canvas((146, 114, 76, 255))
    add_dither(c, [(134, 102, 66, 255), (158, 126, 86, 255), (124, 96, 62, 255)], salt=61, chance_pct=32)
    return c


def gen_camp_mat() -> List[List[Color]]:
    c = gen_homestead_dirt()
    # Woven bedroll/mat
    fill_rect(c, 5, 7, 22, 18, (82, 50, 34, 255))
    fill_rect(c, 6, 8, 20, 16, (176, 84, 62, 255))
    fill_rect(c, 6, 12, 20, 3, (214, 168, 92, 255))
    fill_rect(c, 6, 18, 20, 2, (214, 168, 92, 255))
    # Pillow at top
    fill_rect(c, 9, 9, 14, 4, (236, 228, 210, 255))
    return c


def gen_dungeon_entrance() -> List[List[Color]]:
    c = gen_highland_ground()
    # Stone archway & dark descending stairs
    fill_rect(c, 4, 4, 24, 24, (74, 70, 74, 255))
    fill_rect(c, 6, 6, 20, 20, (24, 22, 30, 255))
    # Stone steps descending
    for step in range(4):
        y = 10 + step * 4
        shade = 102 - step * 18
        fill_rect(c, 8 + step, y, 16 - step * 2, 2, (shade, shade - 4, shade + 6, 255))
    # Torch glints on pillars
    fill_rect(c, 5, 11, 2, 3, (242, 162, 54, 255))
    fill_rect(c, 25, 11, 2, 3, (242, 162, 54, 255))
    return c


# ---------------------------------------------------------------------------
# 32x32 Sprite Generators (transparent background)
# ---------------------------------------------------------------------------

def gen_player() -> List[List[Color]]:
    c = make_canvas((0, 0, 0, 0))
    # Soft shadow
    fill_circle(c, 16, 27, 7.5, (0, 0, 0, 90))
    # Boots
    fill_rect(c, 11, 24, 4, 4, (72, 46, 30, 255))
    fill_rect(c, 17, 24, 4, 4, (72, 46, 30, 255))
    # Tunic / Cloak
    fill_rect(c, 9, 13, 14, 12, (46, 112, 168, 255))
    fill_rect(c, 10, 14, 12, 9, (64, 138, 198, 255))
    # Belt
    fill_rect(c, 9, 20, 14, 2, (98, 66, 38, 255))
    fill_rect(c, 15, 20, 2, 2, (232, 196, 82, 255))
    # Head
    fill_rect(c, 11, 5, 10, 9, (238, 196, 158, 255))
    # Hair
    fill_rect(c, 10, 4, 12, 4, (84, 52, 34, 255))
    fill_rect(c, 10, 7, 2, 3, (84, 52, 34, 255))
    fill_rect(c, 20, 7, 2, 3, (84, 52, 34, 255))
    # Eyes
    set_px(c, 13, 10, (28, 30, 38, 255))
    set_px(c, 18, 10, (28, 30, 38, 255))
    # Backpack rim
    fill_rect(c, 7, 14, 2, 8, (124, 82, 46, 255))
    return c


def gen_homestead_goat() -> List[List[Color]]:
    c = make_canvas((0, 0, 0, 0))
    # Shadow
    fill_circle(c, 16, 26, 7.5, (0, 0, 0, 85))
    # Legs
    fill_rect(c, 10, 21, 3, 6, (186, 180, 168, 255))
    fill_rect(c, 19, 21, 3, 6, (186, 180, 168, 255))
    fill_rect(c, 10, 26, 3, 2, (74, 66, 62, 255))
    fill_rect(c, 19, 26, 3, 2, (74, 66, 62, 255))
    # Body
    fill_rect(c, 8, 13, 16, 9, (232, 228, 218, 255))
    fill_rect(c, 9, 14, 14, 6, (246, 244, 236, 255))
    # Head (right-facing)
    fill_rect(c, 21, 9, 6, 7, (236, 232, 222, 255))
    # Horns
    fill_rect(c, 21, 6, 2, 3, (148, 132, 108, 255))
    fill_rect(c, 24, 6, 2, 3, (148, 132, 108, 255))
    # Eye & beard
    set_px(c, 25, 11, (32, 32, 36, 255))
    fill_rect(c, 24, 16, 2, 2, (204, 198, 188, 255))
    # Small bell on collar
    fill_rect(c, 20, 15, 2, 3, (184, 64, 56, 255))
    set_px(c, 21, 18, (238, 198, 72, 255))
    return c


# ---------------------------------------------------------------------------
# 32x32 Buildable Structure Generators (v0.7.0)
# ---------------------------------------------------------------------------

def gen_wood_floor() -> List[List[Color]]:
    c = make_canvas((156, 114, 72, 255))
    add_dither(c, [(144, 102, 62, 255), (166, 124, 80, 255)], salt=71, chance_pct=28)
    for y in (0, 8, 16, 24):
        fill_rect(c, 0, y, 32, 1, (108, 74, 44, 255))
    for y, x_off in ((0, 10), (8, 22), (16, 6), (24, 18)):
        fill_rect(c, x_off, y + 1, 1, 7, (112, 78, 48, 255))
        set_px(c, x_off - 2, y + 4, (82, 56, 36, 255))
        set_px(c, x_off + 2, y + 4, (82, 56, 36, 255))
    return c


def gen_wood_wall() -> List[List[Color]]:
    c = make_canvas((86, 56, 34, 255))
    # Top timber beam
    fill_rect(c, 1, 1, 30, 8, (138, 94, 56, 255))
    fill_rect(c, 2, 2, 28, 2, (166, 118, 74, 255))
    # Vertical planks
    for x in range(2, 30, 7):
        fill_rect(c, x, 10, 6, 20, (120, 80, 46, 255))
        fill_rect(c, x + 1, 11, 2, 18, (136, 94, 56, 255))
    # Cross brace
    fill_rect(c, 1, 17, 30, 4, (98, 64, 38, 255))
    fill_rect(c, 2, 18, 28, 1, (148, 104, 64, 255))
    # Border outline
    fill_rect(c, 0, 0, 32, 1, (54, 34, 20, 255))
    fill_rect(c, 0, 31, 32, 1, (54, 34, 20, 255))
    fill_rect(c, 0, 0, 1, 32, (54, 34, 20, 255))
    fill_rect(c, 31, 0, 1, 32, (54, 34, 20, 255))
    return c


def gen_door_closed() -> List[List[Color]]:
    c = gen_wood_floor()
    # Frame
    fill_rect(c, 3, 2, 26, 28, (76, 48, 28, 255))
    # Door panel
    fill_rect(c, 6, 4, 20, 24, (146, 98, 56, 255))
    fill_rect(c, 8, 6, 16, 9, (128, 84, 46, 255))
    fill_rect(c, 8, 17, 16, 9, (128, 84, 46, 255))
    # Iron hinges & brass handle
    fill_rect(c, 6, 7, 3, 3, (74, 78, 86, 255))
    fill_rect(c, 6, 21, 3, 3, (74, 78, 86, 255))
    fill_rect(c, 22, 15, 3, 3, (232, 194, 74, 255))
    return c


def gen_door_open() -> List[List[Color]]:
    c = gen_wood_floor()
    # Side jambs
    fill_rect(c, 3, 2, 4, 28, (76, 48, 28, 255))
    fill_rect(c, 25, 2, 4, 28, (76, 48, 28, 255))
    # Swung-open door leaf on left
    fill_rect(c, 6, 2, 5, 24, (146, 98, 56, 255))
    fill_rect(c, 7, 3, 3, 22, (166, 118, 72, 255))
    set_px(c, 9, 14, (232, 194, 74, 255))
    return c


def gen_storage_chest() -> List[List[Color]]:
    c = make_canvas((0, 0, 0, 0))
    # Shadow
    fill_rect(c, 4, 25, 24, 4, (24, 20, 18, 120))
    # Chest body
    fill_rect(c, 4, 7, 24, 20, (68, 42, 22, 255))
    fill_rect(c, 5, 8, 22, 7, (158, 106, 56, 255))
    fill_rect(c, 6, 9, 20, 3, (178, 124, 68, 255))
    fill_rect(c, 5, 16, 22, 10, (132, 86, 44, 255))
    # Iron bands
    fill_rect(c, 8, 8, 2, 18, (88, 94, 104, 255))
    fill_rect(c, 22, 8, 2, 18, (88, 94, 104, 255))
    # Brass lock clasp
    fill_rect(c, 14, 13, 4, 6, (236, 196, 72, 255))
    fill_rect(c, 15, 16, 2, 2, (92, 68, 24, 255))
    return c


def gen_bed() -> List[List[Color]]:
    c = make_canvas((0, 0, 0, 0))
    # Wooden frame
    fill_rect(c, 4, 3, 24, 26, (94, 60, 34, 255))
    fill_rect(c, 5, 4, 22, 4, (132, 88, 52, 255))
    # Pillow
    fill_rect(c, 7, 8, 18, 6, (238, 234, 222, 255))
    fill_rect(c, 8, 9, 16, 3, (250, 248, 240, 255))
    # Quilt blanket
    fill_rect(c, 6, 14, 20, 13, (168, 56, 62, 255))
    fill_rect(c, 7, 15, 18, 3, (196, 78, 82, 255))
    fill_rect(c, 6, 20, 20, 2, (224, 186, 98, 255))
    return c


def gen_cooking_station() -> List[List[Color]]:
    c = make_canvas((0, 0, 0, 0))
    # Stone hearth ring
    fill_circle(c, 16, 18, 12, (92, 96, 104, 255))
    fill_circle(c, 16, 18, 9, (52, 44, 42, 255))
    # Embers & flame
    fill_circle(c, 16, 19, 6, (216, 86, 36, 255))
    fill_circle(c, 16, 18, 3.5, (248, 196, 62, 255))
    # Iron pot / grill bars
    fill_rect(c, 8, 10, 16, 3, (56, 60, 68, 255))
    fill_rect(c, 11, 6, 10, 7, (68, 74, 84, 255))
    fill_rect(c, 12, 7, 8, 2, (112, 120, 132, 255))
    return c


def gen_workbench() -> List[List[Color]]:
    c = make_canvas((0, 0, 0, 0))
    # Legs
    fill_rect(c, 4, 18, 4, 11, (92, 60, 34, 255))
    fill_rect(c, 24, 18, 4, 11, (92, 60, 34, 255))
    # Tabletop
    fill_rect(c, 2, 7, 28, 13, (78, 48, 26, 255))
    fill_rect(c, 3, 8, 26, 10, (164, 116, 68, 255))
    fill_rect(c, 4, 9, 24, 2, (186, 136, 84, 255))
    # Blueprint & hammer on top
    fill_rect(c, 6, 11, 9, 6, (226, 222, 198, 255))
    fill_rect(c, 7, 13, 7, 1, (76, 112, 168, 255))
    fill_rect(c, 19, 10, 7, 3, (120, 128, 138, 255))
    fill_rect(c, 21, 13, 2, 5, (114, 74, 40, 255))
    return c


def gen_sawmill() -> List[List[Color]]:
    c = make_canvas((0, 0, 0, 0))
    # Wooden frame
    fill_rect(c, 3, 12, 26, 16, (92, 60, 34, 255))
    fill_rect(c, 4, 13, 24, 12, (144, 100, 58, 255))
    # Circular saw blade
    fill_circle(c, 16, 13, 8, (188, 196, 208, 255))
    fill_circle(c, 16, 13, 5, (142, 150, 162, 255))
    fill_circle(c, 16, 13, 2, (74, 78, 86, 255))
    # Cut plank beside blade
    fill_rect(c, 5, 21, 22, 4, (194, 148, 92, 255))
    return c


def gen_furnace() -> List[List[Color]]:
    c = make_canvas((0, 0, 0, 0))
    # Stone body
    fill_rect(c, 4, 4, 24, 24, (74, 78, 86, 255))
    fill_rect(c, 5, 5, 22, 22, (112, 118, 128, 255))
    add_dither(c, [(96, 102, 112, 255), (126, 132, 142, 255)], salt=79, chance_pct=25)
    # Chimney top
    fill_rect(c, 9, 2, 14, 5, (64, 68, 76, 255))
    fill_rect(c, 11, 3, 10, 3, (36, 34, 38, 255))
    # Glowing firebox
    fill_rect(c, 10, 15, 12, 11, (48, 32, 28, 255))
    fill_rect(c, 11, 17, 10, 8, (228, 96, 36, 255))
    fill_rect(c, 13, 19, 6, 5, (252, 208, 76, 255))
    return c


def gen_anvil() -> List[List[Color]]:
    c = make_canvas((0, 0, 0, 0))
    # Timber base
    fill_rect(c, 7, 21, 18, 8, (112, 74, 42, 255))
    # Iron anvil body
    fill_rect(c, 3, 9, 26, 6, (82, 88, 98, 255))
    fill_rect(c, 4, 10, 22, 3, (132, 140, 154, 255))
    fill_rect(c, 10, 15, 12, 6, (68, 74, 84, 255))
    fill_rect(c, 7, 20, 18, 3, (56, 60, 68, 255))
    return c


# ---------------------------------------------------------------------------
# Retro WAV SFX Generators
# ---------------------------------------------------------------------------

def write_wav(path: Path, samples: List[float], sample_rate: int = 22050) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        frames = bytearray()
        for s in samples:
            clamped = max(-1.0, min(1.0, s))
            frames.extend(struct.pack("<h", int(clamped * 32767)))
        wf.writeframes(bytes(frames))


def synth_tone(
    duration: float,
    freq_start: float,
    freq_end: float,
    wave_type: str = "square",
    volume: float = 0.25,
    sample_rate: int = 22050,
) -> List[float]:
    count = int(duration * sample_rate)
    out: List[float] = []
    phase = 0.0
    for i in range(count):
        t = i / max(1, count - 1)
        freq = freq_start + (freq_end - freq_start) * t
        phase += 2.0 * math.pi * freq / sample_rate
        if wave_type == "square":
            val = 1.0 if math.sin(phase) >= 0 else -1.0
        elif wave_type == "triangle":
            val = (2.0 / math.pi) * math.asin(math.sin(phase))
        else:
            val = math.sin(phase)
        env = (1.0 - t) ** 1.3
        out.append(val * volume * env)
    return out


def gen_cavern_floor() -> List[List[Color]]:
    c = make_canvas((48, 46, 56, 255))
    add_dither(c, [(42, 40, 50, 255), (56, 54, 66, 255), (38, 36, 46, 255)], 801, 35)
    for px, py in [(6, 10), (19, 6), (25, 22), (11, 26)]:
        fill_rect(c, px, py, 2, 1, (66, 64, 78, 255))
    return c


def gen_cavern_ledge() -> List[List[Color]]:
    c = make_canvas((68, 66, 80, 255))
    add_dither(c, [(60, 58, 72, 255), (78, 76, 92, 255)], 802, 32)
    fill_rect(c, 0, 0, 32, 3, (104, 102, 120, 255))
    fill_rect(c, 0, 29, 32, 3, (34, 32, 42, 255))
    return c


def gen_cavern_wall() -> List[List[Color]]:
    c = make_canvas((26, 24, 34, 255))
    add_dither(c, [(20, 18, 28, 255), (36, 34, 46, 255), (44, 42, 54, 255)], 803, 40)
    fill_rect(c, 2, 3, 28, 10, (48, 46, 60, 255))
    fill_rect(c, 4, 16, 24, 12, (40, 38, 52, 255))
    fill_rect(c, 2, 3, 28, 2, (68, 66, 82, 255))
    return c


def gen_dungeon_stairs_up() -> List[List[Color]]:
    c = gen_cavern_floor()
    fill_rect(c, 4, 4, 24, 24, (74, 70, 82, 255))
    fill_rect(c, 6, 6, 20, 20, (112, 106, 92, 255))
    for i in range(4):
        y = 8 + i * 4
        shade = 190 - i * 24
        fill_rect(c, 8, y, 16, 3, (shade, shade - 8, shade - 22, 255))
    # Warm daylight glow at top of stairs
    fill_rect(c, 10, 6, 12, 3, (236, 224, 164, 255))
    return c


def gen_dungeon_stairs_down() -> List[List[Color]]:
    c = gen_cavern_floor()
    # Dark-tinted stone rim matching cavern masonry
    fill_rect(c, 4, 4, 24, 24, (54, 52, 66, 255))
    fill_rect(c, 6, 6, 20, 20, (32, 30, 44, 255))
    # Descending stone steps narrowing into cool abyssal depth
    for i in range(4):
        y = 7 + i * 4
        inset = 8 + i
        width = 16 - i * 2
        shade = 148 - i * 26
        fill_rect(c, inset, y, width, 3, (shade - 10, shade - 6, shade + 12, 255))
    # Deep indigo/cyan abyssal pit at bottom of stairwell
    fill_rect(c, 11, 22, 10, 4, (16, 20, 36, 255))
    fill_rect(c, 12, 23, 8, 2, (36, 64, 96, 255))
    return c


def gen_treasure_chest() -> List[List[Color]]:
    c = gen_cavern_floor()
    fill_rect(c, 5, 10, 22, 16, (124, 76, 36, 255))
    fill_rect(c, 6, 11, 20, 6, (152, 96, 46, 255))
    fill_rect(c, 5, 16, 22, 2, (220, 186, 64, 255))
    fill_rect(c, 5, 10, 22, 2, (212, 174, 58, 255))
    fill_rect(c, 5, 24, 22, 2, (196, 158, 52, 255))
    fill_rect(c, 14, 15, 4, 5, (248, 220, 92, 255))
    fill_rect(c, 15, 17, 2, 2, (58, 42, 20, 255))
    return c


def gen_treasure_chest_open() -> List[List[Color]]:
    c = gen_cavern_floor()
    fill_rect(c, 5, 8, 22, 6, (98, 60, 28, 255))
    fill_rect(c, 5, 14, 22, 12, (118, 72, 34, 255))
    fill_rect(c, 7, 15, 18, 6, (44, 34, 26, 255))
    fill_rect(c, 5, 14, 22, 2, (186, 150, 56, 255))
    fill_rect(c, 5, 24, 22, 2, (168, 134, 48, 255))
    return c


def gen_forest_slime() -> List[List[Color]]:
    c = make_canvas((0, 0, 0, 0))
    fill_circle(c, 16.0, 20.0, 9.5, (48, 172, 86, 255))
    fill_circle(c, 16.0, 18.0, 8.0, (74, 212, 112, 255))
    fill_rect(c, 8, 22, 16, 5, (40, 148, 74, 255))
    # Glossy highlight
    fill_rect(c, 11, 13, 3, 2, (184, 252, 198, 255))
    # Eyes
    fill_rect(c, 12, 18, 2, 3, (22, 46, 28, 255))
    fill_rect(c, 18, 18, 2, 3, (22, 46, 28, 255))
    return c


def gen_goblin_raider() -> List[List[Color]]:
    c = make_canvas((0, 0, 0, 0))
    # Cloak / body
    fill_rect(c, 10, 15, 12, 11, (114, 58, 44, 255))
    fill_rect(c, 11, 25, 4, 4, (72, 46, 36, 255))
    fill_rect(c, 17, 25, 4, 4, (72, 46, 36, 255))
    # Goblin head & pointed ears
    fill_circle(c, 16.0, 11.0, 5.5, (108, 168, 78, 255))
    fill_rect(c, 6, 10, 5, 2, (94, 150, 68, 255))
    fill_rect(c, 21, 10, 5, 2, (94, 150, 68, 255))
    # Red eyes
    fill_rect(c, 13, 10, 2, 2, (236, 68, 56, 255))
    fill_rect(c, 17, 10, 2, 2, (236, 68, 56, 255))
    # Dagger in hand
    fill_rect(c, 22, 14, 2, 8, (196, 206, 218, 255))
    fill_rect(c, 21, 21, 4, 2, (148, 112, 56, 255))
    return c


def gen_cave_golem() -> List[List[Color]]:
    c = make_canvas((0, 0, 0, 0))
    # Heavy stone torso & shoulders
    fill_rect(c, 6, 9, 20, 14, (112, 110, 124, 255))
    fill_rect(c, 4, 11, 5, 12, (92, 90, 104, 255))
    fill_rect(c, 23, 11, 5, 12, (92, 90, 104, 255))
    fill_rect(c, 8, 22, 6, 7, (84, 82, 96, 255))
    fill_rect(c, 18, 22, 6, 7, (84, 82, 96, 255))
    # Head + glowing amber core/eyes
    fill_rect(c, 11, 4, 10, 7, (128, 126, 142, 255))
    fill_rect(c, 13, 6, 2, 2, (250, 194, 68, 255))
    fill_rect(c, 17, 6, 2, 2, (250, 194, 68, 255))
    fill_rect(c, 14, 14, 4, 4, (242, 152, 52, 255))
    return c


def _gen_tilled_soil_base(salt: int) -> List[List[Color]]:
    c = make_canvas((0, 0, 0, 0))
    # Tilled garden bed inset with furrowed dark soil rows
    fill_rect(c, 2, 2, 28, 28, (96, 64, 40, 255))
    fill_rect(c, 3, 3, 26, 26, (112, 76, 48, 255))
    for fy in (7, 13, 19, 25):
        fill_rect(c, 4, fy, 24, 2, (80, 52, 32, 255))
        fill_rect(c, 4, fy - 1, 24, 1, (128, 88, 56, 255))
    for y in range(4, 28):
        for x in range(4, 28):
            h = deterministic_hash(x, y, salt)
            if (h % 100) < 12:
                c[y][x] = (92, 62, 38, 255)
    return c


def gen_crop_wheat(stage: int) -> List[List[Color]]:
    c = _gen_tilled_soil_base(701 + stage)
    if stage == 0:
        # Planted wheat seeds in furrows
        for sx, sy in [(8, 8), (15, 8), (22, 8), (10, 14), (18, 14), (8, 20), (16, 20), (23, 20)]:
            fill_rect(c, sx, sy, 2, 2, (214, 188, 112, 255))
    elif stage == 1:
        # Small bright green sprouts
        for sx, sy in [(8, 10), (15, 9), (22, 10), (10, 18), (18, 17), (23, 19), (12, 24), (20, 24)]:
            fill_rect(c, sx, sy - 3, 2, 4, (98, 182, 74, 255))
            set_px(c, sx - 1, sy - 2, (124, 206, 92, 255))
    elif stage == 2:
        # Tall green-gold stalks
        for sx in (7, 12, 17, 22):
            for base_y in (15, 25):
                fill_rect(c, sx, base_y - 8, 2, 8, (112, 176, 68, 255))
                fill_rect(c, sx, base_y - 10, 2, 3, (196, 192, 84, 255))
    else:
        # Mature golden wheat sheaves
        for sx in (6, 11, 16, 21, 25):
            for base_y in (16, 26):
                fill_rect(c, sx, base_y - 9, 2, 9, (198, 164, 58, 255))
                fill_rect(c, sx - 1, base_y - 12, 3, 4, (242, 208, 86, 255))
                set_px(c, sx, base_y - 13, (255, 232, 132, 255))
    return c


def gen_crop_carrot(stage: int) -> List[List[Color]]:
    c = _gen_tilled_soil_base(721 + stage)
    if stage == 0:
        for sx, sy in [(9, 8), (16, 8), (22, 8), (11, 14), (19, 14), (9, 20), (17, 20), (23, 20)]:
            fill_rect(c, sx, sy, 2, 2, (176, 132, 88, 255))
    elif stage == 1:
        for sx, sy in [(9, 11), (18, 11), (12, 19), (21, 19), (15, 25)]:
            fill_rect(c, sx, sy - 3, 2, 3, (74, 168, 66, 255))
            set_px(c, sx - 1, sy - 4, (104, 198, 88, 255))
            set_px(c, sx + 2, sy - 4, (104, 198, 88, 255))
    elif stage == 2:
        for sx, sy in [(8, 12), (18, 12), (11, 22), (21, 22)]:
            fill_rect(c, sx - 1, sy - 6, 4, 5, (64, 162, 62, 255))
            fill_rect(c, sx, sy - 8, 2, 3, (98, 198, 84, 255))
            fill_rect(c, sx, sy - 1, 2, 2, (214, 116, 42, 255))
    else:
        # Mature carrots with bright orange crowns peeking from soil + lush leafy tops
        for sx, sy in [(8, 13), (19, 13), (10, 23), (20, 23)]:
            fill_rect(c, sx - 1, sy - 3, 4, 4, (238, 122, 36, 255))
            fill_rect(c, sx, sy - 2, 2, 2, (252, 156, 62, 255))
            fill_rect(c, sx - 2, sy - 8, 6, 5, (58, 158, 58, 255))
            fill_rect(c, sx - 1, sy - 10, 4, 3, (96, 196, 84, 255))
    return c


def gen_crop_berry_bush(stage: int) -> List[List[Color]]:
    c = _gen_tilled_soil_base(741 + stage)
    if stage == 0:
        for sx, sy in [(11, 11), (19, 11), (15, 17), (11, 22), (20, 22)]:
            fill_rect(c, sx, sy, 2, 2, (132, 74, 112, 255))
    elif stage == 1:
        fill_circle(c, 16.0, 17.0, 4.5, (58, 132, 56, 255))
        fill_circle(c, 15.0, 15.5, 2.5, (86, 166, 76, 255))
    elif stage == 2:
        fill_circle(c, 16.0, 17.0, 8.0, (44, 112, 48, 255))
        fill_circle(c, 14.0, 15.0, 5.5, (64, 142, 62, 255))
        fill_circle(c, 19.0, 16.0, 4.5, (72, 152, 68, 255))
    else:
        # Full lush berry bush dotted with vibrant arcane-purple/red berries
        fill_circle(c, 16.0, 17.0, 10.0, (38, 98, 44, 255))
        fill_circle(c, 13.5, 14.5, 6.5, (58, 134, 58, 255))
        fill_circle(c, 19.5, 16.0, 6.0, (66, 144, 64, 255))
        for bx, by in [(11, 12), (17, 10), (22, 14), (10, 19), (15, 18), (20, 20), (14, 23)]:
            fill_rect(c, bx, by, 2, 2, (196, 56, 138, 255))
            set_px(c, bx, by, (242, 138, 204, 255))
    return c


def generate_all(include_sprites: bool = False) -> None:
    tiles: Dict[str, List[List[Color]]] = {
        "grass.png": gen_grass(),
        "meadow_flower.png": gen_meadow_flower(),
        "forest_floor.png": gen_forest_floor(),
        "wild_mushroom.png": gen_wild_mushroom(),
        "tree.png": gen_tree(),
        "water.png": gen_water(),
        "highland_ground.png": gen_highland_ground(),
        "highland_ridge.png": gen_highland_ridge(),
        "rock_wall.png": gen_rock_wall(),
        "ore_vein.png": gen_ore_vein(),
        "homestead_dirt.png": gen_homestead_dirt(),
        "camp_mat.png": gen_camp_mat(),
        "dungeon_entrance.png": gen_dungeon_entrance(),
        "cavern_floor.png": gen_cavern_floor(),
        "cavern_ledge.png": gen_cavern_ledge(),
        "cavern_wall.png": gen_cavern_wall(),
        "dungeon_stairs_up.png": gen_dungeon_stairs_up(),
        "dungeon_stairs_down.png": gen_dungeon_stairs_down(),
        "treasure_chest.png": gen_treasure_chest(),
        "treasure_chest_open.png": gen_treasure_chest_open(),
        "crop_wheat_0.png": gen_crop_wheat(0),
        "crop_wheat_1.png": gen_crop_wheat(1),
        "crop_wheat_2.png": gen_crop_wheat(2),
        "crop_wheat_3.png": gen_crop_wheat(3),
        "crop_carrot_0.png": gen_crop_carrot(0),
        "crop_carrot_1.png": gen_crop_carrot(1),
        "crop_carrot_2.png": gen_crop_carrot(2),
        "crop_carrot_3.png": gen_crop_carrot(3),
        "crop_berry_bush_0.png": gen_crop_berry_bush(0),
        "crop_berry_bush_1.png": gen_crop_berry_bush(1),
        "crop_berry_bush_2.png": gen_crop_berry_bush(2),
        "crop_berry_bush_3.png": gen_crop_berry_bush(3),
        "wood_floor.png": gen_wood_floor(),
        "wood_wall.png": gen_wood_wall(),
        "door_closed.png": gen_door_closed(),
        "door_open.png": gen_door_open(),
        "storage_chest.png": gen_storage_chest(),
        "bed.png": gen_bed(),
        "cooking_station.png": gen_cooking_station(),
        "workbench.png": gen_workbench(),
        "sawmill.png": gen_sawmill(),
        "furnace.png": gen_furnace(),
        "anvil.png": gen_anvil(),
    }
    for name, pixels in tiles.items():
        write_png(TILES_DIR / name, TILE_SIZE, TILE_SIZE, pixels)

    sprites: Dict[str, List[List[Color]]] = {
        "player.png": gen_player(),
        "homestead_goat.png": gen_homestead_goat(),
        "forest_slime.png": gen_forest_slime(),
        "goblin_raider.png": gen_goblin_raider(),
        "cave_golem.png": gen_cave_golem(),
    }
    written_sprites = 0
    if include_sprites:
        for name, pixels in sprites.items():
            write_png(SPRITES_DIR / name, TILE_SIZE, TILE_SIZE, pixels)
            written_sprites += 1

    sfx: Dict[str, List[float]] = {
        "step.wav": synth_tone(0.055, 210.0, 140.0, "triangle", 0.22),
        "wait.wav": synth_tone(0.08, 320.0, 360.0, "sine", 0.16),
        "bump.wav": synth_tone(0.09, 130.0, 75.0, "square", 0.20),
        "ui_click.wav": synth_tone(0.045, 520.0, 680.0, "square", 0.18),
        "day_transition.wav": (
            synth_tone(0.12, 330.0, 330.0, "triangle", 0.20)
            + synth_tone(0.18, 440.0, 554.37, "triangle", 0.22)
        ),
        "chop.wav": (
            synth_tone(0.06, 190.0, 95.0, "square", 0.24)
            + synth_tone(0.05, 150.0, 80.0, "triangle", 0.18)
        ),
        "mine.wav": (
            synth_tone(0.05, 680.0, 420.0, "square", 0.22)
            + synth_tone(0.08, 520.0, 260.0, "triangle", 0.20)
        ),
        "fish.wav": (
            synth_tone(0.08, 340.0, 560.0, "sine", 0.20)
            + synth_tone(0.10, 560.0, 420.0, "sine", 0.16)
        ),
        "gather.wav": (
            synth_tone(0.06, 440.0, 620.0, "triangle", 0.20)
            + synth_tone(0.07, 620.0, 740.0, "triangle", 0.18)
        ),
        "equip.wav": (
            synth_tone(0.045, 300.0, 460.0, "square", 0.18)
            + synth_tone(0.06, 460.0, 620.0, "triangle", 0.18)
        ),
        "craft.wav": (
            synth_tone(0.05, 420.0, 660.0, "square", 0.20)
            + synth_tone(0.06, 660.0, 880.0, "triangle", 0.22)
        ),
        "cook.wav": (
            synth_tone(0.07, 300.0, 420.0, "sine", 0.18)
            + synth_tone(0.09, 480.0, 640.0, "triangle", 0.20)
        ),
        "eat.wav": (
            synth_tone(0.05, 260.0, 340.0, "triangle", 0.18)
            + synth_tone(0.05, 340.0, 440.0, "sine", 0.18)
        ),
        "hit.wav": (
            synth_tone(0.045, 240.0, 90.0, "square", 0.24)
            + synth_tone(0.05, 140.0, 65.0, "triangle", 0.20)
        ),
        "crit.wav": (
            synth_tone(0.05, 580.0, 880.0, "square", 0.24)
            + synth_tone(0.09, 320.0, 110.0, "square", 0.24)
        ),
        "dodge.wav": synth_tone(0.07, 620.0, 920.0, "sine", 0.18),
        "enemy_die.wav": (
            synth_tone(0.08, 300.0, 140.0, "square", 0.22)
            + synth_tone(0.12, 140.0, 60.0, "triangle", 0.22)
        ),
        "stairs.wav": (
            synth_tone(0.07, 420.0, 320.0, "triangle", 0.20)
            + synth_tone(0.08, 320.0, 220.0, "triangle", 0.20)
        ),
        "chest.wav": (
            synth_tone(0.07, 440.0, 554.37, "triangle", 0.22)
            + synth_tone(0.12, 659.25, 880.0, "triangle", 0.24)
        ),
        "withstand.wav": (
            synth_tone(0.08, 260.0, 520.0, "square", 0.24)
            + synth_tone(0.14, 520.0, 780.0, "triangle", 0.24)
        ),
        "build.wav": (
            synth_tone(0.055, 240.0, 180.0, "square", 0.24)
            + synth_tone(0.065, 340.0, 480.0, "triangle", 0.22)
        ),
        "door.wav": (
            synth_tone(0.07, 180.0, 260.0, "triangle", 0.20)
            + synth_tone(0.05, 260.0, 210.0, "sine", 0.16)
        ),
        "save.wav": (
            synth_tone(0.06, 523.25, 659.25, "triangle", 0.20)
            + synth_tone(0.07, 659.25, 783.99, "triangle", 0.22)
            + synth_tone(0.11, 783.99, 1046.50, "sine", 0.20)
        ),
        "coin.wav": (
            synth_tone(0.05, 987.77, 1318.51, "triangle", 0.20)
            + synth_tone(0.09, 1318.51, 1567.98, "sine", 0.22)
        ),
        "dismantle.wav": (
            synth_tone(0.05, 420.0, 220.0, "square", 0.20)
            + synth_tone(0.07, 260.0, 140.0, "triangle", 0.20)
        ),
        "spell_cast.wav": (
            synth_tone(0.06, 520.0, 880.0, "sine", 0.20)
            + synth_tone(0.09, 880.0, 1320.0, "triangle", 0.22)
        ),
        "spell_heal.wav": (
            synth_tone(0.07, 440.0, 554.37, "sine", 0.18)
            + synth_tone(0.07, 554.37, 659.25, "sine", 0.20)
            + synth_tone(0.11, 659.25, 880.0, "triangle", 0.20)
        ),
        "spell_blink.wav": (
            synth_tone(0.04, 1200.0, 480.0, "sine", 0.18)
            + synth_tone(0.06, 480.0, 1480.0, "triangle", 0.20)
        ),
        "bow_shot.wav": (
            synth_tone(0.04, 240.0, 520.0, "triangle", 0.22)
            + synth_tone(0.06, 760.0, 420.0, "sine", 0.16)
        ),
        "throw_knife.wav": (
            synth_tone(0.035, 920.0, 540.0, "square", 0.16)
            + synth_tone(0.05, 620.0, 340.0, "triangle", 0.18)
        ),
        "party_bond.wav": (
            synth_tone(0.06, 392.0, 523.25, "triangle", 0.20)
            + synth_tone(0.10, 523.25, 659.25, "sine", 0.20)
        ),
    }
    for name, samples in sfx.items():
        write_wav(AUDIO_DIR / name, samples)

    print(
        f"Generated {len(tiles)} tiles, {written_sprites} sprites (skipped hand-crafted sprites={not include_sprites}), and {len(sfx)} audio files."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Generate pixel-art tiles and retro SFX.")
    parser.add_argument(
        "--include-sprites",
        action="store_true",
        help="Also overwrite assets/sprites/ with legacy procedural placeholders.",
    )
    args = parser.parse_args()
    generate_all(include_sprites=args.include_sprites)
