"""Ce que My Map Is Rich prend à forever-db : les bêtes à dépecer
(MyMapIsRich_Gathering/Data/Skins.lua depuis la 3.0.0) et les bancs de poissons (tools/skins/pools.json), pour le
calque Récolte, la minimap et l'objectif Métiers (Plus/Goals/Gathering.lua, Plus/Goals/Crafts.lua).

Ni le jeu, ni QuestieDB, ni les tables du client (wago.tools, produit wowf) ne
disent quelles créatures se dépècent. forever-db le dit
(https://github.com/foreverfraddons/forever-db, sa table « skin » : un cuir ou une
peau -> les créatures qui le donnent, avec une chance) : ses données viennent de
Drop Tables (https://github.com/valcheffnet/DropTables, CC BY-SA 4.0, relevées sur
WoW Forever) et de relevés en jeu (GPL v3). Voir MyMapIsRich/LICENSES/ForeverDB.txt.

Ce qui est gardé : les numéros seulement (quel cuir, quelles créatures), rangés par
numéro ; pas les chances. Les créatures elles-mêmes (leur nom, leurs niveaux, leurs
points) viennent de la base des quêtes : tools/quests/build_quests.py les garde
d'après tools/skins/skins.json, écrit ici. Relancer build_quests.py après cet outil
(tools/sync_donnees.py, la commande /sync-donnees, fait tout dans l'ordre).

Les bancs de poissons (2.8.0) : QuestieDB n'en place qu'environ 150, forever-db plus de
1 400 (repris de VMaNGOS, GPL v2 ou ultérieure, et de cMaNGOS classic-db, GPL v3, croisés
avec QuestieDB). Leurs yards sont placés ici sur la carte de leur zone (read_pools), et
build_quests.py les ajoute à ceux de QuestieDB, d'après tools/skins/pools.json.

La faction des PNJ (3.2.0) : QuestieDB n'en donne aucune à beaucoup de PNJ nouveaux de Forever
(Mont Hyjal, Shen'dralas, les Rives Claires). forever-db en connaît d'autres (sa table « nfac » :
« A », « H » ou « AH ») ; elles vont dans tools/skins/factions.json, que build_quests.py lit quand
QuestieDB n'en dit rien.

Le fichier de forever-db n'est jamais exécuté : ses lignes « t[n]={...} » sont lues
par une expression régulière. forever-db publie plusieurs versions par jour, sans
numéro de format : avant d'écrire, l'outil vérifie la forme de la table (check) et
s'arrête si elle a changé, sans rien toucher.

    py tools/skins/build_skins.py [--fetch [étiquette]]
      --fetch   télécharge une version de forever-db (l'étiquette donnée, sinon la plus
                récente « vAAAA.MM.JJ.N ») dans tools/skins/source/ ; sans, la plus
                récente qui s'y trouve
"""

import io
import json
import os
import re
import sys
import urllib.request
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SOURCE = os.path.join(HERE, "source")
OUT = os.path.join(ROOT, "MyMapIsRich_Gathering", "Data", "Skins.lua")
JSON_OUT = os.path.join(HERE, "skins.json")

REPO = "foreverfraddons/forever-db"
# (« latest » est refaite à chaque version : on prend toujours une étiquette datée)
TAGS = "https://api.github.com/repos/%s/git/matching-refs/tags/v" % REPO
ARCHIVE = "https://github.com/%s/archive/refs/tags/%%s.zip" % REPO
TAG_FORM = re.compile(r"^v(\d{4})\.(\d{2})\.(\d{2})\.(\d+)$")

TABLE = re.compile(r"^D\.(\w+) = D\.\w+ or \{\}")
ROW = re.compile(r"^t\[(\d+)\]=\{([\d,]*)\}\s*$")

# La forme attendue (la version du 8 décembre 2026 : 30 cuirs et peaux, 442 créatures) :
# en dessous, la table a changé de forme ou s'est vidée, et rien n'est écrit
MIN_ITEMS, MIN_NPCS = 20, 300
KNOWN = {2318: "Light Leather", 2934: "Ruined Leather Scraps", 783: "Light Hide"}

