import sys
import os
from docx import Document
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Pt

# Cell border colour (hex, no '#'). Override with TABLE_BORDER_COLOR; set it to
# "none" to leave borders to the template / later post-processors.
DEFAULT_BORDER_COLOR = "ED77E5"
DEFAULT_BORDER_SIZE = 8  # eighths of a point (8 = 1pt)
DEFAULT_TABLE_STYLE = "Normal Table"


def set_table_borders(table, color=DEFAULT_BORDER_COLOR, size=DEFAULT_BORDER_SIZE):
    """Set a single-line border of the given colour/size on all four sides of every cell."""
    for row in table.rows:
        for cell in row.cells:
            tcPr = cell._element.get_or_add_tcPr()
            tcBorders = tcPr.find(qn("w:tcBorders"))
            if tcBorders is None:
                tcBorders = OxmlElement("w:tcBorders")
                tcPr.append(tcBorders)
            for side in ("top", "left", "bottom", "right"):
                border = tcBorders.find(qn(f"w:{side}"))
                if border is None:
                    border = OxmlElement(f"w:{side}")
                    tcBorders.append(border)
                border.set(qn("w:val"), "single")
                border.set(qn("w:sz"), str(size))
                border.set(qn("w:color"), color)
                border.set(qn("w:space"), "0")


def update_tables(docx_path, table_style=DEFAULT_TABLE_STYLE, border_color=None):
    # SSC table formatting: template table style, compact 9pt font, cell borders.
    docx_path = os.path.abspath(docx_path)

    # Check if the file exists
    if not os.path.exists(docx_path):
        raise FileNotFoundError(f"Error: Cannot find DOCX file at '{docx_path}'")

    if border_color is None:
        border_color = os.environ.get("TABLE_BORDER_COLOR", DEFAULT_BORDER_COLOR)
    border_color = border_color.strip().lstrip("#")

    # Load the document
    doc = Document(docx_path)

    # Update the tables
    for table in doc.tables:
        # Pandoc emits tblStyle="Table", which the SSC template doesn't define.
        # Point it at the template's default table style instead.
        table.style = table_style
        table.autofit = True
        if border_color.lower() != "none":
            set_table_borders(table, color=border_color)
        # Set smaller font size for all cells in the table
        for row in table.rows:
            for cell in row.cells:
                for paragraph in cell.paragraphs:
                    for run in paragraph.runs:
                        # Set font size to 9pt (slightly smaller than default 11-12pt)
                        run.font.size = Pt(9)

    # Save the updated document
    doc.save(docx_path)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("Usage: python3 update_tables.py <docx_path>")
        print("  TABLE_BORDER_COLOR=<hex|none>  cell border colour (default: ED77E5)")
        sys.exit(1)

    update_tables(sys.argv[1])
