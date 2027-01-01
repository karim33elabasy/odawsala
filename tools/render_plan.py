#!/usr/bin/env python3
"""Draws a plan JSON to a PNG, to check it by eye. Usage: render_plan.py plan.json out.png"""
import json
import sys

from PIL import Image, ImageDraw

S = 1.0  # pixels per cm
PAD = 60


def main(src, out):
    plan = json.load(open(src, encoding="utf-8"))
    solids = plan["walls"] + plan.get("columns", [])
    x0 = min(w["x_min"] for w in solids)
    y0 = min(w["y_min"] for w in solids)
    x1 = max(w["x_max"] for w in solids)
    y1 = max(w["y_max"] for w in solids)
    img = Image.new("RGB", (int((x1 - x0) * S) + 2 * PAD, int((y1 - y0) * S) + 2 * PAD), "white")
    d = ImageDraw.Draw(img)

    def pt(x, y):  # y goes up the page
        return (PAD + (x - x0) * S, PAD + (y1 - y) * S)

    def box(r, **kw):
        a, b = pt(r["x_min"], r["y_max"]), pt(r["x_max"], r["y_min"])
        d.rectangle([a, b], **kw)

    for room in plan["rooms"]:
        fill = "#f3ead8" if room.get("furnishable", True) else "#cccccc"
        d.polygon([pt(x, y) for x, y in room["floor_polygon"]], fill=fill, outline="#bbbbbb")
    for w in plan["walls"]:
        box(w, fill="#444444" if w["height"] > 150 else "#999999")
    colours = {"door": "#e07020", "entrance_door": "#d02020", "opening": "#f0c040",
               "balcony_door": "#20a0d0", "window": "#40c0f0", "utility_opening": "#80d0a0"}
    for o in plan["openings"]:
        box(o, fill=colours.get(o["type"], "#ff00ff"))
        d.text(pt(o["x_min"], o["y_max"]), o["id"], fill="#000000")
    for c in plan.get("columns", []):
        box(c, fill="#000000")
    for room in plan["rooms"]:
        xs = [p[0] for p in room["floor_polygon"]]
        ys = [p[1] for p in room["floor_polygon"]]
        at = pt(min(xs) + 6, max(ys) - 6)
        d.text(at, "%s\n%dx%d" % (room["id"], max(xs) - min(xs), max(ys) - min(ys)), fill="#203060")
    d.text((5, 5), "%s  |  outer %dx%d cm" % (plan.get("name", ""), x1 - x0, y1 - y0), fill="#000000")
    img.save(out)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
