#!/usr/bin/env python3
"""Build a formatted Word (.docx) Code Guide & Live Demo Cheat Sheet for Echoes of the Wild.

Output:
  docs/Echoes_of_the_Wild_Code_Guide_and_Demo_Cheat_Sheet.docx
"""

from __future__ import annotations

from pathlib import Path
from typing import List, Tuple

from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement, parse_xml
from docx.oxml.ns import nsdecls, qn
from docx.shared import Cm, Pt, RGBColor

ROOT = Path(__file__).resolve().parent.parent
OUTPUT_PATH = ROOT / "docs" / "Echoes_of_the_Wild_Code_Guide_and_Demo_Cheat_Sheet.docx"

# Matching forest / slate theme
COLOR_PRIMARY = RGBColor(0x1B, 0x43, 0x32)
COLOR_SECONDARY = RGBColor(0x2D, 0x6A, 0x4F)
COLOR_TEXT = RGBColor(0x1F, 0x29, 0x37)
COLOR_MUTED = RGBColor(0x6B, 0x72, 0x80)
COLOR_CODE = RGBColor(0x11, 0x18, 0x27)
COLOR_WARN = RGBColor(0x92, 0x40, 0x0E)

HEX_PRIMARY = "1B4332"
HEX_SECONDARY = "2D6A4F"
HEX_ACCENT = "40916C"
HEX_LIGHT_BG = "F3F7F5"
HEX_ZEBRA = "F8FAF9"
HEX_CODE_BG = "F3F4F6"
HEX_CALLOUT_BG = "FEF3C7"
HEX_CALLOUT_BDR = "D97706"
HEX_BORDER = "D1D5DB"

FONT_BODY = "Calibri"
FONT_CODE = "Consolas"


# ---------------------------------------------------------------------------
# XML Helpers
# ---------------------------------------------------------------------------

def set_cell_shading(cell, hex_color: str) -> None:
    cell._tc.get_or_add_tcPr().append(parse_xml(f'<w:shd {nsdecls("w")} w:fill="{hex_color}"/>'))


def set_cell_margins(cell, top=75, bottom=75, left=110, right=110) -> None:
    tcPr = cell._tc.get_or_add_tcPr()
    tcMar = OxmlElement("w:tcMar")
    for side, val in (("top", top), ("bottom", bottom), ("left", left), ("right", right)):
        node = OxmlElement(f"w:{side}")
        node.set(qn("w:w"), str(val))
        node.set(qn("w:type"), "dxa")
        tcMar.append(node)
    tcPr.append(tcMar)


def set_table_borders(table, border_color: str = HEX_BORDER) -> None:
    table._tbl.tblPr.append(
        parse_xml(
            f'<w:tblBorders {nsdecls("w")}>'
            f'  <w:top w:val="single" w:sz="4" w:space="0" w:color="{border_color}"/>'
            f'  <w:bottom w:val="single" w:sz="6" w:space="0" w:color="{HEX_PRIMARY}"/>'
            f'  <w:insideH w:val="single" w:sz="4" w:space="0" w:color="{border_color}"/>'
            f'  <w:left w:val="none"/>'
            f'  <w:right w:val="none"/>'
            f'  <w:insideV w:val="none"/>'
            f'</w:tblBorders>'
        )
    )


def set_paragraph_shading(paragraph, hex_color: str) -> None:
    paragraph._p.get_or_add_pPr().append(parse_xml(f'<w:shd {nsdecls("w")} w:fill="{hex_color}"/>'))


def set_paragraph_bottom_border(paragraph, hex_color: str = HEX_BORDER, sz: int = 6) -> None:
    paragraph._p.get_or_add_pPr().append(
        parse_xml(
            f'<w:pBdr {nsdecls("w")}>'
            f'  <w:bottom w:val="single" w:sz="{sz}" w:space="4" w:color="{hex_color}"/>'
            f'</w:pBdr>'
        )
    )


def set_paragraph_left_border(paragraph, hex_color: str = HEX_ACCENT, sz: int = 16) -> None:
    paragraph._p.get_or_add_pPr().append(
        parse_xml(
            f'<w:pBdr {nsdecls("w")}>'
            f'  <w:left w:val="single" w:sz="{sz}" w:space="8" w:color="{hex_color}"/>'
            f'</w:pBdr>'
        )
    )


def add_field(paragraph, field_instr: str, font_size: float = 9.0, color: RGBColor = COLOR_MUTED) -> None:
    run = paragraph.add_run()
    run.font.name = FONT_BODY
    run.font.size = Pt(font_size)
    run.font.color.rgb = color
    for tag, attrs, text in (
        ("w:fldChar", {"w:fldCharType": "begin"}, None),
        ("w:instrText", {"xml:space": "preserve"}, f" {field_instr} "),
        ("w:fldChar", {"w:fldCharType": "separate"}, None),
        ("w:fldChar", {"w:fldCharType": "end"}, None),
    ):
        el = OxmlElement(tag)
        for k, v in attrs.items():
            el.set(qn(k), v)
        if text is not None:
            el.text = text
        run._r.append(el)


def enable_update_fields(doc: Document) -> None:
    el = OxmlElement("w:updateFields")
    el.set(qn("w:val"), "true")
    doc.settings.element.append(el)


# ---------------------------------------------------------------------------
# Layout Building Blocks
# ---------------------------------------------------------------------------

