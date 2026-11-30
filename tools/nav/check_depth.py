"""Mesure de la règle « dessus ou dessous » des itinéraires (Travel/Nav.lua : une destination
d'apparition, sans hauteur, vise la surface recouverte quand sa case en a deux sortes).

QuestieDB n'a pas la hauteur des monstres ni des PNJ. Là où deux surfaces de la grille s'empilent
(une grotte sous la montagne, le dessous d'un pont), le jeu doit choisir. Ce script compare la règle aux
vraies hauteurs de Shortest Path Forever (Data/Heights.lua, tirées de cMaNGOS classic-db) pour les
apparitions des cibles des quêtes (MyMapIsRich/Plus/Data/Quests.lua), et imprime le taux de justesse.

Outil de développement : ces hauteurs ne sont jamais livrées (classic-db est sous GPL v3 seule ; voir
LICENSES/README.txt). Elles ne servent qu'à régler COVER_GAP (tools/nav/build_nav.py).

    python check_depth.py [dossier de ShortestPathForever]
"""

import collections
import glob
import math
import os
import re
import sys

import numpy as np
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "roads"))
sys.path.insert(0, os.path.join(HERE, "..", "hazards"))
import build_nav as bn  # noqa: E402
import build_roads  # noqa: E402
from build_camps import zone_rects, world  # noqa: E402

QUESTS = os.path.join(REPO, "MyMapIsRich", "Plus", "Data", "Quests.lua")
B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
REACH = 6                    # yd : une apparition de QuestieDB et une de classic-db sont la même jusque-là
GAPS = (6, 10, 15, 20)       # yd : les écarts essayés (COVER_GAP)


def targets_and_npcs():
    """{ id : (nom, { carte : points }) } des PNJ cibles d'une quête"""
    text = open(QUESTS, encoding="utf-8").read()
    qsec = text[text.find("quests = {"):text.find("npcs = {")]
    nsec = text[text.find("npcs = {"):text.find("objects = {")]
    targets = set()
    for m in re.finditer(r"\{\{(\d+)(?:,\d+)*\}(?:,\{(\d+)(?:,\d+)*\})*\}", qsec):
        for g in re.findall(r"\{(\d+)", m.group(0)):
            targets.add(int(g))
    npcs = {}
    # (1.7.1 : les points d'un PNJ sont une chaîne « carte=points;... »)
    for m in re.finditer(r"^\t\t\[(\d+)\] = \{\"((?:[^\"\\]|\\.)*)\",[^\"]*\"([^\"]*)\"", nsec, re.M):
        i = int(m.group(1))
        if i in targets:
            npcs[i] = (m.group(2), {int(a): b for a, b in re.findall(r"(\d+)=([^;]+)", m.group(3))})
    return npcs


def points(pts):
    v = [(B64.index(pts[j]) * 4096 + B64.index(pts[j + 1]) * 64 + B64.index(pts[j + 2]) - 32768) / 100
         for j in range(0, len(pts) - 2, 3)]
    return list(zip(v[0::2], v[1::2]))


