"""La base des quêtes (MyMapIsRich/Plus/Data/Quests.lua), pour les marqueurs de quêtes
sur la carte (Plus/Quests/, Plus/Layers/QuestMarks.lua).

Le jeu ne dit pas où sont les monstres et les objets d'une quête, et aucune API
officielle non plus. Ils viennent de la base Forever de QuestieDB
(https://github.com/Questie/QuestieDB : ses données sont sous GPLv3, voir son
LICENSE.md ; relevées en jeu par la communauté de Questie avec QuestieTrace, et
revues pour WoW Forever). Les joueurs n'ont rien à installer : la base est
copiée dans l'addon à chaque mise à jour (commande /sync-donnees de Claude Code, tools/sync_donnees.py).

Ce qui est gardé :
  - les quêtes : niveaux, races et classes, qui les donne et qui les reprend,
    leurs objectifs (monstres, objets du monde, objets à trouver, lieux à
    explorer), leurs prérequis, l'XP qu'elles rapportent sur Forever (QuestieDB,
    support/Forever/QuestXP : mesurée en jeu par QuestieTrace, sinon celle du jeu) ;
  - les PNJ et objets du monde qui servent à une quête, avec leurs apparitions
    (carte du jeu, x, y en % : les coordonnées de Forever), fusionnées quand
    elles sont proches ; une apparition en donjon garde le numéro du donjon
    (le jeu la pose à son entrée) ;
  - leurs noms dans les 9 autres langues du client (pas l'italien : QuestieDB
    ne l'a pas) ;
  - pour chaque objet de quête : qui le lâche, où il se ramasse, qui le vend
    (sans les chances de butin : celles de QuestieDB viennent de Wowhead) ;
  - les citadins (aubergistes, marchands, maîtres, banquiers, esprits soigneurs...,
    avec leur sous-titre traduit), les monstres rares et les boîtes aux lettres :
    le calque Citadins (Plus/Layers/Townsfolk.lua) et « Le plus proche ».
Et, depuis la 2.1.0, l'équipement (MyMapIsRich_Gear/Data/Gear.lua depuis la 3.0.0, l'objectif
Équipement : Plus/Goals/Gear.lua) : les armes et armures qui ont une source
(lâchées par un PNJ, ramassées sur un objet du monde, vendues, données par une
quête), avec leur niveau requis, leur niveau d'objet, leur classe et sous-classe ;
leurs PNJ et objets du monde sont gardés dans la base des quêtes. L'emplacement
et les caractéristiques viennent du jeu (GetItemInfoInstant, GetItemStats).
Depuis la 2.5.0, le butin des boss des donjons (MyMapIsRich/Plus/Data/Loot.lua, l'onglet
Butin de la carte d'un donjon) : write_loot, avec loot_bosses.json.
Depuis la 2.8.0, les bêtes à dépecer (la liste de tools/skins/skins.json, écrite par
tools/skins/build_skins.py : à lancer avant) et les bancs de poissons (FISH_POOLS) sont
gardés avec leurs points : le calque Récolte (Plus/Goals/Gathering.lua). Les points d'un
banc que forever-db connaît viennent de tools/skins/pools.json, écrit par le même outil.
Depuis la 3.2.0, la faction d'un PNJ que QuestieDB ne donne pas vient de forever-db
(tools/skins/factions.json, du même outil) ; sans elle, un donneur est amical aux deux.
S'y ajoute la liste des quêtes que Questie ne propose jamais sur Forever (sa liste
noire et ses fêtes), et les étiquettes qu'il corrige (élite, donjon, raid : là où le
jeu se trompe), lues comme des données : questie_hidden.py.
Les corrections à nous sont dans forever_fixes.json (une entrée de l'outil,
éditée à la main) et s'appliquent à chaque génération.

    py tools/quests/build_quests.py [--fetch] [dossier QuestieDB]
      --fetch   télécharge la dernière version Forever de QuestieDB et la liste noire de
                Questie (GitHub) dans tools/quests/source/ ; sans, les plus récentes qui s'y trouvent
"""

import base64
import io
import json
import os
import re
import sys
import urllib.request
import zipfile
import zlib
from collections import defaultdict

import questie_hidden
from questiedb import QuestieDB, at, lua_list

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SOURCE = os.path.join(HERE, "source")
OUT = os.path.join(ROOT, "MyMapIsRich", "Plus", "Data", "Quests.lua")
RELEASES = "https://api.github.com/repos/Questie/QuestieDB/releases/latest"

LOCALES = ("deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW")
# (1.7.1) L'ordre des champs d'une quête dans le fichier : les plus souvent remplis
# d'abord, pour que les champs vides de la fin ne soient pas écrits (une ligne en Lua
# coûte 16 octets par case jusqu'à la dernière remplie : 15 cases en moyenne au lieu
# de 29). Les numéros sont ceux de l'en-tête du fichier ; Plus/Quests/Db.lua le lit
# dans « order », tools/guide/build_guide.py l'importe d'ici.
QUEST_ORDER = (1, 3, 2, 7, 9, 8, 30, 5, 11, 23, 24, 29, 6, 28, 10, 17, 13, 16, 15, 14, 25, 18, 12, 20, 4,
               19, 27, 21, 26, 31, 22)


# (2.8.0) Les bancs de poissons, par leur nom anglais : gardés avec leurs points (le calque Récolte)
FISH_POOLS = {
    "School of Fish", "School of Tastyfish", "School of Deviate Fish", "Sagefish School", "Greater Sagefish School",
    "Oily Blackmouth School", "Firefin Snapper School", "Stonescale Eel Swarm", "Floating Wreckage",
    "Floating Debris", "Oil Spill", "Patch of Elemental Water", "Shipwreck Debris",
}

ZERO_IS_EMPTY = (4, 5, 6)    # niveau maxi, races, classes : 0 veut dire « aucun » (Db.lua lit « ou 0 »)


def quest_row(rec):
    """Une quête dans l'ordre du fichier (QUEST_ORDER) ; un 0 qui veut dire « aucun » n'est pas écrit"""
    row = []
    for i in QUEST_ORDER:
        v = rec[i - 1] if i <= len(rec) else None
        if i in ZERO_IS_EMPTY and v == 0:
            v = None
        row.append(v)
    return row


def maps_string(maps):
    """Les points d'un PNJ ou d'un objet : « carte=points;carte=points » (1.7.1 : une chaîne
    au lieu d'une table par PNJ), ou None"""
    if not maps:
        return None
    return ";".join("%d=%s" % (k, maps[k]) for k in sorted(maps))
