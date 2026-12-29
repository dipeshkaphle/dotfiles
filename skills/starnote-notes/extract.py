# /// script
# requires-python = ">=3.10"
# dependencies = ["pymupdf"]
# ///
"""Extract what was highlighted, written and excerpted in a StarNote document.

extract.py <StarNote folder>             list the synced documents, newest first
extract.py <document> <output folder>    write important.md, marks.md and images of the pages that matter

<document> is a sync folder (StarNote/sync/v1/<user>/document/<id>) or a .note backup.
"""
import collections
import datetime
import io
import itertools
import json
import pathlib
import struct
import sys
import zipfile

import pymupdf

PEN, HIGHLIGHTER, IMAGE, EXCERPT = 2, 15, 19, 41


def protobuf(data):
    """Parses one message into {field number: [values]}."""
    fields, i = {}, 0

    def varint():
        nonlocal i
        value = shift = 0
        while True:
            byte = data[i]
            i += 1
            value |= (byte & 127) << shift
            shift += 7
            if byte < 128:
                return value

    while i < len(data):
        key = varint()
        kind = key & 7
        if kind == 0:
            value = varint()
        elif kind == 2:
            size = varint()
            value = data[i:i + size]
            i += size
        else:
            size, code = {1: (8, "<d"), 5: (4, "<f")}[kind]
            value = struct.unpack_from(code, data, i)[0]
            i += size
        fields.setdefault(key >> 3, []).append(value)
    return fields


def points(data):
    # 16-byte big-endian records: x, y, then tilt, pressure and time
    return [struct.unpack_from(">ff", data, i) for i in range(0, len(data) - 15, 16)]


class Document:
    def __init__(self, path):
        self.pages, self.shapes, self.points, self.images = {}, {}, {}, {}
        self.pdf, self.title = None, path.stem
        if path.is_dir():
            # Each zip is an incremental update; file names sort by time
            for update in sorted(path.glob("inc/*/*.zip"), key=lambda p: p.name):
                self.read_zip(zipfile.ZipFile(update))
            for file in path.glob("resource/*/*"):
                self.read_resource(file.name, file.read_bytes())
        else:
            self.read_zip(zipfile.ZipFile(path))

    def read_resource(self, name, data):
        if name.lower().endswith(".pdf"):
            self.pdf, self.title = data, name[:-4]
        else:
            self.images[name] = data

    def read_zip(self, archive):
        for name in archive.namelist():
            _, kind, *rest = name.split("/")
            if name.endswith("/") or not rest:
                continue
            if kind in ("docData", "virtual") and rest[0] == "page":
                self.add(self.pages, archive.read(name), modified=2)
            elif kind == "shape":
                inner = zipfile.ZipFile(io.BytesIO(archive.read(name)))
                for part in inner.namelist():
                    self.add(self.shapes, inner.read(part), modified=3, page=rest[-1].split("#")[0])
            elif kind == "point":
                self.read_points(archive.read(name))
            elif kind == "resource":
                self.read_resource(rest[-1], archive.read(name))

    def add(self, records, data, modified, page=None):
        for message in protobuf(data).get(1, []):
            fields = protobuf(message)
            key, time = fields[1][0].decode(), fields.get(modified, [0])[0]
            if key in records and records[key]["time"] > time:
                continue
            records[key] = {"time": time, "fields": fields, "page": page}
            if page and fields.get(25, [b""])[0]:
                self.points[key] = points(fields[25][0])

    def read_points(self, data):
        # Backups keep points apart from shapes: the file ends with an index of (id, offset, size)
        end = len(data) - 4
        for i in range(struct.unpack_from(">I", data, end)[0], end - 43, 44):
            start, size = struct.unpack_from(">II", data, i + 36)
            self.points[data[i:i + 36].decode()] = points(data[start + 4:start + size])


def load_json(fields, number):
    return json.loads(fields[number][0]) if fields.get(number, [b""])[0] else {}


def rect(box):
    return pymupdf.Rect(box["left"], box["top"], box["right"], box["bottom"])


def box_of(record):
    return rect(load_json(record["fields"], 7))


