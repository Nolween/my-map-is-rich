"""Les recettes des métiers (MyMapIsRich_Crafts/Data/Recipes.lua depuis la 3.0.0), pour le plan de montée de
l'objectif Métiers (Plus/Goals/CraftPlan.lua, depuis la 2.3.2).

Le jeu ne dit, d'un métier ouvert, que les recettes que tu connais et leur couleur du
moment. Un plan de ton niveau jusqu'au but demande toutes les recettes du métier et
leurs paliers : ils viennent des tables du client de WoW Forever lui-même (le produit
« wowf » de Blizzard : ses fichiers DB2, exportés en CSV par https://wago.tools ; le
contenu du jeu appartient à Blizzard Entertainment). Depuis la 2.3.3, Forever et pas
Classic Era : Forever a refait ses métiers (des recettes nouvelles, d'autres paliers,
des recettes passées d'un métier à l'autre).
  - SkillLineAbility : la recette, son métier, ses paliers (jaune dès
    TrivialSkillLineRankLow, grise dès TrivialSkillLineRankHigh ; le vert au milieu des
    deux, comme le jeu), si elle s'apprend d'office (AcquireMethod 1) ; AcquireMethod 3 :
    retirée du jeu ;
  - SpellReagents : ses composants ; SpellTotems : ses outils (marteau, bâtonnet...) ;
  - SpellEffect : l'objet qu'elle fait (effet 24) et combien ; le sort d'une recette à
    lire (effet 36) dit la recette qu'il apprend ;
  - ItemEffect et ItemXItemEffect : l'objet de recette qui l'apprend (son effet au
    déclencheur 6 est la recette elle-même) ;
  - ItemSparse : le niveau de métier que demande l'objet de recette (le début de son
    orange), le prix chez un marchand (BuyPrice) des composants et des recettes.
Ce qu'un maître enseigne (à quel niveau, à quel prix) n'est dans aucun fichier du client :
c'est le serveur qui le sait. L'addon le lit en jeu, dans la fenêtre d'un maître
(Plus/Goals/CraftPlan.lua) ; ici, une recette sans objet qui l'apprend, ni apprise
d'office, est « chez le maître », orange dès son jaune en attendant.
Les recettes de Season of Discovery (sorts de 300000 à 999999), restées dans les fichiers
du client, sont marquées « s » quand leur objet de recette n'a pas de source dans la base
Forever de QuestieDB (tools/quests/source/) : l'addon ne les prend que si le jeu les liste
dans la fenêtre du métier (il y donne toutes les recettes du métier sur Forever). Les recettes sans nom (de test, retirées) sont
laissées, et celles de tools/crafts/fixes.json (« skip » : des numéros de sorts, édité à
la main).

L'outil écrit aussi tools/crafts/items.json : les composants, outils, objets de recette et
livres de rang, que tools/quests/build_quests.py garde dans MyMapIsRich_Crafts/Data/Crafts.lua (où les
avoir).

    py tools/crafts/build_recipes.py [--fetch]
      --fetch   télécharge les tables de Forever (wago.tools, produit wowf) dans
                tools/crafts/source/wowf/ ; sans, celles qui s'y trouvent
"""

import csv
import json
import os
import sys
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SOURCE = os.path.join(HERE, "source", "wowf")
OUT = os.path.join(ROOT, "MyMapIsRich_Crafts", "Data", "Recipes.lua")
ITEMS = os.path.join(HERE, "items.json")
FIXES = os.path.join(HERE, "fixes.json")
PRODUCT = "wowf"
URL = "https://wago.tools/db2/%s/csv?product=" + PRODUCT
BUILDS = "https://wago.tools/api/builds"
TABLES = ("SkillLineAbility", "SpellReagents", "SpellTotems", "SpellEffect", "ItemEffect", "ItemXItemEffect",
          "ItemSparse", "SpellName", "Item")

# Les métiers qui se montent en fabriquant (Minage : la fonte ; la récolte se monte en récoltant)
LINES = {
    129: "First Aid", 164: "Blacksmithing", 165: "Leatherworking", 171: "Alchemy", 185: "Cooking",
    186: "Mining", 197: "Tailoring", 202: "Engineering", 333: "Enchanting",
}
CREATE_ITEM, LEARN_SPELL = 24, 36
LEARN_TRIGGER = 6                    # ItemEffect.TriggerType : l'objet apprend ce sort
AUTO, REMOVED = 1, 3                 # AcquireMethod : d'office ; retirée du jeu
SOD = (300000, 1000000)              # les sorts de Season of Discovery
RANK_BOOKS = (16084, 16072)          # Expert en secourisme, Livre de cuisine expert (Plus/Goals/CraftPlan.lua)


