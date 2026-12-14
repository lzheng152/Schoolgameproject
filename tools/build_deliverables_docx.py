#!/usr/bin/env python3
"""Build formatted Word (.docx) school deliverable portfolios in English and Dutch.

Compiles GDD, TDD, DEVLOG, CHECKLIST, CHANGELOG, and a Visual Showcase appendix
from docs/en/ and docs/nl/ into:
  - docs/en/Echoes_of_the_Wild_Deliverables_EN.docx
  - docs/nl/Echoes_of_the_Wild_Deliverables_NL.docx
"""

from __future__ import annotations

import os
import re
from pathlib import Path
from typing import List, Tuple

import docx
from docx import Document
from docx.enum.table import WD_ALIGN_VERTICAL, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement, parse_xml
from docx.oxml.ns import nsdecls, qn
from docx.shared import Cm, Inches, Pt, RGBColor

ROOT = Path(__file__).resolve().parent.parent
SCREENSHOTS_DIR = ROOT / "screenshots"

# Theme palette (forest / slate matching Echoes of the Wild)
COLOR_PRIMARY = RGBColor(0x1B, 0x43, 0x32)      # Deep forest green
COLOR_SECONDARY = RGBColor(0x2D, 0x6A, 0x4F)    # Medium forest green
COLOR_ACCENT = RGBColor(0x40, 0x91, 0x6C)       # Soft emerald
COLOR_TEXT = RGBColor(0x1F, 0x29, 0x37)         # Dark charcoal
COLOR_MUTED = RGBColor(0x6B, 0x72, 0x80)        # Slate gray
COLOR_CODE = RGBColor(0x11, 0x18, 0x27)         # Near black

HEX_PRIMARY = "1B4332"
HEX_SECONDARY = "2D6A4F"
HEX_ACCENT = "40916C"
HEX_LIGHT_BG = "F3F7F5"
HEX_ZEBRA = "F8FAF9"
HEX_CODE_BG = "F3F4F6"
HEX_BORDER = "D1D5DB"

FONT_BODY = "Calibri"
FONT_CODE = "Consolas"