def pages_of(document):
    """Lists (PDF page index or None, page area in StarNote units, visible shapes by type)."""
    shapes = collections.defaultdict(lambda: collections.defaultdict(list))
    for key, shape in document.shapes.items():
        fields = shape["fields"]
        if fields.get(15, [0])[0]:  # erased
            continue
        shape["points"] = document.points.get(key, [])
        shape["width"] = fields.get(5, [1])[0]
        shape["colour"] = fields.get(4, [0])[0] & 0xFFFFFF
        kind = fields.get(12, [0])[0]
        if shape["points"] or kind not in (PEN, HIGHLIGHTER):
            shapes[shape["page"]][kind].append(shape)
    pages = []
    for key, page in document.pages.items():
        fields = page["fields"]
        from_pdf = fields.get(9, [b""])[0] == b"import_pdf"
        index = load_json(fields, 11)["pageIndex"] if from_pdf else None
        # Field 7 includes margins added in StarNote. The PDF page itself fills field 6
        area = rect(load_json(fields, 6)) if from_pdf else box_of(page)
        pages.append((index, area, shapes[key]))
    return sorted(pages, key=lambda p: (p[0] is None, p[0] or 0))


def words_of(page):
    # Without the ligature flag, "ﬁ" comes out as "fi"
    return page.get_text("words", flags=pymupdf.TEXTFLAGS_WORDS & ~pymupdf.TEXT_PRESERVE_LIGATURES)


def join(words, emphasis):
    """Joins (word, passes) pairs, with **bold** around the parts that were gone over repeatedly."""
    parts = []
    for repeated, run in itertools.groupby(words, lambda w: w[1] > 1):
        run = list(run)
        text = " ".join(word for word, _ in run)
        # Two passes alone are often just the ends of two strokes overlapping
        dark = emphasis and repeated and max(passes for _, passes in run) > 2
        parts.append(f"**{text}**" if dark else text)
    return " ".join(parts)


