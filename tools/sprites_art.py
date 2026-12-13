#!/usr/bin/env python3
"""Hand-crafted 32x32 Elin-inspired pixel art definitions for Echoes of the Wild.

Each sprite is authored as an explicit 32x32 character grid with a curated hex
palette, following docs/adr/0001-elin-sprite-and-renderer-conventions.md:
  - 32x32 RGBA PNG, transparent background, NO baked shadow
  - Uniformly right-facing (3/4 front-right) for consistent WorldRenderer flip_h
  - 1px dark-tinted hue-shifted outlines for crisp readability on grass & stone
  - Palette harmonized with assets/tiles/ earthy terrain

Run from the repository root:
    py tools/sprites_art.py
"""

from __future__ import annotations

import struct
import zlib
from pathlib import Path
from typing import Dict, List, Tuple

Color = Tuple[int, int, int, int]

ROOT = Path(__file__).resolve().parent.parent
SPRITES_DIR = ROOT / "assets" / "sprites"
SIZE = 32


def hex_to_rgba(h: str) -> Color:
    h = h.lstrip("#")
    if len(h) == 6:
        return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)
    if len(h) == 8:
        return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), int(h[6:8], 16))
    raise ValueError(f"Invalid hex color: {h}")


def _png_chunk(chunk_type: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(chunk_type + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + chunk_type + data + struct.pack(">I", crc)


def write_png(path: Path, pixels: List[List[Color]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    height = len(pixels)
    width = len(pixels[0])
    raw = bytearray()
    for y in range(height):
        raw.append(0)
        for x in range(width):
            raw.extend(pixels[y][x])
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), level=9)
    png_bytes = (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", idat)
        + _png_chunk(b"IEND", b"")
    )
    path.write_bytes(png_bytes)


def render_grid(name: str, rows: List[str], palette: Dict[str, str]) -> List[List[Color]]:
    if len(rows) != SIZE:
        raise ValueError(f"{name}: expected {SIZE} rows, got {len(rows)}")
    rgba_pal: Dict[str, Color] = {".": (0, 0, 0, 0)}
    for k, v in palette.items():
        rgba_pal[k] = hex_to_rgba(v)
    pixels: List[List[Color]] = []
    for y, row in enumerate(rows):
        if len(row) != SIZE:
            raise ValueError(f"{name}: row {y} has length {len(row)}, expected {SIZE}")
        line: List[Color] = []
        for x, ch in enumerate(row):
            if ch not in rgba_pal:
                raise ValueError(f"{name}: unknown char '{ch}' at ({x}, {y})")
            line.append(rgba_pal[ch])
        pixels.append(line)
    return pixels


# ---------------------------------------------------------------------------
# 1. Player — Iconic Elin Wanderer (3/4 right-facing)
#    Teal/forest cloak & scarf, warm leather tunic & boots, adventurer backpack,
#    chestnut hair, expressive eyes.
# ---------------------------------------------------------------------------

PLAYER_PALETTE: Dict[str, str] = {
    # Outlines (hue-shifted darks)
    "o": "#291c18",  # warm umber outline (hair, skin, leather, boots)
    "O": "#143033",  # deep pine-teal outline (cloak, scarf)
    # Hair (warm chestnut)
    "H": "#8f5939",  # highlight
    "h": "#6e4028",  # mid
    "d": "#4d2a1b",  # shadow
    # Skin & face
    "S": "#fce1c2",  # highlight
    "s": "#f0c299",  # mid
    "a": "#d49a74",  # shadow
    "r": "#e88b82",  # rosy cheek
    "e": "#1f1d29",  # eye dark
    "w": "#fffaf2",  # eye specular
    # Teal/forest cloak & scarf
    "T": "#56c2ad",  # bright highlight
    "t": "#339688",  # mid teal
    "c": "#216b66",  # deep shade
    # Warm leather tunic, backpack & boots
    "L": "#c98b55",  # leather highlight
    "l": "#9c6338",  # leather mid
    "b": "#6b4024",  # leather dark / boots
    "k": "#472918",  # boot sole / deep leather
    # Accents (bedroll, brass buckle, shirt)
    "m": "#e6d3ad",  # cream bedroll / shirt collar
    "n": "#bfab82",  # bedroll shade
    "g": "#f2cc59",  # brass buckle highlight
    "G": "#ba8d2d",  # brass buckle shade
}

PLAYER_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "................................",  # 2
    "............ooooooo.............",  # 3
    "..........ooHHHHHHhoo...........",  # 4
    ".........oHHhhhhhHHhho..........",  # 5
    "........oHhhhhhhhhhhddo.........",  # 6
    "........ohhdhhhhhhhdddo.........",  # 7
    ".......oohddhSSssshddoo.........",  # 8
    ".......ohdhdSSssssshdo..........",  # 9
    ".......ohddoSswesweSao..........",  # 10
    "........oddoSsseaseSao..........",  # 11
    ".........oooSrsssrSao...........",  # 12
    ".........OOTaaaSSSaaOO..........",  # 13
    ".....oooOOTTTTTTTTTTTOO.........",  # 14
    "....ommnoOTTTTTtttttTTO.........",  # 15
    "...omnnnoOTTTtttttttcTO.........",  # 16
    "...oLLbloOOttttcttttccO.........",  # 17
    "...oLllboOOTTTtmmLttccTO........",  # 18
    "...oLllboOTttLllLlltcTTO........",  # 19
    "...oLbboOOTttLllLlltcTsO........",  # 20
    "....obboOTtccbbgGbbccTsO........",  # 21
    ".....ooOOTtccLllLllccOO.........",  # 22
    ".......OTtcccLllLllccO..........",  # 23
    ".......OTtccclllLllccO..........",  # 24
    "........OOccbbboobbbOO..........",  # 25
    ".........oobbbboobbbbo..........",  # 26
    ".........oobkkboobkkbo..........",  # 27
    "..........ookkko.ookko..........",  # 28
    "..........ooooo...oooo..........",  # 29
    "................................",  # 30
    "................................",  # 31
]


# ---------------------------------------------------------------------------
# 2. Forest Slime — Elin Putit-Inspired Woodland Slime (3/4 right-facing)
#    Translucent emerald-lime jelly, glossy specular, cute sprout on crown,
#    expressive eyes shifted right.
# ---------------------------------------------------------------------------

FOREST_SLIME_PALETTE: Dict[str, str] = {
    # Outlines
    "O": "#153622",  # deep pine outline
    "o": "#1d4a26",  # sprout outline
    # Sprout leaf
    "L": "#9be86b",  # bright leaf
    "l": "#58b849",  # mid leaf
    # Jelly body ramp
    "W": "#e8ffe0",  # glossy specular
    "H": "#93eb81",  # bright top highlight
    "m": "#56c462",  # vibrant mid green
    "g": "#3ba352",  # lower body mid
    "d": "#267841",  # deep translucent base
    "b": "#6fd975",  # inner bounce light
    # Face
    "e": "#16261c",  # eye dark
    "w": "#f7fff5",  # eye specular
    "r": "#f09999",  # cute blush
}

FOREST_SLIME_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "................................",  # 2
    "................................",  # 3
    "................................",  # 4
    "................................",  # 5
    "...............ooo..............",  # 6
    "............oooLLlo.............",  # 7
    "...........oLLloolo.............",  # 8
    "............ooloo...............",  # 9
    ".............OOoOO..............",  # 10
    "...........OOmmmmHOO............",  # 11
    ".........OOHHHmmmmmHOO..........",  # 12
    "........OHHWWWHmmmmmmHO.........",  # 13
    ".......OHHWWWHmmmmmmmmmO........",  # 14
    "......OHHHmmHHmmmmmmmmmmO.......",  # 15
    "......OHmmmmmmmmmmmmmmmmO.......",  # 16
    ".....OHmmmmmmmmmweemwemmO.......",  # 17
    ".....OmmmmmmmmmmmeemmeemO.......",  # 18
    ".....OmmmmmmmmmmmeemmeemO.......",  # 19
    "....OmmggggggggrmmmmmmrmgO......",  # 20
    "....OmggmgggggggmOOmmggggO......",  # 21
    "....OgmmbmmggggggggggggggO......",  # 22
    "....OgmmbbmgggggggggggggdO......",  # 23
    "....OggmmmgggggggggggggddO......",  # 24
    ".....OggggggggggggggggddO.......",  # 25
    ".....OdddggggggggggggdddO.......",  # 26
    "......OOdddddddddddddOOO........",  # 27
    "........OOOOOOOOOOOOO...........",  # 28
    "................................",  # 29
    "................................",  # 30
    "................................",  # 31
]


