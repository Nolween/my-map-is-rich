"""Les chemins des donjons : MyMapIsRich/Plus/Data/DungeonRoutes.lua, la place des boss sur le plan
d'un donjon, l'ordre où on les croise, et le chemin qui va de l'un à l'autre.

Source : Forever Dungeon Routes, de Checkov23 (https://github.com/Checkov23/ForeverDungeonRoutes,
GPL-3.0-or-later), ses fichiers Data/DefaultRoutes.lua, Dungeons.lua, Floors.lua et Pictures.lua. Ils
sont lus comme du texte : rien de cet addon n'est exécuté. Ses images de cartes ne sont pas prises
(celles de Santiago Reyes ne sont pas sous la GPL) : seulement des points et des noms.

    git clone --depth 1 https://github.com/Checkov23/ForeverDungeonRoutes
    py tools/dungeonroutes/build_routes.py <dossier du clone>

Un étage est reconnu à ses images du jeu : la première tuile de Floors.lua est celle de notre
Data/Map/DungeonMaps.lua. Un donjon dont nous n'avons le plan que par la minicarte
(DungeonMinimap.lua) passe par les yards du monde. Un étage que nous n'avons pas est laissé, avec son
nombre affiché. Un boss est reconnu à son numéro (MyMapIsRich_Dungeons/Data/Encounters.lua), sinon à
son nom anglais. Pas les raids.
"""

import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MAPS = os.path.join(ROOT, "MyMapIsRich", "Data", "Map")
OUT = os.path.join(ROOT, "MyMapIsRich", "Plus", "Data", "DungeonRoutes.lua")
HALF = 17066.67                       # la moitié d'un continent, en yards
PIC_W, PIC_H = 1002, 668              # l'image d'un étage


def read(*path):
    with open(os.path.join(*path), "r", encoding="utf-8") as f:
        return f.read()


def numbers(text):
    return [float(x) for x in re.findall(r"-?\d+(?:\.\d+)?(?:e-?\d+)?", text)]


def ours():
    """La première tuile -> (mapID, étage), les étages de la minicarte -> leurs yards."""
    tiles, yards = {}, {}
    key = floor = None
    for line in read(MAPS, "DungeonMaps.lua").splitlines():
        m = re.match(r"\t\[(\d+)\] = \{", line)
        if m:
            key, floor = int(m.group(1)), 0
        m = re.match(r"\t\t\{ tiles = \{ (\d+)", line)
        if m:
            floor += 1
            tiles[int(m.group(1))] = (key, floor)
    for line in read(MAPS, "DungeonMinimap.lua").splitlines():
        m = re.match(r"\t\[(\d+)\] = \{", line)
        if m:
            key = int(m.group(1))
        m = re.search(r"yards = \{([^}]*)\}", line)
        if m and key not in yards:
            yards[key] = numbers(m.group(1))       # (le premier étage)
    return tiles, yards


def bosses():
    """{ mapID : [noms] } de Places.lua, { mapID : { numéro : nom } } d'Encounters.lua."""
    names, ids = {}, {}
    text = read(MAPS, "Places.lua")
    text = text[text.index("\tbosses = {"):]
    for m in re.finditer(r'\[(\d+)\] = \{ (".*?) \},?\n', text):
        names[int(m.group(1))] = re.findall(r'"([^"]+)"', m.group(2))
    key = None
    for line in read(ROOT, "MyMapIsRich_Dungeons", "Data", "Encounters.lua").splitlines():
        m = re.match(r"\t\[(\d+)\] = \{", line)
        if m:
            key = int(m.group(1))
        m = re.match(r'\t\t\[(\d+)\] = "(.*)",', line)
        if m:
            ids.setdefault(key, {})[int(m.group(1))] = m.group(2)
    return names, ids


def loose(name):
    return re.sub(r"[^a-z0-9]", "", name.lower())


