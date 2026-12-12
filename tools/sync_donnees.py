"""La synchronisation des données de My Map Is Rich : une seule commande (/sync-donnees de
Claude Code, .claude/skills/sync-donnees/) pour tout ce qui vient d'ailleurs et bouge souvent.

Dans l'ordre :
  0. (3.2.0) les recettes des métiers (tools/crafts/build_recipes.py --fetch), seulement quand la
     version du jeu installé (la ligne « wowf » de .build.info, GAME_BUILD) n'est plus celle de
     tools/crafts/source/wowf/version.txt : elles ne bougent qu'avec le jeu ;
  1. les bêtes à dépecer, de forever-db (tools/skins/build_skins.py --fetch) : la plus récente
     étiquette datée. Si la forme de sa table a changé, l'outil n'écrit rien : on continue avec
     la liste d'avant, et le bilan le dit ;
  2. la base des quêtes, de QuestieDB Forever et de la liste noire de Questie
     (tools/quests/build_quests.py --fetch), qui garde les bêtes de l'étape 1 et écrit aussi
     Gear.lua, Crafts.lua et Loot.lua ;
  3. les quêtes de chaque zone du Guide (tools/guide/build_guide.py).
Puis le bilan : les versions avant et après, la taille des fichiers écrits, les licences
comparées à leur copie dans MyMapIsRich/LICENSES/, et (3.2.0) les zones que Data/Map/Levels.lua n'a
pas, dont le Guide prend les niveaux de leurs quêtes : une zone nouvelle de Forever, à y écrire.
Quand les étapes 2 et 3 ont réussi, la date du jour va dans tools/quests/source/last_sync.txt (le
crochet de fin de tâche la regarde).

Les données de Shortest Path Forever (tools/roads, nav, hazards, teleports, transit) ne bougent
qu'avec le jeu : pas ici.

    py tools/sync_donnees.py            télécharge les dernières versions
    py tools/sync_donnees.py --local    sans téléchargement, avec les sources déjà là
"""

import json
import os
import re
import subprocess
import sys
import datetime

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "MyMapIsRich", "Plus", "Data")
LICENSES = os.path.join(ROOT, "MyMapIsRich", "LICENSES")
QSOURCE = os.path.join(ROOT, "tools", "quests", "source")
SSOURCE = os.path.join(ROOT, "tools", "skins", "source")
SKINS_JSON = os.path.join(ROOT, "tools", "skins", "skins.json")
ZONES = os.path.join(ROOT, "MyMapIsRich_Guide", "Data", "Zones.lua")
# (3.2.0) La version du jeu installé, et celle des tables des recettes
GAME_BUILD = r"K:\World of Warcraft\.build.info"
RECIPES_VERSION = os.path.join(ROOT, "tools", "crafts", "source", "wowf", "version.txt")

# (depuis la 3.0.0, Skins, Gear et Crafts sont dans les modules Récolte, Équipement et Métiers)
FILES = [
    os.path.join(ROOT, "MyMapIsRich_Gathering", "Data", "Skins.lua"),
    os.path.join(DATA, "Quests.lua"),
    os.path.join(ROOT, "MyMapIsRich_Gear", "Data", "Gear.lua"),
    os.path.join(ROOT, "MyMapIsRich_Crafts", "Data", "Crafts.lua"),
    os.path.join(DATA, "Loot.lua"),
    os.path.join(ROOT, "MyMapIsRich_Guide", "Data", "Zones.lua"),
]


def questiedb_version():
    try:
        with open(os.path.join(DATA, "Quests.lua"), encoding="utf-8") as f:
            for line in f:
                m = re.search(r'build = "QuestieDB ([^"]+)"', line)
                if m:
                    return m.group(1)
    except OSError:
        pass
    return None


def skins_tag():
    try:
        with open(SKINS_JSON, encoding="utf-8") as f:
            j = json.load(f)
        return j.get("tag"), len(j.get("npcs", []))
    except (OSError, ValueError):
        return None, 0


def game_version():
    """La version de WoW Forever installée (la ligne « wowf » de .build.info), ou None"""
    try:
        with open(GAME_BUILD, encoding="utf-8", errors="replace") as f:
            for line in f:
                cols = line.rstrip("\n").split("|")
                if cols and cols[-1] == "wowf":
                    for c in cols:
                        if re.fullmatch(r"\d+\.\d+\.\d+\.\d+", c):
                            return c
    except OSError:
        pass
    return None


def recipes_version():
    try:
        with open(RECIPES_VERSION, encoding="utf-8") as f:
            return f.read().strip() or None
    except OSError:
        return None


def guessed_zones():
    """Les zones sans niveaux dans Levels.lua, prises de leurs quêtes par le Guide : [(carte, bas, haut, quêtes)]"""
    out, inside = [], False
    try:
        with open(ZONES, encoding="utf-8") as f:
            for line in f:
                if line.startswith("mod.ZoneLevels"):
                    inside = True
                    continue
                m = inside and re.match(r"^\s*\[(\d+)\] = \{ (\d+), (\d+) \}, -- (\d+)", line)
                if m:
                    out.append(tuple(int(x) for x in m.groups()))
    except OSError:
        pass
    return out


def sizes():
    return {p: os.path.getsize(p) if os.path.exists(p) else 0 for p in FILES}


def state():
    return {"questiedb": questiedb_version(), "skins": skins_tag(), "sizes": sizes()}


