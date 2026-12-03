"""Rebuilds a figure's SVG for editing, with named groups and real text.

Typst writes one flat list of shapes. The labels that rtl.typ leaves in it mark where groups start
and end, and describe the texts. Only those groups are kept.
Usage: svg.py figure.svg
"""
import collections
import json
import re
import sys
import xml.etree.ElementTree as ET

SVG = "{http://www.w3.org/2000/svg}"
INKSCAPE = "{http://www.inkscape.org/namespaces/inkscape}"
SODIPODI = "{http://sodipodi.sourceforge.net/DTD/sodipodi-0.dtd}"
for prefix, ns in (("", SVG), ("inkscape", INKSCAPE), ("sodipodi", SODIPODI)):
    ET.register_namespace(prefix, ns[1:-1])


def offset(node):
    transform = node.get("transform", "translate(0)")
    if not transform.startswith("translate("):
        sys.exit(f"unexpected transform {transform}")
    x, y = (list(map(float, transform[10:-1].split())) + [0])[:2]
    return x, y


def flatten(node, x=0, y=0):
    """Yields (label or None, element, x, y) in drawing order, without Typst's own groups"""
    for child in node:
        if child.tag == SVG + "defs":
            continue
        dx, dy = offset(child)
        label = child.get("data-typst-label", "")
        if label.partition(":")[0] in ("group", "section", "end", "text"):
            yield label, child, x + dx, y + dy
        elif child.tag == SVG + "g":
            yield from flatten(child, x + dx, y + dy)
        elif child.get("fill") != "none" or child.get("stroke"):
            yield None, child, x + dx, y + dy


def text(t, x, y):
    pos = {"x": f"{x + t['dx']:.3f}", "y": f"{y + t['dy']:.3f}"}
    element = ET.Element(SVG + "text", {
        **pos, "font-family": t["font"] + ", monospace", "font-size": f"{t['size']:g}",
        "font-weight": t["weight"].replace("regular", "normal"), "fill": t["fill"],
        "text-anchor": t["align"], "{http://www.w3.org/XML/1998/namespace}space": "preserve"})
    # Inkscape can only add lines to text whose tspan has the line role
    ET.SubElement(element, SVG + "tspan", {SODIPODI + "role": "line", **pos}).text = t["text"]
    return element


path = sys.argv[1]
old = ET.parse(path).getroot()
if any(len(defs) for defs in old.iter(SVG + "defs")):
    sys.exit(f"{path} has glyphs or other definitions, all text has to go through txt()")

new = ET.Element(SVG + "svg", {k: old.get(k) for k in ("viewBox", "width", "height")})
stack = [new]
names = collections.Counter()
texts = 0
for label, element, x, y in flatten(old):
    kind, _, value = (label or "").partition(":")
    value = json.loads(value or "null")
    if kind == "end":
        stack.pop()
    elif kind == "text":
        stack[-1].append(text(value, x, y))
        texts += 1
    elif kind:
        name = re.sub(r"[^\w.-]+", "_", value)
        names[name] += 1
        group = ET.SubElement(stack[-1], SVG + "g", {
            "id": name if names[name] == 1 else f"{name}-{names[name]}",
            INKSCAPE + "label": value})
        if kind == "section" and len(stack) == 1:
            group.set(INKSCAPE + "groupmode", "layer")
        stack.append(group)
    else:
        element.set("transform", f"translate({x:.3f} {y:.3f})")
        stack[-1].append(element)
new[0].set(SODIPODI + "insensitive", "true")  # locks the page background
ET.ElementTree(new).write(path, encoding="utf-8", xml_declaration=True)
print(f"{texts} texts, {sum(names.values())} groups")
