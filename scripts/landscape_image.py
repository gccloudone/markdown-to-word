"""Put the first image of a converted docx on its own landscape page.

Replaces the page breaks before and after the image with section breaks,
makes the middle section landscape and scales the image to fill it.
"""
import copy
import sys

from docx import Document
from docx.oxml.ns import qn
from docx.shared import Inches

path = sys.argv[1]
doc = Document(path)
body = doc.element.body
paras = doc.paragraphs

img_idx = next(i for i, p in enumerate(paras) if p._p.xpath('.//w:drawing'))


def is_break(p):
    return bool(p._p.xpath('.//w:br[@w:type="page"]')) and not p.text.strip()


before = next(i for i in range(img_idx - 1, -1, -1) if is_break(paras[i]))
after = next(i for i in range(img_idx + 1, len(paras)) if is_break(paras[i]))

final = body.find(qn('w:sectPr'))


def make_sect(src, landscape, title_page):
    s = copy.deepcopy(src)
    for tp in s.findall(qn('w:titlePg')):
        s.remove(tp)
    if title_page:
        s.append(copy.deepcopy(src.find(qn('w:titlePg'))))
    if landscape:
        sz = s.find(qn('w:pgSz'))
        w, h = sz.get(qn('w:w')), sz.get(qn('w:h'))
        sz.set(qn('w:w'), h)
        sz.set(qn('w:h'), w)
        sz.set(qn('w:orient'), 'landscape')
    return s


def to_section_break(p, sect):
    for r in p._p.findall(qn('w:r')):
        p._p.remove(r)
    pPr = p._p.get_or_add_pPr()
    pPr.append(sect)


# Section 1: title page (portrait, keeps the first-page header).
to_section_break(paras[before], make_sect(final, landscape=False, title_page=True))
# Section 2: the diagram (landscape).
to_section_break(paras[after], make_sect(final, landscape=True, title_page=False))
# Section 3: rest of the document (portrait, normal header on its first page).
tp = final.find(qn('w:titlePg'))
if tp is not None:
    final.remove(tp)

# Scale the image to fit the landscape text area.
shape = doc.inline_shapes[0]
ratio = shape.height / shape.width
width = Inches(float(sys.argv[2]) if len(sys.argv) > 2 else 9.3)
shape.width = width
shape.height = int(width * ratio)

doc.save(path)
print(f'image on landscape page: {shape.width / 914400:.2f}in x {shape.height / 914400:.2f}in')
