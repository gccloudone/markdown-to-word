import sys
import os
import re
import shutil
import zipfile

# Paragraph styles that pandoc assigns but the SSC template does not define.
# Without a definition, LibreOffice drops list numbering on paragraphs that use
# the style, so bullet lists (pandoc's "Compact" style) render without bullets.
# Each style is based on Normal so it inherits the template's look. Compact keeps
# pandoc's tight list spacing.
PANDOC_STYLES = {
    "BodyText": ("Body Text", ""),
    "FirstParagraph": ("First Paragraph", ""),
    "Compact": ("Compact", '<w:pPr><w:spacing w:before="36" w:after="36"/></w:pPr>'),
    "Date": ("Date", ""),
}


def style_xml(style_id, name, ppr):
    return (
        '<w:style w:type="paragraph" w:customStyle="1" w:styleId="%s">'
        '<w:name w:val="%s"/><w:basedOn w:val="Normal"/><w:qFormat/>%s</w:style>'
        % (style_id, name, ppr)
    )


def add_missing_styles(docx_path):
    docx_path = os.path.abspath(docx_path)
    if not os.path.exists(docx_path):
        raise FileNotFoundError(f"Error: Cannot find DOCX file at '{docx_path}'")

    temp_docx = docx_path + ".tmp"
    with zipfile.ZipFile(docx_path, "r") as zin:
        styles = zin.read("word/styles.xml").decode("utf-8")
        defined = set(re.findall(r'w:styleId="([^"]+)"', styles))
        missing = [sid for sid in PANDOC_STYLES if sid not in defined]
        if not missing:
            return []

        additions = "".join(style_xml(sid, *PANDOC_STYLES[sid]) for sid in missing)
        styles = styles.replace("</w:styles>", additions + "</w:styles>", 1)

        with zipfile.ZipFile(temp_docx, "w", zipfile.ZIP_DEFLATED) as zout:
            for item in zin.infolist():
                data = zin.read(item.filename)
                if item.filename == "word/styles.xml":
                    data = styles.encode("utf-8")
                zout.writestr(item, data)

    shutil.move(temp_docx, docx_path)
    return missing


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("Usage: python3 add_missing_styles.py <docx_path>")
        sys.exit(1)

    added = add_missing_styles(sys.argv[1])
    if added:
        print("Added missing styles: " + ", ".join(added))