# ---------------------------------------------------------------------------
# 3. Goblin Raider — Nimble Elin-Style Cavern Thief (3/4 right-facing)
#    Pointed ears, olive-green skin, ragged leather tunic & red bandana,
#    glinting iron dagger held forward-right.
# ---------------------------------------------------------------------------

GOBLIN_RAIDER_PALETTE: Dict[str, str] = {
    "o": "#1d2917",  # dark olive outline
    "O": "#291a15",  # warm leather/cloth outline
    "G": "#96c75c",  # skin highlight
    "g": "#6da343",  # skin mid
    "d": "#4a782f",  # skin shade
    "R": "#d64d47",  # bandana highlight
    "r": "#a33131",  # bandana mid/shade
    "e": "#ffbe3b",  # mischievous amber eye
    "k": "#1f181a",  # pupil / mouth
    "L": "#9e6d44",  # tunic highlight
    "l": "#734b2e",  # tunic mid
    "b": "#4d301d",  # tunic dark / boots
    "y": "#ebd065",  # stolen gold pouch / buckle
    "S": "#eef5fa",  # dagger shine
    "s": "#9eb0bd",  # dagger blade
    "m": "#5c6c78",  # dagger dark edge
}

GOBLIN_RAIDER_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "................................",  # 2
    "................................",  # 3
    "................................",  # 4
    "...........OOOOOOO..............",  # 5
    ".........OORRRRRrrOO............",  # 6
    "........ORRRrrrrrrrOO...........",  # 7
    ".....oooOrrrrrrrrrOOooo.........",  # 8
    "....oGGgoooooooooooogGGo........",  # 9
    ".....odgGGgggggggGGggdo.........",  # 10
    ".......oggggkegkegggdo..........",  # 11
    ".......odgggkkggkkggdo..........",  # 12
    "........odggggggggddo...........",  # 13
    ".........oodgkkkgdoo............",  # 14
    "..........OoooooooOO............",  # 15
    "........OOLLLLllllLOO...........",  # 16
    ".......OLlLLlllllLLlOO.....oo...",  # 17
    ".......OLllLlllllLllgO....oSSo..",  # 18
    ".......OlbbLlllllbllgO...oSSso..",  # 19
    ".......ObbbbbyybbbbgGO..oSsmo...",  # 20
    "........ObbLllLllbbgGO.oSsmo....",  # 21
    "........ObbLllLllbbOOooOOmo.....",  # 22
    ".........ObllllllbbOogggOo......",  # 23
    ".........ObbOObbOObbOooo........",  # 24
    ".........ObbO....ObbO...........",  # 25
    ".........ObbO....ObbO...........",  # 26
    "........ObbbO....ObbbO..........",  # 27
    "........OOOOO....OOOOO..........",  # 28
    "................................",  # 29
    "................................",  # 30
    "................................",  # 31
]


# ---------------------------------------------------------------------------
# 4. Cave Golem — Chunky Chibi Stone Sentinel (3/4 right-facing)
#    Granite shoulder plates, glowing cyan rune core & eyes, mossy accents,
#    broad heavy fists.
# ---------------------------------------------------------------------------

CAVE_GOLEM_PALETTE: Dict[str, str] = {
    "O": "#1d1d2b",  # deep slate-violet outline
    "H": "#b4bcc9",  # stone highlight
    "s": "#858e9e",  # stone mid
    "d": "#5c6475",  # stone shade
    "k": "#3b404f",  # stone deep crevice
    "M": "#6ab354",  # moss highlight
    "m": "#427d3b",  # moss shade
    "C": "#d9fcff",  # rune bright core
    "c": "#59d6f2",  # rune glow
    "b": "#2985a6",  # rune rim
}

