"""Nakreslí pět misí při pohledu shora (obrázek do docs/mise.md).

Použití: python3 tools/plot-missions.py /tmp/missions.json docs/img/mise.png
"""
import json
import math
import sys

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon

TITLES = [
    "1. Podélné stání vpravo",
    "2. Podélné stání vlevo",
    "3. Kolmé stání",
    "4. Šikmé stání",
    "5. Kolmé stání v úzkém prostoru",
]

# Barvy povrchů a staveb podle druhu prvku
STYLE = {
    "grass": dict(facecolor="#86b46a", edgecolor="none", zorder=1),
    "sidewalk": dict(facecolor="#d6d2c8", edgecolor="none", zorder=1),
    "wall": dict(facecolor="#8c7f6d", edgecolor="none", zorder=2),
    "highCurb": dict(facecolor="#6f6f6a", edgecolor="none", zorder=3),
    "lowCurb": dict(facecolor="#c9c7bd", edgecolor="#8f8d85", linewidth=0.3, zorder=3),
    "line": dict(facecolor="white", edgecolor="none", zorder=3),
    "pillar": dict(facecolor="#e2b021", edgecolor="#333", linewidth=0.5, zorder=4),
}


def corners(rect):
    c, s = math.cos(rect["heading"]), math.sin(rect["heading"])
    hl, hw = rect["length"] / 2, rect["width"] / 2
    pts = [(-hl, -hw), (hl, -hw), (hl, hw), (-hl, hw)]
    return [(rect["x"] + c * a - s * b, rect["y"] + s * a + c * b) for a, b in pts]


def car_shape(ax, rect, color, edge="#222", zorder=5, label=None):
    ax.add_patch(Polygon(corners(rect), closed=True, facecolor=color, edgecolor=edge, linewidth=0.6, zorder=zorder))
    # Šipka ve směru přídě
    c, s = math.cos(rect["heading"]), math.sin(rect["heading"])
    length = rect["length"] * 0.3
    ax.annotate("", xy=(rect["x"] + c * length, rect["y"] + s * length), xytext=(rect["x"] - c * length, rect["y"] - s * length),
                arrowprops=dict(arrowstyle="->", color=edge, lw=0.8), zorder=zorder + 1)
    if label:
        ax.text(rect["x"], rect["y"] - rect["width"] * 0.9, label, ha="center", va="top", fontsize=7, zorder=zorder + 1)


def main():
    data = json.load(open(sys.argv[1]))
    spec = data["spec"]
    fig, axes = plt.subplots(5, 1, figsize=(8, 22))
    for index, (ax, mission) in enumerate(zip(axes, data["missions"])):
        ax.set_facecolor("#5b5d60")
        for feature in mission["features"]:
            kind = feature["kind"]
            if kind == "ceiling":
                continue
            if kind == "parkedCar":
                car_shape(ax, feature["rect"], "#%06x" % int(feature["color"]))
            else:
                ax.add_patch(Polygon(corners(feature["rect"]), closed=True, **STYLE[kind]))
        target = mission["target"]
        ax.add_patch(Polygon(corners(target), closed=True, facecolor="#3aa0ff55", edgecolor="#3aa0ff", linewidth=1.5, zorder=6))
        start = mission["start"]
        offset = spec["length"] / 2 - spec["rear_overhang"]
        start_rect = {
            "x": start["x"] + offset * math.cos(start["heading"]),
            "y": start["y"] + offset * math.sin(start["heading"]),
            "heading": start["heading"],
            "length": spec["length"],
            "width": spec["width"],
        }
        car_shape(ax, start_rect, "#6b6a3d", edge="#ffd34d", zorder=7, label="start")
        # Výřez kolem startu a cíle
        xs = [start_rect["x"], target["x"]]
        ys = [start_rect["y"], target["y"]]
        ax.set_xlim(min(xs) - 7, max(xs) + 9)
        ax.set_ylim(min(ys) - 7, max(ys) + 6)
        ax.set_aspect("equal")
        ax.set_title(TITLES[index], fontsize=11, loc="left")
        ax.tick_params(labelsize=7)
        ax.grid(color="#ffffff22", linewidth=0.4)
    fig.tight_layout()
    fig.savefig(sys.argv[2], dpi=110)


main()