def fetch():
    os.makedirs(SOURCE, exist_ok=True)
    req = urllib.request.Request(BUILDS, headers={"User-Agent": "MyMapIsRich-tools"})
    with urllib.request.urlopen(req) as r:
        builds = json.load(r).get(PRODUCT) or []
    version = builds and builds[0].get("version") or "?"
    for t in TABLES:
        path = os.path.join(SOURCE, t + ".csv")
        req = urllib.request.Request(URL % t, headers={"User-Agent": "MyMapIsRich-tools"})
        with urllib.request.urlopen(req) as r, open(path, "wb") as f:
            f.write(r.read())
        print("  %s : %d Ko" % (t, os.path.getsize(path) // 1024))
    with open(os.path.join(SOURCE, "version.txt"), "w", encoding="utf-8") as f:
        f.write(version + "\n")
    print("  Forever %s" % version)


def rows(name):
    path = os.path.join(SOURCE, name + ".csv")
    if not os.path.exists(path):
        sys.exit("Manque %s : lancer avec --fetch" % path)
    with open(path, encoding="utf-8", newline="") as f:
        for r in csv.DictReader(f):
            yield r


def num(v):
    try:
        return int(round(float(v)))
    except (TypeError, ValueError):
        return 0


def questie_items():
    """Les objets qui ont une source dans la base Forever de QuestieDB (tools/quests)"""
    sys.path.insert(0, os.path.join(ROOT, "tools", "quests"))
    import build_quests
    from questiedb import QuestieDB
    folder = build_quests.newest()
    if not folder:
        sys.exit("pas de QuestieDB dans tools/quests/source : lancer /sync-donnees")
    db = QuestieDB(folder)
    keep = set()
    for it in db.ids("Item"):
        r = db.row("Item", it) or {}
        if any(r.get(k) for k in (2, 3, 4, 5, 6, 14)):
            keep.add(it)
    return keep


def main():
    if "--fetch" in sys.argv:
        print("Téléchargement des tables de Forever (wago.tools, %s)" % PRODUCT)
        fetch()
    fixes = {}
    if os.path.exists(FIXES):
        with open(FIXES, encoding="utf-8") as f:
            fixes = json.load(f)
    skip = set(fixes.get("skip", []))
    version = "?"
    vpath = os.path.join(SOURCE, "version.txt")
    if os.path.exists(vpath):
        version = open(vpath, encoding="utf-8").read().strip()

    names = {num(r["ID"]): r["Name_lang"] for r in rows("SpellName")}
    items = {num(r["ID"]) for r in rows("Item")}

    # les recettes de chaque métier
    recipes = {}
    dropped = {"retirée": 0, "sans nom": 0, "sans composant": 0, "sans objet fait": 0}
    doubtful = 0
    for r in rows("SkillLineAbility"):
        line, spell = num(r["SkillLine"]), num(r["Spell"])
        if line not in LINES or spell in skip:
            continue
        grey = num(r["TrivialSkillLineRankHigh"])
        if grey <= 0:
            continue
        if num(r["AcquireMethod"]) == REMOVED:
            dropped["retirée"] += 1
            continue
        name = names.get(spell, "")
        if not name:
            dropped["sans nom"] += 1
            continue
        yellow = max(1, num(r["TrivialSkillLineRankLow"]))
        recipes[spell] = {"line": line, "yellow": yellow, "grey": max(yellow, grey),
                          "auto": num(r["AcquireMethod"]) == AUTO, "name": name,
                          "reagents": [], "tools": [], "made": 0, "count": 1, "item": 0}

    for r in rows("SpellReagents"):
        rec = recipes.get(num(r["SpellID"]))
        if not rec:
            continue
        for i in range(8):
            it, n = num(r.get("Reagent_%d" % i)), num(r.get("ReagentCount_%d" % i))
            if it > 0 and n > 0:
                rec["reagents"].append((it, n))
    for r in rows("SpellTotems"):
        rec = recipes.get(num(r["SpellID"]))
        if rec:
            rec["tools"] = [t for t in (num(r.get("Totem_0")), num(r.get("Totem_1"))) if t > 0]

    # ce que fait chaque recette ; les sorts qui apprennent une recette
    teaches = {}
    for r in rows("SpellEffect"):
        spell, effect = num(r["SpellID"]), num(r["Effect"])
        if effect == CREATE_ITEM and spell in recipes and num(r["EffectIndex"]) == 0:
            rec = recipes[spell]
            rec["made"] = num(r["EffectItemType"])
            rec["count"] = max(1, num(r.get("EffectBasePointsF")))
        elif effect == LEARN_SPELL:
            target = num(r["EffectTriggerSpell"])
            if target in recipes:
                teaches[spell] = target
    # l'objet de recette (le plus petit numéro, s'il y en a plusieurs) : objet -> effet ->
    # la recette elle-même (déclencheur 6, « apprendre », comme Forever le fait), ou un sort
    # qui l'apprend (effet 36)
    effect_spell = {}
    for r in rows("ItemEffect"):
        spell = num(r["SpellID"])
        if num(r["TriggerType"]) == LEARN_TRIGGER and spell in recipes:
            effect_spell[num(r["ID"])] = spell
        elif spell in teaches:
            effect_spell[num(r["ID"])] = teaches[spell]
    for r in rows("ItemXItemEffect"):
        target = effect_spell.get(num(r["ItemEffectID"]))
        item = num(r["ItemID"])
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
    sourced = questie_items()

    # une recette garde ses composants ; une recette d'enchantement ne fait pas d'objet ;
    # elle s'apprend d'office, par un objet de recette, ou chez le maître
    keep = {}
    for spell, rec in recipes.items():
        if not rec["reagents"]:
            dropped["sans composant"] += 1
            continue
        if rec["line"] != 333 and not (rec["made"] and rec["made"] in items):
            dropped["sans objet fait"] += 1
            continue
        rec["sod"] = SOD[0] <= spell < SOD[1] and not (rec["item"] and rec["item"] in sourced)
        if rec["sod"]:
            doubtful += 1
        if rec["auto"]:
            rec["orange"], rec["how"] = 1, "a"
        elif rec["item"]:
            rec["orange"] = max(1, min(rec["yellow"], item_req.get(rec["item"], 0) or rec["yellow"]))
            rec["how"] = str(rec["item"])
        else:
            # (chez le maître : son niveau se lit en jeu ; en attendant, dès le jaune)
            rec["orange"], rec["how"] = rec["yellow"], "t"
        keep[spell] = rec
    print("recettes laissées : " + ", ".join("%s %d" % kv for kv in dropped.items()))
    print("recettes de Season of Discovery sans source connue (marquées « s ») : %d" % doubtful)

    # les objets cités : composants, outils, objets de recette, livres de rang
    cited = set(RANK_BOOKS)
    for rec in keep.values():
        cited.update(it for it, _ in rec["reagents"])
        cited.update(rec["tools"])
        if rec["item"]:
            cited.add(rec["item"])
    buy = {}
    for r in rows("ItemSparse"):
        it = num(r["ID"])
        if it in cited:
            p = num(r["BuyPrice"])
            if p > 0:
                buy[it] = p

    write(keep, buy, version)
    with open(ITEMS, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"items": sorted(cited)}, f)
        f.write("\n")
    print(ITEMS)
    print("  %d objets cités" % len(cited))


def write(keep, buy, version):
    out = [
        "-- Généré par tools/crafts/build_recipes.py : ne pas modifier à la main.",
        "-- Les recettes des métiers, pour le plan de montée de l'objectif Métiers (Plus/Goals/CraftPlan.lua).",
        "-- Source : les tables du client de WoW Forever %s (DB2, exportées par https://wago.tools) ;" % version,
        "-- le contenu du jeu appartient à Blizzard Entertainment.",
        "--   ns.RecipeData[métier][sort] = \"orange,jaune,vert,gris;objet fait,combien;composant:n,...;comment;outils[;s]\"",
        "--   « s » : une recette de Season of Discovery, prise seulement si le jeu la liste",
        "--   comment : « a » d'office ; « t » chez le maître (son niveau et son prix se lisent en jeu,",
        "--   l'orange vaut le jaune en attendant) ; ou le numéro de l'objet de recette ;",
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
            out.append("\t\t[%d] = \"%d,%d,%d,%d;%d,%d;%s;%s;%s%s\", -- %s" % (
                s, r["orange"], r["yellow"], green, r["grey"], r["made"], r["count"],
                ",".join("%d:%d" % x for x in r["reagents"]), r["how"], ",".join(map(str, r["tools"])),
                ";s" if r["sod"] else "", r["name"].replace("\n", " ")))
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