def configure_doc(doc: Document) -> None:
    enable_update_fields(doc)
    sec = doc.sections[0]
    sec.page_width = Cm(21.0)
    sec.page_height = Cm(29.7)
    sec.top_margin = Cm(2.0)
    sec.bottom_margin = Cm(2.0)
    sec.left_margin = Cm(2.0)
    sec.right_margin = Cm(2.0)
    sec.different_first_page_header_footer = True

    hp = sec.header.paragraphs[0]
    hp.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    hr = hp.add_run("Echoes of the Wild — Code Guide & Live Demo Cheat Sheet")
    hr.font.name = FONT_BODY
    hr.font.size = Pt(8.5)
    hr.font.color.rgb = COLOR_MUTED
    set_paragraph_bottom_border(hp, HEX_BORDER, sz=4)

    fp = sec.footer.paragraphs[0]
    fp.alignment = WD_ALIGN_PARAGRAPH.CENTER
    for txt in ("Page ",):
        r = fp.add_run(txt)
        r.font.name = FONT_BODY
        r.font.size = Pt(8.5)
        r.font.color.rgb = COLOR_MUTED
    add_field(fp, "PAGE", 8.5, COLOR_MUTED)
    r2 = fp.add_run(" of ")
    r2.font.name = FONT_BODY
    r2.font.size = Pt(8.5)
    r2.font.color.rgb = COLOR_MUTED
    add_field(fp, "NUMPAGES", 8.5, COLOR_MUTED)

    normal = doc.styles["Normal"]
    normal.font.name = FONT_BODY
    normal.font.size = Pt(10.2)
    normal.font.color.rgb = COLOR_TEXT
    normal.paragraph_format.line_spacing = 1.15
    normal.paragraph_format.space_after = Pt(5)

    for name, size, color, before, after in (
        ("Heading 1", 17.5, COLOR_PRIMARY, 10, 7),
        ("Heading 2", 13.0, COLOR_SECONDARY, 11, 4),
        ("Heading 3", 11.0, COLOR_PRIMARY, 8, 3),
    ):
        st = doc.styles[name]
        st.font.name = FONT_BODY
        st.font.size = Pt(size)
        st.font.bold = True
        st.font.color.rgb = color
        st.paragraph_format.space_before = Pt(before)
        st.paragraph_format.space_after = Pt(after)
        st.paragraph_format.keep_with_next = True


def add_h1(doc: Document, title: str, page_break: bool = True) -> None:
    if page_break:
        doc.add_page_break()
    h = doc.add_heading(title, level=1)
    set_paragraph_bottom_border(h, HEX_PRIMARY, sz=10)


def add_body(doc: Document, text: str, bold_prefix: str = "", space_after: float = 5.0) -> None:
    p = doc.add_paragraph()
    p.paragraph_format.space_after = Pt(space_after)
    if bold_prefix:
        rb = p.add_run(bold_prefix)
        rb.bold = True
        rb.font.name = FONT_BODY
        rb.font.size = Pt(10.2)
        rb.font.color.rgb = COLOR_PRIMARY
    r = p.add_run(text)
    r.font.name = FONT_BODY
    r.font.size = Pt(10.2)
    r.font.color.rgb = COLOR_TEXT


def add_bullet(doc: Document, bold_lead: str, text: str) -> None:
    p = doc.add_paragraph()
    p.paragraph_format.left_indent = Cm(0.65)
    p.paragraph_format.first_line_indent = Cm(-0.35)
    p.paragraph_format.space_after = Pt(3)
    b = p.add_run("• ")
    b.font.name = FONT_BODY
    b.font.size = Pt(10.2)
    b.font.color.rgb = COLOR_SECONDARY
    if bold_lead:
        rb = p.add_run(bold_lead)
        rb.bold = True
        rb.font.name = FONT_BODY
        rb.font.size = Pt(10.2)
        rb.font.color.rgb = COLOR_TEXT
    r = p.add_run(text)
    r.font.name = FONT_BODY
    r.font.size = Pt(10.2)
    r.font.color.rgb = COLOR_TEXT


def add_code_box(doc: Document, code: str, caption: str = "") -> None:
    if caption:
        cp = doc.add_paragraph()
        cp.paragraph_format.space_before = Pt(4)
        cp.paragraph_format.space_after = Pt(2)
        cp.paragraph_format.keep_with_next = True
        cr = cp.add_run(caption)
        cr.bold = True
        cr.font.name = FONT_CODE
        cr.font.size = Pt(8.8)
        cr.font.color.rgb = COLOR_SECONDARY

    p = doc.add_paragraph()
    p.paragraph_format.left_indent = Cm(0.3)
    p.paragraph_format.right_indent = Cm(0.3)
    p.paragraph_format.space_before = Pt(2)
    p.paragraph_format.space_after = Pt(6)
    p.paragraph_format.line_spacing = 1.05
    set_paragraph_shading(p, HEX_CODE_BG)
    set_paragraph_left_border(p, HEX_SECONDARY, sz=14)
    r = p.add_run(code.rstrip())
    r.font.name = FONT_CODE
    r.font.size = Pt(8.5)
    r.font.color.rgb = COLOR_CODE


def add_callout(doc: Document, title: str, body: str, warn: bool = False) -> None:
    p = doc.add_paragraph()
    p.paragraph_format.left_indent = Cm(0.4)
    p.paragraph_format.right_indent = Cm(0.4)
    p.paragraph_format.space_before = Pt(4)
    p.paragraph_format.space_after = Pt(7)
    set_paragraph_shading(p, HEX_CALLOUT_BG if warn else HEX_LIGHT_BG)
    set_paragraph_left_border(p, HEX_CALLOUT_BDR if warn else HEX_ACCENT, sz=18)
    rt = p.add_run(title + "  ")
    rt.bold = True
    rt.font.name = FONT_BODY
    rt.font.size = Pt(10.0)
    rt.font.color.rgb = COLOR_WARN if warn else COLOR_PRIMARY
    rb = p.add_run(body)
    rb.font.name = FONT_BODY
    rb.font.size = Pt(9.8)
    rb.font.color.rgb = COLOR_TEXT


def add_styled_table(
    doc: Document,
    headers: List[str],
    rows: List[Tuple[str, ...]],
    col_widths_cm: List[float],
    code_cols: Tuple[int, ...] = (),
) -> None:
    tbl = doc.add_table(rows=1 + len(rows), cols=len(headers))
    tbl.alignment = WD_TABLE_ALIGNMENT.CENTER
    tbl.autofit = False
    set_table_borders(tbl)

    for i, h_txt in enumerate(headers):
        cell = tbl.rows[0].cells[i]
        cell.width = Cm(col_widths_cm[i])
        set_cell_shading(cell, HEX_PRIMARY)
        set_cell_margins(cell, top=80, bottom=80, left=95, right=95)
        p = cell.paragraphs[0]
        p.paragraph_format.space_after = Pt(0)
        r = p.add_run(h_txt)
        r.bold = True
        r.font.name = FONT_BODY
        r.font.size = Pt(9.2)
        r.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)

    for r_idx, row in enumerate(rows, start=1):
        bg = "FFFFFF" if r_idx % 2 == 1 else HEX_ZEBRA
        for c_idx, val in enumerate(row):
            cell = tbl.rows[r_idx].cells[c_idx]
            cell.width = Cm(col_widths_cm[c_idx])
            set_cell_shading(cell, bg)
            set_cell_margins(cell, top=65, bottom=65, left=95, right=95)
            p = cell.paragraphs[0]
            p.paragraph_format.space_after = Pt(0)
            r = p.add_run(val)
            is_code = c_idx in code_cols
            r.font.name = FONT_CODE if is_code else FONT_BODY
            r.font.size = Pt(8.4 if is_code else 9.2)
            r.bold = (c_idx == 0 and not is_code)
            r.font.color.rgb = COLOR_CODE if is_code else COLOR_TEXT

    sp = doc.add_paragraph()
    sp.paragraph_format.space_before = Pt(0)
    sp.paragraph_format.space_after = Pt(4)


