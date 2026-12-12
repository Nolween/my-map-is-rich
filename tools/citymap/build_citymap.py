"""Le plan des capitales pour la minimap (MyMapIsRich/Plus/Data/CityMinimap.lua).

Sur WoW Forever, Hurlevent est un seul grand bâtiment (un WMO de 289 groupes,
presque tous « intérieurs ») : dans ses rues, le jeu dessine la minimap en
mode intérieur, avec les images de ce plan (WMOMinimapTexture), en couleurs
franches sur du noir. Le moteur la perd en marchant (elle devient noire) ;
Layers/MinimapTerrain.lua pose ces mêmes images à sa place.

Ce script cherche, dans chaque capitale de surface, le WMO qui en est le plan
(la plupart de sa boîte dans celle de la ville, assez d'images intérieures,
ses rues elles-mêmes « intérieures ») et écrit ses images. Forgefer et Fossoyeuse ont déjà le leur (Data/Map/
CaveMinimap.lua, MapCityMinimap, fait par les outils d'OpenMap).

La lecture des fichiers du jeu (les placements des WMO dans les cases, leurs
groupes, leurs images et leur place) est reprise de tools/map-caves/wmo.py et
minimap.py d'OpenMap (MIT, Copyright (c) 2026 OpenMap contributors,
https://github.com/openmap-world/openmap ; voir MyMapIsRich/LICENSES/
OpenMap.txt), réduite aux cases des capitales. Le fichier écrit garde le
format de MapCityMinimap.

    python -I tools/citymap/build_citymap.py [dossier de cache] [planche.png]

Les fichiers viennent de wago.tools (produit wowf, BUILD ci-dessous : la
version du client de Forever), gardés dans le cache (par défaut
tools/citymap/cache/, hors git). Il faut pillow pour la planche de contrôle.
"""

import csv
import math
import os
import struct
import sys
import time
import urllib.error
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "MyMapIsRich", "Plus", "Data", "CityMinimap.lua")
BUILD = "1.60.1.71346"
UA = {"User-Agent": "mymapisrich-tools/1"}
O = 32 * 1600 / 3               # yards du coin de la carte à son milieu
TILE = 1600 / 3
INTERIOR = 0x2000
# les capitales de surface (Forgefer 1455 et Fossoyeuse 1458 : MapCityMinimap)
CITIES = {1453: "Stormwind", 1454: "Orgrimmar", 1456: "Thunder Bluff", 1457: "Darnassus"}
CITY_SHARE = 2 / 3              # la part de la boîte du WMO dans celle de la ville
MIN_PICS = 40                   # les images intérieures d'un WMO pour qu'il soit le plan (pas une maison)
# la part de ses groupes qui sont « intérieurs » : ses rues aussi, c'est ce qui fait passer la minimap du jeu
# en mode intérieur (Hurlevent 280 sur 289). Darnassus a un WMO à intérieurs, mais ses rues sont dehors.
INDOOR_SHARE = 2 / 3


def chunks(data):
    out, i = [], 0
    while i + 8 <= len(data):
        tag = data[i:i + 4][::-1].decode("latin1")
        size = struct.unpack_from("<I", data, i + 4)[0]
        out.append((tag, data[i + 8:i + 8 + size]))
        i += 8 + size
    return out


class Game:
    def __init__(self, cache):
        self.cache = cache
        os.makedirs(cache, exist_ok=True)

    def fetch(self, url):
        for k in range(8):          # (wago.tools répond 429 si on va trop vite)
            try:
                data = urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=300).read()
                time.sleep(0.6)
                return data
            except urllib.error.HTTPError as e:
                if e.code != 429:
                    raise
                time.sleep(5 * (k + 1))
        raise RuntimeError("wago.tools refuse : " + url)

    def table(self, name):
        path = os.path.join(self.cache, "%s-%s.csv" % (name, BUILD))
        if not os.path.exists(path):
            open(path, "wb").write(self.fetch("https://wago.tools/db2/%s/csv?build=%s" % (name, BUILD)))
        return list(csv.DictReader(open(path, encoding="utf-8")))

    def read(self, fid):
        """un fichier du jeu par son numéro, ou None si la version n'en a pas"""
        path = os.path.join(self.cache, "%d-%s.bin" % (fid, BUILD))
        if not os.path.exists(path):
            open(path, "wb").write(self.fetch("https://wago.tools/api/casc/%d?download&version=%s" % (fid, BUILD)))
        data = open(path, "rb").read()
        return data if len(data) > 100 else None

    def picture(self, fid):
        import io
        from PIL import Image
        data = self.read(fid)
        try:
            return Image.open(io.BytesIO(data)).convert("RGBA")
        except Exception:            # (BLP2 non compressé, que Pillow ne lit pas)
            w, h = struct.unpack("<II", data[12:20])
            off = struct.unpack("<16I", data[20:84])[0]
            return Image.frombytes("RGBA", (w, h), data[off:off + w * h * 4], "raw", "BGRA")