CAVE_GOLEM_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "................................",  # 2
    "..........OOOOOOOOOO............",  # 3
    "........OOHHHHMMsssdOO..........",  # 4
    ".......OHHHsssMsssssddO.........",  # 5
    "......OHHsssssmssssssddO........",  # 6
    "......OHsskkkkssskkkkddO........",  # 7
    "......OHsskCCkssskCCkddO........",  # 8
    "......OssskcckssskcckddO........",  # 9
    "......OsssskkssssskksddO........",  # 10
    "....OOOddsssssssssssdddOOO......",  # 11
    "...OHHHOOOkkssssskkOOOHHHHO.....",  # 12
    "..OHHssHHOHHssbbssHHOHHsssHO....",  # 13
    "..OHssssdOHssbCCbsHOOHssssdO....",  # 14
    "..OHssssdOHssbcCbsHOOHssssdO....",  # 15
    "..OssssddOsssbbbbsssOssssddO....",  # 16
    "..OsssdddOsssskkssssOsssdddO....",  # 17
    "..OssddkOOsdssssssdsOOssddkO....",  # 18
    "..OdkkkO.OddddkkddddO.OdkkkO....",  # 19
    "...OOOO..OdkkddddkkdO..OOOO.....",  # 20
    ".........OdddOOOOdddO...........",  # 21
    "........OHssO....OHssO..........",  # 22
    "........OHsdO....OHsdO..........",  # 23
    "........OssddO...OssddO.........",  # 24
    "........OdsddO...OdsddO.........",  # 25
    ".......OdddskO..OdddskO.........",  # 26
    ".......OkkkkkO..OkkkkkO.........",  # 27
    "........OOOOO....OOOOO..........",  # 28
    "................................",  # 29
    "................................",  # 30
    "................................",  # 31
]


# ---------------------------------------------------------------------------
# 5. Wild Wolf — Sleek Woodland Predator (3/4 right-facing)
#    Silver-ash fur, cream chest ruff, perked ears, amber eyes, fluffy tail.
# ---------------------------------------------------------------------------

WILD_WOLF_PALETTE: Dict[str, str] = {
    "O": "#1d202b",  # cool charcoal outline
    "o": "#1d202b",  # cool charcoal outline
    "H": "#c2cbd6",  # fur highlight
    "g": "#8b96a6",  # fur mid
    "d": "#5f697a",  # fur shade
    "C": "#f2ece1",  # cream chest / muzzle / tail tip
    "c": "#cfc6b8",  # cream shade
    "p": "#c7858b",  # inner ear
    "e": "#f5b83d",  # amber predator eye
    "k": "#1e1a24",  # nose / pupil
}

WILD_WOLF_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "................................",  # 2
    "................................",  # 3
    "................................",  # 4
    "................................",  # 5
    "................................",  # 6
    "...................oo...oo......",  # 7
    "..................oHgo.ogHo.....",  # 8
    "..................ogpoogpgo.....",  # 9
    "....ooo..........oHHHgggHHgo....",  # 10
    "...oCCCo........oHHgggggggHgo...",  # 11
    "..oCCcHgo......oHHggggggggggo...",  # 12
    "..oCcHHggo.....oHggggekgggeko...",  # 13
    "...ogHHgggoooooOHggggggggCCko...",  # 14
    "....ogggggHHHHHOHHgggggCCCCko...",  # 15
    ".....ogggHHHHggOHHggggggCCcco...",  # 16
    "......oggggggggOOHCCCgggCCco....",  # 17
    ".......ogggggdddOHCCCCggooo.....",  # 18
    ".......ogggdddddOCCCCCCdo.......",  # 19
    ".......ogdddggggOcccCCCdo.......",  # 20
    ".......odddOggggddOoccdo........",  # 21
    ".......oggO.OggggdO.ogdo........",  # 22
    ".......oggO.OggddO..ogdo........",  # 23
    ".......ogdO..OgdO...ogdo........",  # 24
    ".......ogdO..OgdO...ogdo........",  # 25
    ".......oCCO..oCCO...oCCo........",  # 26
    ".......OOOO..OOOO...OOOO........",  # 27
    "................................",  # 28
    "................................",  # 29
    "................................",  # 30
    "................................",  # 31
]


# ---------------------------------------------------------------------------
# 6. Cave Bat — Hovering Plum-Violet Cavern Bat (3/4 right-facing)
#    Positioned higher in frame so grounded shadow gives clear hovering lift.
# ---------------------------------------------------------------------------

CAVE_BAT_PALETTE: Dict[str, str] = {
    "O": "#1f1229",  # deep midnight-violet outline
    "o": "#1f1229",  # deep midnight-violet outline
    "P": "#8f5ca8",  # body/wing highlight
    "p": "#683d80",  # body/wing mid
    "d": "#452559",  # wing membrane shade
    "w": "#a876bd",  # soft fur tuft
    "e": "#ff524f",  # bright crimson eye
    "y": "#ffe066",  # eye glint
    "f": "#fff8f0",  # tiny fangs
}

CAVE_BAT_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "................................",  # 2
    "................................",  # 3
    ".............OO...OO............",  # 4
    "............OPO...OPO...........",  # 5
    "....OOO.....OpPO.OPpO.....OOO...",  # 6
    "...OPPPO....OPppOppPO....OPPPO..",  # 7
    "..OPpppPO...OwwwPwwwO...OPpppPO.",  # 8
    ".OPpppppPO..OwpppppwO..OPpppppPO",  # 9
    ".OPpddpppPO.OpyeppyeO.OPpppddpPO",  # 10
    ".OpddddpppPOOpppppppOOPpppddddpO",  # 11
    "..OdddddpppPOppfpfppOPpppdddddO.",  # 12
    "..OdddOddpppOOpppppOOpppddOdddO.",  # 13
    "...OO..OdddppOwwwwwOppdddO..OO..",  # 14
    "........OdddOOwpppwOOdddO.......",  # 15
    ".........OOO.OopppoO.OOO........",  # 16
    "..............OpppO.............",  # 17
    "..............OdOdO.............",  # 18
    "...............O.O..............",  # 19
    "................................",  # 20
    "................................",  # 21
    "................................",  # 22
    "................................",  # 23
    "................................",  # 24
    "................................",  # 25
    "................................",  # 26
    "................................",  # 27
    "................................",  # 28
    "................................",  # 29
    "................................",  # 30
    "................................",  # 31
]


# ---------------------------------------------------------------------------
# 7. Dungeon Skeleton — Chibi Undead Warrior (3/4 right-facing)
#    Ivory skull with eerie cyan eye glints, tattered crimson mantle,
#    ribcage, chipped iron blade on right.
# ---------------------------------------------------------------------------