# ---------------------------------------------------------------------------
# Document Content Data
# ---------------------------------------------------------------------------

SIM_FILES = [
    ("scripts/sim/GameSession.gd", "7,179", "Main simulation facade. Owns maps, player vitals, turn clock, day/night cycle, fog of war, combat, spells, dungeons, and the action log."),
    ("scripts/sim/PartyManager.gd", "928", "Manages recruitable companions, active party slots, Mount/Host Bond Slots, AI stances, companion gear, and XP."),
    ("scripts/sim/DungeonGenerator.gd", "553", "Deterministically builds 20×20 underground cavern floors and boss sanctums from data/dungeons.json."),
    ("scripts/sim/InventoryManager.gd", "392", "Handles stackable & unique items, 3 equipment slots (Weapon/Armor/Accessory), carry weight, auto-best-tool lookup, and durability."),
    ("scripts/sim/BuildingSystem.gd", "374", "Tracks placed homestead floors/structures, door open/close state, nearby crafting stations, beds, and per-chest storage."),
    ("scripts/sim/EnemyAI.gd", "372", "5 enemy AI patterns (predator, thief, warrior, ranged, boss) with line-of-sight checks, kiting, and boss telegraph attacks."),
    ("scripts/sim/MerchantSystem.gd", "347", "Controls the Traveling Merchant's 2-day visit schedule, day-scaled rotating stock, buyback list, and 50% sell prices."),
    ("scripts/sim/DataRegistry.gd", "328", "Loads and indexes all 18 JSON catalogs from data/ into read-only dictionaries at startup."),
    ("scripts/sim/ItemFactory.gd", "316", "Procedurally combines base item types × materials × quality tiers × Crafting skill into concrete item stats and tooltips."),
    ("scripts/sim/FarmingSystem.gd", "313", "Tracks planted crop plots, per-turn growth stages, harvesting yields, and Farming-skill-scaled improved seed breeding."),
    ("scripts/sim/SaveSystem.gd", "301", "Saves and loads the entire GameSession to/from user://savegame.json with schema checks and Vector2i/int normalization."),
    ("scripts/sim/CharacterProgression.gd", "287", "Tracks 6 attributes and 10 skills with Elin-style Potential % multipliers, level curves, potential decay, and linked attribute XP."),
    ("scripts/sim/CraftingSystem.gd", "284", "Validates recipes across 5 stations + hand-craft, checks ingredients, rolls item quality from Crafting skill, and builds UI previews."),
    ("scripts/sim/CombatSystem.gd", "243", "Tabletop XdY+Z dice combat: To-Hit vs DV (80% dodge cap), elevation bonuses, Pen vs PV armor mitigation, and critical hits."),
    ("scripts/sim/CookingSystem.gd", "236", "Combines 1–3 ingredients into meals with Cooking-skill scaling, Attribute XP bonuses, and Potential restoration."),
    ("scripts/sim/OverworldGenerator.gd", "191", "Deterministically generates the 30×30 two-biome overworld (Meadow & Forest + Rocky Highlands), pond, homestead, and dungeon entrance."),
]

UI_FILES = [
    ("scripts/ui/Main.gd", "2,043", "Main scene controller. Wires keyboard/mouse input to GameSession, updates WorldRenderer, camera, night tint, HUD widgets, and windows."),
    ("scripts/ui/WorldRenderer.gd", "694", "Custom Node2D _draw() renderer for 32×32 pixel tiles, Fog of War shrouds, crops, structures, telegraphs, animations, and popups."),
    ("scripts/ui/CraftingModal.gd", "674", "Crafting & 3-slot Nutrition Cooking window (C) with station filters, material selection, and live item previews."),
    ("scripts/ui/InventoryModal.gd", "590", "Inventory & Equipment window (I) for equipping gear, eating meals, planting seeds, reading spellbooks, dismantling, and dropping."),
    ("scripts/ui/MerchantWindow.gd", "420", "Two-pane Traveling Merchant shop window for buying stock/buyback, selling items, and showing Gold."),
    ("scripts/ui/PartyWindow.gd", "390", "Party management window (P) for companion roster, Mount/Host Bond Slots, stances, feeding/reviving, and ally gear."),
    ("scripts/ui/CharacterSheetModal.gd", "379", "Character Sheet (K) showing race/class/feats, 6 attributes, 10 skills with XP/Potential bars, known spells, and hotbar pinning."),
    ("scripts/ui/ChestModal.gd", "354", "Two-column Storage Chest window for depositing and withdrawing items with live carry-weight recalculation."),
    ("scripts/ui/CharacterCreation.gd", "331", "Character Creation screen for Name, Seed, Run Mode (Standard/Permadeath), 5 Races, and 5 Classes with live previews."),
    ("scripts/ui/MinimapWidget.gd", "327", "Pixel-crisp HUD minimap rendering explored terrain, Fog of War, structures, stairs, chests, NPCs, and player marker."),
    ("scripts/ui/BuildModal.gd", "299", "Build Menu (B) listing all 10 buildable structures, material costs, and tile placement preview mode."),
    ("scripts/ui/PauseMenuModal.gd", "237", "Pause Menu (Esc) for Resume, Save (F5), Load (F9), Controls overlay, and Return to Title Screen."),
    ("scripts/ui/RunOverOverlay.gd", "220", "Permadeath Run Over epitaph overlay showing build, cause of death, days survived, and enemies slain."),
    ("scripts/ui/WidgetManagerWindow.gd", "209", "HUD Widget Manager (Tab) to toggle widget visibility, lock/unlock dragging, and reset HUD layout."),
    ("scripts/ui/WidgetLayoutStore.gd", "208", "Saves and restores HUD widget positions, visibility flags, and lock state in user://ui_layout.json."),
    ("scripts/ui/HudWidgetFrame.gd", "194", "Reusable draggable smoked-glass HUD widget container with screen-edge clamping."),
    ("scripts/ui/MinimalistTheme.gd", "194", "Shared 'Variant E' UI styling helper (smoked-glass panels and 1px warm-gold hairline borders)."),
    ("scripts/ui/FloatingWindowFrame.gd", "176", "Reusable non-blocking draggable floating window frame with header drag bar and click-to-raise z-order."),
    ("scripts/ui/BossHealthBarWidget.gd", "158", "Top-center Boss HP bar that appears only when a living boss is visible on screen."),
    ("scripts/ui/DungeonClearWindow.gd", "149", "Non-blocking reward summary window shown after clearing a dungeon and rolling Class Set loot."),
    ("scripts/ui/TitleScreen.gd", "134", "Title screen with Seed input, New Game, metadata-aware Continue, Controls, and Quit."),
    ("scripts/ui/AudioManager.gd", "68", "Autoloaded SFX manager preloading 31 retro WAV files and safely no-oping in headless test runs."),
    ("scripts/ui/AppState.gd", "6", "Autoloaded state bridge passing active_session and pending_seed_text between scenes."),
]

