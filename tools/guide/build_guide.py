"""Les quêtes de chaque zone, pour le guide de montée de niveau (le module
MyMapIsRich_Guide : MyMapIsRich_Guide/Data/Zones.lua).

Le guide bâtit ta route de 1 à 60 zone par zone : pour chaque zone, il lui faut
les quêtes qui s'y prennent. Les trouver en jeu demanderait de décoder les
points de tous les donneurs de la base ; on le fait ici, une fois, d'après la
base des quêtes de l'addon (MyMapIsRich/Plus/Data/Quests.lua, générée par
tools/quests/build_quests.py) : rien d'autre à lire, et les corrections de
forever_fixes.json y sont déjà.

La zone d'une quête : la carte du jeu (uiMapID) où son premier donneur placé
dans le monde a le plus d'apparitions. Une ville, une grotte gardent leur carte :
le guide remonte en jeu jusqu'à la zone qui a des niveaux (Data/Map/Levels.lua).
Pas de quête que l'addon ne propose jamais (champ 17), ni sans donneur dans le
monde. La faction, la race, la classe et le niveau se regardent en jeu.

    py tools/guide/build_guide.py
À relancer après chaque /sync-donnees, qui le fait.
"""

import os
import sys
import re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
QUESTS = os.path.join(ROOT, "MyMapIsRich", "Plus", "Data", "Quests.lua")
OUT = os.path.join(ROOT, "MyMapIsRich_Guide", "Data", "Zones.lua")
LEVELS = os.path.join(ROOT, "MyMapIsRich", "Data", "Map", "Levels.lua")

# (3.2.0) Les cartes qui ne sont pas des zones où l'on monte : les six capitales, les continents,
# Azeroth et les champs de bataille. Une quête prise dans l'une d'elles est rangée là où elle se fait
NOT_ZONES = {1453, 1454, 1455, 1456, 1457, 1458,   # Hurlevent, Orgrimmar, Forgefer, Les Pitons-du-Tonnerre, Darnassus, Fossoyeuse
             947, 1414, 1415,                       # Azeroth, Kalimdor, les Royaumes de l'Est
             1459, 1460, 1461}                      # la vallée d'Alterac, le goulet des Chanteguerres, le bassin d'Arathi
GUESS_MIN = 10                                      # quêtes : une carte sans niveaux qui en a autant est une zone


# ---------------------------------------------------------------------------
# Une valeur Lua d'une ligne de la base : tables, chaînes, nombres, booléens
# ---------------------------------------------------------------------------
class Reader:
    NUMBER = re.compile(r"-?\d+(\.\d+)?")

    def __init__(self, text):
        self.s, self.i = text, 0

    def skip(self):
        while self.i < len(self.s) and self.s[self.i] in " \t\r\n":
            self.i += 1

    def value(self):
        self.skip()
        c = self.s[self.i]
        if c == "{":
            return self.table()
        if c == '"':
            return self.string()
        if self.s.startswith("true", self.i):
            self.i += 4
            return True
        if self.s.startswith("false", self.i):
            self.i += 5
            return False
        if self.s.startswith("nil", self.i):
            self.i += 3
            return None
        m = self.NUMBER.match(self.s, self.i)
        if not m:
            raise ValueError("valeur illisible à %d : %r" % (self.i, self.s[self.i:self.i + 20]))
        self.i = m.end()
        return float(m.group(0)) if m.group(1) else int(m.group(0))

    def string(self):
        self.i += 1
        out = []
        while True:
            c = self.s[self.i]
            if c == "\\":
                out.append(self.s[self.i + 1])
                self.i += 2
            elif c == '"':
                self.i += 1
                return "".join(out)
            else:
                out.append(c)
                self.i += 1

    def table(self):
        """{ a, b } -> une liste ; { [k] = v } -> un dictionnaire"""
        self.i += 1
        items, keyed = [], {}
        while True:
            self.skip()
            if self.s[self.i] == "}":
                self.i += 1
                return keyed if keyed else items
            if self.s[self.i] == "[":
                self.i += 1
                key = self.value()
                self.skip()
                self.i += 1                      # ]
                self.skip()
                self.i += 1                      # =
                keyed[key] = self.value()
            else:
                items.append(self.value())
            self.skip()
            if self.s[self.i] == ",":
                self.i += 1


LINE = re.compile(r"^\t\t\[(-?\d+)\] = (\{.*\}),$")


def read_base():
    """Les sections quests, npcs, objects de la base : { section: { id: valeur } }"""
    out, section = {"quests": {}, "npcs": {}, "objects": {}}, None
    with open(QUESTS, "r", encoding="utf-8") as f:
        for raw in f:
            line = raw.rstrip("\n")
            m = re.match(r"^\t(\w+) = \{$", line)
            if m:
                section = m.group(1) if m.group(1) in out else None
                continue
            if section is None:
                continue
            m = LINE.match(line)
            if m:
                out[section][int(m.group(1))] = Reader(m.group(2)).value()
    return out


def at(lst, i):
    """Le champ i (de 1) d'un enregistrement, False s'il manque"""
    return lst[i - 1] if isinstance(lst, list) and len(lst) >= i else False


# (1.7.1) Les champs d'une quête sont rangés dans l'ordre de build_quests.QUEST_ORDER
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "quests"))
from build_quests import QUEST_ORDER  # noqa: E402
QPOS = {f: pos for pos, f in enumerate(QUEST_ORDER, 1)}


def qat(rec, field):
    """Le champ d'une quête (son numéro de l'en-tête de Quests.lua)"""
    return at(rec, QPOS[field])