def world(p, lx, ly):
    """un point du WMO (ses yards à lui) en yards du monde (X vers le nord, Y vers l'ouest)"""
    a = math.radians(p["yaw"] + 180)
    s = p["scale"]
    return (O - p["pos"][2] + (lx * math.cos(a) - ly * math.sin(a)) * s,
            O - p["pos"][0] + (lx * math.sin(a) + ly * math.cos(a)) * s)


def overlap(a, b):
    return max(0, min(a[2], b[2]) - max(a[0], b[0])) * max(0, min(a[3], b[3]) - max(a[1], b[1]))


def main():
    cache = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "cache")
    game = Game(cache)
    maps = {r["ID"]: r for r in game.table("Map")}
    boxes = {}
    for r in game.table("UiMapAssignment"):
        if int(r["UiMapID"]) in CITIES and r["OrderIndex"] == "0":
            boxes[int(r["UiMapID"])] = (int(r["MapID"]), float(r["Region_0"]), float(r["Region_1"]),
                                        float(r["Region_3"]), float(r["Region_4"]))
    blocks = {}
    for r in game.table("WMOMinimapTexture"):
        blocks.setdefault(int(r["WMOID"]), {}).setdefault(int(r["GroupNum"]), []).append(
            (int(r["BlockX"]), int(r["BlockY"]), int(r["FileDataID"])))

    wdts, roots, cities = {}, {}, {}
    for mid in sorted(boxes):
        cont, x0, y0, x1, y1 = boxes[mid]
        if cont not in wdts:
            wdts[cont] = dict(chunks(game.read(int(maps[str(cont)]["WdtFileDataID"]))))
        c = wdts[cont]
        placed = {}
        # (les cases de la boîte de la ville : case (tx, ty) = Y de (32 - tx) à (31 - tx) cases, X de même par ty)
        for tx in range(int((O - y1) // TILE), int((O - y0) // TILE) + 1):
            for ty in range(int((O - x1) // TILE), int((O - x0) // TILE) + 1):
                n = ty * 64 + tx
                if not struct.unpack_from("<I", c["MAIN"], n * 8)[0] & 1:
                    continue
                obj = struct.unpack_from("<8I", c["MAID"], n * 32)[1]
                for tag, d in chunks(game.read(obj) or b"" if obj else b""):
                    if tag != "MODF":
                        continue
                    for k in range(len(d) // 64):
                        fid, uid = struct.unpack_from("<II", d, k * 64)
                        flags, _, _, scale = struct.unpack_from("<4H", d, k * 64 + 56)
                        if flags & 8:   # (le nom est un numéro de fichier)
                            placed[uid] = dict(fid=fid, pos=struct.unpack_from("<3f", d, k * 64 + 8),
                                               yaw=struct.unpack_from("<3f", d, k * 64 + 20)[1], scale=scale / 1024)
        found = []
        for uid, p in sorted(placed.items()):
            if p["fid"] not in roots:
                data = game.read(p["fid"])
                if data:
                    rc = dict(chunks(data))
                    ng = struct.unpack_from("<I", rc["MOHD"], 4)[0]
                    roots[p["fid"]] = dict(wid=struct.unpack_from("<I", rc["MOHD"], 32)[0], groups=[
                        (struct.unpack_from("<I", rc["MOGI"], g * 32)[0], struct.unpack_from("<6f", rc["MOGI"], g * 32 + 4))
                        for g in range(ng)])
                else:
                    roots[p["fid"]] = None
            root = roots[p["fid"]]
            own = root and blocks.get(root["wid"])
            if not own:
                continue
            groups = [(g, box) for g, (flags, box) in enumerate(root["groups"]) if g in own and flags & INTERIOR]
            inner = sum(1 for flags, _ in root["groups"] if flags & INTERIOR)
            if inner < INDOOR_SHARE * len(root["groups"]):
                if len(groups) >= 10:
                    print(CITIES[mid], ": WMO", p["fid"], "laissé,", inner, "groupes intérieurs sur", len(root["groups"]))
                continue
            if sum(len(own[g]) for g, _ in groups) < MIN_PICS:
                continue
            out, xs, ys = [], [], []
            for g, box in groups:
                for bx, by, fid in own[g]:
                    data = game.read(fid)
                    if not data or data[:4] != b"BLP2":
                        continue
                    w, h = struct.unpack("<II", data[12:20])
                    side = max(w, h)    # (px : le carré qui la tient, 2 px le yard)
                    lx0, ly0 = box[0] + bx * 128, box[1] + by * 128
                    cx, cy = world(p, lx0 + side / 4, ly0 + side / 4)
                    out.append((p["pos"][1] + box[2] * p["scale"], fid, cx, cy, side / 2 * p["scale"],
                                math.radians(p["yaw"] - 90), side / w, 1 - side / h))
                for lx in (box[0], box[3]):
                    for ly in (box[1], box[4]):
                        X, Y = world(p, lx, ly)
                        xs.append(X)
                        ys.append(Y)
            if not out:
                continue
            b = [min(xs), min(ys), max(xs), max(ys)]
            if overlap(b, (x0, y0, x1, y1)) < CITY_SHARE * (b[2] - b[0]) * (b[3] - b[1]):
                continue
            found.append(dict(cont=cont, box=b, out=out, wmo=p["fid"]))
        if len(found) > 1:
            sys.exit("deux plans pour %s : %s" % (CITIES[mid], ", ".join(str(f["wmo"]) for f in found)))
        if found:
            cities[mid] = found[0]
            print(CITIES[mid], "WMO", found[0]["wmo"], len(found[0]["out"]), "images")
        else:
            print(CITIES[mid], ": pas de plan (ses rues sont à l'air libre)")

    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("-- Généré par tools/citymap/build_citymap.py : ne pas modifier à la main.\n")
        f.write("-- Le plan des capitales de surface que le jeu dessine dans la minimap en mode intérieur (WMOMinimapTexture),\n")
        f.write("-- pour Layers/MinimapTerrain.lua. Lu dans les fichiers du client de WoW Forever (%s), avec la méthode\n" % BUILD)
        f.write("-- des outils d'OpenMap (MIT, LICENSES/OpenMap.txt). Le format de MapCityMinimap (Data/Map/CaveMinimap.lua) :\n")
        f.write("--   [uiMapID] = { continent, minX, minY, maxX, maxY (yards du monde), { par image, l'étage le plus bas d'abord :\n")
        f.write("--     fichier, centre X, Y, côté (yards), rotation (radians), u1, v0 (coordonnées 0..u1, v0..1 du carré) ... } }\n")
        f.write("local _, root = ...\nlocal ns = root.Plus\n\nns.CityMinimap = {\n")
        for mid, cv in sorted(cities.items()):
            cv["out"].sort(key=lambda o: (o[0], o[1]))
            flat = ", ".join("%d, %.1f, %.1f, %.1f, %.3f, %.3f, %.3f" % o[1:] for o in cv["out"])
            f.write("\t[%d] = { %d, %.0f, %.0f, %.0f, %.0f, { %s } },   -- %s (WMO %d)\n"
                    % (mid, cv["cont"], *cv["box"], flat, CITIES[mid], cv["wmo"]))
        f.write("}\n")
    print("écrit", os.path.normpath(OUT))

    # ------------------------------------------------------------ une planche de contrôle, au choix
    if len(sys.argv) > 2:
        from PIL import Image
        for mid, cv in sorted(cities.items()):
            x0, y0, x1, y1 = cv["box"]
            sheet = Image.new("RGBA", (int(y1 - y0) + 20, int(x1 - x0) + 20), (0, 0, 0, 255))
            for _, fid, cx, cy, side, rot, u1, v0 in cv["out"]:
                im = game.picture(fid)
                w, h = im.size
                sq = Image.new("RGBA", (max(w, h),) * 2, (0, 0, 0, 0))
                sq.paste(im, (0, max(w, h) - h))
                n = max(2, int(side))
                sq = sq.resize((n, n), Image.BILINEAR).rotate(math.degrees(rot), expand=True, resample=Image.BILINEAR)
                px, py = (y1 - cy) + 10, (x1 - cx) + 10      # (l'est à droite, le sud en bas)
                sheet.alpha_composite(sq, (int(px - sq.width / 2), int(py - sq.height / 2)))
            root_, ext = os.path.splitext(sys.argv[2])
            sheet.convert("RGB").save("%s-%d%s" % (root_, mid, ext))


if __name__ == "__main__":
    main()