SNIPPETS = [
    (
        "1. Day/Night Cycle & Turn Loop",
        "scripts/sim/GameSession.gd (lines 2500–2512 & 2675–2697)",
        """func is_night() -> bool:
\treturn _turn_in_day >= DAY_TURN_LIMIT

func get_night_tint_strength() -> float:
\t# Smooth dusk 150..169, full night 170..229, dawn 230..239
\tif _turn_in_day < 150:
\t\treturn 0.0
\tif _turn_in_day < 170:
\t\treturn float(_turn_in_day - 150) / 20.0
\tif _turn_in_day < 230:
\t\treturn 1.0
\treturn float(TURNS_PER_DAY - _turn_in_day) / 10.0

func _advance_turns(amount: int, apply_hunger_tick: bool = true) -> Dictionary:
\t_total_turns += amount
\t_turn_in_day += amount
\twhile _turn_in_day >= TURNS_PER_DAY:
\t\t_turn_in_day -= TURNS_PER_DAY
\t\t_day += 1""",
        "Time only moves when the player acts (1 turn to walk, 3 to chop/mine, 5 to craft, 100 to sleep). "
        "Each day is 240 turns: turns 0–159 are Day and 160–239 are Night. get_night_tint_strength() returns a smooth "
        "0.0-to-1.0 float so Main.gd can blend the daylight and night colors gradually at dusk and dawn.",
    ),
    (
        "2. XP & Potential Progression Formula",
        "scripts/sim/CharacterProgression.gd (lines 40–42 & 188–202)",
        """static func required_xp_for_level(level: int) -> int:
\tvar safe_level: int = maxi(1, level)
\treturn int(round(50.0 * pow(float(safe_level), 1.35)))

func _apply_xp_to_entry(entry: Dictionary, base_xp: float) -> Dictionary:
\tvar potential_used: float = float(entry["potential"])
\tvar effective_xp: float = base_xp * (potential_used / 100.0)
\tentry["xp"] = float(entry["xp"]) + effective_xp
\twhile float(entry["xp"]) >= float(entry["required_xp"]):
\t\tentry["xp"] = float(entry["xp"]) - float(entry["required_xp"])
\t\tvar new_level: int = int(entry["level"]) + 1
\t\tvar new_pot: float = maxf(MIN_POTENTIAL, float(entry["potential"]) - LEVEL_UP_POTENTIAL_DECAY)
\t\tentry["level"] = new_level
\t\tentry["potential"] = new_pot
\t\tentry["required_xp"] = required_xp_for_level(new_level)""",
        "Inspired by Elin: every skill and attribute has a Potential % (20%–300%). Base XP is multiplied by Potential / 100. "
        "Each time you level up, the next level costs 50 * level^1.35 XP and your Potential drops by 15%—which encourages "
        "eating cooked meals to restore Potential.",
    ),
    (
        "3. Modular Item Generation",
        "scripts/sim/ItemFactory.gd (lines 53–64 & 69–73)",
        """var power_mult: float = float(mat_def.get("power_mult", 1.0)) * float(qual_def.get("power_mult", 1.0))
var dur_mult: float = float(mat_def.get("durability_mult", 1.0)) * float(qual_def.get("durability_mult", 1.0))
var value_mult: float = float(mat_def.get("value_mult", 1.0)) * float(qual_def.get("value_mult", 1.0))
var skill_bonus_mult: float = 1.0 + float(maxi(0, crafting_skill_level - 1)) * 0.03

var base_power: int = int(type_def.get("base_power", 1))
var power: int = maxi(1, int(round(float(base_power) * power_mult * skill_bonus_mult)))

if dice_count > 0 and dice_sides > 0:
\tdice_sides = maxi(2, int(round(float(dice_sides) * float(mat_def.get("power_mult", 1.0)))))
\tdice_bonus = dice_bonus + int(qual_def.get("dice_bonus", 0))""",
        "Instead of hardcoding hundreds of items, ItemFactory multiplies 3 small JSON tables together: "
        "Base Item Type (e.g. Sword) × Material (e.g. Iron) × Quality (e.g. Superior) + your Crafting level. "
        "Adding one new material in JSON automatically unlocks new weapons, tools, and armor.",
    ),
    (
        "4. Tabletop Combat Math (Dodge & Armor Mitigation)",
        "scripts/sim/CombatSystem.gd (lines 35–39 & 57–69)",
        """static func compute_dodge_chance(effective_hit: int, effective_dv: int) -> float:
\tif effective_dv <= 0:
\t\treturn 0.0
\tvar denom: float = float(maxi(1, effective_dv + maxi(1, effective_hit)))
\treturn clampf(float(effective_dv) / denom, 0.0, MAX_DODGE_CHANCE)

static func apply_pv_mitigation(raw_damage: int, defender_pv: int, attacker_pen: int) -> Dictionary:
\tvar effective_pv: int = maxi(0, defender_pv - maxi(0, attacker_pen))
\tvar asymp_mult: float = 100.0 / (100.0 + float(effective_pv) * 3.0)
\tvar after_asymp: int = int(round(float(maxi(1, raw_damage)) * asymp_mult))
\tvar flat_mit: int = int(floor(float(effective_pv) * 0.25))
\tvar final_dmg: int = maxi(1, after_asymp - flat_mit)""",
        "Combat works in two clean steps: (1) Hit Check compares attacker To-Hit against defender DV, capped at 80% dodge so "
        "attacks can always land; (2) Damage Mitigation subtracts weapon Penetration from armor PV, applies an asymptotic "
        "curve plus flat reduction, and guarantees at least 1 damage on a hit.",
    ),
    (
        "5. Deterministic Seeded World Generation",
        "scripts/sim/OverworldGenerator.gd (lines 20–35)",
        """for y: int in range(HEIGHT):
\tvar row: Array[Dictionary] = []
\tfor x: int in range(WIDTH):
\t\tvar boundary: float = 16.0 + 3.0 * sin(float(y) * 0.28 + phase_a) + 1.5 * cos(float(y) * 0.65 + phase_b)
\t\tvar is_highland: bool = float(x) >= boundary
\t\tvar biome: String = "rocky_highlands" if is_highland else "meadow_forest"
\t\tvar tile_id: String = "grass"
\t\tif biome == "meadow_forest":
\t\t\tif rng.randf() < 0.20:
\t\t\t\ttile_id = "tree" """,
        "Using a seeded RandomNumberGenerator and sin/cos wave math, the 30×30 map splits naturally into Lush Meadow & Forest "
        "on the left and elevated Rocky Highlands on the right. Typing the same World Seed on the Title Screen always produces "
        "the exact same map.",
    ),
    (
        "6. Fog of War & Dynamic Vision Radius",
        "scripts/sim/GameSession.gd (lines 3289–3293 & 3318–3334)",
        """func get_vision_radius() -> int:
\tvar base: int = VISION_RADIUS_DUNGEON if is_in_dungeon() else (VISION_RADIUS_NIGHT if is_night() else VISION_RADIUS_DAY)
\tvar eff_per: int = _progression.get_attribute_level("perception") + int(_party.get_host_bonuses().get("perception", 0))
\tvar per_bonus: int = clampi(int(floor(float(maxi(0, eff_per)) / float(VISION_PERCEPTION_STEP))), 0, VISION_PERCEPTION_MAX_BONUS)
\treturn base + per_bonus

func _recompute_visibility() -> void:
\t_visible_tiles.clear()
\tvar radius: int = get_vision_radius()
\tfor dy in range(-radius, radius + 1):
\t\tfor dx in range(-radius, radius + 1):
\t\t\tif dx * dx + dy * dy <= radius * radius and has_line_of_sight(_player_pos, _player_pos + Vector2i(dx, dy)):
\t\t\t\t_visible_tiles[_player_pos + Vector2i(dx, dy)] = true""",
        "Every move recalculates visible tiles in a circle using Bresenham line-of-sight so walls and trees block vision. "
        "Vision shrinks at night (7 tiles by day -> 4 at night -> 5 in dungeons) and grows with your Perception attribute.",
    ),
    (
        "7. Data-Driven Game Balance (JSON)",
        "data/materials.json (lines 1–11)",
        """{
  "materials": [
    { "id": "wood",    "hardness": 1, "power_mult": 1.0,  "weight_mult": 0.8,  "durability_mult": 1.0, "value_mult": 1.0 },
    { "id": "stone",   "hardness": 2, "power_mult": 1.15, "weight_mult": 1.3,  "durability_mult": 1.2, "value_mult": 1.1 },
    { "id": "copper",  "hardness": 3, "power_mult": 1.3,  "weight_mult": 1.15, "durability_mult": 1.4, "value_mult": 1.5 },
    { "id": "iron",    "hardness": 5, "power_mult": 1.65, "weight_mult": 1.25, "durability_mult": 1.9, "value_mult": 2.4 },
    { "id": "mithril", "hardness": 8, "power_mult": 2.4,  "weight_mult": 0.75, "durability_mult": 3.0, "value_mult": 6.0 }
  ]
}""",
        "All 18 data/*.json files separate game data from engine code. DataRegistry.gd loads them once on startup, so "
        "rebalancing enemies, spells, crops, recipes, or materials requires zero GDScript changes.",
    ),
    (
        "8. Simulation / Presentation Separation (UI Sync)",
        "scripts/ui/Main.gd (lines 1792–1805 & 1826–1832)",
        """func _sync_all_views() -> void:
\tvar popups: Array[Dictionary] = _session.pop_floating_popups()
\tif not popups.is_empty():
\t\t_world_renderer.call("add_popups", popups)
\t_world_renderer.call("refresh")
\t_camera.position = _world_renderer.call("get_player_world_position")
\t_update_night_tint()
\t_update_hud()

func _update_night_tint() -> void:
\tif bool(_session.is_in_dungeon()):
\t\t_night_modulate.color = _session.get_active_ambient_tint()
\t\treturn
\tvar strength: float = float(_session.get_time_state().get("night_tint_strength", 0.0))
\t_night_modulate.color = DAY_MODULATE.lerp(NIGHT_MODULATE, clampf(strength, 0.0, 1.0))""",
        "Main.gd never calculates HP, combat, or time itself—it asks GameSession to process an action, then calls "
        "_sync_all_views() to redraw tiles, move the camera, blend the day/night tint, and refresh HUD labels. "
        "That clean split is why all 34 automated test suites run headlessly without opening a window.",
    ),
]