DUNGEON_SKELETON_PALETTE: Dict[str, str] = {
    "O": "#241f29",  # deep bone-plum outline
    "o": "#241f29",  # deep bone-plum outline
    "W": "#f5f0e1",  # bright ivory highlight
    "b": "#d4cbb8",  # bone mid
    "d": "#9c9384",  # bone shade
    "k": "#1c1824",  # eye sockets / hollow ribs
    "c": "#7be3f5",  # eerie eye glint
    "R": "#b53f43",  # tattered mantle highlight
    "r": "#7d262e",  # tattered mantle shade
    "S": "#e8f0f5",  # sword shine
    "s": "#9aa8b5",  # sword blade
    "m": "#5a6673",  # sword dark
    "h": "#7a5032",  # hilt wood
}

DUNGEON_SKELETON_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "................................",  # 2
    "...........OOOOOOO..............",  # 3
    ".........OOWWWWWWWOO............",  # 4
    "........OWWWbbbbWWWbO...........",  # 5
    ".......OWWbbbbbbbbbbdO..........",  # 6
    ".......OWbbkkkbkkkbddO..........",  # 7
    ".......OWbbkckbkckbddO..........",  # 8
    ".......Obbbkkkdkkkbdo...........",  # 9
    "........Obbbbdkdbbbdo...........",  # 10
    ".........OObWbWbWbOO............",  # 11
    "..........ObbbbbbbO.............",  # 12
    ".........OORRRRRRROO........OO..",  # 13
    ".......OORRRrrrrrRRRO......OSsO.",  # 14
    "......ORRrOObbbbbOOrRO....OSsmO.",  # 15
    "......ORrO.OWkWkWO.OrO...OSsmO..",  # 16
    "......OrO..ObkWkbO..OO..OSsmO...",  # 17
    ".......O...OWkWkWO..ObOOSsmO....",  # 18
    "...........Odbbbdo...ObhhmO.....",  # 19
    "...........Obbbbbo....OhbO......",  # 20
    "..........OORrRrROO....OO.......",  # 21
    "..........ORrbObbRO.............",  # 22
    "..........OObbObbOO.............",  # 23
    "...........ObbObbO..............",  # 24
    "...........ObdObdO..............",  # 25
    "...........ObbObbO..............",  # 26
    "..........ObbbObbbO.............",  # 27
    "..........OOOO.OOOO.............",  # 28
    "................................",  # 29
    "................................",  # 30
    "................................",  # 31
]


# ---------------------------------------------------------------------------
# 8. Homestead Goat — Cozy Chibi Farm Goat (3/4 right-facing)
#    Fluffy cream wool, curved tan horns, crimson collar + golden bell,
#    little goatee beard, dark hooves.
# ---------------------------------------------------------------------------

HOMESTEAD_GOAT_PALETTE: Dict[str, str] = {
    "O": "#2e2521",  # warm umber-taupe outline
    "W": "#fcfaf2",  # wool highlight
    "c": "#e6dfd0",  # wool mid
    "d": "#bfb5a2",  # wool shade
    "H": "#c9a679",  # horn highlight
    "h": "#967650",  # horn shade
    "p": "#e0a29d",  # inner ear / nose blush
    "e": "#1f1c24",  # eye
    "w": "#ffffff",  # eye shine
    "R": "#cf423c",  # crimson collar
    "g": "#f5cc4c",  # golden bell
    "k": "#4f4540",  # hooves
}

HOMESTEAD_GOAT_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "................................",  # 2
    "................................",  # 3
    "................................",  # 4
    "................................",  # 5
    "...................OO..OO.......",  # 6
    "..................OHhOOHhO......",  # 7
    "...................OhOOOhO......",  # 8
    ".................OOcWWWWcOO.....",  # 9
    "................OpOWWWWWWWcO....",  # 10
    "......OO........OOOWWWweWWcO....",  # 11
    ".....OWcO........OWWWWWWWcWO....",  # 12
    ".....OcWOOOOOOOOOOWWWWWWccWO....",  # 13
    "......OOWWWWWWWWWWRRWWWWWpO.....",  # 14
    ".......OWWWWWWWWWcRRccWccO......",  # 15
    "......OWWWWWWWWWWcRRgOcdO.......",  # 16
    "......OWWWWWWWWWccOOgO.OO.......",  # 17
    "......OWWWWWWWWcccOO............",  # 18
    "......OccWWWWWccddO.............",  # 19
    ".......OddccccddddO.............",  # 20
    ".......OddOOddOOddO.............",  # 21
    ".......OcO.OcO..OcO.............",  # 22
    ".......OcO.OcO..OcO.............",  # 23
    ".......OdO.OdO..OdO.............",  # 24
    ".......OkO.OkO..OkO.............",  # 25
    ".......OkO.OkO..OkO.............",  # 26
    ".......OOO.OOO..OOO.............",  # 27
    "................................",  # 28
    "................................",  # 29
    "................................",  # 30
    "................................",  # 31
]


# ---------------------------------------------------------------------------
# 9. Homestead Chicken — Plump Elin-Style Farm Hen (3/4 right-facing)
#    Cream-white feathers, scarlet comb & wattle, golden beak & feet.
# ---------------------------------------------------------------------------

HOMESTEAD_CHICKEN_PALETTE: Dict[str, str] = {
    "O": "#2e221b",  # warm sepia outline
    "W": "#fffdf5",  # bright feather highlight
    "c": "#ebe3cf",  # feather mid
    "d": "#c7bca5",  # wing/belly shade
    "R": "#e3423b",  # comb highlight
    "r": "#ad2828",  # comb/wattle shade
    "Y": "#f7b538",  # beak & feet highlight
    "y": "#cf8621",  # beak & feet shade
    "e": "#1f1b24",  # eye
    "w": "#ffffff",  # eye glint
}

HOMESTEAD_CHICKEN_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "................................",  # 2
    "................................",  # 3
    "................................",  # 4
    "................................",  # 5
    "................................",  # 6
    "................................",  # 7
    "................OO.OO...........",  # 8
    "...............ORRORRO..........",  # 9
    "...............ORrRrRO..........",  # 10
    "..............OOWWWWWOO.........",  # 11
    ".............OWWWWWWWWWOO.......",  # 12
    "......OO.....OWWWWWWweWWOO......",  # 13
    ".....OWWO....OWWWWWWWWWWYYO.....",  # 14
    "....OWWWWO..OWWWWWWWWWWYYyO.....",  # 15
    "....OcWWWWOOWWWWWWWWWWrrOO......",  # 16
    ".....OcWWWWWWWWWWWcWWWrO........",  # 17
    ".....OOcWWWWWWWWcccWWWO.........",  # 18
    "......OWWWccWWWccddWWWO.........",  # 19
    "......OWWccddWccddWWWWcO........",  # 20
    ".......OWccddddccWWWWcO.........",  # 21
    "........OcccccccccWWcdO.........",  # 22
    ".........OdddccccddddO..........",  # 23
    "..........OOdddddddOO...........",  # 24
    "............OYO..OYO............",  # 25
    "............OYO..OYO............",  # 26
    "...........OYYyO.OYYyO..........",  # 27
    "...........OOOO..OOOO...........",  # 28
    "................................",  # 29
    "................................",  # 30
    "................................",  # 31
]


