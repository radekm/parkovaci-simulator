"""Vykreslí stopy kol z výstupu tools/wheel-tracks.mjs (vyžaduje matplotlib)."""
import json
import math
import sys

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

source, target = sys.argv[1], sys.argv[2]
data = json.load(open(source))
spec, rows = data["spec"], data["rows"]
length, width = spec["length"], spec["width"]
wheelbase, rear_overhang, track = spec["wheelbase"], spec["rear_overhang"], spec["track"]


def point(x, y, heading, forward, left):
    """Bod v soustavě auta (od středu zadní nápravy) převedený do světa."""
    return (
        x + forward * math.cos(heading) - left * math.sin(heading),
        y + forward * math.sin(heading) + left * math.cos(heading),
    )


fig, ax = plt.subplots(figsize=(9, 7))
wheels = {
    "zadní levé kolo": (0, track / 2, "#1f77b4"),
    "zadní pravé kolo": (0, -track / 2, "#6baed6"),
    "přední levé kolo": (wheelbase, track / 2, "#d62728"),
    "přední pravé kolo": (wheelbase, -track / 2, "#ff9896"),
}
for name, (forward, left, color) in wheels.items():
    xs, ys = zip(*[point(r[1], r[2], r[3], forward, left) for r in rows])
    ax.plot(xs, ys, color=color, lw=1.6, label=name)

corners = [(-rear_overhang, -width / 2), (length - rear_overhang, -width / 2),
           (length - rear_overhang, width / 2), (-rear_overhang, width / 2), (-rear_overhang, -width / 2)]
for i, r in enumerate(rows):
    if i % 45 == 0 or i == len(rows) - 1:
        xs, ys = zip(*[point(r[1], r[2], r[3], f, l) for f, l in corners])
        ax.plot(xs, ys, color="#6b6a3d" if r[0] != "C" else "#444", lw=0.8, alpha=0.7)
        ax.plot(*point(r[1], r[2], r[3], length - rear_overhang, 0), "o", ms=2.5, color="k")

ax.set_aspect("equal")
ax.grid(alpha=0.3)
ax.legend(loc="lower right", fontsize=9)
ax.set_title("Stopy kol: jízda vpřed s plným rejdem doleva, pak couvání s plným rejdem doprava\n"
             "(obrysy auta po 0,75 s, černá tečka = předek)", fontsize=10)
ax.set_xlabel("x [m]")
ax.set_ylabel("y [m]")
plt.tight_layout()
plt.savefig(target, dpi=110)