DEMO_EXAMPLES = [
    (
        "1. Start With Extra Gold & More HP",
        "\"Can you make the player start richer or tankier?\"",
        "scripts/sim/GameSession.gd (lines 285 & 290)",
        "_gold = 0\nvar base_max_hp: int = 100",
        "_gold = 500\nvar base_max_hp: int = 250",
        "Start a New Game: the Vitals HUD immediately shows 250/250 HP (+class bonus) and 500 Gold in your wallet—enough to buy items from the Traveling Merchant right away.",
        "GameSession initializes player vitals and currency in one place when starting a new session.",
    ),
    (
        "2. Start the Game at Night",
        "\"Can you show me the Night lighting and enemies right away?\"",
        "scripts/sim/GameSession.gd (line 248)",
        "_turn_in_day = 0",
        "_turn_in_day = 175",
        "The world immediately opens in full Night with the dark blue tint and smaller Fog-of-War vision circle (radius 4 + Perception bonus) instead of waiting 160 turns.",
        "Turn 175 sits inside the full-night band (170–229), triggering both is_night() and night tinting on turn 0.",
    ),
    (
        "3. Speed Up the Day/Night Cycle",
        "\"Can you make a day pass much faster?\"",
        "scripts/sim/GameSession.gd (lines 29–30)",
        "const TURNS_PER_DAY: int = 240\nconst DAY_TURN_LIMIT: int = 160",
        "const TURNS_PER_DAY: int = 60\nconst DAY_TURN_LIMIT: int = 40",
        "A full day now takes only 60 turns (night starts at turn 40), letting you walk around and demonstrate a full Day -> Night -> Dawn cycle in ~30 seconds.",
        "The entire clock, HUD display, and dusk/dawn triggers read these two constants.",
    ),
    (
        "4. Super-Fast Level-Ups (3× XP & Low Threshold)",
        "\"Can you make the player level up faster?\"",
        "scripts/sim/CharacterProgression.gd (lines 8 & 42)",
        "const INITIAL_POTENTIAL: float = 100.0\nreturn int(round(50.0 * pow(float(safe_level), 1.35)))",
        "const INITIAL_POTENTIAL: float = 300.0\nreturn int(round(15.0 * pow(float(safe_level), 1.35)))",
        "Every skill and attribute starts at 300% Potential (3× XP) and only needs 15 XP for Level 2—chopping 1–2 trees or landing 1–2 hits triggers a live level-up!",
        "Demonstrates how Elin's Potential multiplier and exponential level curve work together.",
    ),
    (
        "5. Instant, Zero-Stamina Woodcutting & Mining",
        "\"Can you remove the stamina cost or speed up gathering?\"",
        "scripts/sim/GameSession.gd (lines 46–51)",
        "const CHOP_TURNS: int = 3\nconst CHOP_STAMINA_COST: int = 4\nconst MINE_TURNS: int = 3\nconst MINE_STAMINA_COST: int = 5",
        "const CHOP_TURNS: int = 1\nconst CHOP_STAMINA_COST: int = 0\nconst MINE_TURNS: int = 1\nconst MINE_STAMINA_COST: int = 0",
        "Bumping into trees or ore veins harvests them in 1 turn with 0 Stamina drain, making live crafting/building demos effortless.",
        "Action costs are centralized as named constants at the top of GameSession.gd.",
    ),
    (
        "6. Give a Starter Superior Iron Sword & Bigger Backpack",
        "\"Can you give the player a strong starting weapon and more carry weight?\"",
        "scripts/sim/GameSession.gd (lines 261 & 308)",
        "# Line 261 (starter items)\n# Line 308: 15 + base_str * 2",
        "# Add right after line 261:\n_inventory.add_item(_item_factory.create_item(_registry, \"sword\", \"iron\", \"superior\"))\n# Line 308: 50 + base_str * 2",
        "Press I on turn 1: a Superior Iron Sword is already in your inventory ready to equip, and your carry capacity jumps by +35 kg.",
        "Shows ItemFactory creating a modular weapon on the fly from type + material + quality strings.",
    ),
    (
        "7. Make Forest Slimes Super Weak (or Boss-Strong) [JSON]",
        "\"Can you change an enemy's HP or attack damage?\"",
        "data/enemies.json (lines 7, 10, 16)",
        "\"max_hp\": 24,\n\"dice_bonus\": 1,\n\"aggro_range\": 6",
        "\"max_hp\": 5,    # (or 80 for a tank!)\n\"dice_bonus\": 10,\n\"aggro_range\": 12",
        "With max_hp=5, Forest Slimes die in 1 hit. With max_hp=80, dice_bonus=10, aggro_range=12, they spot you from across the map and hit like mini-bosses.",
        "Pure JSON edit—proves the game is data-driven with zero code changes needed.",
    ),
    (
        "8. Overpower Mithril Gear Multiplier [JSON]",
        "\"Can you change how strong a material is?\"",
        "data/materials.json (line 10)",
        "\"power_mult\": 2.4",
        "\"power_mult\": 5.0",
        "Every Mithril weapon, tool, and armor generated by ItemFactory instantly doubles its Power, Armor PV, and damage dice.",
        "One number in materials.json automatically scales every Mithril item in the entire game.",
    ),
    (
        "9. Instant Crop Growth (Harvest in 6 Turns) [JSON]",
        "\"Can you show farming without waiting days?\"",
        "data/crops.json (line 10)",
        "\"turns_per_stage\": 80",
        "\"turns_per_stage\": 2",
        "Plant Wheat on grass, take 6 steps (3 stages × 2 turns), watch the sprite grow through every stage, and harvest it live in seconds!",
        "FarmingSystem reads growth speed directly from data/crops.json.",
    ),
    (
        "10. Expand Fog-of-War Vision Radius",
        "\"Can you make the player see much further?\"",
        "scripts/sim/GameSession.gd (lines 108–110)",
        "const VISION_RADIUS_DAY: int = 7\nconst VISION_RADIUS_NIGHT: int = 4\nconst VISION_RADIUS_DUNGEON: int = 5",
        "const VISION_RADIUS_DAY: int = 15\nconst VISION_RADIUS_NIGHT: int = 10\nconst VISION_RADIUS_DUNGEON: int = 12",
        "Both the main map and the Minimap immediately reveal a huge lit circle around the player, even at night and underground.",
        "Vision constants feed directly into _recompute_visibility() and Bresenham line-of-sight.",
    ),
    (
        "11. Zoom Camera Out & Make a 'Blood Moon' Night Tint",
        "\"Can you change the camera zoom or night lighting color?\"",
        "scenes/Main.tscn (line 26) & scripts/ui/Main.gd (line 23)",
        "Main.tscn L26: zoom = Vector2(2, 2)\nMain.gd L23:   const NIGHT_MODULATE := Color(0.32, 0.38, 0.58, 1.0)",
        "Main.tscn L26: zoom = Vector2(1.25, 1.25)\nMain.gd L23:   const NIGHT_MODULATE := Color(0.55, 0.25, 0.35, 1.0)",
        "The camera pulls back so you can see most of the 30×30 world at once, and nightfall turns into a dramatic crimson Blood Moon tint.",
        "Pure presentation change—zero effect on simulation math or tests.",
    ),
    (
        "12. Overpowered Cheap Spells & 100% Merchant Sell Price",
        "\"Can you tweak magic damage/MP cost or shop prices?\"",
        "data/spells.json (lines 22 & 27) & scripts/sim/MerchantSystem.gd (line 7)",
        "spells.json:      \"mp_cost\": 10, \"base_power\": 11\nMerchantSystem:   const SELL_PRICE_RATIO: float = 0.5",
        "spells.json:      \"mp_cost\": 1,  \"base_power\": 35\nMerchantSystem:   const SELL_PRICE_RATIO: float = 1.0",
        "Ember Burst costs only 1 MP and blasts a 3×3 area for massive damage; the Traveling Merchant now pays 100% of item value instead of 50%.",
        "Shows both JSON spell tuning and GDScript economy constants side by side.",
    ),
]