# ---------------------------------------------------------------------------
# 10. Loyal Hound — Shiba / Golden Adventurer Companion (3/4 right-facing)
#     Warm golden-ochre coat, cream cheeks & chest, curled tail, red scarf.
# ---------------------------------------------------------------------------

LOYAL_HOUND_PALETTE: Dict[str, str] = {
    "O": "#2b1b14",  # warm chestnut-umber outline
    "G": "#f0a94a",  # golden coat highlight
    "g": "#d48333",  # golden coat mid
    "d": "#a35a22",  # golden coat shade
    "C": "#fff6e3",  # cream cheeks / chest / belly / paws
    "c": "#dfd0b6",  # cream shade
    "p": "#e0948d",  # inner ear
    "e": "#1f191c",  # eye / nose
    "w": "#ffffff",  # eye shine
    "R": "#d94343",  # adventurer neckerchief
    "r": "#99282b",  # scarf shade
}

LOYAL_HOUND_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "................................",  # 2
    "................................",  # 3
    "................................",  # 4
    "................................",  # 5
    "................................",  # 6
    "..................OO...OO.......",  # 7
    ".................OGgO.OgGO......",  # 8
    ".................OgpOOgpGO......",  # 9
    ".....OOO........OGGGgggGGGO.....",  # 10
    "....OCCGO......OGGggggggGGgO....",  # 11
    "...OCCGGgO.....OGgggweggweGO....",  # 12
    "...OCGGGgO.....OGggggggggGCO....",  # 13
    "....OGGGggOOOOOOGgCCggggCCeO....",  # 14
    ".....OGggggGGGGgOGCCCCggCCCO....",  # 15
    "......OGggGGGGggOORRRRRCCcO.....",  # 16
    ".......OGggggggdOOrRRRROOO......",  # 17
    ".......OGgggggddOCCCrrCCO.......",  # 18
    ".......OGggddddgOCCCCCCcO.......",  # 19
    ".......OgddggggdOccCCCCcO.......",  # 20
    ".......OddOggggddOOcccO.........",  # 21
    ".......OggO.OgggdO.OgdO.........",  # 22
    ".......OggO.OggdO..OgdO.........",  # 23
    ".......OgdO..OgdO..OgdO.........",  # 24
    ".......OCCO..OCCO..OCCO.........",  # 25
    ".......OCCO..OCCO..OCCO.........",  # 26
    ".......OOOO..OOOO..OOOO.........",  # 27
    "................................",  # 28
    "................................",  # 29
    "................................",  # 30
    "................................",  # 31
]


# ---------------------------------------------------------------------------
# 11. Putit Pet — Adorable Elin-Style Pastel Sky Putit Companion (3/4 right)
#     Pearlescent sky-blue jelly, cheerful coral ribbon bow on crown,
#     sparkling eyes & rosy cheeks.
# ---------------------------------------------------------------------------

PUTIT_PET_PALETTE: Dict[str, str] = {
    "O": "#1a2b4d",  # deep cerulean-indigo outline
    "o": "#4d1a26",  # ribbon outline
    "R": "#ff7885",  # coral ribbon highlight
    "r": "#d6455a",  # coral ribbon shade
    "W": "#f5fdff",  # glossy specular
    "H": "#b5eeff",  # bright sky highlight
    "m": "#78d2fa",  # pastel sky mid
    "b": "#4ea8e0",  # lower sky mid
    "d": "#347ab8",  # deep translucent base
    "e": "#1a1f33",  # eye dark
    "w": "#ffffff",  # eye specular
    "p": "#ffa3b5",  # cute blush
}

PUTIT_PET_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "................................",  # 2
    "................................",  # 3
    "................................",  # 4
    "................................",  # 5
    "................................",  # 6
    "............oo...oo.............",  # 7
    "...........oRRo.oRRo............",  # 8
    "...........oRrRoRrRo............",  # 9
    "............ooRrRoo.............",  # 10
    "...........OOoooroOO............",  # 11
    ".........OOHHHmmmHHHOO..........",  # 12
    "........OHHWWWHmmmmmHHO.........",  # 13
    ".......OHHWWWHmmmmmmmmmO........",  # 14
    "......OHHHmmHHmmmmmmmmmmO.......",  # 15
    "......OHmmmmmmmmmmmmmmmmO.......",  # 16
    ".....OHmmmmmmmmweemwemmmO.......",  # 17
    ".....OmmmmmmmmmmeemmeemmO.......",  # 18
    ".....OmmmmmmmmmmeemmeemmO.......",  # 19
    "....OmmbbbbbbbppmbbmmppmO.......",  # 20
    "....OmbbmbbbbbbbmOOmmbbbO.......",  # 21
    "....ObmmHmmbbbbbbbbbbbbbO.......",  # 22
    "....ObmmHHmbbbbbbbbbbbbdO.......",  # 23
    "....ObbmmmbbbbbbbbbbbbddO.......",  # 24
    ".....ObbbbbbbbbbbbbbbbddO.......",  # 25
    ".....OdddbbbbbbbbbbbbdddO.......",  # 26
    "......OOdddddddddddddOOO........",  # 27
    "........OOOOOOOOOOOOO...........",  # 28
    "................................",  # 29
    "................................",  # 30
    "................................",  # 31
]


# ---------------------------------------------------------------------------
# 12. Player Race Sprites (ADR-0001) — 32x32, 3/4 right-facing, 1px tinted
#     outlines, transparent background, no baked shadows.
# ---------------------------------------------------------------------------