LANG_CONFIG = {
    "en": {
        "output": ROOT / "docs" / "en" / "Echoes_of_the_Wild_Deliverables_EN.docx",
        "docs_dir": ROOT / "docs" / "en",
        "title": "Echoes of the Wild",
        "subtitle": "Complete School Deliverables Portfolio (English)",
        "header_text": "Echoes of the Wild — School Deliverables (EN)",
        "page_label": "Page ",
        "of_label": " of ",
        "meta": [
            ("Project", "Echoes of the Wild"),
            ("Language", "English (EN)"),
            ("Engine & Tech", "Godot 4.7.2 Standard (Statically Typed GDScript, JSON Data-Driven)"),
            ("Genre", "2D Top-Down Sandbox Survival Roguelike RPG (inspired by Elin)"),
            ("Scope", "v0.1.0 – v2.0.0 (All 5 School Documentation Deliverables + Visual Showcase)"),
        ],
        "overview_heading": "Deliverables Overview",
        "overview_intro": (
            "This portfolio compiles all five school documentation deliverables for "
            "Echoes of the Wild into a single structured Word document, followed by a "
            "visual showcase of in-game screenshots."
        ),
        "overview_cols": ("#", "Deliverable", "Source File", "Description"),
        "deliverables": [
            ("GDD.md", "Game Design Document (GDD)", "Core concept, pillars, world, controls, survival vitals, crafting, cooking, farming, building, combat, and save/load."),
            ("TDD.md", "Technical Design Document (TDD)", "Simulation/presentation architecture, 14 headless simulation modules, JSON schemas, testing, and asset pipeline."),
            ("DEVLOG.md", "Development Log (DEVLOG)", "Milestone-by-milestone engineering goals, technical decisions, lessons learned, and visual verification notes."),
            ("CHECKLIST.md", "Project Checklist", "Complete milestone checklist tracking delivered features and automated test coverage from v0.1.0 to v1.0.0."),
            ("CHANGELOG.md", "Changelog", "Versioned history of all additions and fixes across every milestone from v0.1.0 through v2.0.0."),
        ],
        "toc_heading": "Table of Contents",
        "toc_hint": "(Right-click and select 'Update Field' in Microsoft Word to refresh page numbers.)",
        "appendix_title": "Appendix: Visual Showcase (In-Game Screenshots)",
        "appendix_intro": "Selected 1280×720 screenshots captured directly from the running Godot 4.7.2 build.",
        "screenshots": [
            ("01_title_screen.png", "Figure 1: Title Screen with New Game, Seed Input, Continue, Controls, and Quit."),
            ("02_overworld_day_hud.png", "Figure 2: Seeded 30×30 Overworld (Day) showing Homestead, Vitals HUD, and Action Log."),
            ("03_overworld_night.png", "Figure 3: Overworld at Night with atmospheric CanvasModulate night tinting."),
            ("04_character_sheet.png", "Figure 4: Character Sheet showing 6 Attributes, Skills, XP Progress, and Potential %."),
            ("05_inventory_equipment.png", "Figure 5: Inventory & Equipment Slots (Weapon, Armor, Accessory) with Carry Weight."),
            ("06_crafting_modal.png", "Figure 6: Modular Material Crafting interface across stations and materials."),
            ("07_cooking_modal.png", "Figure 7: 3-Ingredient Nutrition Cooking interface with meal preview."),
            ("08_build_menu.png", "Figure 8: Base Building menu with structure placement preview and material costs."),
            ("09_base_and_farm.png", "Figure 9: Built Homestead Base with structures, Storage Chest, and growing farm crops."),
            ("11_dungeon_combat.png", "Figure 10: Persistent 20×20 Underground Cavern Dungeon and turn-based combat."),
            ("13_side_by_side_windows.png", "Figure 11: Modular non-blocking Floating Windows side-by-side (v2.0.0)."),
            ("14_widget_manager.png", "Figure 12: Modular HUD Widget Manager for toggling, dragging, and locking widgets."),
        ],
    },
    "nl": {
        "output": ROOT / "docs" / "nl" / "Echoes_of_the_Wild_Deliverables_NL.docx",
        "docs_dir": ROOT / "docs" / "nl",
        "title": "Echoes of the Wild",
        "subtitle": "Compleet Overzicht Schoolproducten (Nederlands)",
        "header_text": "Echoes of the Wild — Schoolproducten (NL)",
        "page_label": "Pagina ",
        "of_label": " van ",
        "meta": [
            ("Project", "Echoes of the Wild"),
            ("Taal", "Nederlands (NL)"),
            ("Engine & Techniek", "Godot 4.7.2 Standard (Statisch Getypeerd GDScript, JSON Data-Driven)"),
            ("Genre", "2D Top-Down Sandbox Survival Roguelike RPG (geïnspireerd door Elin)"),
            ("Omvang", "v0.1.0 – v2.0.0 (Alle 5 School-documentatieproducten + Visueel Overzicht)"),
        ],
        "overview_heading": "Overzicht van de Schoolproducten",
        "overview_intro": (
            "Dit document bundelt alle vijf Nederlandse schoolproducten voor "
            "Echoes of the Wild in één overzichtelijk Word-document, aangevuld met een "
            "visueel overzicht van screenshots uit de game."
        ),
        "overview_cols": ("#", "Document", "Bronbestand", "Beschrijving"),
        "deliverables": [
            ("GDD.md", "Game Design Document (GDD)", "Concept, kernpijlers, wereld, besturing, vitals, craften, koken, landbouw, basisbouw, gevechten en opslaan/laden."),
            ("TDD.md", "Technical Design Document (TDD)", "Architectuur (simulatie vs. presentatie), 14 headless simulatiemodules, JSON-schema's, tests en asset-pipeline."),
            ("DEVLOG.md", "Ontwikkelingslogboek (DEVLOG)", "Mijlpaaloverzicht van doelen, technische keuzes, geleerde lessen en visuele verificatie."),
            ("CHECKLIST.md", "Projectchecklist", "Volledige mijlpaalchecklist met opgeleverde features en geautomatiseerde tests van v0.1.0 t/m v1.0.0."),
            ("CHANGELOG.md", "Wijzigingslogboek (CHANGELOG)", "Versiegeschiedenis van alle toevoegingen en bugfixes van v0.1.0 tot en met v2.0.0."),
        ],
        "toc_heading": "Inhoudsopgave",
        "toc_hint": "(Klik met de rechtermuisknop en kies 'Veld bijwerken' in Microsoft Word om paginanummers te vernieuwen.)",
        "appendix_title": "Bijlage: Visueel Overzicht (Screenshots uit de Game)",
        "appendix_intro": "Selectie van 1280×720 screenshots direct vastgelegd vanuit de draaiende Godot 4.7.2-build.",
        "screenshots": [
            ("01_title_screen.png", "Figuur 1: Titelscherm met New Game, Seed-invoer, Continue, Controls en Quit."),
            ("02_overworld_day_hud.png", "Figuur 2: Seeded 30×30 Bovenwereld (Overdag) met startkamp, Vitals-HUD en Action Log."),
            ("03_overworld_night.png", "Figuur 3: Bovenwereld bij Nacht met atmosferische CanvasModulate-nachttint."),
            ("04_character_sheet.png", "Figuur 4: Character Sheet met 6 Attributen, Vaardigheden, XP-voortgang en Potential %."),
            ("05_inventory_equipment.png", "Figuur 5: Inventaris & Uitrustingsslots (Weapon, Armor, Accessory) met draaggewicht."),
            ("06_crafting_modal.png", "Figuur 6: Modulair Materiaal-craften over werkstations en materialen."),
            ("07_cooking_modal.png", "Figuur 7: 3-Ingrediënten Voedingskoken met maaltijdvoorbeeld."),
            ("08_build_menu.png", "Figuur 8: Basisbouwmenu met plaatsingsvoorbeeld en materiaalkosten."),
            ("09_base_and_farm.png", "Figuur 9: Gebouwde basis met structuren, opslagkist en groeiende gewassen."),
            ("11_dungeon_combat.png", "Figuur 10: Persistente 20×20 Ondergrondse Grot-dungeon en beurtgebaseerde gevechten."),
            ("13_side_by_side_windows.png", "Figuur 11: Modulaire niet-blokkerende zwevende vensters naast elkaar (v2.0.0)."),
            ("14_widget_manager.png", "Figuur 12: Modulaire HUD Widget Manager voor tonen, verslepen en vergrendelen van widgets."),
        ],
    },
}