# ---------------------------------------------------------------------------
# Builders
# ---------------------------------------------------------------------------

def build_cover(doc: Document) -> None:
    banner = doc.add_table(rows=1, cols=1)
    banner.alignment = WD_TABLE_ALIGNMENT.CENTER
    banner.autofit = False
    banner.columns[0].width = Cm(17.0)
    cell = banner.cell(0, 0)
    set_cell_shading(cell, HEX_PRIMARY)
    set_cell_margins(cell, top=140, bottom=140, left=180, right=180)
    bp = cell.paragraphs[0]
    bp.paragraph_format.space_after = Pt(0)
    br = bp.add_run("CODEBASE WALKTHROUGH & LIVE DEMO CHEAT SHEET")
    br.bold = True
    br.font.name = FONT_BODY
    br.font.size = Pt(10)
    br.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)

    sp = doc.add_paragraph()
    sp.paragraph_format.space_before = Pt(36)

    tp = doc.add_paragraph()
    tp.paragraph_format.space_after = Pt(6)
    tr = tp.add_run("Echoes of the Wild")
    tr.bold = True
    tr.font.name = FONT_BODY
    tr.font.size = Pt(32)
    tr.font.color.rgb = COLOR_PRIMARY

    sub = doc.add_paragraph()
    sub.paragraph_format.space_after = Pt(22)
    sr = sub.add_run("How the Game Code Works + 12 Live Teacher Demo Code Changes")
    sr.font.name = FONT_BODY
    sr.font.size = Pt(14)
    sr.font.color.rgb = COLOR_SECONDARY
    set_paragraph_bottom_border(sub, HEX_ACCENT, sz=12)

    add_body(
        doc,
        "This guide explains every script and JSON file in Echoes of the Wild in plain English, "
        "walks through the core formulas with real code snippets, and gives you 12 safe, tested "
        "code changes you can make live if your teacher asks you to modify the game during a demo.",
        space_after=18,
    )

    add_styled_table(
        doc,
        ["Project Metric", "Value"],
        [
            ("Engine & Language", "Godot 4.7.2 Standard (Statically Typed GDScript)"),
            ("Simulation Layer (scripts/sim/)", "16 pure RefCounted scripts (zero UI dependencies)"),
            ("Presentation & UI Layer (scripts/ui/)", "23 scripts + 3 Godot scenes (TitleScreen, CharacterCreation, Main)"),
            ("Data-Driven Catalogs (data/)", "18 external JSON files (materials, enemies, recipes, spells, dungeons, etc.)"),
            ("Automated Verification", "34 headless test suites via tools/check.ps1 & tests/test_runner.gd"),
            ("Live Demo Tweaks Included", "12 safe, high-impact edits with exact file paths & line numbers"),
        ],
        [6.2, 10.8],
    )

    sp2 = doc.add_paragraph()
    sp2.paragraph_format.space_before = Pt(16)
    toc_h = doc.add_heading("Table of Contents", level=2)
    toc_h.paragraph_format.space_before = Pt(8)
    hint = doc.add_paragraph()
    hint.paragraph_format.space_after = Pt(4)
    hr = hint.add_run("(Right-click and choose 'Update Field' in Word to refresh page numbers.)")
    hr.italic = True
    hr.font.name = FONT_BODY
    hr.font.size = Pt(9)
    hr.font.color.rgb = COLOR_MUTED
    toc_p = doc.add_paragraph()
    add_field(toc_p, 'TOC \\o "1-2" \\h \\z \\u', 10.0, COLOR_TEXT)