class Surfaces:
    """Les hauteurs de toutes les surfaces de SPF d'une case (la base et les étages)"""

    def __init__(self, spf):
        self.spf, self.data = spf, {}

    def cont(self, c):
        if c not in self.data:
            spf = self.spf
            head = build_roads.nav_header(spf, c)
            files = sorted(glob.glob(os.path.join(spf, "Nav", "Nav%d_*.lua" % c)))
            main = open(os.path.join(spf, "Nav", "Nav%d.lua" % c), encoding="utf-8").read()
            main = main[main.find("ShortestPathForeverPathData[%d] = {" % c):]
            self.data[c] = dict(
                head=head, zstep=float(re.search(r"\bzstep = ([\d.]+),", main).group(1)),
                implicit=re.search(r"\bfloorFormat = 1,", main) is not None,
                grids=bn.packed(files, "grid"), heights=bn.packed(files, "height"),
                floors=bn.packed(files, "floor"), cache={})
        return self.data[c]

    def at(self, c, x, y):
        d = self.cont(c)
        head = d["head"]
        C, ny = head["cells"], head["ny"]
        cs = bn.TILE / C
        gx = int((x - head["cx0"] * bn.TILE) // cs)
        gy = int((y - head["cy0"] * bn.TILE) // cs)
        k, lc = (gx // C) * ny + gy // C, (gx % C) * C + gy % C
        if k not in d["grids"]:
            return []
        if k not in d["cache"]:
            val, _ = bn.decode_grid(d["grids"][k], C)
            z = bn.decode_heights(d["heights"][k], val, C, d["zstep"]) if k in d["heights"] else None
            bycell = collections.defaultdict(list)
            if k in d["floors"]:
                cells, _, zs, _, _, _ = bn.decode_floors(d["floors"][k], C, val, d["implicit"])
                for cell, zz in zip(cells, zs):
                    bycell[cell].append(zz)
            d["cache"][k] = (val, z, bycell)
        val, z, bycell = d["cache"][k]
        out = list(bycell.get(lc, []))
        if val[lc] and z is not None and not math.isnan(z[lc]):
            out.append(float(z[lc]))
        return sorted(out)


def spf_heights(spf):
    """{ continent : [(x, y, z), ...] } (Data/Heights.lua de SPF)"""
    text = open(os.path.join(spf, "Data", "Heights.lua"), encoding="utf-8").read()
    out, cur = {0: [], 1: []}, None
    for line in text.splitlines():
        m = re.match(r"\t\[(\d+)\] = \{", line)
        if m:
            cur = int(m.group(1))
            continue
        m = re.match(r'\t\t\[\d+\] = "([^"]*)"', line)
        if m and cur in out:
            v = [int(t) for t in m.group(1).split()]
            out[cur] += list(zip(v[0::3], v[1::3], v[2::3]))
    return out


def main():
    spf = sys.argv[1] if len(sys.argv) > 1 else bn.DEFAULT_SPF
    rects = zone_rects(spf)
    heights = spf_heights(spf)
    trees = {c: cKDTree(np.array([(a, b) for a, b, _ in h])) for c, h in heights.items() if h}
    surf = Surfaces(spf)
    npcs = targets_and_npcs()
    print("%d PNJ cibles de quêtes ; hauteurs de SPF : %s" % (len(npcs), {c: len(h) for c, h in heights.items()}))
    cases = []                                            # (hauteurs des surfaces de la case, hauteur vraie)
    for _, maps in npcs.values():
        for ui, pts in maps.items():
            r = rects.get(ui)
            if not r or int(r[0]) not in trees:
                continue
            for px, py in points(pts):
                c, x, y = world(r, px, py)
                zs = surf.at(c, x, y)
                if len(zs) < 2:
                    continue
                d, j = trees[c].query((x, y))
                if d <= REACH:
                    cases.append((zs, heights[c][j][2]))
    print("apparitions sur une case à plusieurs surfaces, de hauteur connue : %d" % len(cases))
    for gap in GAPS:
        n = ok = over = under = 0
        for zs, hz in cases:
            if zs[-1] - zs[0] < gap:
                continue                                  # (une seule sorte : rien à choisir)
            n += 1
            own = min(zs, key=lambda z: abs(z - hz))      # (la surface de l'apparition)
            truth = zs[-1] - own >= gap                   # (elle est recouverte)
            if truth:
                ok += 1
            else:
                over += 1
                if zs[-1] - max(z for z in zs if zs[-1] - z >= gap) < 20:
                    under += 1
        print("  COVER_GAP %2d yd : %4d cas, « dessous » juste à %.1f %% ; %d sont dessus (%d à moins de 20 yd)" % (
            gap, n, 100 * ok / max(1, n), over, under))


if __name__ == "__main__":
    main()
