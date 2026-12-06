# My Map Is Rich

Une carte du monde d'un seul tenant pour **WoW Forever**, toutes les zones assemblées, aussi pratique à la souris qu'**à la manette**. On passe d'une zone à la suivante en dézoomant, et on y trace le trajet le plus rapide jusqu'à n'importe quel point.

My Map Is Rich réunit dans un seul addon :
- **la carte d'[OpenMap](https://github.com/openmap-world/openmap)** 0.8.11 : la carte assemblée, ses icônes (donjons, maîtres de vol, bateaux, PNJ de ville), les épingles, la plume, les cartes de donjon… Son code est sous licence MIT, merci à ses auteurs. De la 0.5.0 à la 1.0.0, il a été remplacé pas à pas par celui de My Map Is Rich (voir « Comment c'est fait ») ;
- **tout [OpenMap On Gamepad](https://github.com/Nolween/openmap-on-gamepad)** 0.6.0 : la manette sur la carte, les itinéraires, la flèche GPS (devenue la Boussole), la file (devenue ton chemin), la roue, les lieux et la recherche, le partage avec le groupe.

## La 2.0 : un objectif, un chemin

Depuis la 2.0.0, **tu choisis un objectif, l'addon te trace un chemin**. Un seul objectif à la fois (`Plus/Goals/`) : Niveau · montée guidée (le module Guide), Niveau · quêtes libres, Donjon, ou Aucun (le suivi des quêtes du jeu). Ton chemin (`Plus/Path/`) met tes étapes, puis celles de l'objectif, et le trajet les suit d'une étape à l'autre ; on le voit sur la carte (le calque Ton chemin), dans le panneau de droite (Ta route) et dans le suivi des quêtes, sous la minimap, avec la Boussole. Les écrans suivent les maquettes de la 2.0 (le détail, version par version, est dans le [CHANGELOG](CHANGELOG.md) et la [feuille de route](FEUILLE_DE_ROUTE.md)).

Depuis la 2.1.0, l'objectif **Équipement** (`/mmir equipement`) : `Plus/Goals/Gear.lua` (ce que tu portes, ta spécialisation, le gain de chaque objet, ses sources, ta liste ★ dans `ns.char.gearWish`, dont les objets que tu n'as pas sont les étapes), `Plus/Goals/GearWeights.lua` (notre table : ce que chaque classe porte, le poids des caractéristiques par spécialisation) et `Plus/UI/GearScreen.lua` (l'écran en trois colonnes). Ses données, `Plus/Data/Gear.lua` (les armes et armures qui ont une source : niveau requis, niveau d'objet, classe, sous-classe, qui les lâche, qui les vend, quelle quête les donne), sont générées par `tools/quests/build_quests.py` avec la base des quêtes, qui garde aussi leurs PNJ ; l'emplacement et les caractéristiques viennent du jeu (`GetItemInfoInstant`, `GetItemStats`). `/mmir sonde equipement` montre ce que le jeu en dit. Depuis la 2.1.1, l'objectif a son panneau sur la carte (`Plus/UI/GearPanel.lua`, la vue « gear » de `UI/QuestPanel.lua` : ta liste rangée par endroit) et son mode dans le suivi (`UI/Tracker.lua` : ta prochaine amélioration, ta liste, « Aussi pour toi », `GG.Upgrades`). Depuis la 2.1.2, `Plus/Goals/Prices.lua` relève les prix de l'hôtel des ventes des objets de tes listes quand tu les regardes (`C_AuctionHouse.GetBrowseResults`, `GetItemSearchResultInfo`, `GetCommoditySearchResultInfo` : rien n'est demandé au serveur), dans `MyMapIsRichPlusDB.prices["Royaume-Faction"]` ; l'Équipement en fait une source.

Depuis la 2.2.0, l'objectif **Métiers** (`/mmir metiers`) : `Plus/Goals/Crafts.lua` (tes métiers lus à l'ouverture de leur fenêtre, `C_TradeSkillUI`, dans `ns.char.crafts` ; le plan pas à pas ; ce qu'il faut réunir ; les sources) et `Plus/UI/CraftScreen.lua` (l'écran). Ses données, `Plus/Data/Crafts.lua` (où trouver chaque composant : qui le lâche, les filons et plantes qui le donnent, qui le vend), sont générées par `tools/quests/build_quests.py`, qui garde aussi ces filons et plantes, avec leurs points, dans la base des quêtes. Depuis la 2.2.1 : `Plus/Goals/Gathering.lua` (les nœuds de récolte reconnus par leur nom anglais, le niveau qu'ils demandent, ta couleur, les plus proches, le maître d'un métier), le calque Récolte (`Plus/Layers/Gathering.lua`), le panneau de la carte (`Plus/UI/CraftPanel.lua`, la vue « craft » de `UI/QuestPanel.lua`) et le mode Métiers du suivi (`UI/Tracker.lua`). Depuis la 2.3.2, le plan prend toutes les recettes du métier, pas seulement les tiennes : `Plus/Goals/CraftPlan.lua` (point par point, la recette qui coûte le moins par point ; les tranches « 245 › 260 » ; les rangs du maître ; les recettes à apprendre, première étape du chemin), d'après `Plus/Data/Recipes.lua` (voir « Les recettes des métiers »). Depuis la 2.3.3, ce qu'enseigne un maître se lit dans sa fenêtre (`CP.ReadTrainer`, gardé dans `MyMapIsRichPlusDB.craftTrainers`), et le suivi montre tout le plan, les composants sous chaque recette : un clic sur l'un d'eux lance le chemin vers le plus proche endroit où le ramasser (`CG.GoGet`). Depuis la 2.3.4, l'objectif dit quoi faire maintenant (`CG.Now` : apprendre, réunir, fabriquer ; le fournisseur `Here`, lu par la Boussole), la tournée va jusqu'au prochain passage obligé chez le maître, rangée par arrêt (`CG.Courses`), et l'Atelier (`Plus/UI/Workbench.lua`) se pose contre la fenêtre du métier, avec Fabriquer (`C_TradeSkillUI.CraftRecipe`, sur le clic du joueur). En Métiers, Équipement et Raid, les calques de quêtes s'effacent (`Goals.HidesQuests`).

Depuis la 2.3.0, l'objectif **Raid** (`/mmir raid`) : `Plus/Goals/Raid.lua` (les raids de la carte ; ta liste par raid, `ns.char.raidGoal`, qui part des préréglages de ta classe et de ta spécialisation et des protections du raid ; les soirées ; ce que tu as ; les sources : toi-même par tes métiers lus, puis celles des composants de `Goals/Crafts.lua`) et `Plus/UI/RaidScreen.lua` (l'écran). Depuis la 2.3.1, son panneau sur la carte (`Plus/UI/RaidPanel.lua`, la vue « raid » de `UI/QuestPanel.lua` : tes courses par arrêt) et son mode dans le suivi (`UI/Tracker.lua`).

Après la 2.3.4 (le bilan « en joueur » du 6 décembre, pas encore dans une version) : en Donjon, Équipement, Métiers et Raid, le journal du jeu (L, sa croix droite) montre tes quêtes par-dessus le panneau de l'objectif (`QP.ListOver`, un second appui ou B y revient), `/mmir chemin` et le lien « Ton chemin » (tes étapes à toi, `Path.Mine`) y passent aussi ; les boutons de la quête s'effacent avec les repères (`Goals.HidesQuests`) ; « Régler › » à la manette, carte fermée, ouvre d'abord la carte (`Goals.OpenSettings`) ; « Au démarrage : Aucun » ne joue qu'à la connexion, pas au `/reload` ; les boutons suivent la règle (A agir, Y itinéraire, View au chemin, X taille de la carte, LT Objectif), voir le tableau « À la manette ».