# ---------------------------------------------------------------------------
# XML helpers
# ---------------------------------------------------------------------------

def set_cell_shading(cell, hex_color: str) -> None:
    shading = parse_xml(f'<w:shd {nsdecls("w")} w:fill="{hex_color}"/>')
    cell._tc.get_or_add_tcPr().append(shading)


def set_cell_margins(cell, top=80, bottom=80, left=120, right=120) -> None:
    tcPr = cell._tc.get_or_add_tcPr()
    tcMar = OxmlElement("w:tcMar")
    for side, val in (("top", top), ("bottom", bottom), ("left", left), ("right", right)):
        node = OxmlElement(f"w:{side}")
        node.set(qn("w:w"), str(val))
        node.set(qn("w:type"), "dxa")
        tcMar.append(node)
    tcPr.append(tcMar)


def set_table_borders(table, border_color: str = HEX_BORDER) -> None:
    tblPr = table._tbl.tblPr
    borders = parse_xml(
        f'<w:tblBorders {nsdecls("w")}>'
        f'  <w:top w:val="single" w:sz="4" w:space="0" w:color="{border_color}"/>'
        f'  <w:bottom w:val="single" w:sz="6" w:space="0" w:color="{HEX_PRIMARY}"/>'
        f'  <w:insideH w:val="single" w:sz="4" w:space="0" w:color="{border_color}"/>'
        f'  <w:left w:val="none"/>'
        f'  <w:right w:val="none"/>'
        f'  <w:insideV w:val="none"/>'
        f'</w:tblBorders>'
    )
    tblPr.append(borders)


def set_paragraph_shading(paragraph, hex_color: str) -> None:
    pPr = paragraph._p.get_or_add_pPr()
    shd = parse_xml(f'<w:shd {nsdecls("w")} w:fill="{hex_color}"/>')
    pPr.append(shd)


def set_paragraph_bottom_border(paragraph, hex_color: str = HEX_BORDER, sz: int = 6) -> None:
    pPr = paragraph._p.get_or_add_pPr()
    pBdr = parse_xml(
        f'<w:pBdr {nsdecls("w")}>'
        f'  <w:bottom w:val="single" w:sz="{sz}" w:space="4" w:color="{hex_color}"/>'
        f'</w:pBdr>'
    )
    pPr.append(pBdr)


def set_paragraph_left_border(paragraph, hex_color: str = HEX_ACCENT, sz: int = 18) -> None:
    pPr = paragraph._p.get_or_add_pPr()
    pBdr = parse_xml(
        f'<w:pBdr {nsdecls("w")}>'
        f'  <w:left w:val="single" w:sz="{sz}" w:space="8" w:color="{hex_color}"/>'
        f'</w:pBdr>'
    )
    pPr.append(pBdr)


def add_field(paragraph, field_instr: str, font_size: int = 9, color: RGBColor = COLOR_MUTED) -> None:
    run = paragraph.add_run()
    run.font.name = FONT_BODY
    run.font.size = Pt(font_size)
    run.font.color.rgb = color
    fld_begin = OxmlElement("w:fldChar")
    fld_begin.set(qn("w:fldCharType"), "begin")
    instr = OxmlElement("w:instrText")
    instr.set(qn("xml:space"), "preserve")
    instr.text = f" {field_instr} "
    fld_sep = OxmlElement("w:fldChar")
    fld_sep.set(qn("w:fldCharType"), "separate")
    fld_end = OxmlElement("w:fldChar")
    fld_end.set(qn("w:fldCharType"), "end")
    run._r.append(fld_begin)
    run._r.append(instr)
    run._r.append(fld_sep)
    run._r.append(fld_end)


def enable_update_fields_on_open(doc: Document) -> None:
    settings = doc.settings.element
    update_fields = OxmlElement("w:updateFields")
    update_fields.set(qn("w:val"), "true")
    settings.append(update_fields)