MERGE = (0.3, 1.0, 2.0, 4.0)    # % de la carte : la fusion des points proches, plus large pour un PNJ très présent
MANY = (60, 120, 200)           # au-delà, on passe au rayon suivant
# les catégories de quêtes des fêtes du jeu (zoneOrSort < 0) : jamais proposées
HOLIDAYS = {-22, -364, -366, -369, -370, -374, -375, -376, -1001, -1002, -1003, -1004, -1005,
            -1006, -1007, -1008}
RACES = 0xFFFF                  # les races du jeu d'origine (bits 2^(raceID - 1))
# (le joueur, 28 décembre 2026) Les deux races Skyborne de Forever (raceID 95 et 96) sont les bits 32
# et 33 de QuestieDB (SKYBORNE_ALLIANCE, SKYBORNE_HORDE : src/corrections/enum/expansions.lua), trop
# haut pour la bibliothèque bit du jeu (32 bits) : ils passent aux bits 16 et 17. Sans eux, une quête
# des seuls Skyborne (Welcome to Azeroth, Journey to Sentinel Hill...) était proposée à toutes les races.
SKYBORNE = 0x300000000


def races(mask):
    """Les races d'une quête, en 32 bits : celles du jeu d'origine, les Skyborne aux bits 16 et 17"""
    return (mask & RACES) | ((mask & SKYBORNE) >> 16)


