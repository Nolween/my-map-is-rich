# My Map Is Rich — consignes pour Claude

Add-on World of Warcraft pour **WoW Forever** (client 1.16.x, `## Interface: 16001…16200`, Lua 5.1).
Une carte du monde d'un seul tenant, jouable à la souris et **à la manette**, avec itinéraires, lieux et partage en groupe.
Né d'un fork d'**OpenMap** 0.8.11 (MIT) auquel on a ajouté tout **OpenMap On Gamepad** 0.6.0. Depuis la 1.0.0, tout son code est le nôtre : c'est un addon de la famille « … Is Rich » (My Guild Is Rich, My Gamepad Is Rich, My Auction House Is Rich), dans `G:\Addons Wow Dev\`.

Le [README.md](README.md) décrit les fonctions et la structure, la [CHARTE.md](CHARTE.md) l'apparence. Ce fichier dit **comment travailler**.

## Langue et ton

- Répondre en **français**. Les commentaires du code neuf, le CHANGELOG, la CHARTE et les messages de commit sont en français.
- Le style de la maison : des phrases courtes et concrètes, sans jargon, qui disent **ce que voit ou fait le joueur** (« La Boussole dit l'étape… »). Pas d'anglicismes quand un mot français existe (« addon » et les noms de boutons de manette restent).
- Le code est indenté de **4 espaces**, ses commentaires en français (ceux de `Plus/Map/Art.lua` et `Close.lua`, portés d'OpenMap, ont été traduits). Les fichiers générés de `Data/Map/` gardent leurs commentaires anglais.

## Comment l'addon est rangé

| | |
|---|---|
| Code | `Plus/` : `Map/` (le moteur de la carte), `Layers/` (ses calques), `Pad/`, `Travel/`, `Goals/` (le registre des objectifs et ce qu'ils partagent) et `Path/` (le chemin, 1.9.0), `UI/`, `Data/`, `Locales/` ; les objectifs eux-mêmes sont dans les modules depuis la 3.0.0 |
| Espace de noms | `local _, root = ... ; local ns = root.Plus` en tête de **chaque** fichier ; `root` ne porte que les données de `Data/Map/` (et `root.Media`, posé par `Plus/Init.lua`) |
| Textes | `ns.L.CLE` (`Plus/Locales/`) |
| Sauvegardes | `MyMapIsRichPlusDB` (`ns.db`, défauts dans `DEFAULTS` de `Plus/Core.lua` ; la carte dans `ns.db.map`), `MyMapIsRichPlusCharDB` (`ns.char`, par personnage) |
| Données | `Data/Map/` (les tables de la carte) et `Media/Map/` (ses textures), tirées du jeu par les outils d'OpenMap |
| Modules | des sous-addons à côté de `MyMapIsRich/`, qu'on décoche dans la liste des AddOns : `MyMapIsRich_Guide` (1.5.0, la montée guidée) et depuis la 3.0.0 `MyMapIsRich_Dungeons`, `_Raids`, `_Crafts` (Métiers et l'Atelier), `_Gear` (Équipement) et `_Gathering` (la Récolte) ; leur registre est `Plus/Modules.lua` (`MO.ORDER`) |
| Grilles de marche | depuis la 1.7.0, deux sous-addons chargés à la demande (`MyMapIsRich_Nav0`, `MyMapIsRich_Nav1`, `## LoadOnDemand: 1`) : des données seulement, que `Plus/Travel/Nav.lua` charge (`C_AddOns.LoadAddOn`) quand un itinéraire en a besoin |

- Le reste de Plus atteint la carte **par `ns.Map`** ([Plus/Map/Api.lua](MyMapIsRich/Plus/Map/Api.lua)) et ses données **par `ns.Map.Data`** ([Plus/Map/Data.lua](MyMapIsRich/Plus/Map/Data.lua)), jamais par `root` ou un global.
- **L'ordre de chargement est celui du `.toc`** ([MyMapIsRich/MyMapIsRich.toc](MyMapIsRich/MyMapIsRich.toc)) : `Plus/Init.lua`, puis les données, puis le reste de Plus. Tout fichier ajouté s'y inscrit à sa place (une nouvelle langue avant `Plus\Locales\Init.lua`, un écran après `UI\Widgets.lua`…). Un fichier ajouté demande de **relancer le jeu** : `/reload` ne le charge pas.
- **Un module** (`MyMapIsRich_Guide/`, `_Dungeons/`, `_Raids/`, `_Crafts/`, `_Gear/`, `_Gathering/`) : son `.toc` dit `## Dependencies: MyMapIsRich`, `## Group: MyMapIsRich`, et a la **même version** que le cœur (`build.ps1` le vérifie et met tous les dossiers dans l'archive) ; un lien facultatif entre modules passe par `## OptionalDeps` (Raids → Gear, Crafts ; Crafts → Gathering) et se lit sous garde. Les fichiers du Guide commencent par `local _, mod = ... ; local ns = MyMapIsRich and MyMapIsRich.Plus`. Ceux des cinq modules de la 3.0.0 gardent l'en-tête du cœur (`local _, root = ... ; local ns = root.Plus`) : leur `Init.lua`, le premier de leur `.toc`, pose `mod.Plus = MyMapIsRich and MyMapIsRich.Plus`. Un module finit par `ns.Modules.Register(clé, { ... })` (pour les cinq : `Module.lua`, le dernier) ; un objectif s'inscrit lui-même (`ns.Goals.Register`), son écran aussi (`ns.ObjectiveScreens.Register`, au cœur : `UI/ObjectiveScreens.lua`). Le cœur ne l'appelle **que par `ns.Modules.Get(clé)`, `ns.Modules.Enabled(clé)` ou les tables qu'il pose (`ns.CraftGoal`, `ns.Gathering`…), toujours sous garde**, et marche sans lui ; rien du cœur ne lit un module au chargement (les modules se chargent après lui). Un nouveau module s'ajoute à `MO.ORDER` (avec `MODULE_<CLÉ>` et `MODULE_<CLÉ>_DESC` dans les 10 langues), à `$modules` de `build.ps1`, à `luacheck.yml`, aux jonctions du README et à l'étape « Ce que tu veux » du tutoriel, qui les lit dans `MO.ORDER`. Ses textes vont dans les Locales du cœur (préfixe `GUIDE_`), ses réglages dans `DEFAULTS` de `Plus/Core.lua`. Le sujet Modules de `/mmir` (Réglages › Mes quêtes et objectifs › Modules depuis la 3.4.0 ; la rubrique Objectifs avant, l'onglet Guide avant la 1.16.0) est au cœur : une ligne par module, qui le coupe ou le remet (`ns.Modules.SetEnabled` : `C_AddOns.EnableAddOn` / `DisableAddOn`, sans nom de personnage), et un seul « Recharger ».
- **Une grille de marche** (`MyMapIsRich_Nav0/`, `_Nav1/`) : un `.toc` `## LoadOnDemand: 1`, `## Dependencies: MyMapIsRich`, même version que le cœur ; son fichier commence par `local ns = MyMapIsRich and MyMapIsRich.Plus` (pas `...` : c'est un autre addon) et remplit `ns.Nav[continent]`. Rien d'autre que `Nav.lua` ne la lit ; sans elle, les marches suivent les routes et la ligne droite.
- Ne pas modifier : `Data/Map/` et `Media/Map/` (générés par les outils d'OpenMap), `MyMapIsRich_Nav0/` et `_Nav1/` (générés par `tools/nav`), `Plus/Data/` (généré par `tools/roads`, `tools/nav`, `tools/hazards`, `tools/teleports`, `tools/transit`, `tools/quests`, `tools/crafts`, `tools/skins`, `tools/dungeonroutes` et `tools/citymap`, voir le README ; `tools/skins` avant `tools/quests`, qui garde ses bêtes), `MyMapIsRich_Guide/Data/` (généré par `tools/guide/build_guide.py`, à relancer après chaque synchronisation des quêtes), et depuis la 3.0.0 les `Data/` des modules : `MyMapIsRich_Gear/Data/Gear.lua` et `MyMapIsRich_Crafts/Data/Crafts.lua` (`tools/quests`), `MyMapIsRich_Crafts/Data/Recipes.lua` (`tools/crafts`), `MyMapIsRich_Gathering/Data/Skins.lua` (`tools/skins`), `MyMapIsRich_Dungeons/Data/Encounters.lua` (`tools/encounters`). On régénère, on n'édite pas à la main. Les données venues d'ailleurs se synchronisent par la commande `/sync-donnees` (`tools/sync_donnees.py`) : la base des quêtes (`Plus/Data/Quests.lua`, avec Gear, Crafts et Loot) avec QuestieDB, les bêtes (`Skins.lua`) avec forever-db, puis le Guide. Nos corrections vont dans `tools/quests/forever_fixes.json`.

## D'où vient le code (OpenMap, de la 0.5.0 à la 1.0.0)

Le code d'OpenMap a été remplacé par le nôtre, une version par étape (le détail : [FEUILLE_DE_ROUTE.md](FEUILLE_DE_ROUTE.md)). Ce qu'il en reste à savoir :
- **Les anciennes sauvegardes** (`MyMapIsRichDB`, `MyMapIsRichCharDB`, celles de la carte d'OpenMap) restent déclarées dans le `.toc` et **ne s'effacent jamais** : chaque module en copie une fois ce que le joueur avait par `ns.Map.Migrate` ([Plus/Map/Settings.lua](MyMapIsRich/Plus/Map/Settings.lua) ; épingles, dessins, vols appris…). Un personnage secondaire migre à sa connexion : ces migrations restent.
- Un réglage de la carte se déclare avec sa valeur d'origine par `ns.Map.Settings.Own(clé, défaut)` dans le module qui s'en sert.
- `Plus/Map/Art.lua` (le dessin) et `Close.lua` (le zoom rapproché) sont le code d'OpenMap porté (MIT). Après la 1.2.0, ce qui ne servait qu'aux autres clients d'OpenMap en est parti : ils ne lisent que les tables de `Data/Map/`. On peut les simplifier encore, en vérifiant en jeu.
- Les dessins de Santiago Reyes, faits pour OpenMap, ont été retirés : on ne les remet pas.

## Traduction : les 10 langues, toujours

Tout texte vu par le joueur passe par `L` et existe dans les **10 langues du client** : `enUS` (référence), `frFR`, `deDE`, `esES` (sert aussi à `esMX`), `itIT`, `ptBR`, `ruRU`, `koKR`, `zhCN`, `zhTW`.
Aucune chaîne en dur dans le code, même pour un message de discussion ou une info-bulle.

**Dans `Plus/Locales/`** (le seul système de traduction depuis la 1.0.0 ; celui de My Guild Is Rich : `ns.AddLocale(code, { CLE = "texte" })`) :
- Une clé ajoutée l'est **dans les 10 fichiers dans le même changement**, à la même place (même section, même ordre que `enUS.lua`), traduite pour de vrai. Pas de « TODO », pas de copie de l'anglais.
- Les `%s` / `%d` gardent **le même ordre** que l'anglais (`string.format` n'a pas d'arguments numérotés).
- Ne se traduisent pas : les commandes (`/mmir lieux`), les noms de boutons et de touches (A, B, LB, RT, R3, View, F9…), « My Map Is Rich » et les noms des autres addons.
- Les clés gardent leur préfixe de rubrique : `HINT_`, `OPT_`, `TRAVEL_`, `HUD_`, `PLACES_`, `SHARE_`, `STATUS_`, `WHATSNEW_`…
- Les noms du jeu (zones, PNJ, objets) viennent de l'API du jeu, déjà traduits ; on ne les met pas dans les Locales.
- La longueur compte : l'allemand et le russe sont plus longs, le coréen et le chinois plus courts. Un bouton ou une colonne doit tenir en allemand.
- La police russe du jeu n'a ni `·`, ni `≈`, ni `•` (3.0.3) : les Locales les gardent (doublés au chargement en `ruRU`), le code écrit `ns.SEP`, `ns.DOT`, `ns.ABOUT`, `ns.BULLET`, jamais ces signes en dur (voir la CHARTE, « Le texte »).
- **Les 10 langues ont toutes leurs clés** (2113 en 3.6.0). Pour compter, lire toutes les clés d'une ligne : les 8 langues en rangent souvent plusieurs par ligne. `enUS` et `frFR` ont plusieurs blocs `ns.AddLocale` : une clé redéfinie dans un bloc plus bas remplace la première, alors une clé ne s'écrit qu'une fois. Une clé que le code ne lit plus se retire des 10 fichiers.

**Dans le `.toc`** : `## Notes` existe en anglais et en `Notes-xxXX` pour les 10 autres codes (`esMX` compris). Une fonction majeure ajoutée ou retirée se reporte dans les 11.

## Charte graphique

Tout écran neuf, et tout écran refait, suit [CHARTE.md](CHARTE.md) (la même que My Guild Is Rich, My Gamepad Is Rich et OpenMap On Gamepad). L'essentiel :
- **Aucune texture du jeu en fond** (`BasicFrameTemplate`, `UIPanelButtonTemplate`, `UIPanelScrollFrameTemplate`, marbre…) : des aplats et dégradés dessinés par l'addon.
- Brun très sombre, liserés d'un pixel, **or `#ffd100`** pour le titre, la sélection, ce qui est trouvé. La police est **Marcellus** (Rich UI, 1.8.0) : on écrit le nom d'une police du jeu `GameFont…` et `UI.Font` rend sa jumelle (or pour les libellés, blanc pour les valeurs, gris pour le secondaire) ; en russe, coréen et chinois, la police du jeu reste.
- **Une couleur se prend par sa clé** dans `UI.COLORS` (`UI.Fill`, `UI.Fade`, `UI.Border`, `UI.Tint`, `UI.OnTheme`), jamais en chiffres, sinon elle ne suit pas les 7 thèmes de Rich UI (Brun, Gris clair, Gris foncé, Bleu foncé, Vert foncé, Violet foncé, Rose). Seules l'or et les couleurs à sens (`good`, `bad`, pastilles de boutons) s'écrivent en chiffres.
- On construit avec les composants de [Plus/UI/Widgets.lua](MyMapIsRich/Plus/UI/Widgets.lua) (`UI.Inset`, `UI.Button`, `UI.NavButton`, `UI.Scroll`, `UI.Check`, `UI.KeyCap`, `UI.Coins`…) avant d'en écrire un nouveau. Un composant nouveau va dans `Widgets.lua` et dans le tableau des composants de la CHARTE.
- Panneaux séparés de 6 px (`UI.PAGE_GAP`), marges intérieures de 10 à 16 px, positions calculées depuis le panneau. Une liste vide dit pourquoi, en gris.
- Toutes les fenêtres venues d'OpenMap y sont passées : les épingles (0.7.0), la carte d'un donjon (0.10.0), le plateau de la plume (0.11.0).
- Toute règle nouvelle de la charte s'écrit dans CHARTE.md, en français.

## Règles du jeu (taint, combat, manette)

- **Rien n'est écrit dans les cadres de Blizzard** : seulement `hooksecurefunc` et `HookScript`. Pas de remplacement de fonction globale du jeu. Seules exceptions, dites en tête de leur fichier :
  - venue d'OpenMap, dans `Plus/Map/View.lua` : l'alpha du dessin de la carte du jeu (`ScrollContainer.Child`) et de son nom de zone, cachés sous notre vue et rendus à sa fermeture ;
  - depuis la 1.4.3, dans `Plus/Map/View.lua` : la place de la fenêtre de la carte du jeu (`WorldMapFrame`, `ClearAllPoints` / `SetPoint`), quand le joueur tire la carte réduite par sa liste des quêtes. Carte réduite et hors combat seulement ; ni `SetMovable` ni script posé sur elle. Depuis la 2.3.6, aussi sa taille (`SetScale`, la taille de la carte réduite de 70 à 200 % sans dépasser de l'écran, Réglages › Carte), carte réduite et hors combat ; nos cadres posés sur elle (la vue, le curseur de la manette, la croix sécurisée, la liste des quêtes) prennent l'échelle inverse. En plein écran et hors de nos continents, elle retrouve la sienne. `/mmir carte replacer` lui rend la place et la taille que le jeu lui donnait ;
  - depuis la 3.1.0, dans `Plus/Layers/MinimapTerrain.lua` (décidé par le joueur le 12 décembre 2026) : des textures et un masque créés **dans la minimap du jeu** (`Minimap:CreateTexture` au fond, `BACKGROUND`, et `Minimap:CreateMaskTexture`), le terrain des villes et des cavernes où le moteur de Forever la noircit. C'est la seule place sous ta flèche et ses points (une texture `OVERLAY` les cache, essayé en jeu). Rien d'autre n'est touché en elle ; sa forme se lit par un `hooksecurefunc` sur `SetMaskTexture` ;
  - depuis la 1.2.0, dans `Plus/UI/Tracker.lua` : le suivi des quêtes du jeu (`ObjectiveTrackerFrame`), mis à l'alpha 0 tant que le nôtre est actif, rendu (alpha 1) quand on le coupe. **Jamais de `Hide()` ni de `Show()`** : ses `OnHide` / `OnShow` tourneraient au nom de l'addon, contamineraient l'interface manette, et le jeu bloquerait `SetPreferredGamepadInteractTarget` (1.3.0). Rien n'est touché si le suivi d'EllesmereUI ou de Questie est actif (`TR.Rival()`).
- **Aucune fenêtre de l'addon dans `UISpecialFrames`** : l'interface manette de Forever la parcourt et bloquerait B au nom de l'addon. B ferme les fenêtres de l'addon par [Plus/Pad/Focus.lua](MyMapIsRich/Plus/Pad/Focus.lua). Une exception, gardée par décision du joueur (audit du 5 décembre 2026) et dite en tête de son fichier : les Nouveautés (`MyMapIsRichPlusWhatsNew`, [Plus/UI/WhatsNew.lua](MyMapIsRich/Plus/UI/WhatsNew.lua)), une fenêtre à part, jamais par-dessus la carte, qu'Échap ferme comme celles des autres addons. Aucune autre ne s'y ajoute. La fenêtre `/mmir` (`MyMapIsRichPlusFrame`, [Plus/UI/MainFrame.lua](MyMapIsRich/Plus/UI/MainFrame.lua)) en est sortie en 2.7.0 : devenue la fenêtre unique, elle s'ouvre aussi par-dessus la carte ; Échap la ferme par son propre capteur de touche (hors combat), comme le tutoriel.
- **La manette se prend par des raccourcis prioritaires** (`SetOverrideBindingClick` vers des boutons invisibles à nous, comme `Pad/Bindings.lua`), seulement les boutons utiles, hors combat, rendus à la fermeture. **Jamais par `EnableGamePadButton`** (ni `SetPropagateGamePadInput`) : le jeu exécute alors les autres boutons depuis le code de l'addon et bloque ensuite `SetPreferredGamepadInteractTarget` jusqu'au `/reload` (le tutoriel l'a refait en 1.2.x). **Jamais de `ToggleWorldMap` depuis l'addon** (ni `ShowUIPanel` / `HideUIPanel` de la carte) : son ouverture tournerait au nom de l'addon, et le jeu bloquerait `SetPreferredGamepadInteractTarget` plus tard (en retard : `ns.Risky` ne le voit pas ; la 2.8.1 a retiré les 12 qui restaient). On passe par `ns.MapOpener` ([Plus/UI/MapOpener.lua](MyMapIsRich/Plus/UI/MapOpener.lua)) : `Attach` sur un bouton qui ouvre la carte (un voile sécurisé clique le bouton « Carte du monde » du jeu), `NewSecure` / `Arm` pour un bouton A pris carte fermée, et `After(run)` pour l'action, qui attend `MAP_SHOW` et dit d'ouvrir la carte sinon. Seule exception de la même famille : `EnableGamePadStick` (les sticks seulement, jamais les boutons), sur la liste des quêtes de la carte (`UI/QuestPanel.lua`) et sur la roue (`UI/ActionBar.lua`), hors combat, rendu à `PLAYER_REGEN_DISABLED` et à la fermeture.
- **Une touche du jeu ne change que sur un geste du joueur, hors combat** (1.16.0) : la touche « Objectif » (`MYMAPISRICH_GOAL`) se choisit dans Réglages › Confort et manette › Ta touche Objectif de `/mmir` (avant la 3.4.0 L'essentiel, la carte Manette et clavier ; l'onglet Manette et touches avant la 2.4.0), au clavier, par `SetBinding` + `SaveBindings` ; jamais d'office, jamais en combat, et une touche déjà prise par le jeu demande « Remplacer ». Un bouton de manette ne se capture pas (ce serait `EnableGamePadButton`) : ConsolePort ou Steam Input lui font envoyer une touche du clavier.
- **En combat** (`InCombatLockdown()`) : pas de création ni de déplacement de cadres protégés, pas de changement de raccourcis ; on attend `PLAYER_REGEN_ENABLED`. La manette rend la main au jeu au début d'un combat.
- **Tout écran se joue à la manette** : ses éléments sont atteignables à la croix (focus de `Pad/Focus.lua`, `ns.Map.Cursor.AddRoot` pour les fenêtres sur la carte), A / B / X ont le même sens dans tous (3.6.0 : la règle des boutons est dans la CHARTE), et la barre d'aide (`UI/HintBar.lua`) annonce les boutons avec leurs pastilles (`UI/Glyphs.lua`). Le suivi des quêtes (`UI/Tracker.lua`) est l'exception voulue : hors de la carte, il ne fait qu'afficher (la manette est au jeu) ; ses gestes passent à la manette par la liste des quêtes de la carte et l'onglet Quêtes. De même pour le Guide dans le suivi des quêtes, carte fermée (1.5.2, demandé par le joueur) : à la souris ; à la manette, il est dans le panneau de droite de la carte quand l'objectif le montre (1.10.0 : montée guidée ; aussi sans objectif jusqu'à la 3.2.0, où « none » devient Classique et montre la liste des quêtes ; LT y ouvre Tes objectifs).
- **La veille** : si OpenMap ou OpenMap On Gamepad est activé, My Map Is Rich n'accroche rien (`ns.Conflict()` dans `Plus/Core.lua`). Tout nouveau point d'accroche passe par ce test.
- **Le Guide ne joue jamais à ta place** : il montre et emmène (les itinéraires, la file), il ne prend ni ne rend une quête, ne choisit pas de récompense (décidé en 1.5.0).
- **Les préfixes de messages entre joueurs ne changent pas** (`OpenMap`, `OMGPRoute`) : ils font passer épingles et destinations entre les trois addons (`OpenMapLoc`, les positions d'amis, est parti avec les amis en 0.5.0). Un format de message qui change reste lisible par les versions d'avant. L'avancée des quêtes du groupe (1.2.0, `Plus/Quests/Party.lua`) a son propre préfixe, `MMIRQuest`, entre joueurs de My Map Is Rich seulement.
- Les dépendances facultatives (Questie, My Gamepad Is Rich, Leatrix_Maps, Spoken…) se testent avant usage ; l'addon marche sans aucune. Spoken se prend seulement par sa porte publique (`Spoken/API.lua` : `IsCompatible(1)`, `HasStory` / `PlayStory` / `StopStory`, ses avis `AUDIO_CHANGED`), dans `Plus/UI/QuestPanel.lua`. `HasStory` et `PlayStory` choisissent un instant la quête dans le journal du jeu : sous `ns.Risky("SelectQuest")`, et la réponse de `HasStory` gardée par quête.
- Une API qui peut manquer sur Forever se teste (`if C_ChatInfo and C_ChatInfo.X then`) ou passe par `pcall`.
- Les globaux nouveaux sont préfixés `MyMapIsRich` ; tout le reste est `local`.

## Publier une version

Une version suit le schéma `X.Y.Z` (la première est la 0.1.0). Dans le même changement :
1. `## Version` dans [MyMapIsRich/MyMapIsRich.toc](MyMapIsRich/MyMapIsRich.toc) (c'est elle que lit `build.ps1`), **et la même** dans celui de chaque module ([MyMapIsRich_Guide/MyMapIsRich_Guide.toc](MyMapIsRich_Guide/MyMapIsRich_Guide.toc), et depuis la 3.0.0 `MyMapIsRich_Dungeons`, `_Raids`, `_Crafts`, `_Gear`, `_Gathering`) et de chaque grille de marche ([MyMapIsRich_Nav0/MyMapIsRich_Nav0.toc](MyMapIsRich_Nav0/MyMapIsRich_Nav0.toc), [MyMapIsRich_Nav1/MyMapIsRich_Nav1.toc](MyMapIsRich_Nav1/MyMapIsRich_Nav1.toc) : `tools/nav/build_nav.py` ne les écrit pas).
2. Une entrée `## X.Y.Z` **en tête** de [CHANGELOG.md](CHANGELOG.md), en français, pour le joueur : ce qui change et où le trouver.
3. La fenêtre Nouveautés ([Plus/UI/WhatsNew.lua](MyMapIsRich/Plus/UI/WhatsNew.lua)) : la version en tête de `NOTES` (5 au plus, on retire la plus ancienne) et sa clé `WHATSNEW_MMIR_X_Y_Z` **dans les 10 langues**.
4. Si l'onglet Découvrir change (un projet, un lien), [Plus/UI/Projects.lua](MyMapIsRich/Plus/UI/Projects.lua) se reporte dans les autres addons, qui ont le même fichier.
5. `.\build.ps1` écrit `..\Releases\MyMapIsRich\MyMapIsRich-<version>.zip`.
6. La version approuvée sur CurseForge, son post de mise à jour sur le Discord (voir « Le Discord des addons »).

Commits : seulement quand on le demande, sur le modèle `Version X.Y.Z : résumé en français` (ou une phrase en français pour un changement hors version).

## Le Discord des addons

Les cinq addons « … Is Rich » ont un Discord commun, le serveur **Cashandrick**, en français et en anglais : https://discord.gg/sSvyWUmXUU. Cette invitation n'expire jamais ; ne pas la supprimer. En jeu, elle est en haut de l'onglet Découvrir (`UI.DISCORD_URL` dans [Plus/UI/Projects.lua](MyMapIsRich/Plus/UI/Projects.lua), le même fichier dans tous les addons : si le lien change, le changer partout).

Les salons utiles : `my-map-is-rich` (le forum de cet addon : questions, idées, mises à jour), `bug-reports` (les bugs de tous les addons), `addons-news` et `addons-discussion`.

**À chaque version publiée, un post de mise à jour, sans attendre qu'on le demande** (demande de l'utilisateur, 2026-12-25) :
1. Attendre que CurseForge montre la version « Approved » : pas de post pour une version que les joueurs ne peuvent pas encore prendre, ni pour une version jamais publiée.
2. Regarder dans le forum `my-map-is-rich` que le post de cette version n'existe pas déjà.
3. Y créer un post « Version X.Y.Z » : le français d'abord, puis l'anglais ; ce que voit le joueur et où le trouver, tiré du CHANGELOG et des notes de CurseForge, depuis la dernière version annoncée ; `/reload` ou relancer le jeu ; le lien https://www.curseforge.com/wow/addons/my-map-is-rich-forever. Court, sans mention de rôle ni de tout le monde.
4. Dire à l'utilisateur que c'est posté, avec le titre.

Le post se fait par l'outil Discord de Claude (`discord-mcp`, le bot « Architecte ») : il crée des posts dans les forums, mais n'écrit pas dans les salons de texte comme `addons-news`. Il tourne sur le PC de l'utilisateur, l'application Claude ouverte. S'il n'est pas là : donner le texte prêt à coller, et le dire. Ne jamais demander, lire ni écrire son jeton.

Tout le reste (répondre à un membre, une annonce, changer ou effacer un post, toucher aux salons et aux rôles) demande l'accord de l'utilisateur.

## Vérifier

- Pas de Lua ni de luacheck sur ce poste : relire soigneusement les fins de blocs (`end`), les virgules des tables de Locales et les guillemets dans les traductions (une apostrophe typographique ou un `"` non échappé casse tout le fichier, donc toute la langue).
- [.luacheckrc](.luacheckrc) et [.github/workflows/luacheck.yml](.github/workflows/luacheck.yml) (repris de My Guild Is Rich) : GitHub vérifie la syntaxe à chaque envoi, données générées exclues. Les avertissements (globales, variables inutilisées) sont encore ignorés.
- Test en jeu par les jonctions décrites dans le README (`K:\World of Warcraft\_forever_\Interface\AddOns\MyMapIsRich`, `...\MyMapIsRich_Guide`, les cinq modules de la 3.0.0, `...\MyMapIsRich_Nav0` et `...\MyMapIsRich_Nav1`). Tester aussi **chaque module décoché** : aucune erreur, rien de lui à l'écran, Tes objectifs et Réglages › Modules justes ; et **les grilles décochées** : les itinéraires restent, aux routes. Diagnostics : `/mmir etat`, `/mmir sonde`, `/mmir sonde carte`, `/mmir sonde terrain`, `/mmir test`, `/mmir focus`, `/mmir carte status`, `/mmir carte temps` (qui a pris combien à la dernière ouverture de la carte et à la pire, et depuis la connexion ; depuis la 2.7.1 ses premières images une par une et l'image de l'ouverture coupée en trois : le jeu, nos crochets, l'affichage ; rangé à chaque ouverture dans `MyMapIsRichPlusDB.openTimes`, avec la première et le journal des 8 premières de la session : un `/reload` suffit pour le relire ; `/mmir carte temps nu` : la carte du jeu seule à l'ouverture suivante, mesurée de même, pour comparer ; `/mmir carte temps etapes` : la vue montrée couche par couche à l'ouverture suivante, chacune mesurée (`openTimes.stages`, Diag.lua) ; un rappel de `C_Timer` s'y nomme par `ns.Timing`, un calcul protégé qui doit pouvoir s'arrêter passe par `ns.Sliced`), `/mmir sonde memoire` (la mémoire après nettoyage, et les caches), `/mmir sonde processeur` (une minute de mesure de ce qui tourne en jouant : un script qui tourne souvent s'inscrit par `ns.MeterScript` ou `ns.Metered`), `/mmir guide sonde` et `/mmir guide pourquoi` (le Guide), `/mmir sonde boss` (les boss tués, leur butin, qui l'a eu, et ce que le jeu en a dit), `/mmir sonde equipement` (l'objectif Équipement : les caractéristiques que le jeu rend).
- Après un changement, dire au joueur s'il faut `/reload` ou relancer le jeu (fichier ajouté au `.toc`).

## Fichiers partagés avec les autres addons

Ces fichiers existent, presque identiques, dans My Guild Is Rich, My Gamepad Is Rich et OpenMap On Gamepad. Un changement de fond se signale pour être reporté ailleurs :
- `Plus/UI/Widgets.lua` (repris de My Auction House Is Rich) et la CHARTE ;
- `Plus/UI/Projects.lua`, `Plus/UI/DonateTab.lua` (onglet Découvrir) ;
- `Plus/UI/WhatsNew.lua` (fenêtre Nouveautés) ;
- `Plus/Locales/Locales.lua` (le système de traduction).

## Licences

My Map Is Rich est sous **GPL-3.0-or-later** (à cause des données de marche de Shortest Path Forever, de cjber). Le dessin de la carte, son zoom rapproché et ses données restent sous MIT (`LICENSES/OpenMap.txt`, détail dans `LICENSES/README.txt`), crédits d'OpenMap dans la fenêtre Crédits ([Plus/UI/Credits.lua](MyMapIsRich/Plus/UI/Credits.lua), un texte par langue : `CREDITS_TEXT`). Ace3 n'est plus livré depuis la 0.6.0, et sa licence est retirée. Ces fichiers ne se suppriment pas, et un code repris d'ailleurs ajoute sa licence et son crédit.