# Les bancs de poissons (2.8.0) : la même liste que FISH_POOLS de tools/quests/build_quests.py et
# que NODES de Plus/Goals/Gathering.lua
FISH_POOLS = {
    "School of Fish", "School of Tastyfish", "School of Deviate Fish", "Sagefish School",
    "Greater Sagefish School", "Oily Blackmouth School", "Firefin Snapper School", "Stonescale Eel Swarm",
    "Floating Wreckage", "Floating Debris", "Oil Spill", "Patch of Elemental Water", "Shipwreck Debris",
}
POOLS_OUT = os.path.join(HERE, "pools.json")
# (la version du 8 décembre 2026 : 1 439 bancs, 54 cartes placées)
MIN_POOL_POINTS, MIN_ASSIGN = 800, 40
OBJ_ROW = re.compile(r'^t\[(\d+)\]=\{"((?:[^"\\]|\\.)*)"')
SPAWN_ROW = re.compile(r'^t\["o(\d+)"\]=\{(.*)\}\s*$')
ASSIGN_ROW = re.compile(r"^t\[\d+\]=\{([-\d.,]+)\}\s*$")
MAP_ROW = re.compile(r'^t\[(\d+)\]=\{"(?:[^"\\]|\\.)*",(\d+),(\d+),')

# (3.2.0) La faction des PNJ : t[PNJ]="A", "H" ou "AH" ; la version du 12 décembre 2026 en a 7 440
FACTIONS_OUT = os.path.join(HERE, "factions.json")
FACTION_ROW = re.compile(r'^t\[(\d+)\]="(A|H|AH)"\s*$')
MIN_FACTIONS = 5000


def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "build-skins"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return r.read()


def tag_key(tag):
    m = TAG_FORM.match(tag)
    return tuple(int(x) for x in m.groups()) if m else None


def latest_tag():
    """La plus récente étiquette datée de forever-db (vAAAA.MM.JJ.N)"""
    refs = json.loads(get(TAGS).decode("utf-8"))
    tags = [r["ref"].rsplit("/", 1)[-1] for r in refs]
    tags = [t for t in tags if tag_key(t)]
    if not tags:
        raise SystemExit("forever-db : aucune étiquette datée trouvée (%s)" % TAGS)
    return max(tags, key=tag_key)


def fetch(tag):
    """L'archive de l'étiquette ; seuls les fichiers Lua de ForeverDB/ et l'avis de licence sont gardés"""
    dest = os.path.join(SOURCE, tag)
    url = ARCHIVE % tag
    print("téléchargement : " + url)
    data = get(url)
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        for name in z.namelist():
            parts = name.split("/")
            keep = (len(parts) == 3 and parts[1] == "ForeverDB" and parts[2].endswith(".lua")) \
                or parts[-1] in ("LICENSE-DATA.txt", "LICENSE-DropTables.txt")
            if keep:
                os.makedirs(dest, exist_ok=True)
                with open(os.path.join(dest, parts[-1]), "wb") as f:
                    f.write(z.read(name))
    return dest


def newest():
    if not os.path.isdir(SOURCE):
        return None
    tags = [d for d in os.listdir(SOURCE) if os.path.isdir(os.path.join(SOURCE, d)) and tag_key(d)]
    return os.path.join(SOURCE, max(tags, key=tag_key)) if tags else None


def read_skin(folder):
    """{ cuir: [créatures] } : la table « skin », dans le fichier où elle se trouve ;
    et les lignes de la table qui n'ont pas la forme attendue"""
    skin, odd, found = {}, [], False
    for name in sorted(os.listdir(folder)):
        if not name.endswith(".lua"):
            continue
        inside = False
        with open(os.path.join(folder, name), encoding="utf-8") as f:
            for line in f:
                m = TABLE.match(line)
                if m:
                    inside = m.group(1) == "skin"
                    found = found or inside
                    continue
                if not inside or not line.startswith("t["):
                    continue
                r = ROW.match(line)
                if not r:
                    odd.append(line[:80])
                    continue
                nums = [int(x) for x in r.group(2).split(",") if x]
                # (des paires créature, chance sur 10 000)
                if len(nums) % 2 or any(c > 10000 for c in nums[1::2]):
                    odd.append(line[:80])
                    continue
                npcs = sorted(set(nums[0::2]))
                if npcs:
                    skin[int(r.group(1))] = npcs
    return skin, odd, found


def read_tables(folder, names):
    """Les lignes des tables nommées, par table : { nom: [ligne, ...] }"""
    out = {n: [] for n in names}
    for name in sorted(os.listdir(folder)):
        if not name.endswith(".lua"):
            continue
        cur = None
        with open(os.path.join(folder, name), encoding="utf-8") as f:
            for line in f:
                m = TABLE.match(line)
                if m:
                    cur = m.group(1) if m.group(1) in out else None
                elif cur and line.startswith("t["):
                    out[cur].append(line)
    return out