Depuis la 2.6.0, **ton chemin reste propre** : changer d'objectif vide tes étapes à toi et arrête le trajet en cours (`Plus/Path/Path.lua`, à l'avis `GOAL`), et **Annuler** les remet pendant 10 s (`Path.Undo`, `Path.Cleared`, l'avis `PATH_CLEARED`) ; **Vider** (`Path.Clear`, `/mmir chemin vider`) est en vue dans le panneau de la carte et dans Tes objectifs (`UI/GoalPicker.lua`), qui dit aussi la première étape de chaque objectif : le choisir, c'est partir. Le panneau de la carte commence par **Maintenant** (`Plus/UI/NowCard.lua`) : l'étape en cours, sa flèche (celle de la Boussole, `CO.Now`, `CO.Angle`), sa distance et pourquoi. **La carte réduite est une fenêtre** (`Plus/UI/MapWindow.lua`) : posée sur celle du jeu, quatre bandes autour de notre vue (jamais dessus), avec sa barre de titre, le panneau de droite dedans, la barre d'aide au pied et une poignée au coin (la taille 70-200 %) ; rien n'est écrit dans la fenêtre du jeu de plus qu'avant. Les textes ne disent plus que deux mots : **objectif** et **chemin** (« Y aller », « Suivre ce donjon »…).

## La carte plein écran

Depuis la 0.2.0, M (ou le bouton carte de la manette) ouvre la carte **en plein écran**, à la souris comme à la manette (ou **réduite** : le bouton en haut à droite, ou X à la manette, passe de l'un à l'autre ; réduite, le jeu reste visible, le personnage peut bouger, et la carte se joue de la même façon ; depuis la 2.6.0, c'est une fenêtre : la zone et Fermer dans sa barre de titre, le panneau de droite à côté de la carte, la barre d'aide au pied, une poignée au coin pour sa taille) :
- en haut à gauche, la zone sous le curseur ;
- en haut au milieu, **Aller à…** (LB, Ctrl+F), qui s'ouvre sur la carte ;
- en haut à droite, Me localiser, Me suivre, les réglages de la carte (Réglages › Carte de `/mmir`), Plein écran / Carte réduite et Fermer (sur la carte réduite, Fermer est dans la barre de titre) ;
- à gauche, sous la zone, **le rail des calques** (donjons, maîtres de vol, bateaux et zeppelins, quêtes, citadins, groupe, épingles, dessins) : un clic affiche ou cache un calque, un clic droit (ou Y) ouvre le panneau des calques et leurs détails (en haut, depuis la 2.4.0, **Style : …** règle tous les calques d'un coup : Épurée, Équilibrée, Complète ; « Personnalisée » quand un calque a changé) ; dessous, un bouton pour les maîtres de vol découverts seulement, et un pour les réglages de la carte ; une carte réduite trop basse garde les boutons qui tiennent, les réglages toujours en dernier ;
- dans le calque des quêtes, **les marqueurs de quêtes**, tirés de la base des quêtes de l'addon (sans Questie) : les monstres à tuer, les objets à utiliser, ceux qui lâchent les objets à ramasser, le « ? » où rendre une quête finie, le « ! » des quêtes que tu peux prendre (selon ta race, ta classe, ton niveau et les quêtes déjà faites) ; chacun a son interrupteur dans les détails du calque, et LT / RT les parcourent à la manette. Les détails du calque disent aussi :
  - **les camps** : les apparitions proches d'un monstre font une seule icône, et **les zones de chasse** sont tracées autour ;
  - depuis la 2.4.0, **trois niveaux** en tête des détails du calque : les miennes (objectifs, où rendre, zones de chasse, camps), aussi celles à prendre (+ à prendre, de donjon, bientôt prêtes), tout (+ les grises, toutes les zones) ;
  - **les autres estompées** quand tu choisis une quête dans la liste (sa fiche, ou la manette sur elle) ;
  - **les quêtes bientôt prêtes** (un ou deux niveaux, ou une étape avant) : un « ! » violet et pâle ;
  - **les quêtes de donjon et de raid** : un « ! » orange, montrées par défaut, cachées en décochant « ... donjons et raids compris » ;
  - **aussi sur la minimap**, **aussi dans les info-bulles** (un monstre, un PNJ, un objet dit sa quête et où tu en es), **des icônes sur les plaques de nom** (une épée, un sac, « ! », « ? ») ;
  - **les boutons de la quête** : l'objet de quête à utiliser et le monstre à cibler (le viseur), à l'écran (Maj+glisser pour les déplacer) et par deux raccourcis du jeu ; une case pour chacun depuis la 1.7.2 ; effacés en Métiers, Équipement et Raid, comme les repères des quêtes ;
- un « ! » dit ce que sa quête a de particulier (de ta classe, de donjon ou de raid : un « ! » orange, répétable : un « ! » bleu, « Chaîne 2/5 ») ; sa fiche (A, ou un clic) a **Cacher ce marqueur**, et Réglages › Carte de `/mmir` rend les quêtes cachées. Une quête que la base ne connaît pas est **apprise** quand tu la prends (son « ! » pour tes autres personnages), et un « ! » qu'un PNJ dément s'efface ;
- à droite, **tes quêtes**, toujours affichées (à la manette, la croix du jeu y amène, et la manette passe alors dans la liste, où la croix va de quête en quête ; B, RT ou la croix gauche reviennent à la carte) : chaque quête avec ses objectifs dessous (depuis la 2.3.3 ; la croix les saute), par zone ou les plus proches, une case au début de chaque ligne, d'or quand la quête est suivie (un clic dessus, ou A dans sa fiche : suivre ou ne plus suivre), la fiche d'une quête (A ou un clic : ses objectifs, son histoire, ses récompenses, comme dans le journal du jeu), l'itinéraire, le chemin, suivre, et à la souris partager et abandonner (à la manette, son menu) ; Y ou un clic droit sur une quête ouvre **son menu**, sans passer par la fiche : voir la quête, itinéraire, file, suivre, partager, lien dans la discussion, abandonner (après confirmation), et toutes les quêtes grises d'un coup ; la fiche montre aussi **la chaîne** de la quête (les étapes faites, la suivante et qui la donne) ; avec **Spoken** (facultatif) et son paquet de voix, une quête qu'il double se **lit à voix haute** : le haut-parleur de sa ligne (doré pendant la lecture, un clic arrête), Écouter dans sa fiche, ou Écouter dans son menu (le chemin de la manette) ;
- ta flèche, grande et entourée d'un halo doré qui pulse doucement, pour te trouver d'un coup d'œil ;
- en bas à droite, tes coordonnées et celles du curseur ; au bord, « Toi » quand ta flèche sort de la vue ;
- en bas, la barre d'aide : les boutons de la manette, ou les clics et les touches à la souris.

Carte ouverte en plein écran (hors combat), le personnage ne bouge pas : les touches de déplacement font glisser la carte. À la manette, le stick gauche non plus : tant que la carte n'a pas son curseur (la croix gauche du jeu le lui donne), la manette est dans tes quêtes, dès l'ouverture, et le stick y va de quête en quête. Carte réduite, il bouge comme d'habitude.

À la souris : clic gauche choisir ou zoomer, clic droit dézoomer, molette zoom, glisser pour déplacer, Maj+clic itinéraire, Ctrl+clic au chemin, Alt+clic le menu des actions, clic du milieu me localiser, Échap ou M fermer. La carte réduite se déplace en tirant sa liste des quêtes (clic gauche tenu, hors combat) ; elle garde sa place, et `/mmir carte replacer` la rend au jeu. Sa taille se règle de 70 à 200 % (Réglages › Carte), sans jamais dépasser de l'écran : la carte grandit, pas ses textes, et la liste des quêtes prend toute sa hauteur.

Une icône choisie (A, ou un clic) ouvre **sa fiche**, sous la zone : ce qu'est le point, le temps pour y aller et par où, et quoi faire (itinéraire, file, l'action de l'icône, poser une épingle, envoyer au groupe). Itinéraire (Y) en montre d'abord **l'aperçu** : le temps, l'arrivée, **les trois styles de marche** avec leur durée (Le plus rapide, Équilibré, Routes ; celui du réglage en tête ; A sur un style le choisit, A de nouveau part avec lui), chaque étape ; Partir (A), la file (View), Annuler (B). R3 et Maj+clic partent tout de suite, au style du réglage.

Les styles de marche reprennent les chiffres de [Polestar](https://github.com/fitzforge/polestar) : un pas coûte sa longueur fois le prix du terrain où il entre.

| Terrain | Le plus rapide | Équilibré (le défaut) | Routes |
|---|---|---|---|
| Normal | 1 | 1 | 1 |
| Route | 1 | 0,8 | 0,5 |
| Pente douce | 1 | 1,3 | 1,6 |
| Pente raide | 1,2 | 2,5 | 4 |
| Intérieur (bâtiment, grotte) | 2 | 2 | 2 |
| Intérieur d'une capitale | 1 | 1 | 1 |

L'eau compte trois fois, en plus de la lenteur de la nage, et une ville de l'autre faction vingt fois (sauf celle du départ ou de l'arrivée). Le style choisi dans l'aperçu reste celui de l'itinéraire, jusqu'après un `/reload`. Changer le réglage (« Itinéraires », dans L'essentiel) recalcule l'itinéraire en cours qui le suit.

Les règles du voyage reprennent aussi celles de Polestar :
- **les vols** : un vol jamais mesuré compte sa longueur à 30 yards par seconde, plus 2 s par saut ; décoller compte 4 s pour choisir le chemin, pas dans le temps annoncé ;
- **les téléportations de classe** (mage vers les capitales, avec une rune de téléportation ; Reflet-de-Lune du druide) partent du départ : leur temps est ce qu'il reste de leur recharge plus l'incantation, elles comptent une minute de plus pour choisir le chemin, ne sont gardées que si elles font gagner un cinquième du trajet, et jamais vers la zone où tu es ;
- **les zones trop hautes pour toi** : un yard y compte trois fois si son plus bas niveau a 4 niveaux de plus que toi, vingt fois au-delà de 10 (trois fois seulement sur une route qui la traverse, jusqu'à 20 niveaux d'écart) ; celle du départ et celle de l'arrivée ne comptent pas, et un niveau de plus refait l'itinéraire ;
- **la stabilité** : un recalcul en chemin ne change de vols, de bateaux ou de téléportations que s'il fait gagner 20 s ;
- **« Plus rapide si tu avais le vol de… »** : un trajet sans vol de plus de 2 min, refait comme si tous les vols de ta faction étaient appris ; s'il gagne plus de 30 s par un maître de vol que tu n'as pas, l'aperçu le dit.

La pierre de foyer n'est plus dans les itinéraires depuis la 1.4.0.

**Les longues marches** (plus de 900 yd à vol d'oiseau) passent d'abord par un graphe des passages entre tuiles de la grille (533 yd de côté) : il donne les tuiles par où aller, et le chemin exact se cherche dans ces tuiles et leurs voisines. Hors du jeu, sur des marches de 4 000 à 10 000 yd (Marche de l'Ouest → Baie-du-Butin, Hurlevent → Forgefer à pied, le Carrefour → les Pitons-du-Tonnerre), ce chemin est celui de toute la grille, à moins de 1 % près. Avant, une marche aussi longue dépassait la limite de la recherche et retombait sur une ligne droite. Une marche encore estimée, pendant le calcul, se dessine pâle.

**Dessus ou dessous** : là où deux surfaces s'empilent (une grotte sous la montagne, le dessous d'un pont), la grille sait laquelle recouvre l'autre. QuestieDB ne donne pas la hauteur des monstres ni des PNJ. Un itinéraire vers l'un d'eux (une quête, une étape du circuit du Guide, un PNJ cherché dans les lieux) **vise donc le dessous** : c'est juste dans 85 % des cas, d'après les vraies hauteurs (`tools/nav/check_depth.py`, ci-dessous). Un point cliqué sur la carte vise toujours la surface qu'on y voit. Dans les deux cas, « Viser dessus » / « Viser dessous » dans la roue (View sur la carte) choisit l'autre. Sur la carte, la partie sous terre du tracé est en pointillés, et l'entrée de la grotte a son rond doré. On n'est arrivé sous terre qu'à l'intérieur (`IsIndoors`), ou l'entrée passée sur le tracé. À l'intérieur, une grotte ou un bâtiment, le trajet part de la surface recouverte. Une destination que la marche n'atteint pas (un plateau, le fond d'un trou) : le tracé s'y arrête au plus près.

**Les camps de l'autre faction sont fermés** : ses capitales, ses villes et ses camps, ceux sans maître de vol compris (Bourg-Hurlant, Sabot-de-Sang, Brill, Comté-de-l'Or, Kharanos, Dolanaar…). Un pas dedans compte 1 000 fois, ses abords (30 yd) 20 fois, dans la grille comme dans l'estimation. Seul celui de ton départ ou de ta destination reste ouvert. S'il n'existe vraiment aucun autre chemin, il y passe.

La carte du jeu reste ouverte dessous, invisible : c'est elle que M, Échap et B ferment. La carte classique d'OpenMap (dessinée dans la fenêtre de carte du jeu) n'existe plus depuis la 0.5.0.

Sur une terre que la carte d'un seul tenant n'a pas encore (l'île de Zephras, ajoutée par Forever), la carte du jeu s'ouvre telle quelle, avec sa manette, depuis la 1.7.1 ; un message le dit une fois, et `/mmir carte status` aussi.

## À la manette

| Où | Bouton | Action |
|---|---|---|
| Carte | R3 | Itinéraire le plus rapide jusqu'au point sous le curseur (à pied, vols appris, bateaux, zeppelins, portail de Darnassus, tram des profondeurs) ; R3 sur sa destination l'annule |
| Carte | RB | Me suivre : la carte me garde au centre quand je bouge (RB de nouveau : arrêter) |
| Carte | LB | Aller à… : rechercher au clavier (lieux, PNJ et objets de la base des quêtes, tes quêtes, tes épingles), parcourir, récents, épingles |
| Carte | Y | Le panneau des calques (carte plein écran) |
| Carte | View | La roue, autour du curseur : ajouter à la file, envoyer au groupe, poser une épingle, épingles, plume, réglages de la carte (stick droit pour choisir, A pour valider, View pour fermer) |
| Carte | LT / RT | L'icône précédente / suivante autour du curseur |
| Carte | X | Plein écran ou carte réduite, **où que l'on soit sur la carte** (liste des quêtes, fiche d'un point, lieux, rail des calques, plume, donjon). C'est son seul rôle, dans tous les écrans (depuis le 6 décembre, Équipement et Raid aussi) ; seuls le clavier virtuel (effacer) et l'invitation du groupe (au chemin) gardent leur X |
| Carte | Stick gauche, A, B, croix, L3, stick droit | Ceux du jeu et de la carte : curseur (sur tout l'écran, carte plein écran), appuyer / zoomer, fermer, Carte standard, marqueur, zoom. Sur la carte réduite, la croix bas du jeu met aussi la carte en plein écran (comme X), la croix haut la ramène en carte réduite |
| Liste des quêtes | R3 | Itinéraire tout de suite jusqu'à la quête choisie ; R3 sur la quête du trajet en cours l'annule ; carte réduite : stick droit pour tourner la caméra |
| Liste des quêtes | Y | Le menu de la quête choisie (voir, écouter avec Spoken, itinéraire, file, suivre, partager, lien, abandonner) : la croix choisit, A valide, B ou Y le ferment |
| Liste des quêtes | View | Ajouter la quête choisie au chemin |
| Liste des quêtes | LB / RB | Les tris : proches, suivies, par zone, tout (suivre une quête : son menu, Y, ou A dans sa fiche) |
| Fiche d'une quête | A / Y / View / LT | Suivre ou ne plus suivre / itinéraire / au chemin / Objectif ; partager et abandonner sont dans le menu de la quête (B, puis Y) |
| Fenêtre | Croix, A / B, View, LB / RB | D'un élément à l'autre, valider / retour, clic droit (View sur la carte, X ailleurs), onglets |
| Aller à…, fiche d'un point | A / Y / View | Montrer le lieu (dans Épingles : sa fiche) / l'itinéraire / l'ajouter au chemin, dans les quatre onglets |
| Aperçu d'un itinéraire | A | Sur un style de marche : le choisir ; A de nouveau, ou ailleurs : partir |
| Écrans d'objectif | A | Sur une ligne, le bouton marqué A : Niveau, reprendre ou mettre au chemin ; Donjon, la carte du donjon ; Équipement, ★ Ma liste. Raid : LT / RT la quantité, LT sous 1 retire l'objet |
| Roue, plume, carte d'un donjon | B | Ferme la carte : la carte y est lue sans raccourcis, le jeu garde B (la barre d'aide le dit) |
| Rail des calques | View | Les détails du calque choisi |
| Champ de texte | A | Clavier virtuel |

Pendant un itinéraire, en jeu, **la Boussole** (en haut du suivi des quêtes) dit l'étape et montre où aller, à pied et en fantôme ; Boussole coupée, les étapes s'écrivent dans la discussion. La manette **vibre** à chaque étape. Le panneau de trajet (une fenêtre à part, `Plus/UI/RouteHud.lua`) a été retiré après la 2.3.4 : il redisait la Boussole ; le fichier ne garde que l'écriture des durées et des distances (`ns.RouteHud.Duration`, `ns.RouteHud.Yards`). Mort ou en fantôme, la pierre tombale du jeu montre ton corps sur la carte, et en fantôme l'itinéraire y mène.

**Le bouton de voyage** (réglage « Bouton de voyage », Réglages › Itinéraires) apparaît quand une étape demande d'agir : il lance la téléportation de l'étape, ou, chez le maître de vol sa carte ouverte, prend le vol de l'itinéraire. Clic droit (ou `/mmir trajet passer`) : passer l'étape, l'itinéraire est refait sans elle. Son raccourci se pose dans Raccourcis > My Map Is Rich, à la manette aussi. Maj+glisser le déplace. Chez le maître de vol, un panneau à côté de sa carte dit la prochaine étape et le temps du vol, avec « Prendre ce vol », et un anneau doré marque sa destination.

**Les bateaux et les zeppelins** : leurs horaires s'apprennent en les prenant (une traversée suffit, gardée 6 h, pour tous tes personnages). Un itinéraire compte alors l'attente réelle au quai, depuis ton arrivée (un bateau qui part moins de 10 s après est manqué : le suivant) ; sans horaire, l'attente moyenne de sa ligne. Les alertes (réglage « Alertes des bateaux », Réglages › Itinéraires) : 30 s avant que ton bateau n'arrive au quai où tu l'attends, et 20 s avant ton arrêt à bord, un bandeau, la cloche du bateau ou la corne du zeppelin du jeu (réglage Sons) et l'icône du jeu qui clignote.

**Les distances** (le suivi, la Boussole, la liste des quêtes de la carte, les lieux) sont en yards, l'unité du jeu, ou en mètres et kilomètres depuis la 1.4.7 : réglage « Distances », Réglages › Interface.

**La minimap qui tourne avec toi** (1.5.0) : c'est le réglage du jeu (le CVar `rotateMinimap`, le même que SexyMap) ; sa case dans `/mmir` est partie en 2.4.0, le jeu le règle déjà. L'itinéraire et les quêtes dessinés sur la minimap tournent avec elle.

## Le suivi des quêtes

Depuis la 1.2.0, **le suivi des quêtes de My Map Is Rich** remplace celui du jeu. Depuis la 1.12.0, c'est une colonne de 276 px sous la minimap, faite d'après les maquettes de la 2.0 (`Plus/UI/Tracker.lua`) : en tête, l'étiquette de ton **objectif** et le bouton rouge **Objectif** (la fenêtre Tes objectifs), une ligne grise (« étape 3 / 7 », « 8 au journal · 4 suivies ») et le titre ; puis **la Boussole** (`Plus/UI/Compass.lua`), la bande « maintenant » : sa flèche, ce qu'il faut faire, où et à quelle distance, les traits de ton chemin, et ses états (sur place, étape faite, nouvel objectif, hors du chemin, itinéraire hors du chemin, destination du groupe avec A / X / B même carte fermée). En **montée guidée** avec un circuit : la barre d'XP, puis depuis la 2.6.2 **les quêtes du circuit dans l'ordre du Guide**, comme en quêtes libres (titre, objectifs, « Rendre à… » ; la barre d'or sur celle de l'étape en cours ; celles à prendre en pâle, « Prendre chez… », un clic y emmène ; celles du journal que le circuit ne fait pas n'y sont pas), et « Ensuite ». La liste vient de `Goal.Quests` (`MyMapIsRich_Guide/Module.lua`) ; « Ta route » (`UI/PathView.lua`), sur la carte, montre la même, avec ses objectifs sous chaque quête. Depuis la 2.6.4, une quête de la zone prise en route entre dans le circuit (`C.TakeNew`) ; depuis la 2.6.5, le circuit d'une zone se range par gestes au plus court, prévoit les suites de chaîne (`c.pred`), prend au rythme rapide les quêtes sur le chemin et se refait à chaque changement de `Log.Sig` (`BuildZone`, `C.Reoptimize` de `MyMapIsRich_Guide/Circuit.lua` ; l'étape en cours ne change que pour une minute gagnée) ; depuis la 2.6.6, les quêtes de la zone qui s'ouvrent en route (un niveau, une quête rendue) y entrent quand le Guide refait ses propositions (`Grow`, au signal `GUIDE_SUGGEST`). En **quêtes libres** :
- tes quêtes, avec leur distance : jusqu'au plus proche de ce qu'il reste à faire (un monstre, un objet, un lieu à explorer, d'après la base des quêtes de l'addon), ou jusqu'à celui qui reprend la quête une fois finie ; la liste se range toute seule quand tu marches (pas sous la souris) ;
- **quatre tris** : Proches (les 7 plus proches), Suivies (À rendre d'abord, puis par zone), Par zone (chaque zone repliable), Tout (À rendre, puis En cours par niveau), chaque quête avec ses objectifs (depuis la 2.3.3, dans les quatre) ; dans un donjon, Donjon s'ajoute ; un losange d'or marque les quêtes de ton chemin ;
- **À rendre** : à qui rendre la quête, et où ;
- sous chaque quête, ses objectifs (celui qui avance s'allume d'or), le temps qui reste à une quête minutée, et **l'avancée du groupe** : ceux qui ont My Map Is Rich et la même quête (« Pam : 3/8 ») ;
- un **clic** : l'itinéraire jusqu'au plus proche (encore un clic : annulé) ; **Maj+clic** : le lien dans la discussion ; **clic droit** : le menu (voir dans le journal, itinéraire, file, suivre, masquer du suivi, partager, lien) ;
- **les objets de quête** : en face d'une quête qui a un objet à utiliser (une torche, une fiole…), sa case, sur le bord du suivi tourné vers le centre de l'écran (ou à gauche, ou à droite, au choix) ; un clic l'utilise. En combat, les cases ne peuvent pas bouger : la liste garde alors son ordre.

**Suivre une quête** (son menu ici, ou A sur sa fiche dans la liste de la carte) la met aussi **en avant pour le jeu** depuis la 1.7.1 : sa flèche, son icône dorée sur la carte, et les addons qui suivent la quête du jeu (WaypointUI…). Ne plus la suivre la retire, si c'était elle.

Il reste en jeu et avec la carte réduite ; la carte plein écran le cache (sa liste des quêtes fait la même chose, à la manette aussi, et son menu peut masquer une quête du suivi). En combat, il passe à 60 % et ne garde que l'en-tête et la Boussole. L'objectif **Aucun · suivi du jeu** l'efface et rend celui du jeu (la case « Suivi des quêtes » est alors grisée, et `/mmir suivi` le dit). Ses réglages sont dans **Réglages › Le suivi des quêtes** de `/mmir` (les objets de quête, le progrès du groupe, en combat), son tri dans son menu ; depuis la 2.4.0, il suit la taille du texte, son fond a une opacité fixe, il se déplace toujours et ses objets sont du côté du centre de l'écran. Si le suivi d'**EllesmereUI** ou celui de **Questie** est actif, celui de My Map Is Rich s'efface et Réglages › Le suivi des quêtes le dit, avec un bouton pour passer au nôtre.

## Le Guide (module)

Depuis la 1.5.0, un guide de montée de niveau, de 1 à 60, dans un module à part : **My Map Is Rich - Guide** (le dossier `MyMapIsRich_Guide`), rangé sous My Map Is Rich dans la liste des AddOns. Décoché, il n'est pas chargé : rien du guide à l'écran. Il est **calculé**, pas écrit à l'avance : il part de ton niveau, de ta zone, de ton journal et des quêtes que tu peux prendre (la base des quêtes de l'addon), et se refait quand l'un d'eux change. Il ne prend ni ne rend jamais une quête à ta place.

Depuis la 2.4.0, **la fenêtre /mmir** a quatre onglets (maquette « Réglages simples », `UI/MainFrame.lua` ; les noms d'avant map, display, travel, quests, goals, guide, pad mènent à leur rubrique) : **L'essentiel** (`UI.BuildEssentialPage`, `UI/SettingsPages.lua` : huit cartes d'un seul choix, « Plus › » vers leur rubrique, un bouton qui remet tout), **Réglages** (`UI.BuildSettingsPage` : la liste des rubriques à gauche, `K.Rubric` ; Carte, La minimap et Interface dans `UI/MapPage.lua`, Itinéraires, Le suivi des quêtes, Groupe et partage, Objectifs et Manette dans `UI/SettingsPages.lua`), Aide, Découvrir. Le style de la carte est dans `UI/Layers.lua` (`LY.Style`, `LY.SetStyle`, le calque Quêtes à trois niveaux : `LY.QuestLevel`). Près de trente réglages sont partis : `REMOVED_OPTIONS` de `Plus/Core.lua` et `K.MAP_FIXED` de `UI/MapPage.lua` les remettent une fois à leur valeur d'origine (`settings240`). Depuis la 1.16.3, **l'onglet Aide** (`UI/HelpTab.lua`, maquette « Aide ») a quatorze sujets à gauche et le sujet choisi à droite (textes `L.HELP_<clé>_T` et `L.HELP_<clé>`, `{mot}` en or, `{=CLÉ}` un libellé) ; Crédits et Signaler sous les sujets. Depuis la 1.16.2, **Signaler un problème** (`UI/Report.lua`, maquette « Signaler », `/mmir signaler`) : l'endroit que regarde la carte entouré d'or (le jeu d'icônes `report`), la sorte de problème, une phrase, un code `MMIR1|version|langue|mapID|u|v|zoom|sorte|phrase` à copier (`UI.CopyBox`, nouveau dans `Widgets.lua`) et le lien des signalements ; rien n'est envoyé ; `ns.char.reports` garde les dix derniers. Depuis la 1.16.1, **Aller à…** (`UI/Places.lua`, maquettes « AllerA-* ») a quatre onglets : Rechercher (les lieux, les quêtes du journal, les épingles, les PNJ et objets de Questie ; six filtres sur LT / RT ; les plus proches d'abord parmi les meilleurs), Parcourir (continent, zone et ses niveaux, lieu, en trois colonnes), Récents, Épingles (`ns.Map.MyPins`, la fiche par `ns.PinsWindow.Edit`). Ton chemin a quitté Aller à… : en quêtes libres, `QP.ShowPath` l'ouvre dans le panneau de la carte (Menu, le lien « Ton chemin », `/mmir chemin`), B revient aux quêtes. Depuis la 1.16.0, **la fenêtre /mmir** a les sept onglets de la maquette « Chrome » (`UI/MainFrame.lua` ; les noms d'avant settings, quests, guide mènent à pad, travel, goals) : Carte et Affichage (`UI/MapPage.lua` : les calques de `ns.Layers`, `LY.List`, avec tous leurs détails ; le dessin de la carte, sa fenêtre, la minimap, l'interface), Trajets, Objectifs, Manette et touches (`UI/SettingsPages.lua`, avec le jeu de pièces `ns.SettingsKit` : `K.Row`, `K.Stepper`, `K.Slider`, `K.Grid`…), Aide, Découvrir. La touche Objectif se choisit au clavier (`SetBinding` + `SaveBindings`, hors combat) ; `goalStart` dit l'objectif au démarrage. Depuis la 1.15.0, **l'objectif Donjon** (`Plus/Goals/Dungeon.lua`, au cœur : il marche le module Guide décoché) prépare un donjon choisi : ses étapes sont la chaîne d'abord, puis les quêtes à prendre, puis l'entrée (`ns.char.goalDungeon`, `ns.char.dungeonSkip` pour les étapes passées). Les donjons et leurs quêtes viennent de `Plus/Goals/DungeonData.lua` (`ns.DungeonPlan` : `List`, `Quests`, `Road`, `Opens`…, l'ancien `Dungeons.lua` du Guide, qui n'en garde qu'un renvoi). L'écran Donjon (`Plus/UI/DungeonScreen.lua`, maquette « Donjon ») a trois colonnes : les donjons à ta portée, ce qu'il faut réunir avant d'entrer et toutes ses quêtes, où prendre la quête choisie et comment y aller ; View une quête au chemin, A la carte du donjon, Menu tout ajouter au chemin (le donjon devient l'objectif). Les écrans d'objectif (Niveau, Donjon) s'inscrivent dans `ns.ObjectiveScreens` pour leurs onglets et LB / RB. Depuis la 1.15.1, le panneau de droite de la carte montre le Donjon (`Plus/UI/DungeonPanel.lua`, logé par `QuestPanel.lua` dans la vue « dungeon » : avant d'entrer, les PNJ à voir, le butin, Itinéraire Y, Passer ou Reprendre View) et le suivi des quêtes a son mode Donjon (`Tracker.lua` : les prêts, « Avant d'entrer », « Dedans » et les boss) ; `DG.Ready(d, true)` compte l'entrée, `DG.Remaining` estime le temps qui reste. Depuis la 1.15.2, la carte d'un donjon (`Layers/DungeonView.lua`, maquette « Carte-Donjon ») ouvre sur l'onglet **Pour toi** (tes quêtes du donjon : au journal, à prendre, après une chaîne ; le groupe et les niveaux ; « Préparer ce donjon » : `DS.Open(mapID)`) ; l'onglet Étages est parti (les étages en haut), et à la manette LT / RT changent l'étage, LB / RB l'onglet (`Pad/Dungeon.lua`). Depuis la 1.14.0, **l'écran Niveau** (`MyMapIsRich_Guide/Level.lua`, maquette « Niveau ») s'ouvre par « Régler › », « Pourquoi ? » et « Ta route de 1 à 60 › » : ce que tu vises (montée guidée ou libre, le rythme, le niveau des monstres de −6 à +3, les donjons et les rappels ; depuis la 2.6.3, les quêtes élites, pour les deux façons de monter : `questElites`, `Offers.EliteOut`, aussi dans Réglages › Objectifs), ta feuille de route zone par zone (« ou … » prend l'autre zone : `Plan.Swap`, et la suite se recalcule) et la zone choisie (pourquoi, ce qu'on y fait, comment y aller ; A au chemin, Y sur la carte). Depuis la 1.13.4, **le calque Ton chemin** (`Layers/Path.lua`, maquettes « Main » et « Carte-Calques ») est le premier du rail : un tracé de tirets d'or depuis toi, l'étape en cours dans un rond d'or, les suivantes cerclées d'or, les deux dernières faites cochées ; ses détails : étapes numérotées, le tracé, le chemin sur la minimap. **Ton objectif**, en haut à droite de la carte, ouvre ou ferme le panneau de droite. Depuis la 1.13.2, le Guide n'a plus d'onglets : son **Accueil** (maquette « Accueil ») dit ton niveau et l'XP qui reste, le rythme en trois boutons, jusqu'à quatre propositions numérotées (Commencer A, Ajouter au chemin View, l'itinéraire Y, Pourquoi ?), les rappels (les vols pas encore appris près de toi) et « Ta route de 1 à 60 › » (Menu, en tête du menu, depuis le 6 décembre) ; À prendre et Donjons s'ouvrent par le Menu. Depuis la 1.13.1, en montée guidée avec un circuit, le panneau de droite montre **Ta route** (`UI/PathView.lua`, d'après la maquette « Main ») : ta zone, ton niveau et ton XP, le temps du circuit et l'étape où tu prends un niveau ; les étapes (un rond, la nature, la chose, le compte ; les dernières faites barrées, tes étapes en tête) ; l'étape choisie (où, « Pourquoi », Itinéraire Y, Passer ou Retirer View, Fiche A) ; Menu range ou vide tes étapes, ou arrête le circuit. Depuis la 1.13.0, la fenêtre **Tes objectifs** (`UI/GoalPicker.lua`, 520 px, d'après la maquette « Carte-Objectifs ») donne pour chaque objectif son état en direct et « Régler › » (l'onglet de `/mmir` qui le règle) ; en jeu, le bouton rouge « Objectif » du suivi ouvre la même liste en menu, dans le suivi. Le panneau de droite de la carte a l'en-tête des maquettes : l'objectif en petites capitales, le titre (« Ta route », « Tes quêtes », « Que faire maintenant ? »), « Objectif » (LT) et × (fermé jusqu'à la prochaine ouverture de la carte). Depuis la 1.10.0, c'est ton **objectif** qui le montre : « Niveau · montée guidée » (ou aucun objectif) met le Guide dans le panneau de droite de la carte et dans le suivi, « Niveau · quêtes libres » ta liste de quêtes ; on change d'objectif par **Changer** en haut du panneau (LT), un clic sur son nom dans le suivi, ou le raccourci « tes objectifs » (`UI/GoalPicker.lua`). Avant la 1.10.0, il s'affichait **à la place des quêtes** : son onglet à côté de Quêtes, en haut de la liste des quêtes de la carte (une pastille d'or dit le nombre de ses idées) et dans l'en-tête du suivi des quêtes ; aussi par la roue des actions (View), « Où aller » des lieux ou `/mmir guide`. L'onglet Quêtes ramène la liste. À la manette, dans la liste : RB le Guide, LB (ou B) les quêtes ; dans le Guide, LT / RT changent d'onglet. Le choix est le même pour les deux et reste d'une session à l'autre : carte ouverte, le Guide est dans sa liste de droite ; carte fermée, dans le suivi, qui passe à 400 px pour lui (à la souris : la manette reste au jeu tant que la carte est fermée). Ses onglets (avant la 1.13.2 ; depuis, l'Accueil et son Menu les remplacent) :
- **Que faire ?** : ta barre d'XP, ta difficulté et ton rythme, puis deux ou trois propositions : rester ici, changer de zone, un donjon de ton niveau. Chacune dit son temps (trajet compris), l'XP, les niveaux gagnés et pourquoi ; la meilleure est « Conseillée ». A (un clic) lance **son circuit**, Y (un clic droit) la montre ; le bouton Rythme change le rythme.
- **Circuit** (`Circuit.lua`) : la proposition lancée, enchaînée dans l'ordre le plus court qui prend une quête avant ses objectifs et fait ses objectifs avant de la rendre (le plus proche d'abord, puis chaque étape essayée ailleurs tant que le circuit raccourcit) : prendre, tuer, ramasser, utiliser, explorer, rendre, l'entrée d'un donjon. L'itinéraire va à l'étape en cours ; le circuit passe à la suivante quand elle est faite (le journal du jeu relié à la base : `Log.Goals`). Il remplace la file du trajet et reprend après un `/reload` (`ns.char.guideCircuit`). Une étape réussie sonne et vibre, et l'itinéraire part tout seul vers la suivante ; sous l'étape en cours, où on en est (les quêtes à prendre ou à rendre, les objectifs avec le texte du jeu, « Gnoll tués : 4/10 »). A sur une étape y va, View passe celle en cours.
- **À prendre** : les donneurs des quêtes que tu peux prendre, dans ta difficulté, du plus proche au plus loin.
- **Ta route** : tes zones jusqu'au niveau 60, avec l'autre choix de chaque étape et les donjons de la route.
- **Donjons** (1.6.0, `Dungeons.lua`) : tous les donjons et raids par niveau (les ailes d'un donjon en un seul), le compte de tes quêtes (faites, dans ton journal, à prendre, pas encore) et le trait d'or de ceux de ta fourchette. Un donjon : ses quêtes pour ton personnage (`DN.BaseQuests`), rangées par ce qu'il te reste à faire ; View montre, par une case par membre, qui a chaque quête dans son journal ou l'a faite (message `D1` de `MMIRQuest`). Une quête : sa feuille de route, sa chaîne remontée (`preAll`, `preAny`, `startWith`) jusqu'à ce que tu peux prendre maintenant, et son circuit (`Circuit.BuildRoad` : une étape par geste, chaque quête prise après avoir rendu la précédente, la quête du donjon en dernier). Une quête de la chaîne que commence un objet est dite, sans circuit. B remonte d'un cran.

**La difficulté** est le niveau des monstres que tu veux combattre (de 6 sous le tien à 3 au-dessus au départ) : celle du calque « À ton niveau ». **Le rythme** : le plus rapide, équilibré, toutes les quêtes. Les deux, et « Proposer les donjons », sont dans **l'écran Niveau** depuis la 1.16.0 ; **Réglages › Objectifs** de `/mmir` coupe ou remet le module. L'XP de chaque quête (celle de Forever) s'écrit dans les info-bulles des marqueurs et sur la fiche d'un « ! ».


## Commandes

- `/mmir` : la fenêtre de l'addon (L'essentiel, Réglages, Aide, Découvrir), aussi par le bouton de la minimap, le menu des addons de la minimap et Titan Panel. Depuis la 2.3.6, **la taille du texte** (L'essentiel, de 80 à 150 %) grossit tout le texte de l'addon ensemble : les fenêtres et les bandes de la carte grossissent en entier, sans dépasser de l'écran (`UI.Zoom`) ; la liste des quêtes, les panneaux d'objectif, le suivi et la Boussole gardent leur largeur et leurs lignes suivent (`UI.TextScale`, `UI.LineH`, `UI.InputFont` et l'avis `TEXT_SIZE`, voir la CHARTE)
- `/mmir guide` : l'objectif Niveau · montée guidée, dit dans la discussion, et la carte ouverte sur le Guide ; depuis la montée guidée, les quêtes libres (`guide pourquoi` : ses propositions et leurs raisons dans la discussion ; `guide sonde` : la route)
- `/mmir carte` : les réglages de la carte (Réglages › Carte) ; `/mmir carte <…>` : les commandes de la carte (`status` : ce que fait la vue ; `pins` : tes épingles ; `draw` : la plume ; `forgetflights` : oublier les maîtres de vol appris par ce personnage ; `replacer` : la carte réduite remise à la place et à la taille que lui donne le jeu)
- Les raccourcis du jeu (Raccourcis > My Map Is Rich) : me localiser, poser une épingle, les épingles, la plume, les réglages de la carte, utiliser l'objet de quête, cibler le monstre de la quête
- `/mmir pourquoi <quête>` (son numéro ou son nom) : pourquoi une quête n'a pas de « ! » sur la carte ; `/mmir quetes export` : les quêtes apprises en jouant, à copier dans `tools/quests/forever_fixes.json`
- `/mmir etat` : où en est l'addon ; `/mmir trajet` (`trajet stop`, `trajet passer`) : l'itinéraire en cours
- `/mmir suivi` : le suivi des quêtes montré ou coupé (`suivi replacer` : remis en place ; `suivi replier`)
- `/mmir raid` : l'écran Raid (2.3.0)
- `/mmir metiers` (ou `crafts`) : l'écran Métiers (2.2.0)
- `/mmir equipement` (ou `gear`) : l'écran Équipement (2.1.0) ; `/mmir sonde equipement` : ta spécialisation et ce que le jeu dit de chaque objet porté (ses caractéristiques, son score)
- `/mmir tuto` : le tutoriel (1.16.4, maquette « Tuto ») : sept étapes (bienvenue ; manette ou clavier et souris, et la taille du texte depuis la 2.3.6 ; ton objectif ; ta carte et ton chemin ; le suivi en jeu ; la touche Objectif, choisie au clavier ; le récapitulatif, le suivi des quêtes et les addons qui font la même chose, à couper d'un bouton), montré au premier lancement et une fois à tous pour la 2.0 (`T.VERSION`), aussi par « Revoir le tutoriel » dans l'onglet Aide ; il répond même en veille. Sa dernière étape propose « Faire la visite »
- `/mmir visite` (ou `tour`) : la visite (2.5.0, `UI/Tour.lua`), tout l'addon en dix pages de la forme du tutoriel (la carte, les calques, Aller à…, les itinéraires, ton chemin, les objectifs, le suivi, le groupe et les épingles, les réglages) ; jamais d'office, aussi par « La visite » dans l'onglet Aide
- `/mmir changements` (ou `v2`) : Bienvenue dans la 2 (2.5.0, `UI/Tour.lua`), ce qui a changé depuis la 1.7, en huit pages ; montrée une fois par compte, à la connexion, à qui venait d'avant la 2.0 (sa dernière version vue, `lastVersion`), puis le tutoriel ; aussi par « Depuis la 1.7… » dans l'onglet Aide
- `/mmir lieux`, `/mmir file` (`file vider`), `/mmir news`, `/mmir minimap`, `/mmir on` / `off`, `/mmir reset`
- Diagnostic : `/mmir sonde`, `/mmir sonde carte` (les coordonnées comparées à celles du dessin de la carte), `/mmir sonde terrain` (le terrain de la grille de marche là où tu es, et ce qu'un yard y coûte dans chaque style), `/mmir sonde quetes` (tes quêtes du journal dans la base des quêtes, et où tu es sur la carte), `/mmir test`, `/mmir focus`, `/mmir camera sonde`, `/mmir camera trace`, `/mmir carte status` (où en est la vue de la carte, le temps de son dessin), `/mmir carte temps` (ce qui a pris du temps à la dernière ouverture de la carte et à la pire depuis la connexion : l'image la plus longue de sa première seconde, le temps de l'addon, ses étapes les plus longues)

## Avec OpenMap ou OpenMap On Gamepad

My Map Is Rich les remplace tous les deux. Si l'un d'eux est activé aussi, My Map Is Rich **reste en veille** (rien n'est accroché à la carte) et le dit dans la discussion : désactive-les dans la liste des addons, puis `/reload`.
Les messages entre joueurs gardent leurs préfixes (`OpenMap` pour les épingles, `OMGPRoute` pour les destinations du groupe) : les épingles partagées et les destinations passent entre My Map Is Rich, OpenMap et OpenMap On Gamepad. (Les positions d'amis, préfixe `OpenMapLoc`, sont parties avec les amis et la guilde sur la carte, en 0.5.0.) L'avancée des quêtes du groupe (1.2.0) a son préfixe à elle, `MMIRQuest`, entre joueurs de My Map Is Rich. Depuis la 1.6.0, il dit aussi les quêtes de donjon faites (`D1`), que les versions d'avant ignorent.
Avec **My Gamepad Is Rich** (après la 1.6.2), ses boutons s'effacent quand la carte a la manette.

## Comment c'est fait

```
MyMapIsRich/                le dossier de l'addon
  MyMapIsRich.toc
  Bindings.xml              les raccourcis du jeu (Plus/UI/KeyBindings.lua)
  Plus/                     tout le code de l'addon
    Init.lua Core.lua Diag.lua Locales/ Map/ Layers/ Pad/ Travel/ UI/ Data/
  Data/Map/                 les données de la carte (tirées du jeu par les outils d'OpenMap)
  Media/                    l'icône, la flèche ; Media/Map/ : les textures de la carte
  LICENSE  LICENSES/ (OpenMap.txt, QuestieDB.txt, README.txt)
MyMapIsRich_Guide/          le module Guide (un sous-addon : ## Dependencies: MyMapIsRich)
  MyMapIsRich_Guide.toc
  Plan.lua Suggest.lua Circuit.lua Dungeons.lua Panel.lua Module.lua
                            la route, les propositions, le circuit, le panneau, l'inscription
  Data/Zones.lua            les quêtes de chaque carte (tools/guide/build_guide.py)
MyMapIsRich_Nav0/           la grille de marche des Royaumes de l'Est (1.7.0 : un sous-addon chargé
  MyMapIsRich_Nav0.toc      à la demande, ## LoadOnDemand: 1, par Plus/Travel/Nav.lua) ;
  Nav0.lua                  tools/nav/build_nav.py
MyMapIsRich_Nav1/           la même pour Kalimdor (Nav1.lua)
tools/                      roads/ et nav/ : les données de marche (voir plus bas) ;
                            hazards/ : les villes de l'autre faction (voir plus bas) ;
                            quests/ : la base des quêtes (voir plus bas) ;
                            guide/ : les quêtes de chaque zone, pour le Guide ;
                            media/Arrow.ps1 : la flèche GPS (Media/Arrow.tga) ;
                            media/Glow.ps1 : le halo de ta flèche (Media/Textures/Glow.tga)
```

- **D'où ça vient** : My Map Is Rich est né d'OpenMap 0.8.11 (la carte) et d'OpenMap On Gamepad 0.6.0 (la manette, les itinéraires, les lieux). De la 0.5.0 à la 1.0.0, le code d'OpenMap a été remplacé par le nôtre, une version par étape ([FEUILLE_DE_ROUTE.md](FEUILLE_DE_ROUTE.md)). Le dessin de la carte et son zoom rapproché en sont portés tels quels, et ses données restent celles de ses outils.
- **Plus** porte tout le code : chaque fichier commence par `local _, root = ... ; local ns = root.Plus` (l'espace de noms `root` ne garde que les tables de `Data/Map/`). Ses `ns.L`, `ns.db` (`MyMapIsRichPlusDB`), `ns.char` (`MyMapIsRichPlusCharDB`), `ns.UI`... Il atteint la carte **par `ns.Map`** (`Plus/Map/Api.lua` : la vue, le curseur, les coordonnées, les icônes, les épingles, les vols, la plume, les donjons ; `Plus/Map/Data.lua` : les données ; `Plus/Map/Settings.lua` : les réglages de la carte).
- **Les anciennes sauvegardes** (`MyMapIsRichDB`, `MyMapIsRichCharDB`, celles de la carte d'OpenMap) restent déclarées dans le `.toc` : chaque module en copie une fois ce que le joueur avait (`ns.Map.Migrate`), sans rien effacer. Un personnage secondaire migre à sa propre connexion.
- La veille : `ns.Conflict()` (`Plus/Core.lua`), demandée à la connexion.
- Règle : rien n'est écrit dans les cadres de Blizzard (seulement `hooksecurefunc` / `HookScript`), et aucune fenêtre de la manette n'entre dans `UISpecialFrames` (sauf, par décision du joueur, la fenêtre `/mmir` et les Nouveautés, à part de la carte) : sinon l'interface manette du jeu bloque des actions au nom de l'addon. Deux exceptions, dites en tête de leur fichier : le dessin de la carte du jeu caché sous notre vue (`Plus/Map/View.lua`), et le suivi des quêtes du jeu (`ObjectiveTrackerFrame`) caché tant que le nôtre est actif (`Plus/UI/Tracker.lua` : alpha 0 seulement, rendu quand on le coupe ; jamais de `Hide()` ni de `Show()`, qui contaminaient l'interface manette).
- **Les quêtes** : `Plus/Quests/` lit le journal (`Log.lua`), la base (`Db.lua`), ce qui peut se prendre (`Offers.lua`), ce qui s'apprend en jouant (`Learn.lua`), où aller et à quelle distance (`Where.lua`, partagé par le suivi et la liste des quêtes de la carte) et l'avancée du groupe (`Party.lua`).
- **La carte plein écran** est notre vue (`Plus/Map/View.lua`, depuis la 0.12.0 ; elle venait de la vue manette d'OpenMap), pour la souris et la manette : elle se bâtit une fois, en arrière-plan quelques secondes après la connexion (par tranches de quelques ms par image, hors combat ; la carte ouverte avant, le reste se fait aussitôt), sur son propre cadre, enfant de la carte du jeu (qui reste ouverte dessous). Le dessin de la carte est `Plus/Map/Art.lua`, ses icônes `Plus/Map/PinSets.lua` et le zoom rapproché (la minicarte, les grottes) `Plus/Map/Close.lua` ; le dessin et le zoom rapproché sont ceux d'OpenMap, portés. La vue les atteint par `ns.Map.Art`. Plus pose dessus son habillage (`Plus/UI/MapChrome.lua`) et le rail des calques (`Plus/UI/Layers.lua`).
- Le détail des modules de Plus (la couche des boutons, les itinéraires, le panneau, la roue, les lieux, le groupe) est dans les en-têtes de leurs fichiers, comme dans OpenMap On Gamepad.
- **Les modules** (des sous-addons, comme ceux de My Guild Is Rich) : `Plus/Modules.lua` est leur registre. Un module prend le cœur par le global `MyMapIsRich` (`MyMapIsRich.Plus`, l'espace de noms de l'addon), chaque fichier commençant par `local _, mod = ... ; local ns = MyMapIsRich.Plus`, et s'inscrit à la fin (`ns.Modules.Register("guide", { Show, Toggle, Command, MapButton, Wheel })`). Le cœur ne l'appelle que par `ns.Modules.Get(clé)` : sans lui, rien ne manque. Ses textes sont dans les Locales du cœur (préfixe `GUIDE_`).

## Les données de marche

`MyMapIsRich/Plus/Data/Roads.lua`, `Passages.lua`, `MyMapIsRich_Nav0/Nav0.lua` et `MyMapIsRich_Nav1/Nav1.lua` (depuis la 1.7.0, deux addons chargés à la demande : le cœur charge la grille d'un continent quand un itinéraire en a besoin, et celle du tien un instant après ton arrivée) sont générés par `tools/roads/build_roads.py` et `tools/nav/build_nav.py`, à partir de [Shortest Path Forever](https://github.com/cjber/shortest-path-forever) (de cjber, GPL-3.0-or-later) :

```
python -m venv .venv
.venv\Scripts\pip install -r tools\roads\requirements.txt
.venv\Scripts\python tools\roads\build_roads.py ["K:\World of Warcraft\_forever_\Interface\AddOns\ShortestPathForever"]
.venv\Scripts\python tools\nav\build_nav.py ["K:\World of Warcraft\_forever_\Interface\AddOns\ShortestPathForever"]
```

Depuis la 1.4.0, `build_nav.py` lit le **format 4** des cartes de marche de Shortest Path Forever (1.45 et après). Les pas permis, dans les huit directions et d'une tuile à l'autre, sont ceux de son maillage de marche. Il en tire aussi le terrain de chaque surface :
- **pente douce ou raide** : la pente du sol, les hauteurs lissées sur 5 cases, douce à partir de 22°, raide à partir de 35° ;
- **intérieur** : un plafond à moins de 15 yards, sur un morceau d'au moins 12 cases ;
- **intérieur de cité** : le même, dans une capitale de `Hazards.lua`.

Ces seuils sont en tête du script, et `/mmir sonde terrain` dit en jeu le terrain de la case où tu es, pour les régler.

Il marque aussi chaque surface **recouverte** : une autre surface de sa case est au moins 10 yd plus haut (`COVER_GAP`). Il garde **les chutes depuis le sol** (sauter d'un rebord, dans une fosse) avec leur coût dans le maillage de SPF (`drops`). Le bout d'un ascenseur est la surface à sa hauteur d'où la marche mène quelque part, pas sa cage.

Le choix « dessous » des apparitions se mesure hors du jeu. `tools/nav/check_depth.py` compare la règle aux vraies hauteurs des apparitions (`Data/Heights.lua` de Shortest Path Forever, tirées de cMaNGOS classic-db), pour les cibles des quêtes. Ces hauteurs ne servent qu'à mesurer : elles ne sont pas livrées (classic-db est sous GPL v3 seule).

```
.venv\Scripts\python tools\nav\check_depth.py ["K:\World of Warcraft\_forever_\Interface\AddOns\ShortestPathForever"]
```

`Camps.lua` (les camps de chaque faction) est écrit par `tools/hazards/build_camps.py`, en Python : un camp est un groupe d'au moins 4 PNJ d'une seule faction distants de moins de 40 yd de proche en proche, dont au moins un PNJ de ville (aubergiste, marchand, maître de vol, garde…), d'après la base Forever de QuestieDB déjà copiée par `tools/quests` ; son terrain, les morceaux de 33 yd à moins de 35 yd d'un de ses PNJ.

```
.venv\Scripts\python tools\hazards\build_camps.py ["K:\World of Warcraft\_forever_\Interface\AddOns\ShortestPathForever"]
```

`build_nav.py` écrit aussi, dans `Nav0.lua` et `Nav1.lua`, le graphe des passages entre tuiles (`portals`, `tools/nav/portals.py`) : les passages d'un bord à l'autre, groupés en suites de 48 cases au plus, et leurs coûts dans chaque tuile au style Équilibré, sans les liaisons qu'un autre passage fait aussi bien.

`Transit.lua` (les lignes des bateaux et des zeppelins : leur période, leurs arrêts, leur trajet daté) est écrit par `tools/transit/build_transit.py`, en Python sans dépendance, d'après `Data/Routes.lua` de Shortest Path Forever :

```
py tools\transit\build_transit.py ["K:\World of Warcraft\_forever_\Interface\AddOns\ShortestPathForever"]
```

`Hazards.lua` (les villes et capitales de l'autre faction, que les chemins à pied contournent ; depuis la 1.4.0, la zone de chaque carré de 64 yards et le niveau de chaque zone) est écrit par `tools/hazards/build_hazards.ps1`, et `Teleports.lua` (les téléportations de classe : le sort, où il pose, sa rune) par `tools/teleports/build_teleports.ps1`, à partir des mêmes données de Shortest Path Forever, sans Python :

```
powershell -ExecutionPolicy Bypass -File tools\hazards\build_hazards.ps1 ["K:\World of Warcraft\_forever_\Interface\AddOns\ShortestPathForever"]
powershell -ExecutionPolicy Bypass -File tools\teleports\build_teleports.ps1 ["K:\World of Warcraft\_forever_\Interface\AddOns\ShortestPathForever"]
```

Les deux scripts PowerShell s'enregistrent en UTF-8 **avec BOM** : sans lui, Windows PowerShell 5.1 lit leurs accents de travers.

Les données de la carte (`MyMapIsRich/Data/Map/`) et ses textures (`MyMapIsRich/Media/Map/`) viennent des outils d'OpenMap, dans son dépôt : on les régénère, on ne les édite pas.

## La base des quêtes

`MyMapIsRich/Plus/Data/Quests.lua` (les quêtes, leurs donneurs et leurs objectifs, les PNJ et objets qui y servent avec leurs emplacements, leurs noms dans 9 langues) est écrit par `tools/quests/build_quests.py`, en Python sans dépendance. Le jeu ne dit pas où sont les monstres et les objets d'une quête, et aucune API officielle non plus : ils viennent de la base Forever de [QuestieDB](https://github.com/Questie/QuestieDB) (données sous GPLv3, relevées en jeu par la communauté de Questie et revues pour Forever, nouvelles zones comprises). S'y ajoute la liste des quêtes que Questie ne propose jamais sur Forever (sa liste noire : doublons, quêtes retirées, fêtes, effort de guerre d'Ahn'Qiraj), et les étiquettes qu'il corrige (élite, donjon, raid, là où le jeu se trompe ; ailleurs, l'addon demande au jeu), lues comme des données dans son dépôt (`tools/quests/questie_hidden.py`, rien n'y est exécuté). Le tout est **copié dans l'addon** : les joueurs n'ont ni Questie ni QuestieDB à installer. Depuis la 1.7.1, les champs d'une quête y sont rangés du plus souvent rempli au plus rare (`QUEST_ORDER` de `build_quests.py`, recopié dans le fichier en `order`, que lit `Plus/Quests/Db.lua`), et les lieux d'un PNJ ou d'un objet sont une chaîne « carte=points;... ».

À chaque nouvelle version de QuestieDB, la commande **`/sync-quetes`** de Claude Code (`.claude/skills/sync-quetes/`) fait tout : elle télécharge la dernière archive Forever de QuestieDB et la liste noire de Questie dans `tools/quests/source/` (ignoré par git), régénère, vérifie et résume ce qui a changé. À la main :

```
py tools/quests/build_quests.py --fetch
```

La base porte aussi l'**XP de chaque quête sur Forever** (les fichiers `support/Forever/QuestXP/` de QuestieDB : mesurée en jeu par QuestieTrace, sinon celle du jeu), lue en jeu par `Db.XP(id, niveau)` avec la baisse du jeu au-dessus de son niveau. Après chaque synchronisation, `py tools/guide/build_guide.py` refait `MyMapIsRich_Guide/Data/Zones.lua` (les quêtes qui se prennent dans chaque carte, pour la route du Guide) d'après la base de l'addon.

Nos corrections (une quête à cacher, un PNJ déplacé) vont dans `tools/quests/forever_fixes.json`, une entrée de l'outil, puis on régénère. En jeu, `/mmir sonde quetes` dit ce que la base sait de tes quêtes et où tu es (la carte et x, y en %). Les quêtes et PNJ que QuestieDB n'a pas encore vont dans `addQuests` et `addNpcs` : `/mmir quetes export` donne ce que l'addon a appris en jouant, à relire avant de le coller.

La base porte aussi les **citadins** (aubergistes, marchands, réparateurs, banquiers, maîtres de classe, de métier et des écuries, commissaires-priseurs, esprits soigneurs, avec leur sous-titre traduit), les **monstres rares** et les **boîtes aux lettres** : le calque Citadins du rail, sans Questie. Elle porte encore la **zone de chaque donjon** (l'onglet Quêtes de sa carte, sans Questie) et les quêtes **répétables**.

Depuis la 2.5.0, l'outil écrit aussi `MyMapIsRich/Plus/Data/Loot.lua` : **le butin des boss** des donjons (`ns.LootData[instance][boss]`, l'onglet Butin de la carte d'un donjon, `DN.Loot` dans `Plus/Layers/Dungeons.lua`). Les boss sont ceux de `Data/Map/Places.lua` ; chacun est le PNJ de QuestieDB qui porte son nom, ou les PNJ de sa rencontre listés dans `tools/quests/loot_bosses.json` (« Ring of Law », « The Seven »…). Il garde tout ce que le boss lâche, sauf le butin du monde (plus de 12 PNJ). L'outil affiche les boss qu'il ne trouve pas. Les raids de Forever, pas encore ouverts, n'ont presque rien : leur butin viendra avec QuestieDB.


## Les recettes des métiers

`MyMapIsRich/Plus/Data/Recipes.lua` (les recettes de 9 métiers : leurs paliers orange, jaune, vert, gris ; leurs composants et leurs outils ; comment elles s'apprennent ; le prix des composants chez un marchand) est écrit par `tools/crafts/build_recipes.py`, en Python sans dépendance. Le jeu ne dit, d'un métier ouvert, que les recettes que tu connais : le plan de l'objectif Métiers a besoin de toutes. Elles viennent des **tables du client de WoW Forever** (le produit `wowf` de Blizzard, dans la version du jeu : ses fichiers DB2, exportés en CSV par [wago.tools](https://wago.tools) : `SkillLineAbility`, `SpellReagents`, `SpellTotems`, `SpellEffect`, `ItemEffect`, `ItemXItemEffect`, `ItemSparse`). Forever a refait ses métiers : les tables de Classic Era ne lui vont pas. Ce que les maîtres enseignent (le niveau requis, le prix) est une donnée du serveur, que le client n'a pas : l'addon la lit en jeu, dans la fenêtre d'un maître ; d'ici là, une recette de maître compte dès son jaune. En jeu, la fenêtre d'un métier donne toutes ses recettes, même celles que tu ne connais pas (vu avec `/mmir sonde metiers`) : le plan s'en tient à cette liste. Les recettes de Season of Discovery restées dans les fichiers du client sont marquées « s » quand la base Forever de QuestieDB ne connaît pas de source à leur objet de recette : elles ne comptent que si le jeu les liste.

L'outil écrit aussi `tools/crafts/items.json` (les objets de recette, les livres de rang, les composants et les outils), que `tools/quests/build_quests.py` lit pour garder leurs sources dans `Plus/Data/Crafts.lua` : après lui, relancer `build_quests.py`. Ses tables se téléchargent dans `tools/crafts/source/wowf/` (ignoré par git), avec la version de Forever (`version.txt`) : à refaire à chaque mise à jour du jeu.

```
py tools/crafts/build_recipes.py --fetch
py tools/quests/build_quests.py
```

Une recette à écarter (introuvable sur Forever) va dans `tools/crafts/fixes.json` (`{"skip": [numéro du sort, ...]}`). En jeu, `/mmir sonde metiers` dit ce que le jeu donne de tes métiers et combien de recettes la base connaît pour chacun.

## Licence et crédits

My Map Is Rich est sous licence **GPL-3.0-or-later** (`MyMapIsRich/LICENSE`), parce qu'il livre les données de marche tirées de Shortest Path Forever (merci à cjber) et la base des quêtes tirée de QuestieDB (GPLv3, `MyMapIsRich/LICENSES/QuestieDB.txt` ; My Map Is Rich n'est pas Questie et n'en prend ni le nom ni le logo).
Le dessin de la carte, son zoom rapproché et ses données viennent d'**OpenMap** (© OpenMap contributors, licence MIT : `MyMapIsRich/LICENSES/OpenMap.txt`) ; ses crédits sont dans la fenêtre Crédits de l'onglet Aide (`MyMapIsRich/Plus/UI/Credits.lua`). Ace3 n'est plus livré depuis la 0.6.0. Les images de la carte sont celles de Blizzard.

## Paquet

```
.\build.ps1
```
écrit `..\Releases\MyMapIsRich\MyMapIsRich-<version>.zip`, avec les quatre dossiers : `MyMapIsRich`, le module `MyMapIsRich_Guide` et les grilles de marche `MyMapIsRich_Nav0` et `MyMapIsRich_Nav1` (même version, vérifiée par le script).

## Développement

Une jonction par dossier, depuis le dossier du jeu :
```
mklink /J "K:\World of Warcraft\_forever_\Interface\AddOns\MyMapIsRich" "G:\Addons Wow Dev\MyMapIsRich\MyMapIsRich"
mklink /J "K:\World of Warcraft\_forever_\Interface\AddOns\MyMapIsRich_Guide" "G:\Addons Wow Dev\MyMapIsRich\MyMapIsRich_Guide"
mklink /J "K:\World of Warcraft\_forever_\Interface\AddOns\MyMapIsRich_Nav0" "G:\Addons Wow Dev\MyMapIsRich\MyMapIsRich_Nav0"
mklink /J "K:\World of Warcraft\_forever_\Interface\AddOns\MyMapIsRich_Nav1" "G:\Addons Wow Dev\MyMapIsRich\MyMapIsRich_Nav1"
```