def parse_maps(maps):
    """Les points d'un PNJ ou d'un objet : « carte=points;... » (1.7.1), ou l'ancienne table"""
    if isinstance(maps, dict):
        return {int(k): v for k, v in maps.items()}
    if isinstance(maps, str):
        out = {}
        for part in maps.split(";"):
            k, _, v = part.partition("=")
            if k.isdigit():
                out[int(k)] = v
        return out
    return {}


def read_levels():
    """Les zones qui ont des niveaux (Data/Map/Levels.lua) : { uiMapID: (bas, haut) }"""
    out = {}
    with open(LEVELS, "r", encoding="utf-8") as f:
        for line in f:
            m = re.match(r"^\s*\[(\d+)\] = \{\s*(\d+),\s*(\d+)\s*\}", line)
            if m:
                out[int(m.group(1))] = (int(m.group(2)), int(m.group(3)))
    return out


def centile(values, p):
    """Le p-ième centile (0..1) d'une liste rangée"""
    return values[min(len(values) - 1, int(p * len(values)))]


def main():
    base = read_base()
    quests, npcs, objects = base["quests"], base["npcs"], base["objects"]
    levels = read_levels()

    def spawns(ref):
        """{ carte: nombre de points } du donneur (PNJ > 0, objet < 0)"""
        rec = npcs.get(ref) if ref > 0 else objects.get(-ref)
        maps = parse_maps(at(rec, 6) if ref > 0 else at(rec, 3))
        return {k: len(v) // 6 for k, v in maps.items() if isinstance(v, str)}

    def main_map(ref):
        """La carte où ce PNJ ou cet objet a le plus de points, ou None"""
        sp = spawns(ref)
        return max(sp, key=lambda m: (sp[m], -m)) if sp else None

    def done_in(rec):
        """(3.2.0) La carte où se fait une quête prise en ville : celle de sa première cible placée
        hors d'une ville, sinon celle de qui la rend ; None : elle se fait en ville"""
        for goal in qat(rec, 10) or []:
            m = goal and main_map(goal[0])
            if m and m not in NOT_ZONES:
                return m
        for ref in qat(rec, 9) or []:
            m = main_map(ref)
            if m and m not in NOT_ZONES:
                return m
        return None

    zones, kept, lost, moved = {}, 0, 0, 0
    for qid in sorted(quests):
        rec = quests[qid]
        if qat(rec, 17):                         # (jamais proposée)
            continue
        where = None
        for ref in qat(rec, 8) or []:
            where = main_map(ref)
            if where is not None:
                break
        if where is None:
            lost += 1
            continue
        if where in NOT_ZONES:
            there = done_in(rec)
            if there is not None:
                where = there
                moved += 1
        zones.setdefault(where, []).append(qid)
        kept += 1

    # (3.2.0) Le filet : une carte qui a assez de quêtes, sans niveaux dans Levels.lua et qui n'est
    # ni une ville ni un continent, est une zone que Forever a ajoutée. Ses niveaux sont pris de
    # ses quêtes (du 10e au 90e centile), pour que le Guide ne la perde pas en attendant qu'on
    # l'écrive dans Levels.lua (sync_donnees.py le dit dans son bilan)
    guessed = {}
    for ui, ids in zones.items():
        if ui in levels or ui in NOT_ZONES or len(ids) < GUESS_MIN:
            continue
        lv = []
        for q in ids:
            level = qat(quests[q], 2) or 0
            if level <= 0:
                level = qat(quests[q], 3) or 0       # (le niveau requis, quand la quête suit le tien)
            if level > 0:
                lv.append(level)
        lv.sort()
        if len(lv) >= GUESS_MIN:
            guessed[ui] = (centile(lv, 0.1), centile(lv, 0.9), len(ids))

    lines = [
        "-- Généré par tools/guide/build_guide.py : ne pas modifier à la main (refait par /sync-donnees).",
        "-- Les quêtes qui se prennent dans chaque carte du jeu, d'après la base des quêtes de l'addon",
        "-- (MyMapIsRich/Plus/Data/Quests.lua : la base Forever de QuestieDB, sous GPLv3, voir",
        "-- LICENSES/QuestieDB.txt). zones[uiMapID] = { questID, ... } ; une ville, une grotte gardent leur",
        "-- carte : le guide remonte jusqu'à la zone qui a des niveaux (Plan.lua). (3.2.0) Une quête prise",
        "-- dans une capitale est rangée dans la carte où elle se fait (sa première cible, sinon qui la rend).",
        "local _, mod = ...",
        "",
        "mod.QuestZones = {",
    ]
    for ui in sorted(zones):
        lines.append("\t[%d] = {%s}," % (ui, ",".join(str(q) for q in zones[ui])))
    lines.append("}")
    lines += [
        "",
        "-- (3.2.0) Les zones sans niveaux dans Data/Map/Levels.lua, niveaux pris de leurs quêtes (du 10e au",
        "-- 90e centile) : Plan.Levels les lit après Levels.lua. [uiMapID] = { bas, haut }, -- quêtes",
        "mod.ZoneLevels = {",
    ]
    for ui in sorted(guessed):
        lo, hi, n = guessed[ui]
        lines.append("\t[%d] = { %d, %d }, -- %d" % (ui, lo, hi, n))
    lines.append("}")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    body = "\n".join(lines) + "\n"
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(body)
    print(OUT)
    print("  %d quêtes dans %d cartes (%d sans donneur placé dans le monde, %d prises en ville rangées"
          " là où elles se font) ; %.0f Ko"
          % (kept, len(zones), lost, moved, len(body.encode("utf-8")) / 1024))
    for ui in sorted(guessed):
        lo, hi, n = guessed[ui]
        print("  zone sans niveaux, prise d'après ses quêtes : %d (%d quêtes, niveaux %d à %d)" % (ui, n, lo, hi))


if __name__ == "__main__":
    main()