# ---------------------------------------------------------------------------
# Inline Markdown Renderer
# ---------------------------------------------------------------------------

# Matches: `code`, **bold**, *italic*, [text](url)
INLINE_PATTERN = re.compile(
    r"(`[^`]+`|\*\*[^*]+\*\*|\*[^*\n]+\*|\[[^\]]+\]\([^)]+\))"
)


def add_inline_markdown(paragraph, text: str, base_size: float = 10.5, base_color: RGBColor = COLOR_TEXT) -> None:
    pos = 0
    for match in INLINE_PATTERN.finditer(text):
        if match.start() > pos:
            r = paragraph.add_run(text[pos:match.start()])
            r.font.name = FONT_BODY
            r.font.size = Pt(base_size)
            r.font.color.rgb = base_color

        token = match.group(0)
        if token.startswith("`") and token.endswith("`"):
            r = paragraph.add_run(token[1:-1])
            r.font.name = FONT_CODE
            r.font.size = Pt(max(base_size - 1.0, 8.5))
            r.font.color.rgb = COLOR_CODE
            rPr = r._r.get_or_add_rPr()
            rPr.append(parse_xml(f'<w:shd {nsdecls("w")} w:fill="{HEX_CODE_BG}"/>'))
        elif token.startswith("**") and token.endswith("**"):
            inner = token[2:-2]
            # Handle inline code or italic nested inside bold
            if "`" in inner:
                sub_parts = re.split(r"(`[^`]+`)", inner)
                for sp in sub_parts:
                    if not sp:
                        continue
                    if sp.startswith("`") and sp.endswith("`"):
                        r = paragraph.add_run(sp[1:-1])
                        r.bold = True
                        r.font.name = FONT_CODE
                        r.font.size = Pt(max(base_size - 1.0, 8.5))
                        r.font.color.rgb = COLOR_CODE
                    else:
                        r = paragraph.add_run(sp)
                        r.bold = True
                        r.font.name = FONT_BODY
                        r.font.size = Pt(base_size)
                        r.font.color.rgb = base_color
            else:
                r = paragraph.add_run(inner)
                r.bold = True
                r.font.name = FONT_BODY
                r.font.size = Pt(base_size)
                r.font.color.rgb = base_color
        elif token.startswith("*") and token.endswith("*"):
            r = paragraph.add_run(token[1:-1])
            r.italic = True
            r.font.name = FONT_BODY
            r.font.size = Pt(base_size)
            r.font.color.rgb = base_color
        elif token.startswith("["):
            m = re.match(r"\[([^\]]+)\]\(([^)]+)\)", token)
            label = m.group(1) if m else token
            r = paragraph.add_run(label)
            r.font.name = FONT_BODY
            r.font.size = Pt(base_size)
            r.font.color.rgb = COLOR_SECONDARY
            r.underline = True

        pos = match.end()

    if pos < len(text):
        r = paragraph.add_run(text[pos:])
        r.font.name = FONT_BODY
        r.font.size = Pt(base_size)
        r.font.color.rgb = base_color


# ---------------------------------------------------------------------------
# Document Styling & Structure
# ---------------------------------------------------------------------------

def configure_document(doc: Document, cfg: dict) -> None:
    enable_update_fields_on_open(doc)

    section = doc.sections[0]
    section.page_width = Cm(21.0)    # A4
    section.page_height = Cm(29.7)
    section.top_margin = Cm(2.2)
    section.bottom_margin = Cm(2.2)
    section.left_margin = Cm(2.2)
    section.right_margin = Cm(2.2)
    section.different_first_page_header_footer = True

    # Running header & footer (non-cover pages)
    header_p = section.header.paragraphs[0]
    header_p.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    hr = header_p.add_run(cfg["header_text"])
    hr.font.name = FONT_BODY
    hr.font.size = Pt(8.5)
    hr.font.color.rgb = COLOR_MUTED
    set_paragraph_bottom_border(header_p, HEX_BORDER, sz=4)

    footer_p = section.footer.paragraphs[0]
    footer_p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r1 = footer_p.add_run(cfg["page_label"])
    r1.font.name = FONT_BODY
    r1.font.size = Pt(8.5)
    r1.font.color.rgb = COLOR_MUTED
    add_field(footer_p, "PAGE", font_size=8.5, color=COLOR_MUTED)
    r2 = footer_p.add_run(cfg["of_label"])
    r2.font.name = FONT_BODY
    r2.font.size = Pt(8.5)
    r2.font.color.rgb = COLOR_MUTED
    add_field(footer_p, "NUMPAGES", font_size=8.5, color=COLOR_MUTED)

    # Base Normal style
    normal = doc.styles["Normal"]
    normal.font.name = FONT_BODY
    normal.font.size = Pt(10.5)
    normal.font.color.rgb = COLOR_TEXT
    normal.paragraph_format.line_spacing = 1.15
    normal.paragraph_format.space_after = Pt(5)

    # Heading styles
    h_specs = [
        ("Heading 1", 18, COLOR_PRIMARY, 12, 8),
        ("Heading 2", 13.5, COLOR_SECONDARY, 12, 5),
        ("Heading 3", 11.5, COLOR_PRIMARY, 8, 3),
        ("Heading 4", 10.5, COLOR_TEXT, 6, 2),
    ]
    for name, size, color, before, after in h_specs:
        st = doc.styles[name]
        st.font.name = FONT_BODY
        st.font.size = Pt(size)
        st.font.bold = True
        st.font.color.rgb = color
        st.paragraph_format.space_before = Pt(before)
        st.paragraph_format.space_after = Pt(after)
        st.paragraph_format.keep_with_next = True