def run(title, args):
    """Une étape : sa sortie passe telle quelle ; vrai si elle a réussi"""
    print("\n=== %s ===" % title, flush=True)
    env = dict(os.environ, PYTHONIOENCODING="utf-8")
    r = subprocess.run([sys.executable] + args, cwd=ROOT, env=env)
    return r.returncode == 0


def squash(text):
    return re.sub(r"\s+", " ", text).strip()


def newest(folder, prefix, key):
    if not os.path.isdir(folder):
        return None
    names = [d for d in os.listdir(folder) if d.startswith(prefix) and key(d)]
    return os.path.join(folder, max(names, key=key)) if names else None


def version_key(prefix):
    def key(name):
        rest = name[len(prefix):]
        return tuple(int(x) for x in rest.split(".")) if re.fullmatch(r"[\d.]+", rest) else None
    return key


def skin_tag_key(name):
    m = re.fullmatch(r"v(\d{4})\.(\d{2})\.(\d{2})\.(\d+)", name)
    return tuple(int(x) for x in m.groups()) if m else None


def license_checks():
    """(nom, avis de la source, copie chez nous) : l'avis doit se trouver, mot pour mot aux blancs
    près, dans la copie"""
    out = []
    qdb = newest(QSOURCE, "QuestieDB-", version_key("QuestieDB-"))
    if qdb:
        out.append(("QuestieDB", os.path.join(qdb, "QuestieDB", "LICENSE.md"), "QuestieDB.txt"))
    q = newest(QSOURCE, "Questie-", version_key("Questie-"))
    if q:
        out.append(("Questie (liste noire)", os.path.join(q, "LICENSE.md"), "QuestieDB.txt"))
    fdb = newest(SSOURCE, "v", skin_tag_key)
    if fdb:
        out.append(("forever-db", os.path.join(fdb, "LICENSE-DATA.txt"), "ForeverDB.txt"))
        out.append(("Drop Tables", os.path.join(fdb, "LICENSE-DropTables.txt"), "ForeverDB.txt"))
    return out


def main():
    local = "--local" in sys.argv
    fetch = [] if local else ["--fetch"]
    before = state()

    # (3.2.0) les recettes, quand le jeu a changé
    game, recipes = game_version(), recipes_version()
    ok_recipes = True
    if game and recipes and game != recipes and not local:
        ok_recipes = run("0. Les recettes des métiers (le jeu est passé de %s à %s)" % (recipes, game),
                         ["tools/crafts/build_recipes.py", "--fetch"])

    ok_skins = run("1. Les bêtes à dépecer (forever-db)", ["tools/skins/build_skins.py"] + fetch)
    ok_quests = run("2. La base des quêtes (QuestieDB Forever)", ["tools/quests/build_quests.py"] + fetch)
    ok_guide = ok_quests and run("3. Les quêtes du Guide", ["tools/guide/build_guide.py"])

    after = state()
    print("\n=== Bilan ===")
    print("QuestieDB  : %s -> %s" % (before["questiedb"], after["questiedb"]))
    print("forever-db : %s (%d bêtes) -> %s (%d bêtes)" % (before["skins"] + after["skins"]))
    print("Recettes   : tables du jeu %s (jeu installé : %s)" % (recipes_version() or "?", game or "introuvable"))
    for p in FILES:
        a, b = before["sizes"][p], after["sizes"][p]
        jump = " <- saut de %+.0f %%" % ((b - a) * 100 / a) if a and abs(b - a) > a * 0.2 else ""
        print("  %-60s %8.0f Ko -> %8.0f Ko%s" % (os.path.relpath(p, ROOT), a / 1024, b / 1024, jump))

    print("\nLicences :")
    lic_ok = True
    for name, src, copy in license_checks():
        if not os.path.exists(src):
            print("  %-22s avis absent de la source (%s)" % (name, os.path.relpath(src, ROOT)))
            lic_ok = False
            continue
        with open(src, encoding="utf-8", errors="replace") as f:
            a = squash(f.read())
        with open(os.path.join(LICENSES, copy), encoding="utf-8", errors="replace") as f:
            b = squash(f.read())
        same = a in b
        lic_ok = lic_ok and same
        print("  %-22s %s" % (name, "inchangée" if same else "A CHANGÉ : comparer %s et LICENSES/%s"
                                                     % (os.path.relpath(src, ROOT), copy)))

    problems = []
    if not ok_recipes:
        problems.append("les recettes n'ont pas été reprises : celles d'avant sont gardées")
    elif game and recipes_version() and game != recipes_version():
        problems.append("les recettes datent du jeu %s, le jeu installé est en %s : relancer sans --local"
                        % (recipes_version(), game))
    for ui, lo, hi, n in guessed_zones():
        problems.append("zone sans niveaux, prise d'après ses quêtes : %d (%d quêtes, niveaux %d à %d) : "
                        "l'écrire dans MyMapIsRich/Data/Map/Levels.lua, avec sa source" % (ui, n, lo, hi))
    if not ok_skins:
        problems.append("forever-db : rien d'écrit, la liste des bêtes d'avant est gardée")
    if not ok_quests:
        problems.append("la base des quêtes n'a pas été refaite")
    elif not ok_guide:
        problems.append("le Guide n'a pas été refait")
    if not lic_ok:
        problems.append("une licence a changé ou manque : ne rien publier avant de l'avoir lue")
    if ok_quests and ok_guide and not local:
        with open(os.path.join(QSOURCE, "last_sync.txt"), "w", encoding="ascii") as f:
            f.write(datetime.date.today().isoformat())
    print("\n" + ("À voir :\n  - " + "\n  - ".join(problems) if problems else "Tout s'est bien passé."))
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
