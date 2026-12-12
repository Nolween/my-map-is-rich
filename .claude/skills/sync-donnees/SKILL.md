---
name: sync-donnees
description: Synchronise les données de My Map Is Rich venues d'ailleurs (les quêtes de QuestieDB Forever et la liste noire de Questie, les bêtes à dépecer de forever-db), régénère Quests, Gear, Crafts, Loot, Skins et le Guide, les vérifie et résume ce qui a changé. À lancer chaque jour (le crochet de fin de tâche le demande), quand une source publie une nouvelle version, ou avant de publier une version de l'addon.
---

# Synchroniser les données

Trois sources bougent souvent. My Map Is Rich en copie une partie dans `MyMapIsRich/Plus/Data/` (`Quests.lua`, `Loot.lua`) et, depuis la 3.0.0, dans les `Data/` des modules (`MyMapIsRich_Gear/Data/Gear.lua`, `MyMapIsRich_Crafts/Data/Crafts.lua`, `MyMapIsRich_Gathering/Data/Skins.lua`), et on ne modifie jamais ces fichiers à la main. Réponds en français.

| Source | Ce qu'on en tire | Outil | Licence (notre copie) |
|---|---|---|---|
| QuestieDB, base Forever (https://github.com/Questie/QuestieDB) | `Quests.lua`, `Gear.lua`, `Crafts.lua`, `Loot.lua` | `tools/quests/build_quests.py` | GPLv3 (`LICENSES/QuestieDB.txt`) |
| Questie : liste noire, fêtes, étiquettes corrigées (https://github.com/Questie/Questie) | les quêtes cachées, les élites | `tools/quests/questie_hidden.py`, lu comme des données | GPLv3 (fin de `LICENSES/QuestieDB.txt`) |
| forever-db (https://github.com/foreverfraddons/forever-db) : tables `skin`, `obj`, `spw`, `spm`, `umaa`, `umap`, `nfac` (3.2.0) | `Skins.lua` : quelle bête donne quel cuir ; `tools/skins/pools.json` : les bancs de poissons, que la base des quêtes reprend ; `tools/skins/factions.json` : la faction des PNJ que QuestieDB ne donne pas | `tools/skins/build_skins.py` | GPL v3, et Drop Tables en CC BY-SA 4.0 (`LICENSES/ForeverDB.txt`) |

Le Guide (`MyMapIsRich_Guide/Data/Zones.lua`, `tools/guide/build_guide.py`) se refait d'après la base des quêtes.

Les recettes (`tools/crafts`, tables du jeu de wago.tools) ne changent qu'avec le jeu : depuis la 3.2.0, la commande les reprend quand la version du jeu installé (`K:\World of Warcraft\.build.info`, ligne `wowf`) n'est plus celle de `tools/crafts/source/wowf/version.txt`. Les données de Shortest Path Forever (`tools/roads`, `nav`, `hazards`, `teleports`, `transit`) ne font pas partie de cette commande.

## Étapes

1. **Lancer la commande**, depuis la racine du dépôt :
   ```
   py tools/sync_donnees.py
   ```
   Elle fait tout dans l'ordre et s'arrête à la première étape qui échoue, sauf la première.
   0. **Les recettes**, seulement quand le jeu a changé de version (`tools/crafts/build_recipes.py --fetch`) : ses tables vont dans `tools/crafts/source/wowf/`, puis `MyMapIsRich_Crafts/Data/Recipes.lua` et `tools/crafts/items.json`, que l'étape 2 lit.
   1. **Les bêtes.** La plus récente étiquette datée de forever-db (`vAAAA.MM.JJ.N`, plusieurs par jour) est téléchargée dans `tools/skins/source/`, un dossier ignoré par git. Le fichier n'est jamais exécuté : ses lignes sont lues par une expression régulière. L'outil vérifie d'abord la forme de la table : la table `skin` existe, ses lignes sont des paires créature et chance, il y a au moins 20 cuirs et 300 créatures, et le Cuir léger, les Débris de cuir abîmé et la Peau légère ont des bêtes. Il lit aussi les bancs de poissons : leurs yards du monde, placés sur la carte de leur zone par la table du jeu `umaa`. Il faut au moins 40 cartes placées et 800 points de bancs (1 439 en décembre 2026), et aucun ne doit tomber hors des cartes connues. Depuis la 3.2.0, il lit aussi la table `nfac` (la faction de plus de 5 000 PNJ, « A », « H » ou « AH »). Si la forme a changé, il n'écrit rien et dit pourquoi. La commande continue alors avec les listes d'avant (`tools/skins/skins.json` et `pools.json`).
   2. **Les quêtes.** La dernière archive Forever de QuestieDB et la dernière version de Questie sont téléchargées dans `tools/quests/source/`. La base est écrite avec les bêtes de l'étape 1 (les créatures de `skins.json` gardent leurs points et leurs niveaux) et les bancs de poissons. Puis `Gear.lua`, `Crafts.lua` et `Loot.lua`. Si la version est déjà là, l'outil le dit et régénère quand même : `forever_fixes.json` a pu changer.
   3. **Le Guide.** `MyMapIsRich_Guide/Data/Zones.lua`. Une quête prise dans une capitale y est rangée dans la zone où elle se fait. Une carte d'au moins 10 quêtes sans niveaux dans `MyMapIsRich/Data/Map/Levels.lua` (ni ville, ni continent) y reçoit les niveaux de ses quêtes (`mod.ZoneLevels`) : c'est une zone nouvelle de Forever.

   La commande se termine par un **bilan** :
   - les versions avant et après (QuestieDB, l'étiquette de forever-db et son nombre de bêtes), et celle des tables des recettes à côté de celle du jeu installé ;
   - la taille de chaque fichier écrit, avec « saut de N % » au-delà de 20 % ;
   - les licences : chaque avis de la source est cherché, mot pour mot aux blancs près, dans notre copie de `MyMapIsRich/LICENSES/` ;
   - « Tout s'est bien passé », ou « À voir » avec la liste des problèmes. Depuis la 3.2.0, « À voir » dit aussi les **zones sans niveaux** prises d'après leurs quêtes, et des recettes plus vieilles que le jeu.

   Quand les quêtes et le Guide sont faits (téléchargement compris), la date du jour va dans `tools/quests/source/last_sync.txt`. Le crochet de fin de tâche (`.claude/hooks/check-quests-sync.sh`) s'en sert pour relancer cette commande une fois par jour. `py tools/sync_donnees.py --local` refait tout sans rien télécharger, et n'écrit pas la date.

2. **Vérifier**, dans la sortie de chaque étape.
   - **La syntaxe Lua 5.1** des six fichiers écrits. Il n'y a pas de Lua sur ce poste : compile-les avec `lupa.lua51` (`loadstring`, sans les exécuter). lupa est installé dans `G:\Addons Wow Dev\MyMinigameIsRich\.venv`.
   - **Les points hors des cartes connues** restent à 0 ou presque. Sinon, QuestieDB a ajouté des zones absentes de `support/Forever/Zones/areaIdToUiMapId.lua` : signale-le.
   - **La liste noire de Questie** : la ligne « liste noire de Questie : N quêtes, M valeurs illisibles ». M reste à 0. Sinon, une expression nouvelle est apparue dans `QuestieQuestBlacklist.lua` : montre-la et propose de l'ajouter à la grammaire de `questie_hidden.py`, sans jamais exécuter le fichier.
   - **Les étiquettes de Questie** : la ligne « étiquettes de Questie : N quêtes (E élites), M valeurs illisibles ». M reste à 0, avec la même conduite que pour la liste noire. E tourne autour de 630.
   - **L'XP des quêtes** : la ligne « XP des quêtes : N quêtes sur M ». N tourne autour de 4 700. Une forte baisse veut dire que les fichiers `support/Forever/QuestXP/` ont changé de forme.
   - **Le butin** : les « boss non trouvé » de `Loot.lua`. Un nom changé se corrige dans `tools/quests/loot_bosses.json`. Les boss des donjons propres à Forever que QuestieDB n'a pas encore restent dans cette liste, c'est normal.
   - **Les bancs** : la ligne « N sortes de bancs, M points (K hors des cartes connues) ». M tourne autour de 1 400 ; K reste à 0. Sinon, une carte manque dans `umaa` ou ses coins ont changé : montre lesquels.
   - **Les bêtes** : leur nombre bouge peu d'une étiquette à l'autre, quelques créatures de plus. Si forever-db a refusé d'écrire, montre les raisons données. Ouvre la table `skin` de la nouvelle version (`tools/skins/source/<étiquette>/ForeverDB*.lua`) et propose la correction de `read_skin` ou de `check` dans `build_skins.py`, sans rien publier.
   - **Un saut de taille** de plus de 20 % se signale.
   - **Les factions** : la ligne « faction des PNJ sans celle de QuestieDB : N de forever-db, M donneurs amicaux aux deux ». M tourne autour de 60. S'il monte beaucoup, QuestieDB a perdu des factions : signale-le.
   - **Une zone sans niveaux** (le bilan la dit) : cherche ses niveaux (la page de la zone sur le Warcraft Wiki, ou la recherche de groupe du jeu) et propose de l'écrire dans `MyMapIsRich/Data/Map/Levels.lua`, avec sa source en commentaire. En attendant, le Guide prend ceux de ses quêtes.
   - **Le format de QuestieDB.** S'il a changé (une erreur du décodeur `tools/quests/questiedb.py`, une clé `X-…` absente, des champs déplacés dans `src/meta/*Meta.lua` de l'archive), arrête-toi, explique ce qui a changé et propose la correction du décodeur, sans rien publier.

3. **Les licences.** Si le bilan dit « A CHANGÉ » pour une source :
   - montre ce qui diffère entre l'avis de la source et notre copie ;
   - **demande avant de continuer** : la copie de leurs données repose sur leur accord, sous GPLv3 et sous CC BY-SA 4.0 pour Drop Tables ;
   - si le joueur accepte, remplace l'ancien avis par le nouveau dans le fichier de `LICENSES/`.

   Les crédits de la fenêtre Crédits (`CREDITS_TEXT`, dans les 10 langues) doivent garder « Forever Drop Tables contributors » et son lien.

4. **Le résumé**, pour le joueur :
   - l'ancienne et la nouvelle version de QuestieDB, l'ancienne et la nouvelle étiquette de forever-db ;
   - ce qui a changé dans les comptes (quêtes, PNJ, objets, points, bêtes) ;
   - les nouvelles cartes s'il y en a (compare la liste des cartes avec `git diff --stat` et le fichier d'avant) ;
   - le rappel qu'il faut **`/reload`** en jeu pour voir les changements : aucun fichier n'est ajouté au `.toc`.

## Ce qu'on ne fait pas

- **Ne pas committer**, sauf si le joueur le demande. Le message est alors `Données : QuestieDB x.y.z, forever-db vAAAA.MM.JJ.N`, avec la mention de co-auteur habituelle.
- **Ne pas changer la version de l'addon ni le CHANGELOG**, sauf si le joueur prépare une version : la procédure « Publier une version » de CLAUDE.md s'applique alors.
- **Ne pas reprendre les chances de butin** : celles de QuestieDB (`support/*/DropTables`) viennent de Wowhead, et celles de forever-db restent de côté. On ne garde que les numéros.
- **Ne pas prendre d'autres tables de forever-db** sans l'avoir décidé avec le joueur (`nfac` l'a été en 3.2.0). Ses quêtes sont une copie moins complète de QuestieDB.
- **Ne jamais utiliser le nom ni le logo de Questie** pour My Map Is Rich.