def add_cover_page(doc: Document, cfg: dict) -> None:
    # Top accent banner bar
    banner = doc.add_table(rows=1, cols=1)
    banner.alignment = WD_TABLE_ALIGNMENT.CENTER
    banner.autofit = False
    banner.columns[0].width = Cm(16.6)
    cell = banner.cell(0, 0)
    set_cell_shading(cell, HEX_PRIMARY)
    set_cell_margins(cell, top=140, bottom=140, left=180, right=180)
    bp = cell.paragraphs[0]
    bp.paragraph_format.space_after = Pt(0)
    br = bp.add_run(cfg["subtitle"].upper())
    br.font.name = FONT_BODY
    br.font.size = Pt(10)
    br.font.bold = True
    br.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)

    # Spacer
    sp = doc.add_paragraph()
    sp.paragraph_format.space_before = Pt(28)
    sp.paragraph_format.space_after = Pt(0)

    # Big Title
    tp = doc.add_paragraph()
    tp.alignment = WD_ALIGN_PARAGRAPH.LEFT
    tp.paragraph_format.space_after = Pt(6)
    tr = tp.add_run(cfg["title"])
    tr.font.name = FONT_BODY
    tr.font.size = Pt(32)
    tr.font.bold = True
    tr.font.color.rgb = COLOR_PRIMARY

    # Subtitle
    subp = doc.add_paragraph()
    subp.paragraph_format.space_after = Pt(18)
    subr = subp.add_run(cfg["subtitle"])
    subr.font.name = FONT_BODY
    subr.font.size = Pt(14)
    subr.font.color.rgb = COLOR_SECONDARY
    set_paragraph_bottom_border(subp, HEX_ACCENT, sz=12)

    # Cover screenshot if available
    cover_img = SCREENSHOTS_DIR / "01_title_screen.png"
    if cover_img.exists():
        img_p = doc.add_paragraph()
        img_p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        img_p.paragraph_format.space_before = Pt(12)
        img_p.paragraph_format.space_after = Pt(18)
        img_p.add_run().add_picture(str(cover_img), width=Cm(14.5))

    # Metadata table
    meta_tbl = doc.add_table(rows=len(cfg["meta"]), cols=2)
    meta_tbl.alignment = WD_TABLE_ALIGNMENT.CENTER
    meta_tbl.autofit = False
    set_table_borders(meta_tbl, HEX_BORDER)
    for idx, (label, value) in enumerate(cfg["meta"]):
        row = meta_tbl.rows[idx]
        c0, c1 = row.cells[0], row.cells[1]
        c0.width = Cm(4.2)
        c1.width = Cm(12.4)
        set_cell_shading(c0, HEX_LIGHT_BG)
        set_cell_shading(c1, "FFFFFF" if idx % 2 == 0 else HEX_ZEBRA)
        set_cell_margins(c0, top=90, bottom=90, left=120, right=120)
        set_cell_margins(c1, top=90, bottom=90, left=120, right=120)
        p0 = c0.paragraphs[0]
        p0.paragraph_format.space_after = Pt(0)
        r0 = p0.add_run(label)
        r0.bold = True
        r0.font.name = FONT_BODY
        r0.font.size = Pt(10)
        r0.font.color.rgb = COLOR_PRIMARY

        p1 = c1.paragraphs[0]
        p1.paragraph_format.space_after = Pt(0)
        r1 = p1.add_run(value)
        r1.font.name = FONT_BODY
        r1.font.size = Pt(10)
        r1.font.color.rgb = COLOR_TEXT

    doc.add_page_break()