def build_part1_architecture(doc: Document) -> None:
    add_h1(doc, "Part 1: Big-Picture Architecture")
    add_body(
        doc,
        "Echoes of the Wild is built around one core engineering rule: Simulation / Presentation Separation. "
        "All game rules live in pure GDScript classes that do not know anything about buttons, sprites, or audio. "
        "The Godot UI simply sends player inputs to the simulation and draws whatever state comes back.",
    )

    add_code_box(
        doc,
        """  [ Player Input: Keyboard / Mouse ]
                  │
                  ▼
       scripts/ui/Main.gd  (Scene Controller)
                  │  calls action methods (move, chop, attack, cast...)
                  ▼
     scripts/sim/GameSession.gd  (Single Facade)
        ├── DataRegistry.gd ◄── 18 data/*.json files
        ├── OverworldGenerator / DungeonGenerator
        ├── CharacterProgression / ItemFactory / InventoryManager
        ├── CraftingSystem / CookingSystem / FarmingSystem / BuildingSystem
        ├── CombatSystem / EnemyAI / PartyManager / MerchantSystem
        └── SaveSystem.gd ──► user://savegame.json
                  │
                  ▼  Main.gd calls _sync_all_views()
     WorldRenderer.gd (_draw 32×32 tiles) + 7 HUD Widgets + Floating Windows""",
        caption="Data & Control Flow (One Turn Loop)",
    )

    doc.add_heading("Why This Architecture Is Easy to Explain to a Teacher", level=2)
    add_bullet(doc, "1. Headless Testability: ", "Because scripts/sim/ has zero Node or SceneTree dependencies, 34 automated test suites run in seconds from the command line without opening a window.")
    add_bullet(doc, "2. Data-Driven Balance (18 JSON files): ", "Enemies, materials, recipes, crops, spells, races, classes, and dungeons live in data/*.json. You can rebalance the game without touching GDScript.")
    add_bullet(doc, "3. Facade Pattern (GameSession.gd): ", "UI screens only talk to GameSession instead of wiring 15 managers together directly. That keeps UI code simple and prevents bugs.")
    add_bullet(doc, "4. Modular Variant E UI: ", "HUD widgets (HudWidgetFrame.gd) can be dragged, hidden, or locked and save their layout to user://ui_layout.json. Floating windows (FloatingWindowFrame.gd) do not block map clicks.")
    add_bullet(doc, "5. Preload Safety: ", "Scripts use preload(\"res://...\") instead of global class_name lookups, verified by tools/check.ps1 so headless CLI runs never break on a fresh checkout.")


