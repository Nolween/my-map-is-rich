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


def main():
    base = read_base()
    quests, npcs, objects = base["quests"], base["npcs"], base["objects"]

    def spawns(ref):
        """{ carte: nombre de points } du donneur (PNJ > 0, objet < 0)"""
        rec = npcs.get(ref) if ref > 0 else objects.get(-ref)
        maps = parse_maps(at(rec, 6) if ref > 0 else at(rec, 3))
        return {k: len(v) // 6 for k, v in maps.items() if isinstance(v, str)}

    zones, kept, lost = {}, 0, 0
    for qid in sorted(quests):
        rec = quests[qid]
        if qat(rec, 17):                         # (jamais proposée)
            continue
        starts = qat(rec, 8) or []
        where = None
        for ref in starts:
            sp = spawns(ref)
            if sp:
                where = max(sp, key=lambda m: (sp[m], -m))
                break
        if where is None:
            lost += 1
            continue
        zones.setdefault(where, []).append(qid)
        kept += 1

    lines = [
        "-- Généré par tools/guide/build_guide.py : ne pas modifier à la main (refait par /sync-donnees).",
        "-- Les quêtes qui se prennent dans chaque carte du jeu, d'après la base des quêtes de l'addon",
        "-- (MyMapIsRich/Plus/Data/Quests.lua : la base Forever de QuestieDB, sous GPLv3, voir",
        "-- LICENSES/QuestieDB.txt). zones[uiMapID] = { questID, ... } ; une ville, une grotte gardent leur",
        "-- carte : le guide remonte jusqu'à la zone qui a des niveaux (Plan.lua).",
        "local _, mod = ...",
        "",
        "mod.QuestZones = {",
    ]
    for ui in sorted(zones):
        lines.append("\t[%d] = {%s}," % (ui, ",".join(str(q) for q in zones[ui])))
    lines.append("}")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    body = "\n".join(lines) + "\n"
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(body)
    print(OUT)
    print("  %d quêtes dans %d cartes (%d sans donneur placé dans le monde) ; %.0f Ko"
          % (kept, len(zones), lost, len(body.encode("utf-8")) / 1024))


if __name__ == "__main__":
    main()
