"""Les bêtes à dépecer (MyMapIsRich/Plus/Data/Skins.lua), pour le calque Récolte, la
minimap et l'objectif Métiers (Plus/Goals/Gathering.lua, Plus/Goals/Crafts.lua).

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
OUT = os.path.join(ROOT, "MyMapIsRich", "Plus", "Data", "Skins.lua")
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
    bad = check(skin, odd, found)
    if bad:
        print("forever-db %s : la forme de la table « skin » a changé, rien n'est écrit." % tag)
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
    print("forever-db %s" % tag + (" (avant : %s, %d créatures)" % before if before else ""))
    print(OUT)
    print("  %d cuirs et peaux, %d créatures, %.0f Ko" % (len(skin), len(npcs), len(body.encode("utf-8")) / 1024))
    print(JSON_OUT)


if __name__ == "__main__":
    main()