PLAYER_HUMAN_PALETTE: Dict[str, str] = {
    "o": "#291c18",  # warm umber outline
    "O": "#182d3b",  # deep slate-blue outline
    "H": "#9c623d",  # hair highlight
    "h": "#78462a",  # hair mid
    "d": "#522d1a",  # hair shadow
    "S": "#fce1c2",  # skin highlight
    "s": "#f0c299",  # skin mid
    "a": "#d49a74",  # skin shadow
    "r": "#e88b82",  # rosy cheek
    "e": "#1f1d29",  # eye dark
    "w": "#fffaf2",  # eye specular
    "T": "#4ca3cc",  # adventurer blue cloak highlight
    "t": "#2e78a6",  # adventurer blue cloak mid
    "c": "#1e547a",  # adventurer blue cloak shade
    "L": "#c98b55",  # leather highlight
    "l": "#9c6338",  # leather mid
    "b": "#6b4024",  # leather dark / boots
    "k": "#472918",  # boot sole
    "m": "#e8d6b3",  # cream bedroll / shirt
    "n": "#bfa980",  # bedroll shade
    "g": "#f2cc59",  # brass buckle highlight
    "G": "#ba8d2d",  # brass buckle shade
}

PLAYER_HUMAN_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "................................",  # 2
    "............ooooooo.............",  # 3
    "..........ooHHHHHHhoo...........",  # 4
    ".........oHHhhhhhHHhho..........",  # 5
    "........oHhhhhhhhhhhddo.........",  # 6
    "........ohhdhhhhhhhdddo.........",  # 7
    ".......oohddhSSssshddoo.........",  # 8
    ".......ohdhdSSssssshdo..........",  # 9
    ".......ohddoSswesweSao..........",  # 10
    "........oddoSsseaseSao..........",  # 11
    ".........oooSrsssrSao...........",  # 12
    ".........OOTaaaSSSaaOO..........",  # 13
    ".....oooOOTTTTTTTTTTTOO.........",  # 14
    "....ommnoOTTTTTtttttTTO.........",  # 15
    "...omnnnoOTTTtttttttcTO.........",  # 16
    "...oLLbloOOttttcttttccO.........",  # 17
    "...oLllboOOTTTtmmLttccTO........",  # 18
    "...oLllboOTttLllLlltcTTO........",  # 19
    "...oLbboOOTttLllLlltcTsO........",  # 20
    "....obboOTtccbbgGbbccTsO........",  # 21
    ".....ooOOTtccLllLllccOO.........",  # 22
    ".......OTtcccLllLllccO..........",  # 23
    ".......OTtccclllLllccO..........",  # 24
    "........OOccbbboobbbOO..........",  # 25
    ".........oobbbboobbbbo..........",  # 26
    ".........oobkkboobkkbo..........",  # 27
    "..........ookkko.ookko..........",  # 28
    "..........ooooo...oooo..........",  # 29
    "................................",  # 30
    "................................",  # 31
]

PLAYER_ELF_PALETTE: Dict[str, str] = {
    "o": "#2c2824",  # soft charcoal-umber outline
    "O": "#153624",  # deep forest-emerald outline
    "H": "#f5ecd0",  # silver-blonde hair highlight
    "h": "#dfd0a8",  # silver-blonde hair mid
    "d": "#b39f74",  # hair shadow
    "S": "#fff0de",  # fair skin highlight
    "s": "#f2d4b8",  # fair skin mid
    "a": "#d4ad8e",  # fair skin shadow
    "r": "#f0a3a0",  # cheek tint
    "e": "#214d3d",  # emerald eye
    "w": "#ffffff",  # eye specular
    "T": "#63bf7c",  # emerald cloak highlight
    "t": "#399158",  # emerald cloak mid
    "c": "#23633d",  # emerald cloak shade
    "m": "#f0e8d5",  # ivory tunic highlight
    "n": "#cfc3a9",  # ivory tunic shade
    "g": "#f7d463",  # gold circlet / leaf clasp
    "G": "#c2962f",  # gold shade
    "b": "#4b5c42",  # sleek forest boots
    "k": "#2d3b27",  # boot sole
}

PLAYER_ELF_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "...........oooooooo.............",  # 2
    ".........ooHHHHHHHHoo...........",  # 3
    "........oHHhhhhhhhhHho..........",  # 4
    "........oHggGggggGghho..........",  # 5
    ".......oHhddddhhddddhho.........",  # 6
    ".......oHhdhSSsssshddho.........",  # 7
    ".....oooHhdSSsssssshdhoo........",  # 8
    "....oSSooHoSswesweSaoSSo........",  # 9
    ".....ooaoHoSsseaseSaoao.........",  # 10
    ".......oHdoSrsssrSaoHo..........",  # 11
    ".......oHddoaaSSSaaodo..........",  # 12
    "......oHddOOTTTgGTTTOO..........",  # 13
    "......oHdOOTTTttttTTTTO.........",  # 14
    "......oHoOTTTttmmtttcTTO........",  # 15
    "......ooOOTtccmmmmtccTTO........",  # 16
    ".......OOTtccmmnnmmccTsO........",  # 17
    ".......OTtccmmgGgnmccTsO........",  # 18
    "......OOTtccmmnnnnmccOO.........",  # 19
    "......OTtcccmmnnnnmccO..........",  # 20
    ".....OOTtcccmmnnnnmccO..........",  # 21
    ".....OTtcccmnnnmmnnccO..........",  # 22
    "......OOtccmnnnmmnnccO..........",  # 23
    ".......OOccbbbooobbbOO..........",  # 24
    ".........oobbbboobbbbo..........",  # 25
    ".........oobbbboobbbbo..........",  # 26
    ".........oobkkboobkkbo..........",  # 27
    "..........ookkko.ookko..........",  # 28
    "..........ooooo...oooo..........",  # 29
    "................................",  # 30
    "................................",  # 31
]

PLAYER_DWARF_PALETTE: Dict[str, str] = {
    "o": "#291b14",  # deep iron-umber outline
    "O": "#222933",  # steel-slate outline
    "M": "#b8c7d4",  # steel helm highlight
    "m": "#8293a3",  # steel helm mid
    "n": "#546373",  # steel helm shade
    "g": "#f0c24d",  # gold brow band / buckle
    "G": "#b58424",  # gold shade
    "S": "#f7cca8",  # ruddy skin highlight
    "s": "#e3a781",  # ruddy skin mid
    "a": "#bd7d5b",  # skin shadow
    "e": "#1c1a24",  # eye dark
    "w": "#fffaf0",  # eye specular
    "B": "#db6d32",  # copper beard highlight
    "b": "#b34d1d",  # copper beard mid
    "d": "#7d3112",  # copper beard shadow
    "R": "#b34b3b",  # russet tunic highlight
    "r": "#873327",  # russet tunic mid
    "c": "#5c2019",  # russet tunic shade
    "L": "#7a5338",  # heavy leather belt / boots
    "k": "#452b1a",  # boot sole / deep leather
}