def build_part2_file_map(doc: Document) -> None:
    add_h1(doc, "Part 2: Complete File-by-File Code Map")
    add_body(
        doc,
        "Use these tables if your teacher asks \"Where is X implemented?\" Every script in the project is listed below with its line count and plain-English responsibility.",
    )

    doc.add_heading("2.1 Simulation Layer (scripts/sim/ — 16 Files)", level=2)
    add_styled_table(doc, ["File Path", "Lines", "What It Does"], SIM_FILES, [5.6, 1.5, 9.9], code_cols=(0,))

    doc.add_heading("2.2 Presentation & UI Layer (scripts/ui/ — 23 Files)", level=2)
    add_styled_table(doc, ["File Path", "Lines", "What It Does"], UI_FILES, [5.6, 1.5, 9.9], code_cols=(0,))

    doc.add_heading("2.3 Data Catalogs (data/ — 18 JSON Files) & Scenes", level=2)
    add_bullet(doc, "Core World & Character JSON: ", "biomes.json, tiles.json, attributes.json, skills.json, races.json, classes.json, class_sets.json, dungeons.json")
    add_bullet(doc, "Items, Crafting & Survival JSON: ", "materials.json, item_types.json, qualities.json, recipes.json, ingredients.json, crops.json, structures.json")
    add_bullet(doc, "Combat, Magic & Party JSON: ", "enemies.json, spells.json, companions.json")
    add_bullet(doc, "Godot Scenes (scenes/): ", "TitleScreen.tscn (entry point), CharacterCreation.tscn (build setup), Main.tscn (world + camera + HUD layers).")


def build_part3_walkthroughs(doc: Document) -> None:
    add_h1(doc, "Part 3: Core Code Walkthroughs")
    add_body(
        doc,
        "Below are 8 real code snippets straight from the project. Each includes a short plain-English explanation you can use when walking your teacher through how the game works.",
    )

    for title, loc, code, explanation in SNIPPETS:
        doc.add_heading(title, level=2)
        add_code_box(doc, code, caption=loc)
        add_body(doc, explanation, bold_prefix="How to explain it: ", space_after=8)


def build_part4_live_demo(doc: Document) -> None:
    add_h1(doc, "Part 4: Live Demo Cheat Sheet (12 Safe Code Changes)")
    add_callout(
        doc,
        "LIVE DEMO PRO TIP:",
        "Save the file (Ctrl+S) and press F5 in Godot to see any change immediately. "
        "JSON edits (#7, #8, #9, #12) are the safest live tweaks because they cannot cause GDScript syntax errors. "
        "After the demo, run 'git checkout -- .' to cleanly reset all demo changes.",
        warn=True,
    )

    doc.add_heading("Quick-Reference Index", level=2)
    summary_rows = [
        (ex[0], ex[2], ex[5].split(":")[0] if ":" in ex[5] else ex[5][:78] + "...")
        for ex in DEMO_EXAMPLES
    ]
    add_styled_table(
        doc,
        ["Demo Tweak", "Where to Edit", "Immediate Result"],
        summary_rows,
        [5.0, 5.2, 6.8],
        code_cols=(1,),
    )

    doc.add_heading("Step-by-Step Live Change Cards", level=2)
    for title, prompt, loc, before, after, effect, why in DEMO_EXAMPLES:
        doc.add_heading(title, level=3)
        add_body(doc, prompt, bold_prefix="If the teacher asks: ", space_after=2)
        add_body(doc, loc, bold_prefix="File & Line(s): ", space_after=3)
        add_code_box(doc, f"# BEFORE\n{before}\n\n# AFTER\n{after}")
        add_body(doc, effect, bold_prefix="What happens when you re-run: ", space_after=2)
        add_body(doc, why, bold_prefix="1-line explanation for teacher: ", space_after=8)


def build_part5_commands(doc: Document) -> None:
    add_h1(doc, "Part 5: Useful Commands During Your Demo")
    add_body(doc, "Keep these PowerShell commands handy if your teacher wants to see automated tests pass or wants you to revert your live edits:")

    add_code_box(
        doc,
        """# 1. Run ALL static checks + 34 headless Godot test suites
powershell -ExecutionPolicy Bypass -File .\\tools\\check.ps1

# 2. Run one fast test suite (e.g., combat or farming)
powershell -ExecutionPolicy Bypass -File .\\tools\\check.ps1 -Suite combat

# 3. See exactly what you changed during the live demo
git diff

# 4. Undo all live demo edits cleanly back to the committed version
git checkout -- .""",
        caption="PowerShell Commands (run from project root)",
    )


def main() -> None:
    doc = Document()
    configure_doc(doc)
    build_cover(doc)
    build_part1_architecture(doc)
    build_part2_file_map(doc)
    build_part3_walkthroughs(doc)
    build_part4_live_demo(doc)
    build_part5_commands(doc)

    OUTPUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    doc.save(str(OUTPUT_PATH))
    size_kb = OUTPUT_PATH.stat().st_size / 1024.0
    print(f"Saved {OUTPUT_PATH} ({size_kb:.1f} KB)")


if __name__ == "__main__":
    main()