def passages(page, strokes, scale, covers, emphasis=False):
    """Lists the pieces of text covered by strokes."""
    bands = []
    for stroke in strokes:
        xs = [x * scale for x, _ in stroke["points"]]
        ys = sorted(y * scale for _, y in stroke["points"])
        half = stroke["width"] * scale / 2
        bands.append((min(xs) - half, max(xs) + half, ys[len(ys) // 2], half))
    found, current = [], []
    for x0, y0, x1, y1, word, *_ in words_of(page):
        inset = (x1 - x0) * 0.3
        passes = sum(left <= x0 + inset and right >= x1 - inset and covers(y, half, y0, y1)
                     for left, right, y, half in bands)
        if passes:
            current.append((word, passes))
        elif current:
            found.append(current)
            current = []
    found.append(current)
    return [join(words, emphasis) for words in found if words]


def highlighted(y, half, top, bottom):
    return abs(y - (top + bottom) / 2) < half * 0.9


def underlined(y, half, top, bottom):
    return -0.35 < (y - bottom) / (bottom - top) < 0.35


def is_underline(stroke):
    xs, ys = zip(*stroke["points"])
    return max(xs) - min(xs) > 80 and max(ys) - min(ys) < 30


def text_in(page, area):
    """Text of the words whose middle is inside an area."""
    return " ".join(w[4] for w in words_of(page)
                    if pymupdf.Point((w[0] + w[2]) / 2, (w[1] + w[3]) / 2) in area)


def draw(source, index, size, shapes, images, file):
    """Renders a page with everything on it, widened to fit writing outside its edges."""
    everything = [s for group in shapes.values() for s in group]
    area = pymupdf.Rect(0, 0, size.x1, size.y1)
    for shape in everything:
        if shape["points"] or shape in shapes[IMAGE]:
            area |= box_of(shape) + (-20, -20, 20, 20)
    scale = 595 / size.x1
    move = lambda x, y: ((x - area.x0) * scale, (y - area.y0) * scale)
    canvas = pymupdf.open().new_page(width=area.width * scale, height=area.height * scale)
    if index is not None:
        canvas.show_pdf_page(pymupdf.Rect(*move(0, 0), *move(size.x1, size.y1)), source, index)
    for shape in shapes[IMAGE]:
        name = load_json(shape["fields"], 14).get("relativePath", "").strip("/")
        if name in images:
            box = box_of(shape)
            canvas.insert_image(pymupdf.Rect(*move(box.x0, box.y0), *move(box.x1, box.y1)), stream=images[name])
    for kind, opacity in ((HIGHLIGHTER, 0.3), (PEN, 1)):
        for stroke in shapes[kind]:
            line = [move(*p) for p in stroke["points"]]
            if len(line) > 1:
                colour = [(stroke["colour"] >> shift & 255) / 255 for shift in (16, 8, 0)]
                canvas.draw_polyline(line, color=colour, width=stroke["width"] * scale, lineCap=1,
                                     lineJoin=1, stroke_opacity=opacity)
    for shape in shapes[EXCERPT]:
        box = box_of(shape)
        canvas.draw_rect(pymupdf.Rect(*move(box.x0, box.y0), *move(box.x1, box.y1)), color=(1, 0, 1), dashes="[4]")
    canvas.get_pixmap(dpi=140).save(file)


def extract(path, output):
    document = Document(path)
    output.mkdir(parents=True, exist_ok=True)
    pdf = pymupdf.open(stream=document.pdf) if document.pdf else None
    contents = pdf.get_toc() if pdf else []
    everything, important = [f"# {document.title}\n"], [f"# {document.title}\n"]
    for number, (index, size, shapes) in enumerate(pages_of(document), 1):
        if index is None:
            heading = f"## Notebook page {number}"
        else:
            page = pdf[index]
            label = page.get_label()
            heading = f"## PDF page {index + 1}" + (f" (printed {label})" if label else "")
            section = [title for _, title, start in contents if start <= index + 1]
            heading += f": {section[-1]}" if section else ""
        lines = []
        if index is not None:
            scale = page.rect.width / size.x1
            lines += [f"- {text}" for text in passages(page, shapes[HIGHLIGHTER], scale, highlighted, emphasis=True)]
            lines += [f"- UNDERLINED: {text}" for text in
                      passages(page, filter(is_underline, shapes[PEN]), scale, underlined)]
            for shape in shapes[EXCERPT]:
                info = json.loads(load_json(shape["fields"], 24).get("a", {}).get("KEY_EXCERPT_INFO", "{}"))
                area = rect(info["rectList"][0]) if info.get("rectList") else box_of(shape)
                if min(area.width, area.height) > 100:  # smaller ones are slips of the pen
                    lines.append(f"- EXCERPT: {text_in(page, area * scale)}"
                                 + (f" (comment: {info['note']})" if info.get("note") else ""))
        matters = [line for line in lines if "**" in line or line.startswith("- EXCERPT")]
        if matters or shapes[IMAGE] or not all(map(is_underline, shapes[PEN])):
            image = output / f"page-{number if index is None else index + 1:03}.png"
            draw(pdf, index, size, shapes, document.images, image)
            lines.append(f"- IMAGE: {image.name}")
            matters.append(lines[-1])
        for target, content in ((everything, lines), (important, matters)):
            if content:
                target.append("\n".join([heading, "", *content, ""]))
    for name, content in (("marks.md", everything), ("important.md", important)):
        (output / name).write_text("\n".join(content))
        print(output / name)


def list_documents(folder):
    documents = []
    for path in folder.glob("sync/v1/*/document/*"):
        updates = sorted(p.stem for p in path.glob("inc/*/*.zip"))
        # Update names are version 7 UUIDs: the first 48 bits are the time in milliseconds
        time = int(updates[-1].replace("-", "")[:12], 16) if updates else 0
        title = next((p.stem for p in path.glob("resource/content/*.pdf")), "(notebook)")
        documents.append((time, title, path))
    for time, title, path in sorted(documents, reverse=True):
        print(datetime.date.fromtimestamp(time / 1000) if time else "no notes  ", title, path, sep="\t")


if __name__ == "__main__":
    arguments = [pathlib.Path(a) for a in sys.argv[1:]]
    if len(arguments) == 1 and arguments[0].is_dir():
        list_documents(arguments[0])
    elif len(arguments) == 2:
        extract(*arguments)
    else:
        sys.exit(__doc__)
