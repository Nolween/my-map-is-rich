"""Les recettes des métiers (MyMapIsRich/Plus/Data/Recipes.lua), pour le vrai plan de
montée de l'objectif Métiers (Plus/Goals/Crafts.lua, depuis la 2.3.2).

Le jeu ne dit, d'un métier ouvert, que les recettes que tu connais et leur couleur du
moment. Un plan de ton niveau jusqu'au but demande toutes les recettes du métier et
leurs paliers : ils viennent des tables du client Classic Era (les fichiers DB2 du jeu,
exportés en CSV par https://wago.tools ; le contenu du jeu appartient à Blizzard
Entertainment) :
  - SkillLineAbility : la recette, son métier, ses paliers (orange dès MinSkillLineRank,
    jaune dès TrivialSkillLineRankLow, grise dès TrivialSkillLineRankHigh ; le vert au
    milieu des deux, comme le jeu), et si elle s'apprend d'office (AcquireMethod 1) ;
  - SpellReagents : ses composants ; SpellTotems : ses outils (marteau, bâtonnet...) ;
  - SpellEffect : l'objet qu'elle fait (effet 24) et combien ; le sort d'une recette à
    lire (effet 36) dit la recette qu'il apprend ;
  - ItemEffect : l'objet de recette (classe 9) qui porte ce sort ;
  - ItemSparse : le prix chez un marchand (BuyPrice) des composants et des recettes.
Le niveau où un maître enseigne une recette, son prix et les maîtres qui l'enseignent
sont des données du serveur : ils viennent de cMaNGOS classic-db
(https://github.com/cmangos/classic-db, GPL-3.0 : voir LICENSES/classic-db.txt ; les
tables npc_trainer, npc_trainer_template et creature_template). Une recette qu'aucun
maître n'enseigne, sans objet qui l'apprend ni apprise d'office, est laissée.
Les recettes ajoutées au client après la 1.12 (Season of Discovery, sorts au-delà de
300000) ne sont gardées que si leur objet de recette a une source dans la base Forever
de QuestieDB (tools/quests/source/). Les recettes de test sont laissées (leur nom), et
celles de tools/crafts/fixes.json (« skip » : des numéros de sorts, édité à la main).

L'outil écrit aussi tools/crafts/items.json : les composants et objets de recette, que
tools/quests/build_quests.py garde dans Plus/Data/Crafts.lua (où les avoir).

    py tools/crafts/build_recipes.py [--fetch]
      --fetch   télécharge les tables (wago.tools, Classic Era) et classic-db dans
                tools/crafts/source/ ; sans, celles qui s'y trouvent
"""

import csv
import gzip
import json
import os
import sys
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SOURCE = os.path.join(HERE, "source")
OUT = os.path.join(ROOT, "MyMapIsRich", "Plus", "Data", "Recipes.lua")
ITEMS = os.path.join(HERE, "items.json")
FIXES = os.path.join(HERE, "fixes.json")
URL = "https://wago.tools/db2/%s/csv?product=wow_classic_era"
TABLES = ("SkillLineAbility", "SpellReagents", "SpellTotems", "SpellEffect", "ItemEffect", "ItemSparse",
          "SpellName", "Item")

# Les métiers qui se montent en fabriquant (Minage : la fonte ; la récolte se monte en récoltant)
LINES = {
    129: "First Aid", 164: "Blacksmithing", 165: "Leatherworking", 171: "Alchemy", 185: "Cooking",
    186: "Mining", 197: "Tailoring", 202: "Engineering", 333: "Enchanting",
}
SKIP_WORDS = ("test", "debug", "[ph]", "unused", "deprecated", "old ", "(old)", "qa ", "zzold", "dnd", "monster -")
CREATE_ITEM, LEARN_SPELL = 24, 36
CLASSIC_DB = "https://raw.githubusercontent.com/cmangos/classic-db/master/Full_DB/ClassicDB_1_12_1_z2815.sql.gz"
NEW_SPELLS = 300000          # au-delà : ajoutées au client après la 1.12
MAX_TRAINERS = 12            # au-delà, « chez tout maître de ce métier »
RANK_BOOKS = (16084, 16072)  # Expert en secourisme, Livre de cuisine expert