def main(source):
    data = os.path.join(source, "ForeverDungeonRoutes", "Data")
    tiles, yards = ours()
    names, ids = bosses()
    # (ses étages : la tuile, ou la formule de l'image vers le monde)
    first, frames = {}, {}
    for text in (read(data, "Floors.lua"), read(data, "Pictures.lua")):
        for m in re.finditer(r"\n(?:\t|DR\.Floors)\[(\d+)\] = \{(.*?)(?=\n(?:\t|DR\.Floors)\[\d+\]|\Z)", text, re.S):
            t = re.search(r"tiles = \{ (\d+)", m.group(2))
            if t:
                first[int(m.group(1))] = int(t.group(1))
            f = re.search(r"frame = \{([^}]*)\}", m.group(2))
            if f:
                frames[int(m.group(1))] = numbers(f.group(1))

    def place(inst, floor, x, y):
        """Un point de son étage sur le nôtre : (étage, x, y), ou None."""
        if floor in first:
            at = tiles.get(first[floor])
            return (at[1], x, y) if at and at[0] == inst else None
        if inst in yards and floor in frames:
            a, b, c, d, e, f = frames[floor]
            det = a * e - b * d
            north = ((x - c) * e - b * (y - f)) / det
            west = (a * (y - f) - (x - c) * d) / det
            east0, south0, across = yards[inst]
            return 1, (HALF - west - east0) / across, (HALF - north - south0) / across * PIC_W / PIC_H
        return None

    out, lost, unknown = {}, {}, []
    routes = read(data, "DefaultRoutes.lua")
    # (« key » et « instanceID » de Dungeons.lua, dans l'ordre ; pas les raids)
    for m in re.finditer(r'\{ key = "(\w+)", (.*?)instanceID = (\d+)', read(data, "Dungeons.lua")):
        key, inst = m.group(1), int(m.group(3))
        start = routes.find('DR.DefaultRoutes["%s"] = {' % key)
        if start < 0 or inst in (249, 309, 409, 469, 509, 531, 533, 2981, 3052):
            continue
        body = routes[start:routes.find("\n}\n", start)]
        dungeon = out.setdefault(inst, {"order": [], "at": {}, "routes": [], "rough": False})
        route = {"main": [], "side": []}
        for p in re.finditer(r'\{kind="(main|side)", floor=(\d+),.*?pts=\{([^}]*)\}', body):
            v = numbers(p.group(3))
            pts = [place(inst, int(p.group(2)), v[i], v[i + 1]) for i in range(0, len(v) - 1, 2)]
            if None in pts:
                lost.setdefault(inst, set()).add(int(p.group(2)))
                continue
            route[p.group(1)].append((pts[0][0], [(x, y) for _, x, y in pts]))
        for s in re.finditer(r'\{kind="(\w+)", floor=(\d+), x=([\d.]+), y=([\d.]+), name="([^"]*)"(.*)', body):
            name = None
            for i in numbers((re.search(r"encounters=\{([^}]*)\}", s.group(6)) or [0, ""])[1]):
                name = name or ids.get(inst, {}).get(int(i))
            for n in names.get(inst, []):
                if not name and loose(n) == loose(s.group(5)):
                    name = n
            if not name:
                if s.group(1) == "boss":
                    unknown.append("%s : %s" % (key, s.group(5)))
                continue
            if name in dungeon["at"] or name in dungeon["order"]:
                continue
            dungeon["order"].append(name)
            at = place(inst, int(s.group(2)), float(s.group(3)), float(s.group(4)))
            if at:
                dungeon["at"][name] = at
        if route["main"]:
            dungeon["routes"].append(route)
        if re.search(r'name = "Approximate', body):
            dungeon["rough"] = True

    try:
        rev = subprocess.run(["git", "-C", source, "log", "-1", "--format=%h, %cs"], capture_output=True, text=True).stdout.strip()
    except OSError:
        rev = ""

    def four(x):
        return str(int(round(x * 1e4)))

    def line(floor, pts):
        return "{ %d, %s }" % (floor, ",".join(four(a) + "," + four(b) for a, b in pts))

    lines = [
        "-- Généré par tools/dungeonroutes/build_routes.py : ne pas modifier à la main.",
        "-- Les chemins dans les donjons (Layers/DungeonPath.lua) : où est chaque boss, dans quel ordre on les",
        "-- croise, et le chemin de l'un à l'autre, sur le plan de leur étage (Data/Map/DungeonMaps.lua).",
        "-- Source : Forever Dungeon Routes, de Checkov23 (%s), GPL-3.0-or-later." % rev,
        "--   [mapID de l'instance] = {",
        "--     order = { les boss, noms anglais de Data/Map/Places.lua }, rough = vrai : un chemin à peu près,",
        "--     at = { [boss] = { étage, x, y } },",
        "--     { { étage, x, y, x, y... }, ..., side = { les détours } }, une aile chacun }",
        "-- x et y vont de 0 à 10000, en largeur et en hauteur de l'image.",
        "local _, root = ...",
        "local ns = root.Plus",
        "",
        "ns.DungeonRoutes = {",
    ]
    for inst in sorted(out):
        d = out[inst]
        if not (d["order"] or d["routes"]):
            continue
        lines.append("\t[%d] = {%s" % (inst, " rough = true," if d["rough"] else ""))
        lines.append("\t\torder = { %s }," % ", ".join('"%s"' % n for n in d["order"]))
        lines.append("\t\tat = {")
        for n, (f, x, y) in d["at"].items():
            lines.append('\t\t\t["%s"] = { %d, %s, %s },' % (n, f, four(x), four(y)))
        lines.append("\t\t},")
        for r in d["routes"]:
            lines.append("\t\t{")
            lines += ["\t\t\t%s," % line(*p) for p in r["main"]]
            if r["side"]:
                lines.append("\t\t\tside = {")
                lines += ["\t\t\t\t%s," % line(*p) for p in r["side"]]
                lines.append("\t\t\t},")
            lines.append("\t\t},")
        lines.append("\t},")
    lines += ["}", ""]
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))
    for inst in sorted(names):
        if inst in out:
            missing = [n for n in names[inst] if n not in out[inst]["at"]]
            print(inst, len(out[inst]["at"]), "boss placés,", len(out[inst]["routes"]), "chemins ; sans place :", missing)
    print("Étages que nous n'avons pas :", lost)
    print("Boss inconnus :", unknown)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
