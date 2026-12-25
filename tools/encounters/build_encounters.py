"""Les rencontres des donjons : MyMapIsRich_Dungeons/Data/Encounters.lua, le numéro que le jeu donne
à chaque boss (DungeonEncounterID, celui d'ENCOUNTER_END) et son nom anglais, celui de
Data/Map/Places.lua. En jeu, le nom d'une rencontre arrive dans la langue du client : c'est par ce
numéro que MyMapIsRich_Dungeons/Kills.lua reconnaît un boss, et trouve son butin (Plus/Data/Loot.lua).

Source : la table DungeonEncounter du client de WoW Forever (produit « wowf » de Blizzard), exportée en
CSV par https://wago.tools. À refaire quand le jeu ajoute un donjon ou un boss :

    py tools/encounters/build_encounters.py

Les boss de Places.lua sans rencontre, et les rencontres sans boss, sont affichés.
"""

import csv
import io
import json
import os
import re
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PLACES = os.path.join(ROOT, "MyMapIsRich", "Data", "Map", "Places.lua")
OUT = os.path.join(ROOT, "MyMapIsRich_Dungeons", "Data", "Encounters.lua")
PRODUCT = "wowf"
URL = "https://wago.tools/db2/DungeonEncounter/csv?product=" + PRODUCT
BUILDS = "https://wago.tools/api/builds"


def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read().decode("utf-8")


def bosses():
    """{ mapID : [noms anglais] }, la table « bosses » de Places.lua."""
    with open(PLACES, "r", encoding="utf-8") as f:
        text = f.read()
    text = text[text.index("\tbosses = {"):]
    out = {}
    for m in re.finditer(r'\[(\d+)\] = \{ (".*?) \},?\n', text):
        out[int(m.group(1))] = re.findall(r'"([^"]+)"', m.group(2))
    return out


def main():
    version = json.loads(fetch(BUILDS))[PRODUCT][0]["version"]
    known = bosses()
    found = {}
    for row in csv.DictReader(io.StringIO(fetch(URL))):
        key = int(row["MapID"])
        if key in known:
            found.setdefault(key, {})[int(row["ID"])] = row["Name_lang"]
    lines = [
        "-- Généré par tools/encounters/build_encounters.py : ne pas modifier à la main.",
        "-- Les rencontres des donjons et des raids (Kills.lua) : le numéro qu'ENCOUNTER_END donne à un boss.",
        "-- Source : la table DungeonEncounter du client de WoW Forever %s (DB2, exportée par https://wago.tools) ;" % version,
        "-- le contenu du jeu appartient à Blizzard Entertainment.",
        "--   [mapID de l'instance] = { [numéro de la rencontre] = nom anglais du boss, celui de Data/Map/Places.lua }",
        "local _, root = ...",
        "local ns = root.Plus",
        "",
        "ns.EncounterData = {",
    ]
    for key in sorted(found):
        lines.append("\t[%d] = {" % key)
        for num in sorted(found[key]):
            name = found[key][num].replace("\\", "\\\\").replace('"', '\\"')
            lines.append('\t\t[%d] = "%s",' % (num, name))
        lines.append("\t},")
        for name in known[key]:
            if name not in found[key].values():
                print("  boss sans rencontre : %d, %s" % (key, name))
        for num, name in found[key].items():
            if name not in known[key]:
                print("  rencontre hors de Places.lua : %d, %s (%d)" % (key, name, num))
    for key in sorted(set(known) - set(found)):
        print("  donjon sans rencontre : %d" % key)
    lines.append("}")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("%s : %d donjons, %d rencontres (Forever %s)" % (
        os.path.relpath(OUT, ROOT), len(found), sum(len(x) for x in found.values()), version))


if __name__ == "__main__":
    main()