def add_overview_and_toc(doc: Document, cfg: dict) -> None:
    h = doc.add_heading(cfg["overview_heading"], level=1)
    set_paragraph_bottom_border(h, HEX_PRIMARY, sz=8)

    intro = doc.add_paragraph()
    intro.paragraph_format.space_after = Pt(10)
    r = intro.add_run(cfg["overview_intro"])
    r.font.name = FONT_BODY
    r.font.size = Pt(10.5)
    r.font.color.rgb = COLOR_TEXT

    # Deliverables table
    rows_data = cfg["deliverables"]
    tbl = doc.add_table(rows=len(rows_data) + 1, cols=4)
    tbl.alignment = WD_TABLE_ALIGNMENT.CENTER
    tbl.autofit = False
    set_table_borders(tbl)

    col_widths = [Cm(1.0), Cm(4.4), Cm(2.8), Cm(8.4)]
    hdr_cells = tbl.rows[0].cells
    for i, col_title in enumerate(cfg["overview_cols"]):
        hdr_cells[i].width = col_widths[i]
        set_cell_shading(hdr_cells[i], HEX_PRIMARY)
        set_cell_margins(hdr_cells[i], top=90, bottom=90, left=100, right=100)
        p = hdr_cells[i].paragraphs[0]
        p.paragraph_format.space_after = Pt(0)
        run = p.add_run(col_title)
        run.bold = True
        run.font.name = FONT_BODY
        run.font.size = Pt(9.5)
        run.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)

    for idx, (fname, title, desc) in enumerate(rows_data, start=1):
        cells = tbl.rows[idx].cells
        bg = "FFFFFF" if idx % 2 == 1 else HEX_ZEBRA
        vals = [str(idx), title, fname, desc]
        for i, val in enumerate(vals):
            cells[i].width = col_widths[i]
            set_cell_shading(cells[i], bg)
            set_cell_margins(cells[i], top=80, bottom=80, left=100, right=100)
            p = cells[i].paragraphs[0]
            p.paragraph_format.space_after = Pt(0)
            run = p.add_run(val)
            run.font.name = FONT_CODE if i == 2 else FONT_BODY
            run.font.size = Pt(9.0 if i == 2 else 9.5)
            run.bold = (i == 1)
            run.font.color.rgb = COLOR_PRIMARY if i == 1 else COLOR_TEXT

    # Table of Contents
    toc_h = doc.add_heading(cfg["toc_heading"], level=2)
    toc_h.paragraph_format.space_before = Pt(18)

    hint_p = doc.add_paragraph()
    hint_p.paragraph_format.space_after = Pt(6)
    hr = hint_p.add_run(cfg["toc_hint"])
    hr.italic = True
    hr.font.name = FONT_BODY
    hr.font.size = Pt(9)
    hr.font.color.rgb = COLOR_MUTED

    toc_p = doc.add_paragraph()
    add_field(toc_p, 'TOC \\o "1-2" \\h \\z \\u', font_size=10, color=COLOR_TEXT)


# ---------------------------------------------------------------------------
# Block-level Markdown Parser
# ---------------------------------------------------------------------------

def render_table(doc: Document, lines: List[str]) -> None:
    parsed_rows = []
    for line in lines:
        stripped = line.strip().strip("|")
        cells = [c.strip() for c in stripped.split("|")]
        parsed_rows.append(cells)

    if len(parsed_rows) < 2:
        return
    # Skip separator row (row 1)
    header = parsed_rows[0]
    body = [r for r in parsed_rows[2:] if any(c for c in r)]
    num_cols = len(header)

    tbl = doc.add_table(rows=1 + len(body), cols=num_cols)
    tbl.alignment = WD_TABLE_ALIGNMENT.CENTER
    tbl.autofit = True
    set_table_borders(tbl)

    for i, text in enumerate(header):
        cell = tbl.rows[0].cells[i]
        set_cell_shading(cell, HEX_SECONDARY)
        set_cell_margins(cell, top=80, bottom=80, left=100, right=100)
        p = cell.paragraphs[0]
        p.paragraph_format.space_after = Pt(0)
        r = p.add_run(re.sub(r"[`*]", "", text))
        r.bold = True
        r.font.name = FONT_BODY
        r.font.size = Pt(9.5)
        r.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)

    for r_idx, row_vals in enumerate(body, start=1):
        bg = "FFFFFF" if r_idx % 2 == 1 else HEX_ZEBRA
        for c_idx in range(num_cols):
            val = row_vals[c_idx] if c_idx < len(row_vals) else ""
            cell = tbl.rows[r_idx].cells[c_idx]
            set_cell_shading(cell, bg)
            set_cell_margins(cell, top=70, bottom=70, left=100, right=100)
            p = cell.paragraphs[0]
            p.paragraph_format.space_after = Pt(0)
            add_inline_markdown(p, val, base_size=9.5)

    spacer = doc.add_paragraph()
    spacer.paragraph_format.space_before = Pt(0)
    spacer.paragraph_format.space_after = Pt(4)