def read_pools(folder):
    """Les bancs de poissons : { objet: { "name", "spawns": { carte: [[x, y], ...] } } } en % de la
    carte de leur zone ; et les problèmes de forme.

    forever-db range les apparitions d'un objet en yards du monde (spw : { { continent, X, Y, X, Y,
    ... } }), parfois en ‰ d'une carte (spm : { [carte] = { x, y, ... } }). Les yards se placent sur
    une carte par la table du jeu UiMapAssignment (umaa : carte, continent, zone, coins de la carte
    0..1, coins de la région en yards, X puis Y puis Z) : la plus petite zone qui contient le point,
    sinon son continent ; comme le jeu, X va vers le nord (le haut de la carte), Y vers l'ouest."""
    t = read_tables(folder, ("obj", "spw", "spm", "umaa", "umap"))
    bad = []
    kind = {}
    for line in t["umap"]:
        m = MAP_ROW.match(line)
        if m:
            kind[int(m.group(1))] = int(m.group(3))     # (2 continent, 3 zone)
    assign = []                                         # (aire, continent, carte, uiMin, uiMax, région)
    for line in t["umaa"]:
        m = ASSIGN_ROW.match(line)
        v = [float(x) for x in m.group(1).split(",")] if m else []
        if len(v) != 13:
            bad.append("umaa : ligne de forme inconnue : %s" % line[:80])
            continue
        ui, cont = int(v[0]), int(v[1])
        if kind.get(ui) not in (2, 3) or cont not in (0, 1):
            continue
        x0, y0, x1, y1 = v[7], v[8], v[10], v[11]
        if x1 <= x0 or y1 <= y0:
            continue
        assign.append(((x1 - x0) * (y1 - y0), cont, ui, v[3:5], v[5:7], (x0, y0, x1, y1)))
    assign.sort()
    if len(assign) < MIN_ASSIGN:
        bad.append("umaa : %d cartes placées en yards (au moins %d)" % (len(assign), MIN_ASSIGN))

    def place(cont, X, Y):
        for _, c, ui, umin, umax, (x0, y0, x1, y1) in assign:
            if c == cont and x0 <= X <= x1 and y0 <= Y <= y1:
                fx, fy = (y1 - Y) / (y1 - y0), (x1 - X) / (x1 - x0)
                return ui, round((umin[0] + fx * (umax[0] - umin[0])) * 100, 2), \
                    round((umin[1] + fy * (umax[1] - umin[1])) * 100, 2)
        return None

    names = {}
    for line in t["obj"]:
        m = OBJ_ROW.match(line)
        if m and m.group(2) in FISH_POOLS:
            names[int(m.group(1))] = m.group(2)
    pools, lost = {}, 0
    for line in t["spw"]:
        m = SPAWN_ROW.match(line)
        if not m or int(m.group(1)) not in names:
            continue
        oid = int(m.group(1))
        for grp in re.findall(r"\{([-\d.,]*)\}", m.group(2)):
            v = [float(x) for x in grp.split(",") if x]
            if len(v) < 3 or len(v) % 2 == 0:
                bad.append("spw : o%d de forme inconnue" % oid)
                continue
            for i in range(1, len(v), 2):
                p = place(int(v[0]), v[i], v[i + 1])
                if not p:
                    lost += 1
                    continue
                sp = pools.setdefault(oid, {"name": names[oid], "spawns": {}})["spawns"]
                sp.setdefault(p[0], []).append([p[1], p[2]])
    for line in t["spm"]:
        m = SPAWN_ROW.match(line)
        if not m or int(m.group(1)) not in names or int(m.group(1)) in pools:
            continue
        oid = int(m.group(1))
        for ui, grp in re.findall(r"\[(\d+)\]=\{([\d,]*)\}", m.group(2)):
            v = [int(x) for x in grp.split(",") if x]
            sp = pools.setdefault(oid, {"name": names[oid], "spawns": {}})["spawns"]
            sp.setdefault(int(ui), []).extend([v[i] / 10, v[i + 1] / 10] for i in range(0, len(v) - 1, 2))
    n = sum(len(p) for o in pools.values() for p in o["spawns"].values())
    if n < MIN_POOL_POINTS:
        bad.append("trop peu de bancs : %d points (au moins %d)" % (n, MIN_POOL_POINTS))
    return pools, n, lost, bad