PLAYER_DWARF_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "................................",  # 2
    "................................",  # 3
    "................................",  # 4
    "...........OOOOOOOO.............",  # 5
    ".........OOMMMMMMMMOO...........",  # 6
    "........OMMmmmmmmmmnnO..........",  # 7
    ".......OOMggggggggggnOO.........",  # 8
    ".......OmmnGGGGGGGGnmnO.........",  # 9
    ".......OnnoSSsssssSOnnO.........",  # 10
    ".......oBboSswesweSaoBo.........",  # 11
    ".......oBBoSsseaseSaBBo.........",  # 12
    "......ooBBBoBBBBBBBoBBoo........",  # 13
    ".....OORoBBbBBbBBbBBboROO.......",  # 14
    "....OORRoBBbBBbBBbBBboRROO......",  # 15
    "...OORRRroBbdBBbBBbdboRRmMO.....",  # 16
    "...OMmRRRroBbdBBbdBboRRmmMO.....",  # 17
    "...OMmnRRrroBbdBbdboRRrnnMO.....",  # 18
    "...OnnnRRrrroBddBboRRrrnsO......",  # 19
    "....OOcRRrrrroBdboRRrrrnsO......",  # 20
    ".....OcLLLLLLgGggLLLLLLcO.......",  # 21
    ".....OcRRrrrrrLLrrrrrRRcO.......",  # 22
    ".....OccRRrrrrccrrrrRRccO.......",  # 23
    "......OOccLLLLooLLLLccOO........",  # 24
    ".......ooLLLLLooLLLLLoo.........",  # 25
    ".......ookkkkko.kkkkkoo.........",  # 26
    ".......ookkkkko.kkkkkoo.........",  # 27
    "........ooooooo.oooooo..........",  # 28
    "................................",  # 29
    "................................",  # 30
    "................................",  # 31
]

PLAYER_BEASTKIN_PALETTE: Dict[str, str] = {
    "o": "#2b1914",  # warm dark umber outline
    "O": "#3d1216",  # deep crimson outline
    "F": "#e8a85a",  # tawny fur highlight
    "f": "#c78038",  # tawny fur mid
    "d": "#8f5120",  # tawny fur shadow
    "p": "#f2b8a2",  # inner ear pink-cream
    "M": "#faebd2",  # cream muzzle / tail tip
    "m": "#dec7a2",  # cream shade
    "e": "#21191a",  # eye dark
    "y": "#f7d44c",  # amber eye glint
    "w": "#fffaf0",  # eye specular
    "R": "#d94343",  # crimson scarf highlight
    "r": "#a8282c",  # crimson scarf mid
    "c": "#75191e",  # crimson scarf shade
    "V": "#66584b",  # dark hide vest highlight
    "v": "#4a3e35",  # dark hide vest mid
    "k": "#2e2620",  # hide shadow / boots
    "g": "#e6bc55",  # fang / clasp
}

PLAYER_BEASTKIN_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    ".........oo........oo...........",  # 2
    "........oFfo......oFfo..........",  # 3
    "........oFpfooooooFpfo..........",  # 4
    "........oFpfFFffffFpfo..........",  # 5
    "........oFFffffffffddo..........",  # 6
    ".......ooFfffffffffddoo.........",  # 7
    ".......oFffFFfffFFffddo.........",  # 8
    ".......oFdfFMMmmmMFfdo..........",  # 9
    ".......oFdoMwyeMyeMmdo..........",  # 10
    "........odoMmmmommmMdo..........",  # 11
    ".........ooMmmmmmmMmo...........",  # 12
    ".........OORRRRrrrRROO..........",  # 13
    "........OORRRRRrrrrRRRO.........",  # 14
    ".......OORRrRRRrrrrccRRO........",  # 15
    "....oooOORrVVVVVVVVrcRRO........",  # 16
    "...oMMmoOORVVvvvvVVrcRRO........",  # 17
    "..oMMFfo.oOVVvgvvVVrcfFo........",  # 18
    "..oFFffo..oVVvvvvVVccfFo........",  # 19
    "..oFffdo..oVVvvvvVVccoo.........",  # 20
    "...offddooOVVkkkkVVcO...........",  # 21
    "....oodddoOVVvvvvVVcO...........",  # 22
    "......oooo.oVVvvVVvo............",  # 23
    "...........oVVvvVVvo............",  # 24
    "..........ooFFooFFoo............",  # 25
    "..........oFffooFffo............",  # 26
    "..........okkkookkko............",  # 27
    "..........okkkookkko............",  # 28
    "..........oooo..oooo............",  # 29
    "................................",  # 30
    "................................",  # 31
]

PLAYER_FAIRY_PALETTE: Dict[str, str] = {
    "o": "#342442",  # deep plum-violet outline
    "O": "#24435c",  # deep starlight-cyan outline
    "W": "#e3faff",  # wing gossamer bright
    "w": "#a8e6ff",  # wing gossamer cyan
    "u": "#c9b5ff",  # wing gossamer lavender
    "H": "#f2a7d8",  # rose-lilac hair highlight
    "h": "#cf76b4",  # rose-lilac hair mid
    "d": "#944982",  # rose-lilac hair shade
    "f": "#fff380",  # blossom crown yellow
    "p": "#ff85b3",  # blossom crown pink
    "S": "#fff2e6",  # porcelain skin highlight
    "s": "#f7d9c4",  # porcelain skin mid
    "a": "#dbb098",  # porcelain skin shadow
    "e": "#2e2454",  # deep violet eye
    "i": "#ffffff",  # eye specular
    "T": "#d4e8ff",  # starlight dress highlight
    "t": "#94bdf2",  # starlight dress mid
    "c": "#6086cc",  # starlight dress shade
    "g": "#ffe57f",  # starlight sash
}