def render_code_block(doc: Document, lines: List[str]) -> None:
    p = doc.add_paragraph()
    p.paragraph_format.left_indent = Cm(0.4)
    p.paragraph_format.right_indent = Cm(0.4)
    p.paragraph_format.space_before = Pt(4)
    p.paragraph_format.space_after = Pt(6)
    p.paragraph_format.line_spacing = 1.05
    set_paragraph_shading(p, HEX_CODE_BG)
    set_paragraph_left_border(p, HEX_SECONDARY, sz=12)
    r = p.add_run("\n".join(lines))
    r.font.name = FONT_CODE
    r.font.size = Pt(8.8)
    r.font.color.rgb = COLOR_CODE


def render_markdown_file(doc: Document, md_path: Path, section_prefix: str) -> dict:
    raw = md_path.read_text(encoding="utf-8")
    lines = raw.splitlines()
    stats = {"headings": 0, "tables": 0, "codeblocks": 0, "bullets": 0, "checkboxes": 0}

    doc.add_page_break()

    i = 0
    n = len(lines)
    first_h1_seen = False

    while i < n:
        line = lines[i]
        stripped = line.strip()

        # Blank line
        if not stripped:
            i += 1
            continue

        # Fenced code block
        if stripped.startswith("```"):
            code_lines = []
            i += 1
            while i < n and not lines[i].strip().startswith("```"):
                code_lines.append(lines[i])
                i += 1
            i += 1  # skip closing fence
            render_code_block(doc, code_lines)
            stats["codeblocks"] += 1
            continue

        # Horizontal rule
        if re.match(r"^-{3,}$|^\*{3,}$", stripped):
            p = doc.add_paragraph()
            p.paragraph_format.space_before = Pt(4)
            p.paragraph_format.space_after = Pt(6)
            set_paragraph_bottom_border(p, HEX_BORDER, sz=6)
            i += 1
            continue

        # Headings
        hm = re.match(r"^(#{1,4})\s+(.*)$", stripped)
        if hm:
            level = len(hm.group(1))
            text = hm.group(2).strip()
            if level == 1 and not first_h1_seen:
                text = f"{section_prefix}: {text}"
                first_h1_seen = True
            h = doc.add_heading(level=min(level, 4))
            add_inline_markdown(
                h,
                text,
                base_size={1: 18, 2: 13.5, 3: 11.5, 4: 10.5}[min(level, 4)],
                base_color={1: COLOR_PRIMARY, 2: COLOR_SECONDARY, 3: COLOR_PRIMARY, 4: COLOR_TEXT}[min(level, 4)],
            )
            if level == 1:
                set_paragraph_bottom_border(h, HEX_PRIMARY, sz=10)
            stats["headings"] += 1
            i += 1
            continue

        # Pipe table
        if stripped.startswith("|") and i + 1 < n and re.match(r"^\|?[\s:-]+\|", lines[i + 1].strip()):
            tbl_lines = []
            while i < n and lines[i].strip().startswith("|"):
                tbl_lines.append(lines[i])
                i += 1
            render_table(doc, tbl_lines)
            stats["tables"] += 1
            continue

        # Blockquote
        if stripped.startswith(">"):
            quote_lines = []
            while i < n and lines[i].strip().startswith(">"):
                quote_lines.append(lines[i].strip().lstrip(">").strip())
                i += 1
            p = doc.add_paragraph()
            p.paragraph_format.left_indent = Cm(0.6)
            p.paragraph_format.space_before = Pt(4)
            p.paragraph_format.space_after = Pt(6)
            set_paragraph_left_border(p, HEX_ACCENT, sz=16)
            set_paragraph_shading(p, HEX_LIGHT_BG)
            add_inline_markdown(p, " ".join(quote_lines), base_size=10.0, base_color=COLOR_TEXT)
            continue

        # Checklist item: - [x] or - [ ]
        cm = re.match(r"^(\s*)[-*]\s+\[([ xX])\]\s+(.*)$", line)
        if cm:
            indent_spaces = len(cm.group(1))
            checked = cm.group(2).lower() == "x"
            content = cm.group(3).strip()
            p = doc.add_paragraph()
            p.paragraph_format.left_indent = Cm(0.5 + (indent_spaces // 2) * 0.45)
            p.paragraph_format.first_line_indent = Cm(-0.45)
            p.paragraph_format.space_after = Pt(3)
            box = p.add_run("☑ " if checked else "☐ ")
            box.font.name = "Segoe UI Symbol"
            box.font.size = Pt(10.5)
            box.font.color.rgb = COLOR_PRIMARY if checked else COLOR_MUTED
            add_inline_markdown(p, content, base_size=10.0)
            stats["checkboxes"] += 1
            i += 1
            continue

        # Unordered bullet list
        bm = re.match(r"^(\s*)[-*]\s+(.*)$", line)
        if bm:
            indent_spaces = len(bm.group(1))
            level = min(indent_spaces // 2, 3)
            content = bm.group(2).strip()
            p = doc.add_paragraph()
            p.paragraph_format.left_indent = Cm(0.65 + level * 0.5)
            p.paragraph_format.first_line_indent = Cm(-0.35)
            p.paragraph_format.space_after = Pt(3)
            bullet_char = "• " if level == 0 else ("◦ " if level == 1 else "▪ ")
            br = p.add_run(bullet_char)
            br.font.name = FONT_BODY
            br.font.size = Pt(10.5)
            br.font.color.rgb = COLOR_SECONDARY
            add_inline_markdown(p, content, base_size=10.2)
            stats["bullets"] += 1
            i += 1
            continue

        # Ordered list
        om = re.match(r"^(\s*)(\d+)\.\s+(.*)$", line)
        if om:
            indent_spaces = len(om.group(1))
            num = om.group(2)
            content = om.group(3).strip()
            p = doc.add_paragraph()
            p.paragraph_format.left_indent = Cm(0.75 + (indent_spaces // 2) * 0.5)
            p.paragraph_format.first_line_indent = Cm(-0.5)
            p.paragraph_format.space_after = Pt(3.5)
            nr = p.add_run(f"{num}. ")
            nr.bold = True
            nr.font.name = FONT_BODY
            nr.font.size = Pt(10.2)
            nr.font.color.rgb = COLOR_PRIMARY
            add_inline_markdown(p, content, base_size=10.2)
            stats["bullets"] += 1
            i += 1
            continue

        # Metadata-style trailing double-space lines (e.g., **Version:** v1.0.0  )
        # Group consecutive plain lines into one paragraph unless they end with two spaces
        para_lines = [line.rstrip()]
        ends_hard_break = line.endswith("  ")
        i += 1
        while (
            not ends_hard_break
            and i < n
            and lines[i].strip()
            and not lines[i].strip().startswith(("#", "```", "|", ">"))
            and not re.match(r"^\s*[-*]\s+", lines[i])
            and not re.match(r"^\s*\d+\.\s+", lines[i])
            and not re.match(r"^-{3,}$|^\*{3,}$", lines[i].strip())
        ):
            para_lines.append(lines[i].strip())
            if lines[i].endswith("  "):
                i += 1
                break
            i += 1

        p = doc.add_paragraph()
        p.paragraph_format.space_after = Pt(2 if ends_hard_break else 5)
        add_inline_markdown(p, " ".join(para_lines), base_size=10.5)

    return stats


def add_visual_appendix(doc: Document, cfg: dict) -> int:
    doc.add_page_break()
    h = doc.add_heading(cfg["appendix_title"], level=1)
    set_paragraph_bottom_border(h, HEX_PRIMARY, sz=10)

    intro = doc.add_paragraph()
    intro.paragraph_format.space_after = Pt(10)
    r = intro.add_run(cfg["appendix_intro"])
    r.font.name = FONT_BODY
    r.font.size = Pt(10.5)
    r.font.color.rgb = COLOR_TEXT

    embedded = 0
    for filename, caption in cfg["screenshots"]:
        img_path = SCREENSHOTS_DIR / filename
        if not img_path.exists():
            continue
        img_p = doc.add_paragraph()
        img_p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        img_p.paragraph_format.space_before = Pt(6)
        img_p.paragraph_format.space_after = Pt(3)
        img_p.paragraph_format.keep_with_next = True
        img_p.add_run().add_picture(str(img_path), width=Cm(14.0))

        cap_p = doc.add_paragraph()
        cap_p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        cap_p.paragraph_format.space_after = Pt(10)
        cr = cap_p.add_run(caption)
        cr.italic = True
        cr.font.name = FONT_BODY
        cr.font.size = Pt(9.0)
        cr.font.color.rgb = COLOR_MUTED
        embedded += 1

    return embedded


def build_language_doc(lang: str) -> Path:
    cfg = LANG_CONFIG[lang]
    doc = Document()
    configure_document(doc, cfg)
    add_cover_page(doc, cfg)
    add_overview_and_toc(doc, cfg)

    print(f"Building {lang.upper()} Word document -> {cfg['output']}")
    for idx, (fname, _title, _desc) in enumerate(cfg["deliverables"], start=1):
        md_path = cfg["docs_dir"] / fname
        if not md_path.exists():
            raise FileNotFoundError(f"Missing deliverable: {md_path}")
        prefix = f"Part {idx}" if lang == "en" else f"Deel {idx}"
        stats = render_markdown_file(doc, md_path, prefix)
        print(f"  + {fname}: {stats}")

    imgs = add_visual_appendix(doc, cfg)
    print(f"  + Visual Showcase: {imgs} screenshots embedded")

    cfg["output"].parent.mkdir(parents=True, exist_ok=True)
    doc.save(str(cfg["output"]))
    size_kb = cfg["output"].stat().st_size / 1024.0
    print(f"  Saved ({size_kb:.1f} KB)")
    return cfg["output"]


def main() -> None:
    for lang in ("en", "nl"):
        build_language_doc(lang)


if __name__ == "__main__":
    main()