# ---------------------------------------------------------------------------
# La source : une version de QuestieDB Forever
# ---------------------------------------------------------------------------
def fetch():
    """La dernière version Forever, extraite dans source/QuestieDB-<version>/."""
    req = urllib.request.Request(RELEASES, headers={"User-Agent": "build-quests", "Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(req) as r:
        rel = json.load(r)
    asset = next((a for a in rel.get("assets", []) if re.search(r"Forever\.zip$", a["name"])), None)
    if not asset:
        raise SystemExit("pas d'archive Forever dans la version %s de QuestieDB" % rel.get("tag_name"))
    dest = os.path.join(SOURCE, "QuestieDB-%s" % rel["tag_name"].lstrip("v"))
    # (l'XP des quêtes est lue depuis la 1.5.0 : une source plus ancienne, sans elle, est reprise)
    if os.path.exists(os.path.join(dest, "QuestieDB", "QuestieDB_Forever.toc")) and \
            os.path.exists(os.path.join(dest, "QuestieDB", "support", "Forever", "QuestXP", "xpDB-classic.lua")):
        print("déjà là : %s" % dest)
        return os.path.join(dest, "QuestieDB")
    print("téléchargement de %s (%.1f Mo)" % (asset["name"], asset["size"] / 1e6))
    req = urllib.request.Request(asset["browser_download_url"], headers={"User-Agent": "build-quests"})
    with urllib.request.urlopen(req) as r:
        data = r.read()
    os.makedirs(dest, exist_ok=True)
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        for name in z.namelist():
            # (seulement ce que l'outil lit : le .toc, les zones, les factions, l'XP des quêtes, les
            # constantes, la licence)
            if re.search(r"(QuestieDB_Forever\.toc|support/Forever/(Zones|FactionTemplates|QuestXP)/[^/]*\.lua"
                         r"|src/corrections/enum/zones\.lua|QuestieDB/LICENSE\.md|QuestieDB/gpl-3\.0\.md)$", name):
                z.extract(name, dest)
    return os.path.join(dest, "QuestieDB")


def newest():
    best = None
    if os.path.isdir(SOURCE):
        for d in os.listdir(SOURCE):
            m = re.match(r"QuestieDB-(\d+)\.(\d+)\.(\d+)", d)
            if m and os.path.exists(os.path.join(SOURCE, d, "QuestieDB", "QuestieDB_Forever.toc")):
                key = tuple(int(x) for x in m.groups())
                if not best or key > best[0]:
                    best = (key, os.path.join(SOURCE, d, "QuestieDB"))
    return best and best[1]


# ---------------------------------------------------------------------------
# Les points
# ---------------------------------------------------------------------------
def merge(points, radius):
    kept, cells = [], {}
    for x, y in points:
        cx, cy = int(x // radius), int(y // radius)
        near = any((kx - x) ** 2 + (ky - y) ** 2 < radius * radius
                   for i in (cx - 1, cx, cx + 1) for j in (cy - 1, cy, cy + 1)
                   for kx, ky in cells.get((i, j), ()))
        if not near:
            kept.append((x, y))
            cells.setdefault((cx, cy), []).append((x, y))
    return kept


def thin(points):
    pts = merge(points, MERGE[0])
    for i, limit in enumerate(MANY):
        if len(pts) <= limit:
            break
        pts = merge(pts, MERGE[i + 1])
    return pts


# six bits par caractère (A-Za-z0-9+/), trois caractères par valeur : x ou y (en %) * 100 + 32768
B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"


def encode(points):
    out = []
    for x, y in points:
        for v in (int(round(x * 100)) + 32768, int(round(y * 100)) + 32768):
            v = max(0, min(v, 262143))
            out.append(B64[v >> 12] + B64[(v >> 6) & 63] + B64[v & 63])
    return "".join(out)


def as_map(v):
    """Une table Lua { [clé] = ... } décodée : une liste si ses clés sont 1, 2, ..."""
    if isinstance(v, dict):
        return v
    if isinstance(v, list):
        return {i + 1: x for i, x in enumerate(v) if x is not None}
    return {}


def points(v):
    return [(at(p, 1), at(p, 2)) for p in lua_list(v)
            if isinstance(at(p, 1), (int, float)) and isinstance(at(p, 2), (int, float))]


# ---------------------------------------------------------------------------
# L'écriture en Lua
# ---------------------------------------------------------------------------
def lstr(s):
    s = s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\r", "")
    return '"' + s + '"'


def lua(v):
    if v is None or v is False:
        return "false"
    if v is True:
        return "true"
    if isinstance(v, str):
        return lstr(v)
    if isinstance(v, float):
        r = round(v, 2)
        return str(int(r)) if r == int(r) else repr(r)
    if isinstance(v, int):
        return str(v)
    if isinstance(v, dict):
        return "{" + ",".join("[%d]=%s" % (k, lua(v[k])) for k in sorted(v)) + "}"
    if isinstance(v, (list, tuple)):
        items = list(v)
        while items and (items[-1] is None or items[-1] is False):
            items.pop()
        return "{" + ",".join(lua(x) for x in items) + "}"
    raise TypeError(v)


def quest_xp(folder):
    """L'XP de chaque quête sur Forever : { quête: (niveau, xp) }. QuestieDB en a deux fichiers :
    xpDB-classic.lua (tirée des fichiers du jeu) et xpDB-traces.lua (mesurée en jeu sur Forever par
    QuestieTrace), qui passe devant, comme dans l'ordre de chargement de QuestieDB. L'XP est celle
    d'une quête faite à son niveau ; la baisse quand on la fait plus haut se calcule en jeu."""
    xp = {}
    base = os.path.join(folder, "support", "Forever", "QuestXP")
    pattern = re.compile(r"\[(\d+)\]\s*=\s*\{\s*(\d+)\s*,\s*(\d+)\s*\}")
    for name in ("xpDB-classic.lua", "xpDB-traces.lua"):
        path = os.path.join(base, name)
        if not os.path.exists(path):
            continue
        with open(path, "r", encoding="utf-8") as f:
            for m in pattern.finditer(f.read()):
                xp[int(m.group(1))] = (int(m.group(2)), int(m.group(3)))
    return xp


def ids(v):
    return [x for x in lua_list(v) if isinstance(x, int) and x > 0]


def signed(v):
    """Des ids gardant leur signe (preQuestGroup : < 0, à avoir fait sans regarder ses exclusives)."""
    return [x for x in lua_list(v) if isinstance(x, int) and x != 0]


# (depuis la 3.0.0, dans le module Équipement)
GEAR_OUT = os.path.join(ROOT, "MyMapIsRich_Gear", "Data", "Gear.lua")


def write_gear(db, gear, npcs, objects, quests):
    """MyMapIsRich_Gear/Data/Gear.lua : une chaîne par objet, lue à la demande (Plus/Goals/Gear.lua)."""
    def num(v):
        return v if isinstance(v, int) else 0
    out = [
        "-- Généré par tools/quests/build_quests.py : ne pas modifier à la main (commande /sync-donnees).",
        "-- L'équipement : les armes et armures qui ont une source (Plus/Goals/Gear.lua, l'objectif Équipement).",
        "-- Source : la base Forever de QuestieDB %s (https://github.com/Questie/QuestieDB, commit %s)," % (db.version, db.commit[:8]),
        "-- données sous GPLv3 (voir LICENSES/QuestieDB.txt) ; le contenu du jeu appartient à Blizzard Entertainment.",
        "--   [objet] = \"niveau requis,niveau d'objet,classe,sous-classe;lâché par;objets du monde;marchands;quêtes\"",
        "--   lâché par : des PNJ (ns.QuestData.npcs), ou « * » : un butin du monde (plus de 12 PNJ) ;",
        "--   objets du monde : où il se ramasse (ns.QuestData.objects) ; quêtes : celles qui le donnent en récompense.",
        "--   L'emplacement, la qualité et les caractéristiques viennent du jeu (GetItemInfoInstant, GetItemStats).",
        "local _, root = ...",
        "local ns = root.Plus",
        "",
        "ns.GearData = {",
    ]
    n = 0
    for it in sorted(gear):
        req, ilvl, cls, sub, drops, objs, vendors, rewards, world = gear[it]
        drops = [d for d in drops if d in npcs]
        objs = [o for o in objs if o in objects]
        vendors = [v for v in vendors if v in npcs]
        rewards = [q for q in rewards if q in quests]
        if not (drops or objs or vendors or rewards or world):
            continue
        n += 1
        out.append("\t[%d] = \"%d,%d,%d,%d;%s;%s;%s;%s\"," % (
            it, num(req), num(ilvl), num(cls), num(sub), "*" if world else ",".join(map(str, drops)),
            ",".join(map(str, objs)), ",".join(map(str, vendors)), ",".join(map(str, rewards))))
    out.append("}")
    body = "\n".join(out) + "\n"
    with open(GEAR_OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(body)
    print(GEAR_OUT)
    print("  %d armes et armures, %.0f Ko" % (n, len(body.encode("utf-8")) / 1024))


LOOT_OUT = os.path.join(ROOT, "MyMapIsRich", "Plus", "Data", "Loot.lua")
PLACES = os.path.join(ROOT, "MyMapIsRich", "Data", "Map", "Places.lua")
LOOT_DROPS = 12               # lâché par plus de PNJ : un butin du monde, pas celui du boss


def write_loot(db, area_inst):
    """Plus/Data/Loot.lua (2.5.0) : ce que lâche chaque boss des donjons (l'onglet Butin de la carte
    d'un donjon, Plus/Layers/DungeonView.lua). Les boss sont ceux de Data/Map/Places.lua (bosses,
    dans l'ordre du jeu) ; un boss est le PNJ de QuestieDB qui porte son nom (celui qui apparaît
    dans l'instance, sinon celui qui lâche le plus), ou les PNJ de sa rencontre (loot_bosses.json).
    Tous les objets qu'il lâche, de toute sorte, sauf le butin du monde."""
    with open(PLACES, "r", encoding="utf-8") as f:
        text = f.read()
    block = text[text.index("\tbosses = {"):]
    block = block[:block.index("\n\t},")]
    bosses = {}
    for m in re.finditer(r"\[(\d+)\] = \{(.*)\},", block):
        bosses[int(m.group(1))] = [re.sub(r"\\(.)", r"\1", s) for s in re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(2))]
    with open(os.path.join(HERE, "loot_bosses.json"), "r", encoding="utf-8") as f:
        fix = json.load(f)
    names = {int(k): v for k, v in fix.get("names", {}).items()}
    none = {int(k): set(v) for k, v in fix.get("none", {}).items()}

    by_name = defaultdict(list)
    for e in db.ids("Npc"):
        r = db.row("Npc", e)
        if r and r.get(1):
            by_name[r.get(1)].append(e)
    drops = defaultdict(list)
    for it in db.ids("Item"):
        r = db.row("Item", it)
        if not r:
            continue
        who = ids(r.get(2))
        if len(who) > LOOT_DROPS:
            continue
        for n in who:
            drops[n].append((0 if r.get(12) in (2, 4) else 1, it))

    def inside(e, inst):
        r = db.row("Npc", e)
        return any(area_inst.get(area) == inst for area in as_map(r.get(7) if r else None))

    def npc(name, inst):
        cands = by_name.get(name, [])
        here = [c for c in cands if inside(c, inst)]
        cands = sorted(here or cands, key=lambda c: (-len(drops.get(c, [])), c))
        return cands[:1]

    out = [
        "-- Généré par tools/quests/build_quests.py : ne pas modifier à la main (commande /sync-donnees).",
        "-- Le butin des boss des donjons (Plus/Layers/DungeonView.lua, l'onglet Butin de la carte d'un donjon).",
        "-- Source : la base Forever de QuestieDB %s (https://github.com/Questie/QuestieDB, commit %s)," % (db.version, db.commit[:8]),
        "-- données sous GPLv3 (voir LICENSES/QuestieDB.txt) ; le contenu du jeu appartient à Blizzard Entertainment.",
        "--   [mapID de l'instance] = { [nom anglais du boss, celui de Data/Map/Places.lua] = \"objet,objet,...\" }",
        "--   tout ce qu'il lâche (l'équipement d'abord), sauf le butin du monde (plus de %d PNJ) ;" % LOOT_DROPS,
        "--   un boss absent : QuestieDB ne connaît pas encore son butin sur Forever (les raids pas encore ouverts).",
        "--   Les chances de butin ne sont pas connues ; le nom et la qualité viennent du jeu (GetItemInfo).",
        "local _, root = ...",
        "local ns = root.Plus",
        "",
        "ns.LootData = {",
    ]
    lost, empty, n_boss, n_items = [], 0, 0, 0
    for inst in sorted(bosses):
        rows = []
        for boss in bosses[inst]:
            if boss in none.get(inst, ()):
                continue
            who = names.get(inst, {}).get(boss)
            if who is None:
                who = [boss]
            found = [e for name in who for e in npc(name, inst)]
            if who and not found:
                lost.append("%d %s" % (inst, boss))
                continue
            items = sorted(set(x for e in found for x in drops.get(e, [])))
            if not items:
                empty += 1
                continue
            n_boss += 1
            n_items += len(items)
            rows.append("\t\t[%s] = \"%s\"," % (lstr(boss), ",".join(str(it) for _, it in items)))
        if rows:
            out.append("\t[%d] = {" % inst)
            out.extend(rows)
            out.append("\t},")
    out.append("}")
    body = "\n".join(out) + "\n"
    with open(LOOT_OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(body)
    print(LOOT_OUT)
    print("  %d boss, %d objets, %d boss sans butin connu, %.0f Ko"
          % (n_boss, n_items, empty, len(body.encode("utf-8")) / 1024))
    for x in lost:
        print("  boss non trouvé (loot_bosses.json) : %s" % x)


# (depuis la 3.0.0, dans le module Métiers)
CRAFTS_OUT = os.path.join(ROOT, "MyMapIsRich_Crafts", "Data", "Crafts.lua")


def write_crafts(db, crafts, npcs, objects):
    """MyMapIsRich_Crafts/Data/Crafts.lua : où trouver chaque composant des métiers (Plus/Goals/Crafts.lua)."""
    out = [
        "-- Généré par tools/quests/build_quests.py : ne pas modifier à la main (commande /sync-donnees).",
        "-- Les composants des métiers : où les trouver (Plus/Goals/Crafts.lua, l'objectif Métiers).",
        "-- Source : la base Forever de QuestieDB %s (https://github.com/Questie/QuestieDB, commit %s)," % (db.version, db.commit[:8]),
        "-- données sous GPLv3 (voir LICENSES/QuestieDB.txt) ; le contenu du jeu appartient à Blizzard Entertainment.",
        "--   [objet] = \"lâché par;objets du monde;marchands\"",
        "--   lâché par : des PNJ (ns.QuestData.npcs), ou « *n » : un butin du monde (n PNJ le lâchent) ;",
        "--   objets du monde : où il se ramasse, filons et plantes compris (ns.QuestData.objects, leurs points).",
        "--   Les recettes elles-mêmes viennent du jeu, à l'ouverture d'un métier (C_TradeSkillUI).",
        "local _, root = ...",
        "local ns = root.Plus",
        "",
        "ns.CraftData = {",
    ]
    n = 0
    for it in sorted(crafts):
        drops, objs, vendors, world = crafts[it]
        drops = [d for d in drops if d in npcs]
        objs = [o for o in objs if o in objects]
        vendors = [v for v in vendors if v in npcs]
        if not (drops or objs or vendors or world):
            continue
        n += 1
        out.append("\t[%d] = \"%s;%s;%s\"," % (it, ("*%d" % world) if world else ",".join(map(str, drops)),
                                              ",".join(map(str, objs)), ",".join(map(str, vendors))))
    out.append("}")
    body = "\n".join(out) + "\n"
    with open(CRAFTS_OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(body)
    print(CRAFTS_OUT)
    print("  %d composants, %.0f Ko" % (n, len(body.encode("utf-8")) / 1024))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    folder = args[0] if args else (fetch() if "--fetch" in sys.argv else newest())
    if not folder:
        raise SystemExit("pas de QuestieDB : lancer avec --fetch, ou donner son dossier")
    db = QuestieDB(folder)
    print("QuestieDB %s (%s)" % (db.version, db.commit[:8]))
    with open(os.path.join(HERE, "forever_fixes.json"), "r", encoding="utf-8") as f:
        fixes = json.load(f)
    hidden = set(fixes.get("hideQuests", []))
    # (les donjons de Forever que QuestieDB ne relie pas encore à leur zone : forever_fixes.json)
    for inst, area in fixes.get("instances", {}).items():
        if int(inst) not in db.instance_to_area:
            db.instance_to_area[int(inst)] = int(area)
    for alt, area in fixes.get("dungeonAreas", {}).items():
        db.dungeon_alt_areas.setdefault(int(alt), int(area))
    area_inst = {a: i for i, a in db.instance_to_area.items()}
    # (une autre zone d'un donjon : la même instance)
    dungeon_areas = {alt: base for alt, base in db.dungeon_alt_areas.items()
                     if base in area_inst and alt not in area_inst}
    for alt, base in dungeon_areas.items():
        area_inst[alt] = area_inst[base]
    # la liste noire et les fêtes de Questie (lues comme des données : questie_hidden.py)
    qfolder = questie_hidden.fetch(SOURCE) if "--fetch" in sys.argv else questie_hidden.newest(SOURCE)
    if not qfolder:
        raise SystemExit("pas de liste noire de Questie : lancer avec --fetch")
    blacklist, skipped = questie_hidden.questie_hidden(qfolder)
    print("liste noire de Questie (%s) : %d quêtes, %d valeurs illisibles"
          % (os.path.basename(qfolder), len(blacklist), skipped))
    # (les étiquettes que Questie corrige : élite, donjon, raid... ; ailleurs, le jeu le dit)
    tags, skipped = questie_hidden.questie_tags(qfolder)
    if not tags:
        raise SystemExit("pas d'étiquettes de Questie (%s) : lancer avec --fetch" % questie_hidden.TAGS)
    print("étiquettes de Questie : %d quêtes (%d élites), %d valeurs illisibles"
          % (len(tags), sum(1 for t in tags.values() if t == 1), skipped))

    def react_object(fid):
        eg = db.faction_enemy.get(fid) if fid else None
        if eg is None:
            return 3
        if eg & 1:
            return 0
        return (0 if eg & 2 else 1) | (0 if eg & 4 else 2)

    # --- les quêtes
    quests, need_npc, need_obj, need_item = {}, set(), set(), set()

    def refs(v):
        """{ PNJ, objets } -> [ PNJ (> 0), objets (< 0) ]"""
        return ids(at(v, 1)) + [-o for o in ids(at(v, 2))]

    for qid in db.ids("Quest"):
        if qid in hidden:
            continue
        r = db.row("Quest", qid)
        if not r or not r.get(1):
            continue
        starts, ends = refs(r.get(2)), refs(r.get(3))
        obj = r.get(10)
        goals = []
        for c in lua_list(at(obj, 1)):          # les monstres : { id, texte?, icône }
            if isinstance(at(c, 1), int):
                goals.append([at(c, 1)])
        for kc in lua_list(at(obj, 5)):         # le crédit : { { ids }, id principal, texte? }
            root = at(kc, 2)
            if isinstance(root, int):
                goals.append([root] + [i for i in ids(at(kc, 1)) if i != root])
        for o in lua_list(at(obj, 2)):          # les objets du monde
            if isinstance(at(o, 1), int):
                goals.append([-at(o, 1)])
        items = [at(i, 1) for i in lua_list(at(obj, 3)) if isinstance(at(i, 1), int)]
        trigger = {}
        for area, pts in as_map(at(r.get(9), 2)).items():
            ui = db.area_to_uimap.get(area)
            pts = [p for p in points(pts) if p[0] >= 0]
            if ui and pts:
                trigger.setdefault(ui, []).extend(pts)
        skill = at(r.get(18), 1)
        sort = r.get(17) or 0
        # (une quête que Questie ne propose jamais sur Forever : sa liste noire, ses fêtes)
        never = sort in HOLIDAYS or qid in blacklist
        quests[qid] = {
            "rec": [r[1], r.get(5) or 0, r.get(4) or 0, r.get(32) or 0, races(r.get(6) or 0), r.get(7) or 0, sort,
                    starts or None, ends or None, goals or None, items or None, signed(r.get(12)) or None,
                    ids(r.get(16)) or None, r.get(27) or None, skill or None, lua_list(r.get(19)) or None,
                    never or None, None, r.get(25) or None, r.get(30) or None, r.get(33) or None, r.get(34) or None,
                    ids(r.get(13)) or None, r.get(22) or None, ids(r.get(28)) or None, r.get(36) or None,
                    lua_list(r.get(20)) or None, bool((r.get(24) or 0) & 1) or None, tags.get(qid)],
            "trigger": trigger,
        }
        for ref in starts + ends + [g for goal in goals for g in goal]:
            (need_npc if ref > 0 else need_obj).add(abs(ref))
        need_item.update(items)
    # (les quêtes de Forever que QuestieDB n'a pas encore : apprises en jeu, /mmir quetes export ;
    # races et classes : des masques, 0 pour tous ; la faction vient de la réaction du donneur)
    for qid, a in fixes.get("addQuests", {}).items():
        qid = int(qid)
        if qid in quests or qid in hidden:
            continue
        starts, ends = [int(x) for x in a.get("starts", [])], [int(x) for x in a.get("ends", [])]
        rec = [None] * 29
        rec[0], rec[1], rec[2] = a.get("title") or "?", a.get("level") or 0, a.get("minLevel") or 0
        rec[3], rec[4], rec[5], rec[6] = 0, a.get("races") or 0, a.get("classes") or 0, 0
        rec[7], rec[8] = starts or None, ends or None
        rec[28] = tags.get(qid)
        quests[qid] = {"rec": rec, "trigger": {}}
        for ref in starts + ends:
            (need_npc if ref > 0 else need_obj).add(abs(ref))
    # (nos corrections, après : elles valent aussi pour les quêtes ajoutées)
    # (l'XP de Forever : 30 l'XP à son niveau, 31 ce niveau s'il n'est pas celui de la quête ; le guide
    # de montée et les info-bulles)
    xp = quest_xp(folder)
    for qid, q in quests.items():
        got = xp.get(qid)
        rec = q["rec"]
        while len(rec) < 31:
            rec.append(None)
        if got and got[1] > 0:
            rec[29] = got[1]
            rec[30] = got[0] if got[0] != rec[1] else None
    print("XP des quêtes : %d quêtes sur %d" % (sum(1 for q in quests.values() if q["rec"][29]), len(quests)))
    for qid, over in fixes.get("quests", {}).items():
        if int(qid) in quests:
            for k, v in over.items():
                quests[int(qid)]["rec"][int(k) - 1] = v

    # --- les objets de quête : qui les lâche, où ils se ramassent, qui les vend

    items = {}
    for it in sorted(need_item):
        r = db.row("Item", it)
        if not r:
            continue
        drops = ids(r.get(2)) + [-o for o in ids(r.get(3))]
        vendors = ids(r.get(14))
        if drops or vendors:
            items[it] = [drops or None, vendors or None]
            need_npc.update(d for d in drops + vendors if d > 0)
            need_obj.update(-d for d in drops if d < 0)

    # --- l'équipement (2.1.0) : les armes (classe 2) et armures (classe 4) qui ont une source.
    # Lâchée par plus de GEAR_DROPS PNJ : un butin du monde, sans ses PNJ
    GEAR_DROPS = 12
    gear = {}
    for it in db.ids("Item"):
        r = db.row("Item", it)
        if not r or r.get(12) not in (2, 4):
            continue
        drops, objs, vendors, rewards = ids(r.get(2)), ids(r.get(3)), ids(r.get(14)), ids(r.get(6))
        if not (drops or objs or vendors or rewards):
            continue
        world = len(drops) > GEAR_DROPS
        if world:
            drops = []
        gear[it] = [r.get(10) or 0, r.get(9) or 0, r.get(12), r.get(13) or 0, drops, objs, vendors, rewards, world]
        need_npc.update(drops)
        need_npc.update(vendors)
        need_obj.update(objs)

    # --- les composants des métiers (2.2.0) : les articles de commerce (classe 7) et les
    # réactifs (classe 5) qui ont une source ; leurs PNJ, marchands et objets du monde (filons,
    # plantes) sont gardés. Lâché par plus de GEAR_DROPS PNJ : un butin du monde, avec leur nombre.
    # Depuis la 2.3.2, aussi les objets cités par les recettes (tools/crafts/items.json, écrit
    # par tools/crafts/build_recipes.py : les composants d'autres classes, les outils, les
    # objets de recette et les livres de rang) et leurs maîtres
    crafts = {}
    cited, trainers = set(), set()
    items_json = os.path.join(ROOT, "tools", "crafts", "items.json")
    if os.path.exists(items_json):
        with open(items_json, encoding="utf-8") as f:
            listed = json.load(f)
        cited, trainers = set(listed.get("items", [])), set(listed.get("npcs", []))
        need_npc.update(t for t in trainers if db.row("Npc", t))
    for it in db.ids("Item"):
        r = db.row("Item", it)
        if not r or (r.get(12) not in (5, 7) and it not in cited):
            continue
        drops, objs, vendors = ids(r.get(2)), ids(r.get(3)), ids(r.get(14))
        if not (drops or objs or vendors):
            continue
        world = len(drops) if len(drops) > GEAR_DROPS else 0
        if world:
            drops = []
        crafts[it] = [drops, objs, vendors, world]
        need_npc.update(drops)
        need_npc.update(vendors)
        need_obj.update(objs)

    # --- les PNJ de service (« Le plus proche » dans les lieux de l'addon, le calque Citadins) :
    # leurs fonctions d'après les drapeaux de Questie (ceux de Vanilla), la classe d'un maître de
    # classe, leur sous-titre ; et les monstres rares (rang 2 élite rare, 4 rare)
    SERVICE = [(128, 1), (16384, 2), (256, 4), (8192, 16), (4096, 32), (4, 64), (32, 256)]
    # (aubergiste, réparation, banquier, écuries, enchères, marchand, esprit soigneur ; 16 maître : ci-dessous)
    CLASSES = {"Druid": "DRUID", "Hunter": "HUNTER", "Mage": "MAGE", "Paladin": "PALADIN", "Priest": "PRIEST",
               "Rogue": "ROGUE", "Shaman": "SHAMAN", "Warlock": "WARLOCK", "Warrior": "WARRIOR"}
    services, rares = {}, set()
    for e in db.ids("Npc"):
        r = db.row("Npc", e)
        if not r:
            continue
        if r.get(6) in (2, 4):
            rares.add(e)
            need_npc.add(e)
        f = r.get(15) or 0
        if not isinstance(f, int):
            continue
        mask, cls = 0, None
        for qf, ours in SERVICE:
            if f & qf:
                mask |= ours
        sub = r.get(14) if isinstance(r.get(14), str) else ""
        if f & 16:
            if sub.endswith(" Trainer") and sub[:-8] in CLASSES:
                mask |= 8
                cls = CLASSES[sub[:-8]]
            else:
                mask |= 128             # (les autres maîtres : métiers, armes, familiers...)
        if mask:
            services[e] = [mask, cls, sub or None]
            need_npc.add(e)

    # --- les boîtes aux lettres : des objets du monde (« Mailbox »)
    mailboxes = set()
    for e in db.ids("Object"):
        r = db.row("Object", e)
        if r and r.get(1) == "Mailbox":
            mailboxes.add(e)
            need_obj.add(e)

    # --- la récolte (2.8.0) : les bêtes à dépecer, d'après tools/skins/skins.json (écrit par
    # tools/skins/build_skins.py, depuis forever-db), et les bancs de poissons (des objets du
    # monde, reconnus par leur nom anglais ; Plus/Goals/Gathering.lua a la même liste)
    skins_json = os.path.join(ROOT, "tools", "skins", "skins.json")
    if os.path.exists(skins_json):
        with open(skins_json, encoding="utf-8") as f:
            need_npc.update(n for n in json.load(f).get("npcs", []) if db.row("Npc", n))
    for e in db.ids("Object"):
        r = db.row("Object", e)
        if r and r.get(4) and r.get(1) in FISH_POOLS:
            need_obj.add(e)
    # (les bancs de forever-db, en % de carte : tools/skins/pools.json. Il en connaît dix fois plus
    # que QuestieDB, avec ceux de QuestieDB : ses points remplacent les leurs, sans doublon)
    pools_json = os.path.join(ROOT, "tools", "skins", "pools.json")
    pools = {}
    if os.path.exists(pools_json):
        with open(pools_json, encoding="utf-8") as f:
            for e, p in json.load(f).get("pools", {}).items():
                if p.get("name") in FISH_POOLS and p.get("spawns"):
                    pools[int(e)] = p
        need_obj.update(pools)

    # --- les apparitions
    lost = [0]

    def spawns(v):
        out, inst = defaultdict(list), set()
        for area, pts in as_map(v).items():
            pts = points(pts)
            if any(x < 0 for x, _ in pts):          # (-1, -1) : dans un donjon
                if area in area_inst:
                    inst.add(area_inst[area])
                pts = [p for p in pts if p[0] >= 0]
            ui = db.area_to_uimap.get(area)
            if pts and ui:
                out[ui].extend(pts)
            elif pts:
                lost[0] += len(pts)
        return out, inst

    def placed(key, eid, sp):
        fix = fixes.get(key, {}).get(str(eid))
        if fix:
            if fix.get("replace"):
                sp = defaultdict(list)
            for ui, pts in fix.get("spawns", {}).items():
                sp[int(ui)].extend(tuple(p) for p in pts)
        return {ui: encode(thin(p)) for ui, p in sp.items() if p}

    # (3.2.0) La faction d'un PNJ : celle de QuestieDB ; sans elle, celle de forever-db (sa table
    # « nfac », tools/skins/factions.json, écrit par tools/skins/build_skins.py) ; sans aucune des deux
    # ni faction du jeu (factionID), un PNJ qui donne ou rend une quête est amical aux deux, comme
    # Questie le fait (même cible d'une autre quête : c'est alors « va lui parler »). Beaucoup de
    # donneurs nouveaux de Forever (Mont Hyjal, Shen'dralas, les Rives Claires) n'en ont pas dans
    # QuestieDB : réputés hostiles, leurs quêtes n'étaient jamais proposées. Les monstres gardent 0
    # (Plan.MobLevel, Circuit.GoalKind du Guide)
    REACT = {"A": 1, "H": 2, "AH": 3}
    factions = {}
    factions_json = os.path.join(ROOT, "tools", "skins", "factions.json")
    if os.path.exists(factions_json):
        with open(factions_json, encoding="utf-8") as f:
            factions = {int(k): v for k, v in json.load(f).get("factions", {}).items()}
    givers = set()
    for q in quests.values():
        rec = q["rec"]
        givers.update(ref for ref in (rec[7] or []) + (rec[8] or []) if ref > 0)
    from_fdb, assumed = 0, 0

    npcs, objects, npoints = {}, {}, 0
    for e in sorted(need_npc):
        r = db.row("Npc", e)
        if not r:
            continue
        sp, inst = spawns(r.get(7))
        enc = placed("npcs", e, sp)
        npoints += sum(len(s) // 6 for s in enc.values())
        react = REACT.get(r.get(13) or "", 0)
        if not r.get(13):
            if factions.get(e):
                react = REACT[factions[e]]
                from_fdb += 1
            elif not r.get(12) and e in givers:
                react = 3
                assumed += 1
        npcs[e] = [r.get(1) or "", r.get(4) or 0, r.get(5) or 0, r.get(6) or 0, react, enc or None, sorted(inst) or None]
    # (les PNJ de Forever que QuestieDB n'a pas encore : appris en jeu, /mmir quetes export)
    for e, a in fixes.get("addNpcs", {}).items():
        e = int(e)
        if e in npcs:
            continue
        sp = defaultdict(list)
        for ui, pts in a.get("spawns", {}).items():
            sp[int(ui)].extend(tuple(p) for p in pts)
        enc = {ui: encode(thin(p)) for ui, p in sp.items() if p}
        npcs[e] = [a.get("name") or "", 0, 0, 0, a.get("react") or 0, enc or None, None]
    for e in sorted(need_obj):
        r = db.row("Object", e)
        if e in pools:
            sp, inst = defaultdict(list), set()
            for ui, pts in pools[e]["spawns"].items():
                sp[int(ui)].extend(tuple(p) for p in pts)
            enc = placed("objects", e, sp)
            npoints += sum(len(s) // 6 for s in enc.values())
            objects[e] = [(r and r.get(1)) or pools[e]["name"], react_object(r and r.get(6)), enc or None, None]
            continue
        if not r:
            continue
        sp, inst = spawns(r.get(4))
        enc = placed("objects", e, sp)
        npoints += sum(len(s) // 6 for s in enc.values())
        objects[e] = [r.get(1) or "", react_object(r.get(6)), enc or None, sorted(inst) or None]

    def anywhere(ref):
        rec = npcs.get(ref) if ref > 0 else objects.get(-ref)
        if not rec:
            return False
        return bool(rec[5] or rec[6]) if ref > 0 else bool(rec[2] or rec[3])

    for q in quests.values():
        rec = q["rec"]
        # (une quête dont aucun donneur n'apparaît nulle part ne se propose pas)
        if rec[7] and not any(anywhere(s) for s in rec[7]):
            rec[16] = True
        rec[17] = {ui: encode(thin(p)) for ui, p in q["trigger"].items()} or None

    # --- l'écriture
    lines = []
    w = lines.append
    w("-- Généré par tools/quests/build_quests.py : ne pas modifier à la main (commande /sync-donnees).")
    w("-- Les quêtes, leurs donneurs, leurs objectifs et où les trouver (Plus/Quests/, Layers/QuestMarks.lua).")
    w("-- Source : la base Forever de QuestieDB %s (https://github.com/Questie/QuestieDB, commit %s)," % (db.version, db.commit[:8]))
    w("-- données sous GPLv3 (voir LICENSES/QuestieDB.txt) ; les points des bancs de poissons viennent de")
    w("-- forever-db (GPL v3, d'après VMaNGOS et cMaNGOS classic-db : LICENSES/ForeverDB.txt). Le contenu du")
    w("-- jeu (noms, titres) appartient à Blizzard Entertainment.")
    w("--   order = les champs d'une quête, dans l'ordre où ses lignes les écrivent (les plus remplis d'abord)")
    w("--   quests[id] = { 1 titre anglais, 2 niveau, 3 niveau requis, 4 niveau maxi, 5 races, 6 classes,")
    w("--     7 zone (zoneOrSort), 8 donneurs, 9 preneurs, 10 cibles, 11 objets, 12 prérequis (toutes), 13 exclusives,")
    w("--     14 prépare la quête, 15 métier, 16 réputation mini { faction, valeur }, 17 à ne pas proposer (liste")
    w("--     noire et fêtes de Questie, ou aucun donneur dans le monde), 18 lieux à explorer, 19 quête à avoir en")
    w("--     cours, 20 sort à connaître (< 0 : à ne pas connaître), 21 quête qui la retire une fois faite,")
    w("--     22 quête à avoir prise ou faite, 23 prérequis (une parmi), 24 quête suivante, 25 quêtes qui y mènent,")
    w("--     26 quête qui la bloque tant qu'elle est en cours, 27 réputation maxi, 28 répétable,")
    w("--     29 étiquette corrigée par Questie (1 élite, 41 JcJ, 62 raid, 81 donjon... ; sans elle, le jeu la dit),")
    w("--     30 XP sur Forever (faite à son niveau), 31 ce niveau, s'il n'est pas celui de la quête }")

    w("--     donneurs, preneurs : PNJ (id > 0) et objets du monde (id < 0) ; cibles : { { id, id qui en donne")
    w("--     aussi le crédit, ... } } ; prérequis (toutes) : id < 0, à avoir faite sans regarder ses exclusives ;")
    w("--     lieux à explorer : { [carte] = points }.")
    w("--   npcs[id] = { nom, niveau mini, niveau maxi, rang, réaction, \"carte=points;carte=points\", { donjons } }")
    w("--   objects[id] = { nom, réaction, \"carte=points;...\", { donjons } }")
    w("--     réaction : 1 amical envers l'Alliance, 2 envers la Horde (3 les deux, 0 aucun) ; carte : son uiMapID ;")
    w("--     points : x, y en % de la carte, trois caractères chacun (A-Za-z0-9+/, six bits, le plus fort")
    w("--     d'abord), valeur * 100 + 32768 ; donjons : leur mapID d'instance.")
    w("--   items[id] = { { qui le lâche : PNJ > 0, objet < 0 }, { qui le vend } }")
    w("--   services[id] = { fonctions (1 aubergiste, 2 réparation, 4 banquier, 8 maître de classe, 16 maître des")
    w("--     écuries, 32 commissaire-priseur, 64 marchand, 128 autre maître : métier, armes..., 256 esprit")
    w("--     soigneur), classe du maître (WARRIOR...), sous-titre anglais } : les PNJ de service, dans npcs")
    w("--   rares = { id, ... } : les monstres rares (élite rare, rare), dans npcs")
    w("--   mailboxes = { id, ... } : les boîtes aux lettres, dans objects")
    w("--   instances[mapID d'instance] = sa zone (celle des quêtes du donjon : leur zoneOrSort)")
    w("--   dungeonAreas[zone] = la zone du donjon dont elle est une autre partie (ses quêtes y sont parfois)")
    w("--   names[langue] = les noms traduits (ceux qui diffèrent de l'anglais), une ligne chacun : « n<id>=nom »")
    w("--     pour un PNJ, « o<id>=nom » pour un objet, « s<id>=sous-titre » pour un PNJ de service ; en zlib")
    w("--     puis base64 (seule ta langue est décodée).")
    w("local _, root = ...")
    w("local ns = root.Plus")
    w("")
    w("ns.QuestData = {")
    w("\tbuild = %s," % lstr("QuestieDB %s" % db.version))
    w("\torder = {%s}," % ",".join(str(i) for i in QUEST_ORDER))
    w("\tquests = {")
    for qid in sorted(quests):
        w("\t\t[%d] = %s," % (qid, lua(quest_row(quests[qid]["rec"]))))
    w("\t},")
    w("\tnpcs = {")
    for e in sorted(npcs):
        n = list(npcs[e])
        n[5] = maps_string(n[5])
        w("\t\t[%d] = %s," % (e, lua(n)))
    w("\t},")
    w("\tobjects = {")
    for e in sorted(objects):
        o = list(objects[e])
        o[2] = maps_string(o[2])
        w("\t\t[%d] = %s," % (e, lua(o)))
    w("\t},")
    w("\titems = {")
    for it in sorted(items):
        w("\t\t[%d] = %s," % (it, lua(items[it])))
    w("\t},")
    # (les PNJ de service qui apparaissent quelque part dans le monde)
    w("\tservices = {")
    for e in sorted(services):
        if e in npcs and npcs[e][5]:
            w("\t\t[%d] = %s," % (e, lua(services[e])))
    w("\t},")
    # (les monstres rares et les boîtes aux lettres qui apparaissent quelque part dans le monde)
    seen = [e for e in sorted(rares) if e in npcs and npcs[e][5]]
    w("\trares = {%s}," % ",".join(str(e) for e in seen))
    seen = [e for e in sorted(mailboxes) if e in objects and objects[e][2]]
    w("\tmailboxes = {%s}," % ",".join(str(e) for e in seen))
    # (les donjons : la zone de chacun, celle de ses quêtes, pour l'onglet Quêtes de sa carte)
    w("\tinstances = {")
    for inst in sorted(db.instance_to_area):
        w("\t\t[%d] = %d," % (inst, db.instance_to_area[inst]))
    w("\t},")
    # (les autres zones d'un donjon, où ses quêtes sont parfois rangées : la zone du donjon)
    w("\tdungeonAreas = {")
    for alt in sorted(dungeon_areas):
        w("\t\t[%d] = %d," % (alt, dungeon_areas[alt]))
    w("\t},")
    w("\tnames = {")
    for loc in LOCALES:
        # (une ligne par nom : « n<id>=nom » pour un PNJ, « o<id>=nom » pour un objet ; en zlib puis base64)
        text = []
        for tag, entity, keep in (("n", "Npc", npcs), ("o", "Object", objects)):
            names = db.names(loc, entity)
            for e in sorted(keep):
                n = names.get(e)
                if n and n != keep[e][0] and "\n" not in n:
                    text.append("%s%d=%s" % (tag, e, n))
        # (les sous-titres des PNJ de service : « Nourriture & boissons »)
        subs = db.names(loc, "Npc", 2)
        for e in sorted(services):
            n = subs.get(e)
            if e in npcs and npcs[e][5] and n and n != services[e][2] and "\n" not in n:
                text.append("s%d=%s" % (e, n))
        blob = base64.b64encode(zlib.compress("\n".join(text).encode("utf-8"), 9)).decode("ascii")
        w("\t\t%s = %s," % (loc, lstr(blob)))
    w("\t},")
    w("}")

    body = "\n".join(lines) + "\n"
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(body)
    print(OUT)
    print("  %d quêtes, %d PNJ, %d objets du monde, %d objets de quête, %d points (%d hors des cartes connues)"
          % (len(quests), len(npcs), len(objects), len(items), npoints, lost[0]))
    print("  %.0f Ko" % (len(body.encode("utf-8")) / 1024))
    print("  faction des PNJ sans celle de QuestieDB : %d de forever-db, %d donneurs amicaux aux deux%s"
          % (from_fdb, assumed, "" if factions else " (pas de tools/skins/factions.json)"))
    maps = defaultdict(int)
    for n in npcs.values():
        for ui in (n[5] or {}):
            maps[ui] += 1
    print("  cartes : %d (Rives Claires, 2548 : %d PNJ)" % (len(maps), maps.get(2548, 0)))
    if 7 in quests:
        print("  contrôle : quête 7 %r, cibles %s" % (quests[7]["rec"][0], quests[7]["rec"][9]))
    # (un donjon ou un raid de la carte sans aucune quête : sa zone a sans doute changé chez QuestieDB)
    with_quests = {dungeon_areas.get(q["rec"][6], q["rec"][6]) for q in quests.values()}
    with open(PLACES, "r", encoding="utf-8") as f:
        dungeons = dict(re.findall(r'\{ (\d+), "([^"]+)", (?:true|false)', f.read()))
    for inst, name in sorted(dungeons.items(), key=lambda d: int(d[0])):
        if db.instance_to_area.get(int(inst)) not in with_quests:
            print("  donjon sans quête, à vérifier (forever_fixes.json) : %s %s" % (inst, name))
    write_gear(db, gear, npcs, objects, quests)
    write_crafts(db, crafts, npcs, objects)
    write_loot(db, area_inst)
    # (la date de la dernière synchronisation, tools/quests/source/last_sync.txt, est écrite par
    # tools/sync_donnees.py quand toutes les étapes ont réussi)


if __name__ == "__main__":
    main()