def fetch():
    os.makedirs(SOURCE, exist_ok=True)
    for t in TABLES:
        path = os.path.join(SOURCE, t + ".csv")
        req = urllib.request.Request(URL % t, headers={"User-Agent": "MyMapIsRich-tools"})
        with urllib.request.urlopen(req) as r, open(path, "wb") as f:
            f.write(r.read())
        print("  %s : %d Ko" % (t, os.path.getsize(path) // 1024))
    path = os.path.join(SOURCE, "ClassicDB.sql.gz")
    req = urllib.request.Request(CLASSIC_DB, headers={"User-Agent": "MyMapIsRich-tools"})
    with urllib.request.urlopen(req) as r, open(path, "wb") as f:
        f.write(r.read())
    print("  classic-db : %d Ko" % (os.path.getsize(path) // 1024))


def sql_rows(text, table):
    """Les lignes d'un « INSERT INTO `table` VALUES (...),(...); » de classic-db"""
    head = "INSERT INTO `%s` VALUES " % table
    at = 0
    while True:
        i = text.find(head, at)
        if i < 0:
            return
        i += len(head)
        row, cur, quote, depth = [], [], False, 0
        while i < len(text):
            c = text[i]
            if quote:
                if c == "\\":
                    cur.append(text[i + 1])
                    i += 2
                    continue
                if c == "'":
                    quote = False
                else:
                    cur.append(c)
            elif c == "'":
                quote = True
            elif c == "(":
                depth, row, cur = 1, [], []
            elif c == "," and depth:
                row.append("".join(cur))
                cur = []
            elif c == ")" and depth:
                row.append("".join(cur))
                depth = 0
                yield row
            elif c == ";" and not depth:
                break
            elif depth:
                cur.append(c)
            i += 1
        at = i


def trainers():
    """{ sort appris : (niveau requis, prix, {maîtres}) } d'après classic-db"""
    path = os.path.join(SOURCE, "ClassicDB.sql.gz")
    if not os.path.exists(path):
        sys.exit("Manque %s : lancer avec --fetch" % path)
    text = gzip.open(path, "rt", encoding="utf-8", errors="replace").read()
    by_template = {}
    for r in sql_rows(text, "creature_template"):
        tpl = num(r[75])
        if tpl:
            by_template.setdefault(tpl, set()).add(num(r[0]))
    out = {}

    def add(spell, cost, skill, npcs):
        old = out.get(spell)
        if old:
            out[spell] = (min(old[0], skill), min(old[1], cost), old[2] | npcs)
        else:
            out[spell] = (skill, cost, set(npcs))
    for r in sql_rows(text, "npc_trainer"):
        add(num(r[1]), num(r[2]), num(r[4]), {num(r[0])})
    for r in sql_rows(text, "npc_trainer_template"):
        add(num(r[1]), num(r[2]), num(r[4]), by_template.get(num(r[0]), set()))
    return out


def questie_items():
    """Les objets qui ont une source dans la base Forever de QuestieDB (tools/quests)"""
    sys.path.insert(0, os.path.join(ROOT, "tools", "quests"))
    import build_quests
    from questiedb import QuestieDB
    folder = build_quests.newest()
    if not folder:
        sys.exit("pas de QuestieDB dans tools/quests/source : lancer /sync-quetes")
    db = QuestieDB(folder)
    keep = set()
    for it in db.ids("Item"):
        r = db.row("Item", it) or {}
        if any(r.get(k) for k in (2, 3, 4, 5, 6, 14)):
            keep.add(it)
    return keep


def rows(name):
    path = os.path.join(SOURCE, name + ".csv")
    if not os.path.exists(path):
        sys.exit("Manque %s : lancer avec --fetch" % path)
    with open(path, encoding="utf-8", newline="") as f:
        for r in csv.DictReader(f):
            yield r


def num(v):
    try:
        return int(float(v))
    except (TypeError, ValueError):
        return 0


def main():
    if "--fetch" in sys.argv:
        print("Téléchargement des tables (wago.tools, Classic Era)")
        fetch()
    fixes = {}
    if os.path.exists(FIXES):
        with open(FIXES, encoding="utf-8") as f:
            fixes = json.load(f)
    skip = set(fixes.get("skip", []))

    names = {num(r["ID"]): r["Name_lang"] for r in rows("SpellName")}
    items = {num(r["ID"]) for r in rows("Item")}

    # les recettes de chaque métier
    recipes = {}
    for r in rows("SkillLineAbility"):
        line, spell = num(r["SkillLine"]), num(r["Spell"])
        if line not in LINES or spell in skip:
            continue
        grey = num(r["TrivialSkillLineRankHigh"])
        if grey <= 0:
            continue
        name = names.get(spell, "")
        low = name.lower()
        if not name or any(w in low for w in SKIP_WORDS):
            continue
        orange = max(1, num(r["MinSkillLineRank"]))
        yellow = max(orange, num(r["TrivialSkillLineRankLow"]))
        grey = max(yellow, grey)
        old = recipes.get(spell)
        if old and old["orange"] <= orange:
            continue
        recipes[spell] = {"line": line, "orange": orange, "yellow": yellow, "grey": grey,
                          "auto": num(r["AcquireMethod"]) == 1, "ups": max(1, num(r["NumSkillUps"])),
                          "name": name, "reagents": [], "tools": [], "made": 0, "count": 1, "item": 0}

    for r in rows("SpellReagents"):
        rec = recipes.get(num(r["SpellID"]))
        if not rec:
            continue
        for i in range(8):
            it, n = num(r["Reagent_%d" % i]), num(r["ReagentCount_%d" % i])
            if it > 0 and n > 0:
                rec["reagents"].append((it, n))
    for r in rows("SpellTotems"):
        rec = recipes.get(num(r["SpellID"]))
        if rec:
            rec["tools"] = [t for t in (num(r["Totem_0"]), num(r["Totem_1"])) if t > 0]

    # ce que fait chaque recette ; les sorts qui apprennent une recette
    teaches = {}
    for r in rows("SpellEffect"):
        spell, effect = num(r["SpellID"]), num(r["Effect"])
        if effect == CREATE_ITEM and spell in recipes and num(r["EffectIndex"]) == 0:
            rec = recipes[spell]
            rec["made"] = num(r["EffectItemType"])
            rec["count"] = max(1, num(r["EffectBasePoints"]) + max(1, num(r["EffectDieSides"])))
        elif effect == LEARN_SPELL:
            target = num(r["EffectTriggerSpell"])
            if target in recipes:
                teaches[spell] = target
    # l'objet de recette (le plus petit numéro, s'il y en a plusieurs)
    for r in rows("ItemEffect"):
        target = teaches.get(num(r["SpellID"]))
        item = num(r["ParentItemID"])
        if target and item in items:
            rec = recipes[target]
            if not rec["item"] or item < rec["item"]:
                rec["item"] = item

    # le niveau requis d'un objet de recette : le début de l'orange
    need = {rec["item"] for rec in recipes.values() if rec["item"]}
    item_req = {}
    for r in rows("ItemSparse"):
        it = num(r["ID"])
        if it in need:
            item_req[it] = num(r["RequiredSkillRank"])

    # les maîtres (classic-db) : un sort de maître apprend la recette, ou l'est
    taught = {}
    for spell, (skill, cost, npcs) in trainers().items():
        target = teaches.get(spell, spell)
        if target in recipes:
            old = taught.get(target)
            if old:
                taught[target] = (min(old[0], skill), min(old[1], cost), old[2] | npcs)
            else:
                taught[target] = (skill, cost, set(npcs))
    sourced = questie_items()

    # une recette garde ses composants ; une recette d'enchantement ne fait pas d'objet ;
    # elle s'apprend d'office, chez un maître, ou par un objet de recette
    keep = {}
    dropped = {"sans composant": 0, "sans objet fait": 0, "introuvable": 0, "ajoutée après la 1.12": 0}
    for spell, rec in recipes.items():
        if not rec["reagents"]:
            dropped["sans composant"] += 1
            continue
        if rec["line"] != 333 and not (rec["made"] and rec["made"] in items):
            dropped["sans objet fait"] += 1
            continue
        if spell >= NEW_SPELLS and not (rec["item"] and rec["item"] in sourced):
            dropped["ajoutée après la 1.12"] += 1
            continue
        t = taught.get(spell)
        if rec["auto"]:
            rec["how"] = "a"
        elif t:
            rec["orange"] = max(1, t[0])
            npcs = sorted(t[2])
            rec["how"] = "t%d" % t[1] + ((":" + " ".join(map(str, npcs))) if 0 < len(npcs) <= MAX_TRAINERS else "")
            rec["trainers"] = npcs if len(npcs) <= MAX_TRAINERS else []
        elif rec["item"]:
            rec["orange"] = max(1, item_req.get(rec["item"], 1))
            rec["how"] = str(rec["item"])
        else:
            dropped["introuvable"] += 1
            continue
        rec["yellow"] = max(rec["orange"], rec["yellow"])
        rec["grey"] = max(rec["yellow"], rec["grey"])
        keep[spell] = rec
    print("recettes laissées : " + ", ".join("%s %d" % kv for kv in dropped.items()))

    # les objets cités : composants, outils, objets de recette
    cited, npcs = set(), set()
    for rec in keep.values():
        npcs.update(rec.get("trainers") or [])
        cited.update(it for it, _ in rec["reagents"])
        cited.update(rec["tools"])
        if rec["item"]:
            cited.add(rec["item"])
    # (les livres du rang Expert de Secourisme et de Cuisine : Plus/Goals/CraftPlan.lua, RANK_BOOK)
    cited.update(RANK_BOOKS)
    buy = {}
    for r in rows("ItemSparse"):
        it = num(r["ID"])
        if it in cited:
            p = num(r["BuyPrice"])
            if p > 0:
                buy[it] = p

    write(keep, buy)
    with open(ITEMS, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"items": sorted(cited), "npcs": sorted(npcs)}, f)
        f.write("\n")
    print(ITEMS)
    print("  %d objets cités, %d maîtres" % (len(cited), len(npcs)))


def write(keep, buy):
    out = [
        "-- Généré par tools/crafts/build_recipes.py : ne pas modifier à la main.",
        "-- Les recettes des métiers, pour le plan de montée de l'objectif Métiers (Plus/Goals/Crafts.lua).",
        "-- Source : les tables du client Classic Era (DB2, exportées par https://wago.tools) ;",
        "-- le contenu du jeu appartient à Blizzard Entertainment.",
        "--   ns.RecipeData[métier][sort] = \"orange,jaune,vert,gris;objet fait,combien;composant:n,...;comment;outils\"",
        "--   comment : « a » d'office ; « t<prix> » chez un maître (son prix en cuivre), suivi de",
        "--   « :maître maître... » si peu l'enseignent ; ou le numéro de l'objet de recette ;",
        "--   les maîtres : cMaNGOS classic-db (GPL-3.0, LICENSES/classic-db.txt) ;",
        "--   les noms viennent du jeu (GetSpellInfo, GetItemInfo)",
        "--   ns.RecipeBuy[objet] = son prix chez un marchand (cuivre), s'il est vendu",
        "local _, root = ...",
        "local ns = root.Plus",
        "",
        "ns.RecipeData = {",
    ]
    counts = {}
    for line in sorted(LINES):
        mine = sorted((s for s, r in keep.items() if r["line"] == line),
                      key=lambda s: (keep[s]["orange"], keep[s]["grey"], s))
        if not mine:
            continue
        counts[LINES[line]] = len(mine)
        out.append("\t[%d] = { -- %s" % (line, LINES[line]))
        for s in mine:
            r = keep[s]
            green = (r["yellow"] + r["grey"]) // 2
            how = r["how"]
            out.append("\t\t[%d] = \"%d,%d,%d,%d;%d,%d;%s;%s;%s\", -- %s" % (
                s, r["orange"], r["yellow"], green, r["grey"], r["made"], r["count"],
                ",".join("%d:%d" % x for x in r["reagents"]), how, ",".join(map(str, r["tools"])),
                r["name"].replace("\n", " ")))
        out.append("\t},")
    out.append("}")
    out.append("")
    out.append("ns.RecipeBuy = {")
    for it in sorted(buy):
        out.append("\t[%d] = %d," % (it, buy[it]))
    out.append("}")
    body = "\n".join(out) + "\n"
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(body)
    print(OUT)
    for k, v in counts.items():
        print("  %-15s %d recettes" % (k, v))
    print("  %d prix de marchand, %.0f Ko" % (len(buy), len(body.encode("utf-8")) / 1024))


if __name__ == "__main__":
    main()