PLAYER_FAIRY_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "................................",  # 2
    "............ooooooo.............",  # 3
    "..........ooHpfffpHoo...........",  # 4
    ".........oHHhhhhhhhHho..........",  # 5
    "........oHhhhhhhhhhhddo.........",  # 6
    "........oHhdSSsssshdhdo.........",  # 7
    "...OOOO.oHdSSsssssshddo.........",  # 8
    "..OWWWwOoHoSsiesieSahdo.........",  # 9
    ".OWWWwwuOooSsssasSSahdo.........",  # 10
    ".OWWwwwuuOo.oSssssSooo..........",  # 11
    "..OWwwuuuOO..ooSSSoo............",  # 12
    "...OOwuuOOTTTTTTTTO.............",  # 13
    "....OOuOOTTTgggTTTTO............",  # 14
    "...OOuuOOTTTtttTTTTO............",  # 15
    "..OWwuuOOTtttttctTsO............",  # 16
    "..OWwuOOTtttttttccSO............",  # 17
    "...OOuOOTttTtttTccOO............",  # 18
    "....OOOOTtTTtTTtccO.............",  # 19
    ".......OTtTTtTTtccO.............",  # 20
    ".......OOTtTtTtccOO.............",  # 21
    "........OOccccccOO..............",  # 22
    "..........oSSooSSo..............",  # 23
    "..........oSSooSSo..............",  # 24
    "..........oTTooTTo..............",  # 25
    "...........oo..oo...............",  # 26
    "................................",  # 27
    "................................",  # 28
    "................................",  # 29
    "................................",  # 30
    "................................",  # 31
]


# ---------------------------------------------------------------------------
# 17. Traveling Merchant — Warm Cloak, Wide Traveler Hat & Trade Pack (3/4 right)
# ---------------------------------------------------------------------------

TRAVELING_MERCHANT_PALETTE: Dict[str, str] = {
    "o": "#291c18",  # warm dark outline
    "O": "#331424",  # deep plum outline (cloak & hat)
    # Hat & coat (rich burgundy / plum)
    "P": "#a83e5c",  # highlight
    "p": "#7d2944",  # mid
    "c": "#521a2d",  # deep shade
    # Gold trim & coin pouch
    "g": "#f7d45e",  # bright gold
    "G": "#c28e2b",  # shaded gold
    # Skin & beard
    "S": "#fce1c2",  # highlight
    "s": "#f0c299",  # mid
    "a": "#d49a74",  # shadow
    "e": "#1f1d29",  # eye dark
    "w": "#fffaf2",  # eye specular
    "H": "#d9c8b4",  # warm silver-grey beard/hair
    "h": "#a89580",  # beard shade
    # Trade pack & boots (leather + rolled carpet)
    "L": "#c98b55",  # leather highlight
    "l": "#9c6338",  # leather mid
    "b": "#6b4024",  # dark leather / boots
    "k": "#472918",  # sole
    "T": "#48a692",  # teal rolled rug highlight
    "t": "#2d7569",  # teal rolled rug shade
}

TRAVELING_MERCHANT_ROWS: List[str] = [
    "................................",  # 0
    "................................",  # 1
    "...........OOOOOOO..............",  # 2
    ".........OOPPPPPppOO............",  # 3
    "........OPPppppppppOO...........",  # 4
    "........OPpgggggggpcO...........",  # 5
    "......OOOPpppppppppcOOO.........",  # 6
    ".....OPPPcccccccccccPPPO........",  # 7
    "......OOOoooSSsssoooOOO.........",  # 8
    "........oHHoSsssssHho...........",  # 9
    "........oHhoSswesweao...........",  # 10
    "....ooo..oHoSsseaseao...........",  # 11
    "...oTTto..ooSHHSSHHao...........",  # 12
    "..oTttto.OOgPPHHHPPgOO..........",  # 13
    "..oLLbloOOPPPgggggPPPOO.........",  # 14
    "..oLllboOPPPpppppppPPPO.........",  # 15
    "..oLglboOPPppppppppccPO.........",  # 16
    "..oLGlboOPPpPpppppcccPO.........",  # 17
    "..oLllboOPPpPppgGppccPO.........",  # 18
    "..oLlbboOPppPppgGppccPO.........",  # 19
    "...obbboOPppPpppppccTsO.........",  # 20
    "....oooOOPppbbgGbbccTsO.........",  # 21
    ".......OOPppPpppppcgOO..........",  # 22
    ".......OPpppPpppppcGO...........",  # 23
    ".......OPpggPpppppccO...........",  # 24
    "........OOccbbboobbbOO..........",  # 25
    ".........oobbbboobbbbo..........",  # 26
    ".........oobkkboobkkbo..........",  # 27
    "..........ookkko.ookko..........",  # 28
    "..........ooooo...oooo..........",  # 29
    "................................",  # 30
    "................................",  # 31
]


SPRITES = {
    "player.png": (PLAYER_ROWS, PLAYER_PALETTE),
    "player_human.png": (PLAYER_HUMAN_ROWS, PLAYER_HUMAN_PALETTE),
    "player_elf.png": (PLAYER_ELF_ROWS, PLAYER_ELF_PALETTE),
    "player_dwarf.png": (PLAYER_DWARF_ROWS, PLAYER_DWARF_PALETTE),
    "player_beastkin.png": (PLAYER_BEASTKIN_ROWS, PLAYER_BEASTKIN_PALETTE),
    "player_fairy.png": (PLAYER_FAIRY_ROWS, PLAYER_FAIRY_PALETTE),
    "forest_slime.png": (FOREST_SLIME_ROWS, FOREST_SLIME_PALETTE),
    "goblin_raider.png": (GOBLIN_RAIDER_ROWS, GOBLIN_RAIDER_PALETTE),
    "cave_golem.png": (CAVE_GOLEM_ROWS, CAVE_GOLEM_PALETTE),
    "wild_wolf.png": (WILD_WOLF_ROWS, WILD_WOLF_PALETTE),
    "cave_bat.png": (CAVE_BAT_ROWS, CAVE_BAT_PALETTE),
    "dungeon_skeleton.png": (DUNGEON_SKELETON_ROWS, DUNGEON_SKELETON_PALETTE),
    "homestead_goat.png": (HOMESTEAD_GOAT_ROWS, HOMESTEAD_GOAT_PALETTE),
    "homestead_chicken.png": (HOMESTEAD_CHICKEN_ROWS, HOMESTEAD_CHICKEN_PALETTE),
    "loyal_hound.png": (LOYAL_HOUND_ROWS, LOYAL_HOUND_PALETTE),
    "putit_pet.png": (PUTIT_PET_ROWS, PUTIT_PET_PALETTE),
    "traveling_merchant.png": (TRAVELING_MERCHANT_ROWS, TRAVELING_MERCHANT_PALETTE),
}


def generate_sprites() -> None:
    for filename, (rows, palette) in SPRITES.items():
        pixels = render_grid(filename, rows, palette)
        write_png(SPRITES_DIR / filename, pixels)
    print(f"Wrote {len(SPRITES)} hand-crafted sprites to {SPRITES_DIR}")


if __name__ == "__main__":
    generate_sprites()