def read_factions(folder):
    """{ PNJ: "A" | "H" | "AH" } : la table « nfac » ; et les problèmes de forme"""
    rows = read_tables(folder, ("nfac",))["nfac"]
    out, bad = {}, []
    for line in rows:
        m = FACTION_ROW.match(line)
        if m:
            out[int(m.group(1))] = m.group(2)
    odd = len(rows) - len(out)
    if odd:
        bad.append("nfac : %d lignes de forme inconnue, par exemple : %s"
                   % (odd, next(r for r in rows if not FACTION_ROW.match(r))[:80]))
    if len(out) < MIN_FACTIONS:
        bad.append("nfac : %d PNJ (au moins %d)" % (len(out), MIN_FACTIONS))
    return out, bad


def check(skin, odd, found):
    """La forme de la table : une liste de problèmes (vide : tout va bien)"""
    bad = []
    if not found:
        bad.append("la table « skin » n'existe plus (renommée ?)")
    if odd:
        bad.append("%d lignes de forme inconnue, par exemple : %s" % (len(odd), odd[0]))
    npcs = {n for lst in skin.values() for n in lst}
    if len(skin) < MIN_ITEMS or len(npcs) < MIN_NPCS:
        bad.append("trop peu de données : %d cuirs (au moins %d), %d créatures (au moins %d)"
                   % (len(skin), MIN_ITEMS, len(npcs), MIN_NPCS))
    for it, name in KNOWN.items():
        if not skin.get(it):
            bad.append("%s (%d) n'a plus de créature" % (name, it))
    return bad


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--fetch" in sys.argv:
        folder = fetch(args[0] if args else latest_tag())
    else:
        folder = newest()
    if not folder:
        raise SystemExit("pas de forever-db : lancer avec --fetch")
    tag = os.path.basename(folder)
    skin, odd, found = read_skin(folder)
    pools, npools, lost, pbad = read_pools(folder)
    factions, fbad = read_factions(folder)
    bad = check(skin, odd, found) + pbad + fbad
    if bad:
        print("forever-db %s : la forme de ses tables a changé, rien n'est écrit." % tag)
        for b in bad:
            print("  - " + b)
        raise SystemExit(2)
    npcs = sorted({n for lst in skin.values() for n in lst})

    before = None
    if os.path.exists(JSON_OUT):
        with open(JSON_OUT, encoding="utf-8") as f:
            old = json.load(f)
        before = (old.get("tag"), len(old.get("npcs", [])))

    out = [
        "-- Généré par tools/skins/build_skins.py : ne pas modifier à la main (commande /sync-donnees).",
        "-- Les bêtes à dépecer : qui donne quel cuir ou quelle peau (Plus/Goals/Gathering.lua, le calque",
        "-- Récolte et la minimap ; Plus/Goals/Crafts.lua, la liste de courses de l'objectif Métiers).",
        "-- Source : forever-db %s (https://github.com/foreverfraddons/forever-db, GPL v3), sa table « skin »," % tag,
        "-- tirée de Drop Tables (Forever Drop Tables contributors, https://github.com/valcheffnet/DropTables,",
        "-- CC BY-SA 4.0) et de relevés en jeu ; voir LICENSES/ForeverDB.txt. Les chances ne sont pas reprises.",
        "-- Le contenu du jeu appartient à Blizzard Entertainment.",
        "--   [cuir] = \"créature,créature,...\" (ns.QuestData.npcs : leur nom, leurs niveaux, leurs points)",
        "local _, root = ...",
        "local ns = root.Plus",
        "",
        "ns.SkinData = {",
    ]
    for it in sorted(skin):
        out.append("\t[%d] = \"%s\"," % (it, ",".join(map(str, skin[it]))))
    out.append("}")
    body = "\n".join(out) + "\n"
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(body)
    with open(JSON_OUT, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"tag": tag, "npcs": npcs}, f)
        f.write("\n")
    with open(POOLS_OUT, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"tag": tag, "pools": {str(k): pools[k] for k in sorted(pools)}}, f, separators=(",", ":"))
        f.write("\n")
    with open(FACTIONS_OUT, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"tag": tag, "factions": {str(k): factions[k] for k in sorted(factions)}}, f, separators=(",", ":"))
        f.write("\n")
    print("forever-db %s" % tag + (" (avant : %s, %d créatures)" % before if before else ""))
    print(OUT)
    print("  %d cuirs et peaux, %d créatures, %.0f Ko" % (len(skin), len(npcs), len(body.encode("utf-8")) / 1024))
    print(JSON_OUT)
    print(POOLS_OUT)
    print("  %d sortes de bancs, %d points (%d hors des cartes connues)" % (len(pools), npools, lost))
    print(FACTIONS_OUT)
    print("  la faction de %d PNJ" % len(factions))


if __name__ == "__main__":
    main()
