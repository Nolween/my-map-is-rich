# Journal des versions — My Map Is Rich

## 3.6.8

**Les quêtes grises se cachent plus facilement.** (Un joueur sur CurseForge : il ne trouvait pas comment cacher les quêtes de bas niveau.) Un `/reload` suffit.

- **Le calque Quêtes** (clic droit sur la carte, Y à la manette) : son dernier niveau, « Tout », s'appelle maintenant « Tout, même les grises ». Pour cacher les quêtes trop faciles pour toi, choisis « Aussi celles à prendre », le niveau d'origine.
- **L'explication d'une quête grise** nomme ce niveau. Elle parlait encore d'une case retirée dans la 2.4.0.

## 3.6.7

**La base des quêtes est à jour.** Un `/reload` suffit. Cette version contient aussi la 3.6.5 et la 3.6.6, ci-dessous, qui n'ont pas été envoyées seules.

- **Les quêtes** (QuestieDB 1.1.19) : 4 de plus et 86 corrigées. Des chaînes sont dans le bon ordre (« On Guard in Stonetalon » aux Serres-Rocheuses, les quêtes de Kum'isha dans les Terres foudroyées), « Egg Collection » dit quel objet ramasser, et deux quêtes cachées à tort sont proposées : « Bleeding Edge » (Maleterres de l'est) et « Praise from the Emerald Circle » (après « Words of the High Chief »).
- **Dépeçage** : une quarantaine de bêtes de plus dans le calque Récolte (forever-db v2026.12.29.365).
- **Butin** : quelques objets de plus sur cinq boss de donjon, dont La Bête, le seigneur Incendius et Jandice Barov.

## 3.6.6

**Rien ne se perd plus en donjon, et neuf défauts corrigés.** (Audit des erreurs, points choisis par le joueur.) Un `/reload` suffit.

- **Ta destination et ta file attendent la sortie du donjon** : le jeu n'y dit pas où tu es. Avant, un `/reload` en donjon effaçait la destination, « Suivant » vidait la file, et l'itinéraire ne reprenait pas après une mort. Maintenant, tout repart dès que tu sors.
- **« Y aller » dans la file** ne met plus ta destination en cours en double quand le départ est impossible.
- **Signaler un problème** (Aide) : la fenêtre s'ouvre de nouveau.
- **Le suivi des quêtes** ne se vide plus à cause d'une quête absente de la base, et les « ! » de la carte et de la minimap ne manquent plus pour la même raison.
- **Le Guide, page Donjons** : le bouton vers l'entrée lance bien l'itinéraire.
- **En groupe**, tu n'es dit « arrivé » que si tu y es. L'avancée des quêtes refusée par le jeu (trop de messages, un boss) est renvoyée un peu plus tard.
- **Le bouton de voyage** ne reste plus collé à la souris si un combat commence pendant que tu le déplaces.
- **Les prix de l'hôtel des ventes** (Équipement, Métiers, Raid) disent leur vrai âge, plus « 0 s ».

## 3.6.5

**Les icônes de Questie reviennent sur la carte.** (Audit de compatibilité, points choisis par le joueur.) Un `/reload` suffit.

- **Questie 12.22 et après** ne laisse plus les autres addons prendre ses icônes : elles avaient disparu de la carte. La carte en montre maintenant ses propres copies, à partir du même zoom qu'avant, avec l'info-bulle de Questie. Maj + clic et Ctrl + clic font ce qu'ils font chez Questie. Ses boutons à lui ne sont plus touchés.
- **À la manette**, LT et RT passent de nouveau d'une icône de Questie à l'autre, et l'aimant les attire.
- **Les boutons invisibles** que Questie et RareScanner laissent sur la carte du jeu, sous la nôtre, ne peuvent plus prendre la souris à sa place.
- **Ta destination et ta file** sont rangées dans la sauvegarde de ton personnage, et **les prix vus à l'hôtel des ventes** sont gardés, même si le jeu ne donne plus de nom de royaume (annoncé pour Forever). Ce que tu avais est repris tout seul.
- **Les PNJ** restent reconnus si le jeu change la forme de leurs identifiants.
- `/mmir etat` dit si les icônes de Questie se lisent, et combien il y en a.

## 3.6.4

**Plus de demande de don en jeu.** Un `/reload` suffit.

- **Découvrir** : le texte, le lien et le QR code PayPal sont retirés, dans les 10 langues. Les règles de Blizzard interdisent aux addons de demander des dons en jeu. Mes autres addons et leur Discord y restent.

## 3.6.3

**La carte s'ouvre plus légèrement.** (Un joueur sur CurseForge : le jeu se fige un instant à chaque ouverture de la carte.) Un `/reload` suffit.

- **La carte en fenêtre garde sa taille** : agrandie jusqu'au bord de l'écran, elle changeait deux fois de taille à chaque ouverture. Elle compte maintenant la place de la liste des quêtes dès le départ : à sa plus grande taille, elle peut être un peu plus petite qu'avant.
- **Les icônes de Questie et des autres addons** ne sont recalculées et reposées que si elles ont changé, au lieu de toutes à chaque ouverture, puis deux fois par seconde.
- **La carte n'est plus reposée** quand rien n'a bougé, en plein écran comme en fenêtre.
- **Les points de récolte** arrivent un instant après la carte, et ne se refont que si tu as bougé, ou changé de niveau ou de réglage.

**Moins de travail pendant que tu joues.** (Un tour complet de l'addon, demandé par le joueur.) Rien ne change à l'écran :

- **La Boussole** n'est repeinte que si ce qu'elle dit a changé, au lieu de deux fois par seconde.
- **Ton chemin sur la minimap** ne se refait que si tu bouges, tournes ou zoomes, ou si le chemin change.
- **Le Guide** ne refait plus la carte et les panneaux à chaque monstre tué, seulement quand une quête avance vraiment. Les comptes (4 / 10) suivent toujours.
- **Tes quêtes faites** sont relues une fois au lieu de deux quand le journal bouge, et **ta position** est demandée au jeu une seule fois par image.
- **La minimap des villes et des cavernes** laisse moins de mémoire à nettoyer au jeu.

Si la carte fige encore chez toi, ouvre-la, attends deux secondes, tape `/mmir carte temps` et envoie-nous ce qui s'affiche.

## 3.6.2

**À la manette, un volet après l'autre.** (Le joueur : « ça saute, ça passe de 1 à 3 ».) Un `/reload` suffit si la 3.6.0 est déjà en place.

- **Droite ne saute plus de volet** : dans les écrans d'objectif, elle va de la colonne à la première liste, puis au volet suivant. En Donjon : l'objectif, les donjons, puis les quêtes, les boss ou le butin. De même en Métiers, Raid, Équipement et Niveau.
- **Tu retrouves ce que tu avais choisi** : en revenant dans la liste des donjons, le cadre doré se pose sur ton donjon, même s'il est tout en bas, et la liste défile jusqu'à lui. Avant, il allait au plus proche et changeait ton choix.
- **« Tous les donjons » garde son ordre** : choisir un donjon loin de ton niveau le remontait en tête de liste, et la ligne sous le cadre devenait celle d'un autre.
- **Gauche revient par le même chemin**, un volet à la fois, jusqu'à la colonne.
- **L'écran Donjon s'ouvre sur la liste des donjons** (LB / RB), plus sur le volet de droite. LT / RT mènent toujours à la liste de ce que tu veux y faire.

## 3.6.1

**La manette dans la fenêtre de l'addon.** (Le joueur : « la navigation à la manette sur cette interface ne marche plus ».) Un `/reload` suffit si la 3.6.0 est déjà en place.

- **La croix ne saute plus de la page à la colonne de gauche** : avec les sept objectifs dans la colonne, haut et bas y ramenaient sans prévenir. Dans la colonne, haut et bas changent de ligne, A l'ouvre (et, si elle est déjà ouverte, entre dans sa page), droite entre dans la page. Dans la page, gauche au bord revient à la ligne ouverte.
- **Il y a toujours un élément choisi** : le cadre doré disparaissait entre Montée guidée et Quêtes libres (LB / RB), et d'une famille de Réglages à l'autre (LT / RT).
- **Carte fermée aussi** : ouverte par la minimap, le suivi des quêtes, `/mmir` ou la touche Objectif, la fenêtre prend la manette, hors combat, et la rend en se fermant. Avant, ses boutons ne répondaient que par-dessus la carte.
- **Une liste défile jusqu'au bout à la croix**, même avec un bouton placé dessous (Équipement).
- **Ouverte depuis le plan d'un donjon**, la fenêtre prend la manette même si la croix était dans le panneau du plan.

## 3.6.0

**Le Donjon, refait, et les mêmes boutons partout.** (Le joueur : « à la manette, c'est un enfer », « qu'on arrive facilement à trouver comment faire les quêtes ».) Des fichiers sont neufs : **relance le jeu**, un `/reload` ne suffit pas.

- **La page Donjon** (`/mmir donjon`) demande d'abord quel donjon (ceux à ta portée, le plus proche de ton niveau en premier), puis ce que tu veux y faire :
  - **Faire ses quêtes** : quoi prendre, où et chez qui, dans l'ordre, jusqu'à l'entrée ; à côté, toutes les étapes de la quête choisie.
  - **Aller à l'entrée** : droit à la porte, sans quête en route, avec le temps du trajet.
  - **Voir les boss** : dans l'ordre où tu les croises, avec ce que chacun lâche.
  - **Voir le butin** : ce qui vaut mieux que ce que tu portes d'abord, et la différence point par point.
- **Sur la carte, un seul panneau pour le donjon**, à droite, avec trois onglets : **Quêtes**, **Carte** et **Butin**. Le butin ne s'ouvre plus caché derrière les quêtes, et B ramène toujours aux quêtes. « Changer » (Menu) passe à un autre donjon.
- **Le chemin jusqu'à chaque boss** : sur le plan du donjon, choisis un boss, son chemin se dessine depuis le dernier boss tué, sinon depuis l'entrée ; un bouton à l'escalier mène à l'étage suivant. Quelques donjons (Scholomance, sept donjons neufs de Forever) n'ont pas encore de places connues : leurs boss sont listés dans l'ordre.
- **Les boss tués** sont cochés, avec l'heure, ce qu'ils ont lâché et qui l'a eu. « Nouveau passage » repart de zéro.
- **Tes objectifs sont un par un dans la colonne de gauche** de la fenêtre, **Réglages tout en bas** ; la page « Tes objectifs » disparaît. Aide et Découvrir sont en petit, en bas à droite.
- **À la manette, un bouton fait la même chose partout** : A choisir, Y y aller, X la carte, B un pas en arrière, View l'autre geste de la ligne (passer l'étape, ta liste ★), LB / RB l'onglet ou l'objectif d'à côté. Dans la page Donjon, LT / RT changent ce que tu veux y faire.
- **Corrigé** : une même quête affichée trois fois quand elle en ouvrait plusieurs ; « La carte du donjon » qui pouvait ne rien ouvrir depuis la fenêtre, carte fermée ; le compte de ton journal caché sous le bouton Objectif.

Le jeu ne dit pas à l'addon où tu es dans un donjon : ta place et celle de ton groupe sur le plan attendent un essai.

## 3.5.3

**Plus de donjons au choix.** (Le joueur : « là je suis niveau 59, je devrais avoir un peu plus de choix ».) Un `/reload` suffit.

- **Tes objectifs, Donjon** montre tous les donjons à ta portée, le plus proche de ton niveau d'abord. Avant, la liste s'arrêtait à quatre, et c'étaient les plus bas : au niveau 59, il manquait Scholomance, Stratholme, la Terrasse du Façonneur et Blackmaw Hold. La liste défile si elle est longue.
- **Raid** aussi montre tous les raids : il s'arrêtait à quatre sur six.
- **La Terrasse du Façonneur a de nouveau ses quêtes** (cratère d'Un'Goro, cinq quêtes : deux pour l'Alliance, trois pour la Horde), dans l'objectif Donjon comme sur la carte. La base de Questie avait changé le numéro de ce donjon, et l'addon les cherchait encore sous l'ancien. Une sixième, « Digestible Research », attend que Questie sache qui la donne.
- **La Cité de Dalaran** a une quête de plus pour l'Alliance, « More Unstable Magic ».

## 3.5.2

**Les addons ont leur Discord.** Un `/reload` suffit.

- **Découvrir** (`/mmir`, Découvrir) : tout en haut, une bande cadrée d'or, « Rejoins le Discord », avec le lien à copier (https://discord.gg/sSvyWUmXUU). On y trouve les nouveautés, de l'aide, un endroit pour signaler un bug et pour proposer une idée, en français et en anglais.

## 3.5.1

**Un seul signal à l'arrivée.** (Le joueur : « une fois qu'on est arrivé, c'est bon, on a compris ».) Un `/reload` suffit.

- **Le son et la vibration de la manette ne se répètent plus** sur le lieu d'une quête : une fois en arrivant, puis plus rien pour les monstres ou les PNJ autour de toi. Avant, chaque monstre tué pouvait lancer un petit trajet vers le suivant, avec son arrivée et son signal. Ils reviennent à l'endroit suivant, ou si tu repars loin et que tu reviens.
- **Le tracé ne repart plus pour quelques pas** tant que tu es sur place et que l'étape n'est pas finie. L'étape faite, il part vers la suivante, comme avant.

## 3.5.0

**L'objectif Donjon dit quoi faire, dans le meilleur ordre.** (Le joueur : « je ne sais pas trop où aller ».) Un `/reload` suffit.

- **L'ordre le plus court** : les quêtes à prendre, à finir et à rendre avant d'entrer sont numérotées depuis ta position, une zone après l'autre, puis l'entrée. **La zone où tu es passe en premier** ; quand tu changes de zone, la liste et le tracé se remettent dans l'ordre depuis là. « Avant d'entrer » (ton niveau, ton groupe) descend juste avant l'entrée. Avant, les chaînes passaient d'abord, puis les quêtes par niveau. Les distances de cet ordre sont à vol d'oiseau, sans les vols ni les bateaux.
- **Étape par étape** : pour une chaîne, la ligne dit la quête à prendre, à finir ou à rendre maintenant ; la suivante arrive dès que c'est fait. Les quêtes qui se prennent dans le donjon ou s'y font ont leur rubrique, « Dedans », après l'entrée. Une quête du donjon déjà prise, à finir dehors ou à rendre, est dans l'ordre aussi.
- **Un clic sur une ligne lance le chemin**, dans le suivi des quêtes et dans le panneau à droite de la carte (Y à la manette). L'info-bulle dit chez qui et où.
- **Les indices d'une quête prise** : elle reste à sa place dans l'ordre, et dessous tu lis ce qu'elle demande, ce qu'il te reste à faire, sur qui se trouve un objet, à qui la rendre, puis la quête suivante de sa chaîne. Avant, une quête dont le jeu ne donne pas le lieu (« écouter une histoire ») quittait l'ordre.
- **Le tracé continue** : une quête prise, finie ou rendue, le chemin part tout de suite vers l'étape suivante. Avant, il s'arrêtait à l'arrivée chez le donneur et ne repartait pas. C'est corrigé pour tous les objectifs. Un trajet que tu annules ne repart pas tout seul.
- **Une rubrique par zone**, qui se replie d'un clic dans le suivi. Ce que tu ne peux pas encore faire est sous « Pas encore » ; les quêtes à faire dans le donjon, déjà prises, sont au bout, repliées.
- **Le panneau de la carte défile** et montre tout l'ordre ; « Les PNJ à voir », qui le répétait, est retiré.
- **La carte ouverte par le journal (L)** montre d'abord l'ordre du donjon ; un second appui, tes quêtes. « L'ordre du donjon › », en haut du panneau, y ramène.
- **L'écran Donjon dit la même chose que le panneau et le suivi** (`/mmir donjon`) : une quête déjà prise dit où la finir ou à qui la rendre, et le chemin y mène, au lieu de toujours l'entrée. Une quête qui n'attend que ton niveau dit lequel, là comme dans le suivi. Les comptes laissent de côté les quêtes qui ne sont plus pour toi, et « N choses à faire avant d'entrer » compte tout.
- **Toutes les quêtes du donjon** sont dans sa liste, qui défile ; elle s'arrêtait à 7.
- **Une étape passée se reprend** : elle est sous « Passées », dans le suivi des quêtes et dans le panneau de la carte. Un clic (View à la manette, « Reprendre l'étape ») la remet à sa place dans l'ordre. Avant, il fallait rechoisir le donjon.
- **« C'est fait » quand tu as pris toutes les quêtes que tu peux faire dans le donjon**, celles qui se prennent dedans comprises. Ton niveau, ton groupe et l'entrée ne comptent plus ; une étape passée non plus. Le chemin vers l'entrée reste.
- **« À ta portée » : jusqu'à 3 niveaux au-dessus de toi**, dans l'écran Donjon et dans Tes objectifs (c'était 10 et 6). « Tous les donjons » montre les autres.
- **Les quêtes grises restent dans la liste** : tu peux préparer un donjon sous ton niveau. Une phrase de l'écran Donjon disait le contraire.
- **« Réglages par défaut » remet vraiment tout** : les calques de la carte et leurs détails, le chemin, les quêtes et la récolte sur la minimap, le bouton de la minimap, la place du suivi. Avant, ceux-là restaient comme tu les avais mis. Tes épingles et ton chemin ne changent pas ; des épingles cachées se voient de nouveau.
- **`/mmir reset` fait la même chose que ce bouton**, et demande d'abord si tu es sûr.
- **Des textes disaient l'ancien rangement des Réglages** : un module coupé, les quêtes élites écartées, « Y aller » coupé, l'Aide et la visite nomment maintenant la bonne page. L'Aide dit aussi `/mmir boussole`, `/mmir suivi replier` et `/mmir camera`.
- Les données sont à jour : QuestieDB 1.1.16, forever-db v2026.12.24.320 (624 bêtes à dépecer) et les recettes du jeu 1.60.1.71619. Les quêtes des Ruines de Lordaeron sont maintenant rangées dans leur donjon.

## 3.4.2

**La Boussole se déplace.** (Un joueur sur Steam Deck, le suivi des quêtes coupé, ne pouvait pas l'écarter du haut de l'écran.) Un `/reload` suffit.

- **Seule, la Boussole se glisse à la souris** : quand le suivi des quêtes est coupé (ou avec l'objectif Classique, ou le suivi de Questie ou d'EllesmereUI), elle est seule en haut de l'écran. Glisse-la où tu veux : elle garde sa place. Son info-bulle le dit.
- **« Remettre la Boussole en place »**, dans `/mmir` › Réglages › La Boussole (à la manette aussi), la rend en haut au centre. « Réglages d'origine : La Boussole » fait de même, et la puce d'or du sujet dit qu'elle a été déplacée.
- **`/mmir boussole`** remet maintenant la Boussole en place (il remettait le suivi des quêtes : c'est toujours `/mmir suivi replacer`).
- Logée dans le suivi des quêtes, elle ne change pas : elle suit le suivi, qui se glisse par son titre.

## 3.4.1

**Les boutons de la quête au milieu de l'écran sont retirés.** (Ils gênaient, surtout sur un petit écran comme celui du Steam Deck, et ne se déplaçaient qu'avec Maj + glisser.) Un fichier est retiré : il faut relancer le jeu, `/reload` ne suffit pas.

- **Le bouton de l'objet de quête et celui de la cible** ne sont plus posés à l'écran, et leurs deux raccourcis (Raccourcis › My Map Is Rich : utiliser l'objet de quête, cibler le monstre de la quête) sont retirés.
- **Les objets de quête restent dans le suivi des quêtes**, en petit, en face de chaque quête : un clic les utilise. Ils se coupent ou se remettent dans `/mmir` › Réglages › Le suivi des quêtes, « Montrer les objets de quête ».
- La case « Boutons de la quête (objet, cible) » quitte les détails du calque Quêtes et la page Le suivi des quêtes.

## 3.4.0

**Les Réglages repensés autour de ce que tu veux changer.** Un fichier est ajouté : il faut relancer le jeu, `/reload` ne suffit pas.

- **« Que veux-tu régler ? »** : `/mmir` › Réglages s'ouvre sur cinq familles : Ma carte, Aller quelque part, Mes quêtes et objectifs, Jouer à plusieurs, Confort et manette. Chaque sujet dit son état (« Affiché », « Coupé », « Équilibrée », « 100 % »…), avec une puce d'or quand tu y as touché.
- **Une famille, une liste, une page** : la liste des sujets reste à gauche, la page du sujet choisi à droite. Plus de rangée de neuf boutons, plus de note grise « c'est ailleurs » : chaque réglage a une page.
- **Les calques de la carte se règlent aussi ici** : chaque calque (Ton chemin, Donjons et raids, Maîtres de vol, Quêtes…) a sa page, avec les mêmes détails qu'au rail de la carte. Les deux changent le même réglage. Le bouton « Réglages de la carte… » du rail ouvre la page du calque choisi.
- **Réglages d'origine, sujet par sujet** : au pied de chaque page, « Réglages d'origine : … » ne remet que ce sujet. Le grand « Tout remettre d'origine » est sur l'entrée, dans « Quelque chose cloche ? ».
- **Chercher un réglage** : le champ en haut (Y à la manette) trouve un sujet ou un réglage par son nom, et ouvre sa page.
- **Cinq gestes pour qui sait ce qu'il veut** : le style de la carte, ma touche Objectif, replacer la carte réduite, remettre mes quêtes cachées, couper ou remettre un module.
- **L'essentiel n'existe plus** : ses choix sont dans leur sujet (la façon de marcher dans Marcher, la Boussole dans La Boussole, le suivi dans Le suivi des quêtes, le groupe dans Partager, les couleurs et le texte dans Texte et couleurs, la manette et ma touche Objectif dans Confort et manette).
- Les anciens noms (`/mmir reglages`, les « Régler › » des écrans d'objectif, la touche de la carte) mènent toujours au bon sujet.
- Pas encore : la colonne d'aperçu à droite des pages, le « Plus de réglages ▸ » replié, les sections grisées en combat, X = « Voir sur la carte », « Me guider › » à Select, et « Réglages d'origine » avec point or sur les pages de calque (prévus dans la maquette).

## 3.3.4

**Le suivi des quêtes se redimensionne, en largeur et en hauteur.** Un `/reload` suffit.

- **La largeur** va maintenant de 200 à 700 px (276 à 500 avant). Tire le bord gauche du suivi, ou le curseur de `/mmir` › Réglages › Suivi des quêtes.
- **La hauteur** se tire par le bord bas : c'est la hauteur au-delà de laquelle la liste défile. Le suivi reste court quand il y a peu à montrer. Un curseur « Hauteur du suivi » (Automatique = 60 % de l'écran) fait de même dans les Réglages.
- **Le coin bas-gauche** tire la largeur et la hauteur d'un seul geste.
- « Remettre le suivi en place » rend aussi la largeur d'origine et la hauteur automatique.

## 3.3.3

**Les boutons de la quête se coupent aussi dans les Réglages.** (Au milieu de l'écran, le bouton de l'objet de quête et celui de la cible gênaient, et la case pour les couper n'était que dans un détail du calque Quêtes.) Un `/reload` suffit.

- **Une case « Boutons de la quête (objet, cible) »**, en première ligne de `/mmir` › Réglages › Suivi des quêtes. C'est la même que dans le calque Quêtes de la carte (clic droit ou Y sur le calque) : cocher l'une coche l'autre. Elle coupe ou remet ensemble le bouton d'objet et celui de cible ; Maj + glisser les déplace toujours.
- Les données sont à jour : QuestieDB 1.1.15 et forever-db v2026.12.14.248 (544 bêtes à dépecer).

## 3.3.2

**La montée guidée laisse les quêtes répétables déjà faites.** (Le joueur : refaite, une répétable rapporte moins et ne sert plus vraiment.) Un `/reload` suffit.

- **Faite une fois, une répétable sort de la montée guidée.** Le Guide ne la met plus dans ta route de zones, ni dans Rester ici, Changer de zone, À prendre, ni dans ton circuit. Jamais faite, elle compte comme les autres, une fois : avant, la route les écartait toutes, et les propositions les gardaient même faites.
- **L'addon retient les répétables que tu rends**, pour chaque personnage : le jeu ne les compte en général pas faites. Une répétable finie qui quitte ton journal compte rendue, même quand le jeu ne le dit pas tout de suite.
- **Sur la carte, son « ! » bleu reste** (elle se reprend), et son info-bulle, comme sa fiche, dit « Répétable, déjà faite ». `/mmir pourquoi` le dit aussi.
- L'étape « Rendre » d'une répétable se coche maintenant dans la liste du circuit.
- Les répétables rendues avant cette version : si le jeu ne les a pas retenues, l'addon ne les connaît pas encore. Le Guide peut en proposer une une dernière fois, puis la laisse dès que tu l'as rendue.

## 3.3.1

**La montée guidée croit le donneur.** (Le Guide envoyait prendre « Poisoned Water » chez le Duc Hydraxis, qui ne la proposait pas, et y renvoyait encore après.) Un `/reload` suffit.

- **Une quête que le PNJ ne propose pas sort de ton circuit.** Le Guide choisit tes quêtes d'après la base des quêtes : ton niveau, ta race, ta classe, ce que tu as déjà fait, ta réputation… Le serveur de Forever en décide parfois autrement. Maintenant, quand tu parles au donneur et qu'il ne propose pas la quête, l'étape est passée et une ligne le dit dans la discussion : « Duc Hydraxis ne propose pas Poisoned Water pour l'instant, étape passée. » La quête revient à ton prochain niveau.
- La carte retirait déjà le « ! » d'une quête démentie. Ce démenti regarde maintenant toutes les quêtes que la base prête au PNJ, même quand les « ! » de la carte sont coupés.
- **Plus de « [0] » devant une quête que le jeu ne connaît pas encore**, dans le suivi des quêtes : son niveau vient de la base.

## 3.3.0

**La montée guidée part des zones les plus faciles.** (Le joueur trouvait les zones proposées trop dures, et n'en voyait jamais une plus basse que son niveau.) Un `/reload` suffit.

- **Tu règles le niveau des quêtes, plus celui des monstres.** Dans l'écran Niveau (Objectifs › Niveau), les dix cases de −6 à +3 s'appellent maintenant « Niveau des quêtes » : à −6, le Guide prend des quêtes jusqu'à 6 niveaux sous le tien. Seul le niveau de la quête compte : une quête de ta fourchette n'est plus écartée pour un monstre un peu plus haut.
- **Ta route de 1 à 60 commence par le plus facile.** À chaque étape, le Guide prend la zone dont les quêtes sont les plus basses, même sous ton niveau, puis remonte. Au niveau 55, réglé de −6 à 0, la route passe d'abord par Tanaris, Féralas, la Gorge des Vents brûlants, le Cratère d'Un'Goro, Azshara… au lieu de partir tout de suite vers les zones de ton niveau. Une zone où il te reste seulement quelques quêtes (4 au moins) entre aussi dans la route. La montée est plus tranquille, avec un peu plus de changements de zone.
- **Deux chiffres sur chaque ligne de « Tes zones ».** À gauche, les niveaux de la zone (« 48-55 »), aux couleurs du jeu selon ses quêtes : vert, plus basses que toi ; jaune, à ton niveau ; orange, au-dessus. À droite, ton niveau quand tu y seras : « toi 55-56 · 9 quêtes ». Dans la colonne de la zone choisie : « niveaux 48-55 · 15 quêtes » sous son nom, « toi 55 » en haut.
- Les propositions du Guide (Rester ici, Changer de zone, À prendre) suivent la même fourchette. L'aide (Les objectifs), la visite et `/mmir guide pourquoi` le disent.

**L'objectif Aucun devient Classique : tes quêtes comme sans l'addon.**

- **Classique** remplace Aucun (Objectif, ou Réglages › Objectifs › Au démarrage : « Le suivi classique »). Le suivi des quêtes du jeu revient comme avant ; sur la carte, le panneau de droite montre maintenant **tes quêtes, comme le journal du jeu** (avec leurs tris et la recherche), au lieu de te proposer quoi faire.
- **Le compte de ton journal sur son maximum** (« 23 / 25 »), quel que soit ton objectif : en haut de la liste des quêtes de la carte, dans le suivi des quêtes et dans la barre du bas de la fenêtre `/mmir` ; en quêtes libres et en Classique, aussi sous Objectifs, dans sa colonne de gauche. Il passe en or à 2 places du maximum, en rouge quand le journal est plein. Quand une quête prise le remplit presque, puis le remplit, une ligne le dit dans la discussion.
- **Abandonner les quêtes grises** : journal presque plein, un bouton « Abandonner N grises » s'ouvre à côté de la recherche, dans la liste des quêtes de la carte. Ce sont les quêtes trop faciles pour toi, pas finies. Tu confirmes d'abord.
- **Abandonner une quête à la manette** : dans la fiche d'une quête, Menu, deux appuis (le premier demande « Vraiment abandonner ? »). Avant, il fallait passer par le menu de la quête.
- **Abandonner depuis le suivi des quêtes** : le menu d'une quête (clic droit) propose de l'abandonner, ou d'abandonner toutes les grises, avec une confirmation.

## 3.2.0

**La montée guidée connaît enfin les nouvelles zones de Forever.** (Le joueur trouvait que le Guide oubliait les dernières zones, pourtant pleines de quêtes.) Un `/reload` suffit.

- **Le Mont Hyjal et Shen'dralas entrent dans ta route.** L'addon ne leur connaissait pas de niveaux : la montée guidée ne les proposait jamais, ni dans la route, ni dans « Rester ici » ou « Changer de zone », et la carte ne disait pas leurs niveaux. Hyjal (niveaux 55 à 60, plus de 150 quêtes) vient maintenant vers le niveau 54. Shen'dralas (38 à 45) vient vers 42. Une route de 20 à 60 passe ainsi d'environ 36 étapes à 26 : moins de changements de zone.
- **Une zone que Forever ajoutera ne se perdra plus.** Tant qu'on n'a pas écrit ses niveaux, le Guide les prend de ses quêtes. La synchronisation des données le signale, pour qu'on les écrive.
- **Les quêtes des nouveaux PNJ de Forever sont proposées.** Beaucoup de donneurs du Mont Hyjal, de Shen'dralas et des Rives Claires n'ont pas de faction dans la base des quêtes : l'addon les prenait pour des ennemis. Leurs quêtes n'avaient ni « ! » sur la carte ni place dans le Guide : 19 des 28 quêtes de Shen'dralas, une vingtaine à Hyjal et aux Rives Claires. Ces donneurs sont maintenant amicaux pour les deux factions, comme le fait Questie. Si l'un d'eux ne te propose pas sa quête quand tu lui parles, la carte s'en souvient et retire son « ! », comme avant.
- **Les quêtes prises en ville comptent.** Une quête prise à Hurlevent, Orgrimmar ou une autre capitale comptait dans la ville, qui n'a pas de niveaux, et sortait de ta route, même quand elle se fait ailleurs (« va voir au Bois de la Pénombre… »). Elle compte maintenant dans la zone où elle se fait : environ 230 quêtes, dont beaucoup de quêtes de classe. Le circuit passe toujours la prendre en ville.

**Métiers : les filons, les plantes et les recettes de Forever.**

- **La Récolte montre les filons de thorium lourd, la Démonsauge et la Marefoil** du Mont Hyjal, sur la carte et la minimap, et la tournée de « Je récolte » y mène. Leurs composants servent à des recettes de Forever (la barre de thorium lourd à 44). Le niveau de métier qu'ils demandent n'est dans aucune table du jeu : 300 pour le thorium lourd et 285 pour les deux plantes, en attendant de le relever en jeu.
- **Les recettes suivent le jeu du moment** (Forever 1.60.1.71346) : des paliers de couleur ont changé, surtout ceux des recettes propres à Forever. La synchronisation des données reprend maintenant les recettes d'elle-même quand le jeu change de version.

## 3.1.0

**Métiers : J'achète ou Je récolte, et tes courses à l'hôtel des ventes.** **Relance le jeu** : le module Métiers a un fichier de plus (un `/reload` ne le charge pas).

- **Deux façons de monter un métier.** En tête de l'écran Métiers (Tes objectifs › Métiers), deux gros boutons : **J'achète** ou **Je récolte**. Tant que tu n'as pas choisi, l'écran te le demande avant de montrer le plan. Le choix est gardé par personnage, et se change à tout moment, là ou dans Réglages › Objectifs. (Un joueur le demandait : « je suis riche, j'achète ; je suis pauvre, je vais chercher les composants moi-même ».)
  - **J'achète** : tout compte à son prix, et ton temps compte double. Le plan prend plus volontiers des recettes orange et jaunes, qui montent à coup sûr : moins de fabrications.
  - **Je récolte** : ce que tu peux miner, cueillir, dépecer ou prendre sur un monstre ne coûte que le temps d'aller le chercher (le triple sur un monstre : le butin n'est pas sûr). Ce que vend un marchand garde son prix. Le plan prend alors les recettes faites de ce que tu récoltes, et ses lignes le disent : « à récolter toi-même ».
- **La tournée suit ta façon.** En Je récolte, elle t'emmène au filon, à la plante, à la bête ou au monstre le plus proche, si tu as le métier qu'il faut (sinon à l'hôtel des ventes). En J'achète, elle t'emmène à l'hôtel des ventes. Les fournitures des marchands restent chez le marchand dans les deux cas. La Boussole et ton chemin suivent.
- **Tes courses à l'hôtel des ventes.** Avec Métiers pour objectif, un panneau s'ouvre à droite de la fenêtre de l'hôtel des ventes : ce qu'il te faut là, combien, à quel prix, et le total.
  - **Relever les prix** lit tout l'hôtel des ventes d'un coup et note le prix des composants de tes métiers. Le serveur ne le permet qu'une fois toutes les 15 minutes : le panneau dit combien de temps attendre.
  - **Acheter** : un clic sur une ligne (ou le bouton du bas) demande au serveur le prix exact de ce qui te manque. Le panneau te le dit (en rouge s'il dépasse de plus de 10 % le prix noté), et rien ne part sans ta confirmation. Un objet qui ne s'empile pas s'achète à la main, dans la fenêtre du jeu.
  - **À la manette** : X relève les prix (ou annule), Y achète le composant suivant (puis confirme). Les pastilles sont sur les boutons.

**La minimap ne noircit plus dans les villes et les cavernes.** (Demandé par le joueur : à Hurlevent, elle devenait noire en marchant, et il fallait zoomer pour la revoir quelques secondes.)

- C'est la minimap du jeu de Forever qui noircit là, même sans aucun addon. My Map Is Rich y dessine maintenant lui-même **le terrain sous tes pieds** : dans les rues des capitales, les cases de la minimap du jeu, vues du ciel ; dans une caverne, une mine, Forgefer ou Fossoyeuse, leur plan de l'intérieur.
- **À Hurlevent et à Orgrimmar, le plan de la ville**, comme le jeu le dessine : ses rues, ses toits et ses places en couleurs franches, tirés des fichiers du jeu. Les abords (et le port de Hurlevent) gardent les cases vues du ciel.
- Il passe **sous ta flèche** et sous les points du jeu (le groupe, les herbes et les minerais repérés) : rien ne disparaît. Il tourne avec la minimap, suit son zoom et prend sa forme (ronde, carrée, ou celle de My Interface Is Rich).
- Dans un bâtiment dont on n'a pas le plan (une auberge), et partout ailleurs, la minimap du jeu reste telle quelle.
- Il s'éteint dans Réglages › La minimap, « Le terrain dans les villes et les cavernes ».

**Montée guidée : ce qui est à rendre tout près se rend d'abord.** (Un joueur voyait le Guide l'envoyer loin alors qu'il avait une quête à rendre à côté.)

- **Une quête finie dont le preneur est tout près se rend tout de suite**, si le détour coûte moins d'une minute environ. Avant, le circuit cherchait seulement le chemin le plus court en tout : il gardait souvent cette quête pour le retour au même PNJ, et tu passais devant lui sans rien rendre. Maintenant, l'XP vient tout de suite (et parfois un niveau, qui ouvre de nouvelles quêtes).
- **Une quête que tu finis en route** fait de même : si son preneur est tout près, la Boussole y va d'abord, et la discussion le dit (« … est à rendre tout près, tu y passes d'abord »). Avant, l'étape en cours ne changeait que pour gagner au moins une minute de chemin.
- **Même dans la zone voisine** : une quête finie dont le preneur est dans une autre zone (la voisine, une capitale), mais tout près, entre dans le circuit. Avant, il ne gardait que les quêtes de sa zone.

**Métiers, Équipement et Raid : une erreur cachée corrigée.** Leurs étapes d'achat (un marchand, l'hôtel des ventes) gardaient l'endroit où acheter sous le même nom que ce qui dit au chemin d'où vient une étape. Le chemin s'arrêtait alors sur une erreur, que le jeu ne montre pas d'office : il pouvait ne plus se mettre à jour quand leurs étapes changeaient. C'était là depuis la 2.3.4.

## 3.0.5

**Métiers : moins de recettes vertes, et la chance de chaque ligne.** Un `/reload` suffit après une 3.0.x ; depuis une version d'avant, **relance le jeu**.

- **Le plan compte tes composants à leur prix.** Dans Tes objectifs › Métiers, le plan choisit à chaque point la recette qui coûte le moins par point. Ce que tu avais déjà dans tes sacs ne coûtait rien : une recette verte faite avec eux passait devant tout, même à 10 % de chance, et brûlait dix lots pour un point. Tes composants valent maintenant leur prix (relevé à l'hôtel des ventes, chez le marchand, ou estimé). (Un joueur trouvait qu'il faisait trop de vert.)
- **Le temps compte aussi.** Chaque fabrication compte pour un peu de temps, plus au rang Artisan qu'au rang Apprenti. Une recette jaune un peu plus chère passe donc devant une verte qu'il faudrait faire quatre fois. Le plan garde aussi moins longtemps une recette qui verdit.
- **Chaque ligne du plan dit sa chance et son coût par point.** Sous le nom de la recette : « 100 % › 45 % · 12 pa le point », la chance de gagner un point au début et à la fin de la tranche, et ce qu'un point coûte en composants (« ≈ » si un prix n'est qu'estimé).
- **Plus de prix relevés.** Quand tu parcours l'hôtel des ventes, My Map Is Rich relève aussi le prix des composants des recettes que le plan a comparées, pas seulement de celles qu'il a gardées : il les compare ensuite sur de vrais prix.
- **Les bêtes à dépecer à jour** (forever-db v2026.12.12.193) : 512 bêtes au lieu de 485, sur la carte et la minimap de la Récolte.

## 3.0.4

**Les icônes de quête au-dessus des monstres restent, même calque éteint.** Un `/reload` suffit après une 3.0.x ; depuis une version d'avant, **relance le jeu**.

- **L'épée et le sac au-dessus des monstres ne dépendent plus de la carte.** L'épée au-dessus des monstres à tuer, le sac au-dessus de ceux qui lâchent (ou vendent) ce qu'il te faut, le « ? » et le « ! » au-dessus des PNJ, et tes quêtes dans les info-bulles des monstres et des objets s'effaçaient quand tu éteignais le calque Quêtes sur la carte. Ils restent maintenant, comme ceux de la minimap depuis la 2.8.1. Pour les cacher, il y a leur case dans les détails du calque (clic droit sur le calque Quêtes, ou Y) : « Dans le monde (info-bulles, plaques de nom) ». Le niveau choisi en tête de ces détails (les miennes, à prendre, tout) vaut toujours pour eux, et ils restent effacés en Métiers, Équipement et Raid. Les barres de nom ennemies du jeu doivent être affichées (touche V) : l'icône se pose au-dessus. (Un joueur ne les trouvait plus depuis la mise à jour.)

## 3.0.3

**Plus de carrés en russe, et les quêtes et les bêtes à jour.** Un `/reload` suffit après une 3.0.x ; depuis une version d'avant, **relance le jeu**.

- **Plus de carrés en russe.** En russe, My Map Is Rich garde la police du jeu, et elle n'a ni le point médian (·), ni le signe « environ » (≈), ni la puce (•) : ils s'affichaient en carrés, dans presque chaque écran (« Уровень · прокачка », l'en-tête de `/mmir`, les étapes du suivi, les Nouveautés…). Ils sont remplacés partout par -, ~ et -, dans les textes comme dans ceux que l'addon assemble (le nom, la race, le niveau et la zone en tête de `/mmir`, les lignes du suivi, la fiche d'un point, le Guide, les écrans d'objectif). Les autres langues ne changent pas. (Un joueur russe l'a signalé.)
- **Les quêtes à jour** : QuestieDB 1.1.13.
- **33 créatures de plus** donnent un cuir ou une peau (485 en tout, d'après forever-db du 10 décembre 2026) : elles s'affichent dans le calque Récolte et sur la minimap, et la liste de courses de l'objectif Métiers les propose.

## 3.0.2

**Les boutons de quête disent où les cacher.** Un `/reload` suffit après une 3.0.0 ou une 3.0.1 ; depuis une version d'avant, **relance le jeu**.

- **Deux séries de boutons, deux réglages : leur info-bulle le dit maintenant.** Au survol de l'objet ou de la cible de quête, sous le centre de l'écran : « Pour les cacher : sur la carte, clic droit sur le calque Quêtes (ou Y), puis décoche « Boutons de la quête (objet, cible) » ». Au survol d'un objet de quête à côté du suivi des quêtes : « Pour les cacher : /mmir, Réglages, Le suivi des quêtes, décoche « Montrer les objets de quête » ». (Un joueur cherchait la case et ne la trouvait pas.)
- **Les bons boutons dans les aides de l'Équipement et des Raids.** Ta liste vide de l'Équipement dit que c'est A qui met l'étoile sur un objet (elle disait X) ; la liste d'un raid dit que LT à 1, ou le bouton x, retire un objet (elle disait X, qui va ailleurs depuis la 2.7.0).

## 3.0.1

**Les bêtes à dépecer à jour.** Un `/reload` suffit après une 3.0.0 ; depuis une version d'avant, **relance le jeu** (la 3.0.0 ajoute cinq addons).

- **7 créatures de plus** donnent un cuir ou une peau (452 en tout, d'après forever-db du 8 décembre 2026) : elles s'affichent dans le calque Récolte et sur la minimap, et la liste de courses de l'objectif Métiers les propose pour le Cuir léger et les autres.

## 3.0.0

**Tu choisis ce que My Map Is Rich charge : la montée guidée, les donjons, les raids, les métiers, l'équipement et la récolte deviennent des parties que tu peux décocher.** Cinq addons s'ajoutent à la liste des AddOns : **relance le jeu** (un `/reload` ne suffit pas). L'archive contient maintenant 9 dossiers, tous à mettre dans `Interface\AddOns` (l'application CurseForge le fait pour toi).

- **Six parties à part.** Dans la liste des AddOns de l'écran des personnages, sous My Map Is Rich : **Montée guidée** (le Guide, déjà à part depuis la 1.5), **Donjons**, **Raids**, **Métiers** (avec l'Atelier à côté de la fenêtre de ton métier), **Équipement** et **Récolte** (les filons, plantes, bêtes à dépecer et bancs de poissons, sur la carte et la minimap). Une partie décochée n'est pas chargée du tout : ni son code ni ses données ne prennent de mémoire. `/mmir sonde memoire` donne la part de chacune.
- **Ce qui reste toujours là** : la carte, les trajets, les lieux et Aller à…, les quêtes sur la carte, le suivi des quêtes et la Boussole, les épingles, le groupe. Les entrées des donjons et leur butin restent aussi sur la carte (le calque Donjons), même sans la partie Donjons.
- **Dans `/mmir`, Réglages › Objectifs** a une ligne par partie : son icône, son état (actif, coupé, ou ce qu'elle sera au prochain rechargement) et un bouton **Couper le module** ou **Remettre le module**. Un seul bouton **Recharger** applique tout. L'info-bulle dit ce que fait chaque partie et son nom dans la liste des AddOns. Tout se fait aussi à la manette.
- **Tes objectifs dit ce qui manque.** Quand une partie d'objectif n'est pas chargée, une ligne grise le dit (« Pas chargés : Raids. »), avec un bouton **Les modules…** qui mène à Réglages › Objectifs.
- **Ton objectif est gardé.** Si tu suivais un raid et que tu coupes la partie Raids, tu passes aux quêtes libres ; ton choix revient quand tu la remets. Les commandes d'une partie coupée (`/mmir raid`, `/mmir metiers`…) disent qu'elle est coupée et où la remettre.
- **Métiers sans Récolte** : les métiers d'artisanat se montent comme avant, mais le Minage, l'Herboristerie, le Dépeçage et la Pêche demandent la partie Récolte. L'info-bulle et le tutoriel le rappellent.
- **Le tutoriel gagne l'étape « Ce que tu veux ».** Dès l'étape 2, les six parties, cochées comme elles le sont, chacune avec son icône et une phrase. L'étape suivante, « Ce que tu peux couper », suit tes choix : elle ne propose pas de couper GatherMate2 si tu décoches la Récolte, ni ton guide de montée si tu décoches la montée guidée. Un seul rechargement fait tout (**Appliquer et recharger**, ou **Couper et recharger** s'il n'y a que des addons à couper), les parties et les addons en double, et le tutoriel reprend à l'étape suivante. Il a 9 étapes et se remontre une fois à tous.
- **Tu viens de la 1.7 ?** « Bienvenue dans la 3 » te montre ce qui a changé (les objectifs, ton chemin, la fenêtre `/mmir`, les parties à décocher), puis le tutoriel. Tout ce qui est arrivé depuis la 1.7.2 est détaillé plus bas, de la 1.8.0 à la 2.8.1.
- **Un accueil qui ne se perd plus.**
  - Un nouveau joueur qui coupait un addon pendant le tutoriel recevait « Bienvenue dans la 2 » après le rechargement : ce n'est plus le cas.
  - Le tutoriel ouvert depuis Bienvenue reprend à l'étape où il s'était arrêté, au lieu de repartir au début et de revenir à la connexion suivante.
  - Les Nouveautés ne se perdent plus derrière la visite : elles s'ouvrent quand tu la fermes.

## 2.8.1

**L'écran Donjon montre tous les donjons, et tu peux aller droit à l'entrée sans faire les quêtes.** Une image s'ajoute : **relance le jeu** (un `/reload` ne suffit pas).

- **Tous ceux à ta portée.** La liste de gauche (Objectifs › Donjon) s'arrêtait à 6 donjons : à partir du niveau 50, Hache-Tripes, Stratholme ou Scholomance n'y figuraient pas. Elle défile maintenant (à la molette, ou à la croix de la manette) et les montre tous.
- **« Tous les donjons », sous la liste**, ajoute les autres après « Les autres donjons » : ceux qui sont trop bas pour toi (marqués « trop bas ») et ceux qui sont pour plus tard. « Seulement ceux à ta portée » replie la liste. Le donjon que tu suis reste en tête, même hors de ta portée.
- **Juste l'entrée.** En bas de l'écran Donjon, à côté de « Suivre », le bouton « Juste l'entrée » suit le donjon sans sa chaîne ni ses quêtes : ton chemin n'a qu'une étape, l'entrée. « Avant d'entrer » ne compte plus que le niveau, le groupe et l'entrée. Les quêtes restent dans la liste, pour information.
- **Une fois le donjon suivi**, le même bouton passe de « Juste l'entrée » à « Avec ses quêtes ». Ce choix est gardé pour chaque donjon. Le panneau Donjon de la carte et le suivi des quêtes le suivent aussi.
- **La récolte se fait discrète sur la minimap.** Là où plusieurs marqueurs se touchaient (une rangée de filons, un bosquet de plantes), il n'en reste qu'un, toujours le même : il ne saute pas quand tu marches. Avec le pistage, les anneaux sont fins et à demi transparents ; sans lui, les icônes sont un peu plus petites et effacées. Le point jaune du jeu se voit toujours au milieu.
- **Les points de récolte plus bas que ton métier.** Ils n'apparaissaient jamais : seuls ceux qui te font encore gagner des points étaient montrés. Dans les détails du calque Récolte (clic droit, ou Y à la manette), « Quels points » remplace la case « Seulement ceux de ton niveau de métier » : **À ton niveau** (comme avant), **Aussi plus bas** (les points gris en plus, effacés, pour le cuivre ou la pacifique dont tu as encore besoin) ou **Tous** (aussi ceux trop hauts, en rouge). Sur la carte, les gris ne prennent jamais la place d'un point utile ; sur la minimap, ils passent en dernier quand plusieurs marqueurs se touchent.
- **Le tutoriel, remis à jour, se remontre une fois à tous.** Dès l'étape 2, « Ce que tu peux couper » montre ce que My Map Is Rich fait déjà (la carte du monde, les quêtes sur la carte, le suivi des quêtes, la flèche jusqu'au but, le guide de montée, la récolte) et coche les addons actifs chez toi qui font la même chose : OpenMap, Leatrix Maps, Mapster, Questie, pfQuest, TomTom, Guidelime, RestedXP, GatherMate2, Gatherer… **Couper et recharger** les coupe pour ce personnage ; l'interface recharge et le tutoriel reprend où tu en étais. Avant, la proposition attendait la dernière étape, et ne connaissait ni la récolte ni les guides. Les renvois du tutoriel et de la visite suivent aussi la fenêtre de la 2.7 (Réglages › L'essentiel, l'Aide de `/mmir`), et la dernière page de la visite la dessine avec sa colonne à gauche.
- **Tout ce qui s'affiche sur la minimap se règle au même endroit.** Réglages › La minimap a maintenant ses quatre cases, chacune avec son icône (l'explication au survol) : ton trajet, les étapes de ton chemin, les quêtes et la récolte. Avant, trois d'entre elles étaient cachées dans les détails des calques de la carte (elles y restent aussi). La minimap ne suit plus les calques : éteindre la récolte ou les quêtes sur la carte les garde sur la minimap, et inversement. Quelles quêtes, quels métiers et quels points se choisissent toujours au calque, pour la carte comme pour la minimap.
- **Le message « le jeu a bloqué My Map Is Rich (SetPreferredGamepadInteractTarget()) » ne revient plus.** Il apparaissait après qu'un bouton de l'addon avait ouvert la carte : c'est l'addon qui l'ouvrait, et le jeu bloquait ensuite le ciblage à la manette jusqu'au `/reload`. Maintenant, c'est le jeu qui ouvre la carte au clic : « Ouvrir la carte », « Aller à… » et « Ton chemin » dans `/mmir`, « Voir sur la carte » et ton chemin dans Tes objectifs, Signaler, le pied du suivi des quêtes, « Voir dans le journal » et la fin du tutoriel et de la visite (aussi avec A).
- **Les commandes et les raccourcis te demandent d'ouvrir la carte.** `/mmir chemin`, `/mmir guide`, `/mmir signaler`, `/mmir carte pins` et `/mmir carte draw`, comme les raccourcis « me localiser », « poser une épingle », « les épingles » et « la plume », ne l'ouvrent plus eux-mêmes. La discussion dit « Ouvre la carte (M) pour continuer », et l'action se fait dès que tu l'ouvres, dans la minute.
- Si le jeu bloque encore l'addon un peu après un geste, le message dit lequel, et depuis combien de temps.

## 2.8.0

**Tes ressources de récolte sur la carte et la minimap, dépeçage et pêche compris : plus besoin d'un autre addon.** Deux fichiers s'ajoutent : **relance le jeu** (un `/reload` ne suffit pas).

- **Toujours là, quel que soit l'objectif.** Les filons, les plantes, les bêtes à dépecer et les bancs de poissons de tes métiers s'affichent sur la carte (le calque Récolte) même si tu suis la montée guidée, un donjon ou ton équipement. Avant, ils n'apparaissaient qu'avec l'objectif Métiers. Chaque icône garde ta couleur : orange, un point presque sûr ; jaune ; vert ; les grises ne sont pas montrées.
- **Aussi sur la minimap.** Les 30 plus proches de toi, avec la même couleur et la même info-bulle. Ces marqueurs disent où un filon, une plante ou une bête **peut** être.
- **Le vrai point jaune quand il y a vraiment quelque chose.** Lance le pistage de ton métier (Découverte de gisements, Découverte d'herbes, ou Pistage des bêtes pour un chasseur dépeceur) : le jeu montre alors ses petits points jaunes, là où il y a vraiment quelque chose à récolter. Sur la minimap, les marqueurs de ce métier deviennent des anneaux vides de leur couleur :
  - un anneau avec le point jaune au milieu : la plante (ou le filon, la bête) est vraiment là ;
  - un anneau vide : elle peut y apparaître, mais pas en ce moment.

  Le survol d'un anneau donne l'info-bulle du jeu sur le vrai nœud. Sans pistage, les icônes pleines reviennent. Sur la carte, rien ne change. L'info-bulle d'un marqueur te le rappelle quand tu connais le pistage sans l'avoir lancé.
- **D'office selon tes métiers.** Chaque métier de récolte que tu as est allumé tout seul ; un métier que tu n'as pas ne montre rien. Un personnage sans métier de récolte ne voit aucune icône.
- **Tout se règle au même endroit : le calque Récolte**, à gauche de la carte.
  - Un clic sur son bouton cache toute la récolte, sur la carte et la minimap.
  - Un clic droit (ou Y à la manette) ouvre ses détails : une case par métier que tu as, « Seulement ceux de ton niveau de métier » et « Aussi sur la minimap ».
  - L'info-bulle de chaque icône, sur la carte comme sur la minimap, le rappelle. Réglages › La minimap aussi, d'une ligne grise.
- **Le Dépeçage.** Les bêtes à dépecer sont sur la carte, avec le niveau qu'elles demandent, leur niveau et ce qu'elles donnent (dans l'info-bulle). Dans l'objectif Métiers, le Dépeçage se monte comme le Minage : les bêtes les plus proches à ton niveau, puis la sorte suivante. La liste vient de forever-db (relevée sur WoW Forever, d'après Drop Tables) : une bête très rare peut manquer.
- **La Pêche.** Dans l'objectif Métiers, la Pêche propose les zones les plus proches où chaque lancer prend (orange), ta zone d'abord ; chaque prise peut donner un point. Dans chaque zone, elle t'emmène au banc de poissons le plus proche. Plus de 1 400 bancs sont sur la carte et la minimap (une dizaine de sortes, des côtes de Strangleronce aux lacs de Féralas), au lieu d'environ 150 : ce sont les endroits où un banc peut apparaître, pas forcément là en ce moment.
- **Les cuirs dans la liste de courses.** Le Cuir léger, le Cuir moyen et les autres ont maintenant une source « Dépeçage » : la bête la plus proche qui les donne, avec le chemin pour y aller.
- Les crédits citent forever-db et les contributeurs de Drop Tables.
- **« Objectif » sur la carte ouvre directement Tes objectifs.** Le bouton en haut du panneau de la carte (LT à la manette) et la touche Objectif ouvrent maintenant, carte ouverte, la même page Tes objectifs que le suivi des quêtes, par-dessus la carte. La petite fenêtre « Tes objectifs » de la carte, qui faisait doublon, est partie, avec son « ton objectif : %s. » mal rempli.

## 2.7.2

**Vider vide vraiment ton chemin, après te l'avoir demandé.** Un `/reload` suffit.

- **Vider demande d'abord.** Une petite fenêtre dit ce qui va partir : « Vider » confirme, « Garder » (ou Échap, ou B à la manette) ne touche à rien. Le bouton Vider du panneau de la carte, celui du menu de Ta route, celui de Tes objectifs et `/mmir chemin vider` passent tous par elle.
- **Puis tout part** : tes étapes, le trajet en cours, et les étapes de ton objectif (ses quêtes, ses objectifs). Avant, seules tes étapes partaient, et celles de l'objectif revenaient aussitôt. La Boussole, Ta route, le tracé sur la carte et le suivi des quêtes se vident ; aucun trajet ne repart tout seul.
- **Ton objectif reste choisi, son chemin vide.** Le suivi des quêtes dit « Ton chemin est vide », avec **Reprendre le chemin** en bas ; le panneau de la carte, Tes objectifs et les panneaux Donjon, Métiers, Raid et Équipement le proposent aussi. Lancer un circuit du Guide ou suivre un autre objectif remet aussi un chemin plein. Le chemin reste vide après un `/reload` ou une reconnexion.
- **Annuler** remet tout pendant 10 secondes, comme avant. Une étape que tu ajoutes toi-même après avoir vidé part comme d'habitude.
- **Le suivi des quêtes reste en combat.** Avant, il se repliait : la liste, la barre et le pied s'effaçaient, le reste et la Boussole pâlissaient. Il reste maintenant entier, et la Boussole garde sa ligne du dessous. Si tu préfères l'ancien comportement : Réglages › Le suivi des quêtes › En combat, « Replié » ou « Caché ». Qui l'avait laissé replié (le réglage d'origine) passe une fois à « Il reste » ; « Caché » est gardé.
- **La quête en cours est mieux décrite dans le suivi**, en montée guidée. Sous ses objectifs, elle dit maintenant ce qu'elle demande, avec le texte de ton journal, puis à qui la rendre (« Puis à rendre à … »). Avant, elle n'avait que ses objectifs, et c'était la moins décrite de la liste. Les autres quêtes restent courtes.
- **Le niveau des monstres change vraiment les zones du Guide** (écran Niveau). Le haut de la fourchette peut maintenant descendre sous ton niveau : de −4 à −1, par exemple, tu ne combats que des monstres plus bas que toi, et le Guide va chercher des zones plus faciles. Un clic sur une case y amène le bord le plus proche de la fourchette (pour −4 à −1 depuis −3 à +3 : clique −4, puis 0, puis −1). Et le Guide préfère maintenant le bas de la fourchette : une quête facile compte plus qu'une quête du haut qui rapporterait un peu plus d'XP. La montée est un peu plus lente, plus tranquille. Le rythme « Le plus rapide » garde ses propositions à l'XP seule ; ta route de 1 à 60 préfère le bas dans tous les cas.

## 2.7.1

**Le suivi des quêtes à la taille des menus, et plus large si tu veux.** Un `/reload` suffit.

- **Le texte du suivi des quêtes a la taille de celui de la fenêtre de l'addon.** Le suivi grossit maintenant d'un bloc, comme la fenêtre, et à la même échelle : quand tu changes la taille du texte (Réglages › L'essentiel), les deux suivent ensemble. La fenêtre ne dépasse jamais de l'écran : quand elle s'arrête de grossir, le suivi aussi. La Boussole et le Guide logés dans le suivi suivent avec lui ; seuls, ou sur la carte, ils gardent la taille du texte réglée.
- **Un suivi plus large.** À la souris, tire son bord gauche : il s'élargit vers la gauche et reste collé à droite. À la manette, Réglages › Le suivi des quêtes › Largeur du suivi, de sa largeur d'origine (100 %) à presque deux fois plus large. « Remettre le suivi en place » lui rend aussi sa largeur d'origine.
- **Le Guide ne fige plus l'image quand il compare les zones.** Ses temps de trajet se calculent quelques millisecondes par image, au lieu d'un bloc qui arrêtait le jeu jusqu'à deux dixièmes de seconde. Les propositions sont les mêmes, elles arrivent un instant plus tard.
- **La carte ouverte, rien de lourd ne se charge plus derrière elle** : les données des chemins à pied de ton continent attendent que tu la refermes. Un itinéraire que tu demandes les charge tout de suite, comme avant.
- **Les icônes des quêtes ne retiennent plus l'image à l'ouverture de la carte.** Elles se posent quelques millisecondes par image, au lieu de 250 d'un coup (plus de deux dixièmes de seconde à la première ouverture). Carte fermée, elles se refont en arrière-plan quand ton journal change : la carte les trouve posées en s'ouvrant.
- **La première ouverture de la carte ne fige plus.** La liste des quêtes, à droite de la carte, créait toutes ses lignes au moment où tu ouvrais la carte pour la première fois : plus d'une demi-seconde d'image arrêtée, davantage avec une grande carte. Elles se créent maintenant pendant l'écran de chargement. Et la carte se prépare vraiment pendant que tu joues : avant sa première ouverture, elle ne savait pas encore sa taille et ne préparait rien. Elle reprend maintenant celle de ta dernière ouverture, et ses images sont chargées avant que tu l'ouvres.
- **`/mmir carte temps` en dit plus** : les premières images de l'ouverture une par une, et l'image de l'ouverture coupée en trois (le jeu, l'addon, l'affichage). Tout est gardé à chaque ouverture : un `/reload` suffit pour le relire. `/mmir carte temps nu` montre, à l'ouverture suivante seulement, la carte du jeu seule et la mesure de la même façon : pour savoir ce que le jeu prend sans l'addon. `/mmir carte temps etapes` montre la carte couche par couche à l'ouverture suivante, et mesure chacune.

## 2.7.0

**Une seule fenêtre pour tout, les Objectifs d'abord.** Un fichier est ajouté : **relance le jeu** (un `/reload` ne suffit pas).

- **Une fenêtre au lieu de six.** Le bouton de la minimap (et `/mmir`) ouvre une seule fenêtre, sur l'écran de l'objectif que tu suis : Niveau en montée guidée, Donjon, Métiers, Raid ou Équipement ; Tes objectifs en quêtes libres ou sans objectif. Les écrans d'objectif gardent leur taille et leurs trois colonnes.
- **À gauche, les catégories** : Objectifs (avec, dessous, ce que tu suis), Réglages, puis en bas Aide (« nouveau » après une mise à jour) et Découvrir. **En haut, les écrans de la catégorie**, en boutons rouges : celui affiché est cerclé d'or, celui de ton objectif porte le losange d'or et où tu en es (« niv. 15 », « 112/150 », « 2/5 »).
- **Le bouton Objectif du suivi des quêtes** ouvre la fenêtre sur Tes objectifs (un second clic la referme), et ta touche Objectif aussi, carte fermée : le petit menu des objectifs sous le suivi est parti. Carte ouverte, Objectif (LT) ouvre toujours Tes objectifs sur la carte.
- **Sur la carte**, dans la colonne : Ouvrir la carte, Aller à… et Ton chemin (avec son nombre d'étapes). La carte s'ouvre là où il faut, la fenêtre se ferme.
- **Tes objectifs** (Objectifs, premier bouton, ou `/mmir objectifs`) : les sept objectifs à gauche, le suivi marqué « suivi ». À droite, celui que tu montres : ce qui change quand tu le suis (sur la carte, sous la minimap, dans ton chemin), ton choix sur place (ton rythme, quel métier, quel donjon, quel raid, le tri de tes quêtes), ses premières étapes, puis **Suivre**. Rien ne change tant que tu ne cliques pas Suivre ; le bouton dit ce qu'il remplace, et Annuler remet ton chemin pendant 10 secondes. En haut, la bande **Maintenant** : ton étape, Y aller, Voir sur la carte, Ton chemin ; à la toute première ouverture, Bienvenue et la visite.
- **Un seul objectif suivi, toujours** : un seul losange, une seule étiquette « suivi ». Suivre un autre objectif, ou un autre donjon du même (« Suivre plutôt : La Prison »), remplace le tien.
- **La même barre en bas de chaque écran d'objectif** : l'objectif que tu suis et son étape, Y aller, le bouton de la carte de l'écran, Arrêter (l'objectif Aucun). Quand tu regardes autre chose que ce que tu suis, elle le dit et propose Suivre. Les boutons « Préparer ce donjon », « Monter ce métier » et « Préparer ce raid » des colonnes sont partis : c'est la barre qui suit.
- **Réglages** : L'essentiel, puis une rubrique par bouton du haut (Carte, La minimap, Y aller, Le suivi des quêtes, Groupe et partage, Objectifs, Manette, Interface), chacune sur toute la largeur, en deux colonnes. Le bouton d'une carte de L'essentiel porte le nom de sa rubrique (« Carte › »). La liste « Tes objectifs » de la rubrique Objectifs est partie : chaque objectif se règle dans son écran.
- **À la manette** (carte ouverte) : la croix, A, B ferme ; **LB / RB** passent à l'écran d'à côté (à la catégorie d'à côté pour Aide et Découvrir) ; **X** : Y aller ; Y garde le sens de chaque écran. La barre du bas dit ce que font les boutons.
- **Échap** ferme la fenêtre (hors combat), même ouverte par-dessus la carte.
- **Nouvelles commandes** : `/mmir objectifs`, `/mmir niveau`, `/mmir donjon`, `/mmir reglages`.
- **Corrigé** : dans l'écran Donjon, quand il n'y a pas de donneur à rejoindre (pas de quête choisie, une quête déjà prise ou sans donneur connu), la troisième colonne montre de nouveau comment aller jusqu'à l'entrée, et View l'ajoute à ton chemin : l'entrée n'était jamais trouvée.

## 2.6.8

**L'écran Niveau, plus clair et moins dense.** Un `/reload` suffit.

- Plus rien ne se chevauche, à toutes les tailles du texte : chaque bloc prend la hauteur de son texte et le suivant se pose dessous. Avant, la description de Montée guidée sortait de son cadre, l'aide des monstres passait sous « Proposer les donjons », la première zone touchait la phrase du haut et « tu es ici » était coupé par « Pourquoi ».
- **Ce que tu vises** : l'étiquette « Comment tu veux monter » est partie, les deux cadres suffisent. Le niveau des monstres se règle en cliquant sa case : une case sous 0 fixe le plus bas, 0 ou au-dessus le plus haut. Les flèches « de < > à < > » sont parties, « niveau 49 à 52 » reste, et l'explication est dans l'info-bulle des cases. Le rythme « Toutes les quêtes » s'appelle « Toutes » sur son onglet ; le nom entier et ce qu'il fait sont dans l'info-bulle. La phrase du bas n'apparaît plus qu'en quêtes libres.
- **Tes zones, de 1 à 60** : une ligne par zone (la tranche, la zone, ses quêtes à droite) et une phrase d'intro plus courte. Une zone où la route te fait revenir le dit : « 13 quêtes · retour ». La légende « ou … » et la liste des donjons du bas sont parties : l'onglet Donjon les montre.
- **La zone choisie** : l'autre zone possible de la tranche a son bouton, « Prendre Azshara à la place », sous le pourquoi (LT / RT à la manette, comme avant). Le pourquoi ne répète plus le nombre de quêtes, déjà écrit sous le nom de la zone. Ce qui ne tient pas au-dessus des boutons A et Y n'est plus montré.

## 2.6.7

**L'Accueil du Guide se lit à toutes les tailles du texte.** Un `/reload` suffit.

- Dans le suivi des quêtes et sur la carte, le Guide grossit d'un bloc avec la taille du texte, mais sa place, elle, ne s'élargit pas, et son Accueil était posé au pixel pour la taille du jeu : avec une taille du texte au-dessus de 100 % (Réglages), ton nom chevauchait l'XP qui reste, le temps d'une proposition cachait sa nature et son titre, le texte des boutons Commencer et Ajouter au chemin sortait du bouton, et les deux liens du bas se superposaient.
- Chaque ligne prend maintenant la hauteur de son texte, et ce qui ne tient pas passe dessous : l'XP qui reste sous ton nom, les boutons du rythme sous « Rythme », les boutons sur deux lignes, « Menu : à prendre, donjons » sous « Tes zones, de 1 à 60 ».
- Une proposition dit « en comptant le chemin » s'il y a la place ; sinon son temps seul, et l'info-bulle le dit en entier. Un titre trop long finit par « … ».
- Les propositions qui ne tiennent plus dans la hauteur du suivi ne sont plus montrées par-dessus les boutons : il y en a moins, en entier.
- À la souris, passer sur une ligne ne la choisit plus : dans l'écran Niveau, la zone où était resté le cadre de la manette (ta zone, souvent) se rechoisissait au survol après que tu avais cliqué une autre zone. Même chose dans les écrans Donjon, Raid, Équipement et Métiers, et dans la liste des quêtes de la carte. Seul le clic choisit ; à la manette, la croix choisit toujours la ligne où elle arrive.

## 2.6.6

**Les quêtes qui s'ouvrent en route entrent dans ton circuit.** Un `/reload` suffit.

- En montée guidée, une quête de la zone qui s'ouvre pendant le circuit y entre maintenant : celle qu'un niveau pris rend possible, celle qu'une quête rendue débloque sans en être la suite directe. Avant, elle attendait la proposition suivante du Guide, une fois le circuit fini.
- **Ce qui entre** : les quêtes de la zone que le Guide te proposerait à ce moment, dans ta difficulté, au rythme que tu as choisi (pas les élites si tu les as écartées, pas celles de donjon). Au rythme Le plus rapide, une quête qui rapporte peu entre si elle allonge le trajet de moins d'une minute, comme au lancement.
- **Où** : à leur meilleure place, puis le circuit se remet en ordre au plus court depuis là où tu es. L'étape vers laquelle tu vas ne change toujours que pour une minute gagnée.
- **La discussion les nomme** (« Guide : … vient de s'ouvrir dans la zone, ajoutée à ton circuit. »).
- Une quête que le Guide proposait déjà au lancement et que le rythme a laissée n'est pas annoncée plus tard comme nouvelle ; une quête regardée ne l'est qu'une fois.
- Le Guide refait ses propositions un instant après chaque niveau et chaque quête rendue, hors combat et hors instance : l'ajout vient à ce moment-là.

## 2.6.5

**Un circuit plus court, refait en route.** Un `/reload` suffit.

- **Moins d'allers-retours.** La montée guidée range maintenant son circuit geste par geste : prendre une quête, chacun de ses objectifs, la rendre. Chaque geste vient après ce qu'il demande, et l'ordre est cherché au plus court.
  - **Une quête se rend au passage**, sans attendre que toutes celles du même PNJ soient finies : sa suite se prend tout de suite, et ses objectifs se font avec ceux d'à côté.
  - **Un monstre, un objet, un PNJ qui est à plusieurs endroits** : le circuit va à l'endroit qui est sur ton chemin, plus à celui qui est près du donneur.
  - Les gestes qui se suivent chez le même PNJ font toujours une seule étape (« Rendre 2 quêtes à… »).
- **Refait à chaque quête qui bouge** : prise, un objectif rempli, finie, rendue, abandonnée, ou un niveau pris. Le circuit est recalculé depuis là où tu es. L'étape vers laquelle tu vas ne change que si le nouvel ordre fait gagner au moins une minute ; la discussion le dit alors (« Guide : circuit remis en ordre, bien plus court. Maintenant : … »). Une étape finie laisse le circuit choisir librement la suivante.
- **Les suites de chaîne de la zone sont prévues** dès le lancement, si leur niveau sera le tien : le circuit garde pour après les objectifs qui sont près d'elles. Dans le suivi, elles sont pâles, « Prendre chez… », jusqu'à ce que la quête d'avant soit rendue. Une suite qui ne vient pas (un niveau qui manque) est laissée.
- **Au rythme Le plus rapide**, une quête de la zone laissée parce qu'elle rapporte peu entre dans le circuit si elle allonge le trajet de moins d'une minute.
- Les circuits de donjon et les feuilles de route de l'onglet Donjons ne changent pas.

## 2.6.4

**Les quêtes prises en route entrent dans ton circuit.** Un `/reload` suffit.

- En montée guidée, le circuit était calculé une fois, à son lancement : la suite d'une chaîne que te donnait un PNJ en rendant une quête, ou une quête prise de toi-même, n'y entrait pas, et le suivi la cachait jusqu'à la fin du circuit.
- Maintenant, une quête prise pendant le circuit y entre : ses objectifs, puis l'étape pour la rendre, là où ils allongent le moins le trajet, après l'étape en cours. Une étape à venir chez le même PNJ, ou pour le même monstre, la prend en plus (« Rendre 2 quêtes à… »). La discussion le dit : « Guide : … ajoutée à ton circuit ».
- Elle apparaît dans la liste du suivi, sous la Boussole, et dans « Ta route » sur la carte, à sa place dans l'ordre.
- Seulement une quête de la zone du circuit (son preneur ou l'un de ses objectifs y est) : une quête prise pour une autre zone attend la proposition suivante du Guide. Pas une quête de donjon, ni pendant le circuit d'un donjon ou d'une feuille de route.

## 2.6.3

**Les quêtes élites, à ton choix.** Un `/reload` suffit.

- **Proposer les quêtes élites** : une case dans l'écran Niveau (sous les réglages du Guide, elle vaut pour les deux façons de monter) et dans Réglages › Objectifs de `/mmir`. Cochée par défaut : rien ne change tant que tu n'y touches pas.
- Décochée, seul, tu n'as plus à les esquiver :
  - **en montée guidée**, le Guide ne te propose plus de quête élite à prendre : ni dans ses propositions, ni dans « À prendre », ni dans tes zones de 1 à 60 (le nombre de quêtes et l'XP de chaque zone sont recomptés sans elles). Le circuit en cours saute l'étape qui ne servait qu'à en prendre une, et la liste du suivi ne les montre plus ;
  - **en quêtes libres**, la carte n'a plus de « ! » pour elles (ni les « ! » violets des quêtes bientôt prêtes). `/mmir pourquoi` le dit.
- Les élites déjà dans ton journal restent, avec leurs objectifs. Les quêtes de donjon et de raid gardent leur propre réglage (le calque Quêtes, la case des donjons de l'écran Niveau).

## 2.6.2

**La montée guidée montre tes quêtes, dans l'ordre.** Un `/reload` suffit.

- **Dans le suivi des quêtes** (sous la minimap), sous la Boussole : les quêtes du Guide dans l'ordre où il les fait, présentées comme en quêtes libres. Le titre à la couleur de son niveau, ses objectifs dessous (« Relique d'Eldarath : 4/12 »), « Rendre à… » en vert quand elle est finie, la distance à droite.
  - **La barre d'or** marque la quête de l'étape en cours.
  - **Les quêtes que tu n'as pas encore** sont à leur place dans l'ordre, en pâle, avec « Prendre chez Archimage Tervosh · Marécage d'Âprefange ». Un clic t'y emmène ; prise, elle s'allume et montre ses objectifs.
  - Les quêtes de ton journal que le Guide ne fait pas dans ce circuit n'y sont plus : elles restent dans la liste des quêtes de la carte.
  - Sous la Boussole, il ne reste que le pourquoi de l'étape : les objectifs sont dans la liste. « Ensuite » dit toujours la zone d'après ; le pied ouvre la carte.
- **Sur la carte, « Ta route »** montre la même liste, à la manette comme à la souris : chaque quête avec son rang, son niveau, son titre, son compte (« 4/12 », Terminée), et ses objectifs dessous. Tes propres étapes restent en tête. La case dit la quête choisie : où, pourquoi, Itinéraire (Y), Passer (View, la quête de l'étape en cours), Fiche (A, une quête au journal).

## 2.6.1

**La montée guidée oublie vraiment tes quêtes faites.** Un `/reload` suffit.

- **Tes zones, de 1 à 60** (l'écran Niveau, et le panneau du Guide sur la carte) : la route ne compte plus les quêtes que tu as déjà rendues quand le jeu en envoie la liste, un peu après la connexion. Avant, elle les comptait jusqu'à ton prochain niveau ou ta prochaine quête prise ou rendue.
- Elle ne compte plus non plus les quêtes qu'une autre a fermées : l'autre choix d'une paire, l'approche d'une quête déjà faite, une étape d'une chaîne que tu as dépassée. Le nombre de quêtes et l'XP de chaque zone sont plus justes, et la zone choisie aussi.
- Les idées du Guide et le circuit les écartaient déjà : rien n'y change.
- **Choisir une zone dans l'écran Niveau, c'est la faire**, la tienne ou une autre de tes zones de 1 à 60. Le bouton dit **Y aller** : le circuit de cette zone remplace celui d'un donjon ou d'ailleurs (par exemple Maraudon alors que tu as choisi Azshara). Ton chemin t'y emmène, puis enchaîne ses quêtes. La liste montre ce que le Guide fera dans la zone choisie, pas le chemin d'ailleurs.
  - « Reprendre le chemin » ne revient que si ton chemin est déjà celui de cette zone.
  - Si le Guide calcule encore, le circuit part dès que le calcul est fini.
  - S'il n'y a rien à faire dans ta difficulté : pour une autre zone, le bouton redevient « Mettre au chemin » (son milieu) ; pour ta zone, il n'apparaît pas. Dans les deux cas, le circuit d'ailleurs s'arrête.
- **Décocher « Proposer les donjons de ton niveau » arrête le circuit d'un donjon en cours.**
- **Le suivi de la montée guidée dit enfin quoi faire** (sous la minimap, comme la maquette « Suivi ») :
  - **les étapes se disent en phrases** : « Prendre « Fragments d'Ombréclat » », « Rendre 3 quêtes à Saule », « Ramasser · Bandeau rouge ». Avant, on lisait « Prendre · Archimage Tervosh » sans savoir quelle quête. Partout où une étape s'écrit : le suivi, la Boussole, le panneau de la carte, Ta route ;
  - **la Boussole dit chez qui aller** quand la phrase ne le dit pas : « Archimage Tervosh · Marécage d'Âprefang, au sud-est » ;
  - **sous la Boussole, pourquoi l'étape** (« Pour Maraudon : à prendre avant d'entrer. », « Tu passes niveau 53 en rendant ici. », « À la clé : 3 000 XP. ») **et ce qu'il y a à y faire**, coché à mesure : les quêtes à prendre ou à rendre chez ce PNJ, les objectifs du jeu (« Voleurs défias tués : 4/15 »). Avant, cette liste n'apparaissait que la Boussole coupée ;
  - **le titre dit le but** : « Préparer Maraudon », « Quêtes · Désolace », au lieu d'un nom seul ;
  - **« La suite »** : les temps à la minute (« ~ 12 min », plus « 11 min 58 ») ; la souris sur une étape montre chez qui, où, et ses quêtes ;
  - **« Ensuite »** dit la zone d'après sur ta route, avec tes niveaux (« Féralas, niveaux 53 à 55 »), et plus la zone de la dernière étape ;
  - l'étiquette « Niveau · montée guidée » ne passe plus sous le bouton Objectif quand le texte est grand.

## 2.6.0

**La carte réduite devient une vraie fenêtre, et ton chemin reste propre.** Après la mise à jour, **relance le jeu** : deux fichiers s'ajoutent, un `/reload` ne les charge pas.

- **La carte réduite, une vraie fenêtre** : le cadre doré du jeu ne se voit plus autour. Une fenêtre aux couleurs de ton thème entoure la carte, ton panneau de droite et la barre d'aide.
  - **La barre de titre** dit la zone et son continent. Tire-la pour déplacer la carte ; la croix × y ferme la carte.
  - **Le panneau de droite est dedans** : ouvert, la fenêtre s'élargit ; fermé, elle se resserre. La carte garde sa taille.
  - **La barre d'aide** est le pied de la fenêtre.
  - **La poignée du coin** (en bas à droite, à la souris) agrandit ou rapetisse la carte, de 70 à 200 % : le même réglage que Réglages › Carte, qui reste pour la manette.
  - En haut à droite de la carte, quatre carrés au lieu de cinq : Fermer est passé dans la barre de titre.
  - Le plein écran ne change pas.
- **Choisir, c'est partir** : dans Tes objectifs (LT), chaque objectif dit sa première étape (« D'abord : … »). Le choisir t'y emmène tout de suite, sans autre bouton.
- **Ton chemin propre** : avant, on ajoutait des étapes sans jamais pouvoir les vider. Maintenant :
  - **changer d'objectif vide tes étapes** (celles que tu avais ajoutées) et arrête le trajet en cours. Une bande « Ton chemin est vidé » propose **Annuler** pendant 10 secondes, dans le panneau de la carte, dans le suivi et dans Tes objectifs ;
  - **« Vider »** est en vue : en haut du panneau de la carte (« Tes étapes : 3 · Vider ») et dans Tes objectifs ; le menu de Ton chemin et du suivi le gardent aussi. `/mmir chemin vider` fait de même ;
  - les étapes de ton objectif ne se vident pas : elles reviennent avec lui ;
  - en Métiers, la récolte ne copie plus ses nœuds dans tes étapes : ils sont déjà les étapes de l'objectif, et le bouton **Reprendre le chemin** te remet en route.
- **Maintenant** : le panneau de la carte commence par l'étape en cours. Sa flèche tourne avec toi, sa distance se met à jour, et elle dit pourquoi (la quête, le maître, le donjon…). Un clic amène la carte dessus ; **La fiche** ouvre la quête ; **Passer** passe l'étape. Elle n'est pas dans Ta route, qui la montre déjà, ni dans tes quêtes.
- **Deux mots, partout et dans les 10 langues** : **objectif** (ce que tu veux faire) et **chemin** (les étapes pour y aller).
  - « **Y aller** » remplace « Itinéraire » sur les boutons ;
  - « **Suivre ce donjon** » remplace « Tout ajouter au chemin », et « **Suivre ma liste** », « Toute ma liste au chemin » ;
  - « Au chemin » remplace « Ajouter au chemin » ;
  - le Guide parle de **tes zones, de 1 à 60**.

## 2.5.0

**Bienvenue dans la 2, et la visite de tout l'addon.** Après la mise à jour, **relance le jeu** : un fichier s'ajoute, un `/reload` ne le charge pas.

- **Bienvenue dans la 2** : si tu jouais avec une version d'avant la 2.0 (la dernière publiée était la 1.7.2), une fenêtre te montre, une fois, tout ce qui a changé, en huit pages : un objectif et un chemin ; les six objectifs ; le suivi et la Boussole ; la carte rangée autrement (le style des calques, le calque Quêtes en trois niveaux, Aller à… en quatre onglets) ; ce qui a bougé sous tes doigts (Ctrl+clic au chemin, Alt+clic pour une épingle, A, Y, View, X, LT) ; tes réglages et ton allure. Sa dernière page, « Régler mon addon », ouvre le tutoriel ; si tu la fermes, le tutoriel vient quand même ensuite. Tes épingles, tes dessins et tes vols appris sont gardés.
- **La visite** : tout l'addon en dix pages, pour qui débute ou veut tout revoir : la carte et la fiche d'un point, les calques, Aller à…, les itinéraires, ton objectif et ton chemin, les objectifs en détail, le suivi en jeu, ton groupe et tes épingles, tes réglages et l'Aide. Chaque page renvoie à son sujet de l'Aide.
- **Le tutoriel** propose la visite à sa dernière étape : **Faire la visite**, à côté de Précédent. Si tu as coché des addons à couper, la visite s'ouvre après le rechargement.
- Les deux fenêtres ont la forme du tutoriel (l'image à gauche, le texte à droite, Précédent et Suivant) et se jouent à la manette : la croix va d'un bouton à l'autre, A appuie, B revient d'une page.
- **Les revoir** : `/mmir visite` et `/mmir changements`, ou les boutons **La visite** et **Depuis la 1.7…** en haut de l'onglet Aide. Les commandes de l'Aide et `/mmir aide` les citent.
- Qui vient d'avant la 2.0 voit Bienvenue dans la 2 à la place des Nouveautés : elles ne s'y ajoutent pas.
- **Le butin des donjons, dans l'addon** : sur la carte d'un donjon, l'onglet **Butin** dit ce que lâche chaque boss, sans rien installer : armes et armures, mais aussi recettes et objets de quête. Les objets sont rangés par boss, puis du meilleur au moindre, dans la couleur de leur qualité. **En vert**, une amélioration pour ta spé (le même calcul que l'objectif Équipement). L'étoile dit qu'il est dans ta liste, la coche que tu l'as déjà.
  - Un clic (ou A) sur une arme ou une armure l'ajoute à ta liste de l'Équipement, ou l'en retire. Maj+clic met son lien dans la discussion, Ctrl+clic l'essaie.
  - Un clic sur un boss, dans l'onglet Boss ou sur la carte, ne montre que son butin ; « < Tous les boss » revient au donjon entier.
  - L'onglet **Pour toi** montre ta meilleure amélioration du donjon et le boss qui la lâche.
  - Le butin vient de la base Forever de QuestieDB, que l'addon copie déjà pour les quêtes. Les raids ne sont pas encore ouverts sur WoW Forever : leur butin viendra quand QuestieDB le relèvera. En attendant, l'onglet dit qu'il n'est pas encore connu.
  - NeedRoll n'est plus recommandé. S'il est installé, le bouton « Ouvrir NeedRoll » reste, et Maj+clic sur un boss montre encore sa place sur la carte de NeedRoll.
- **Le calque À ton niveau s'en va** : plus de zones teintées selon ton niveau (ni assombries, ni le nombre de quêtes au milieu), plus de taches où vivent les monstres de ton niveau. Il chargeait la carte pour rien : tes objectifs (Niveau, le Guide) disent déjà où aller. Le style de la carte ne le compte plus. Le niveau des monstres que tu acceptes (de −6 à +3) reste dans l'écran Niveau : c'est la difficulté du Guide.
- La carte calcule un peu moins en refaisant les repères des quêtes : le compte des quêtes à prendre par zone ne servait plus qu'à ce calque.
- **Les quêtes déjà faites ne restent plus « à prendre »** : à la connexion, le jeu envoie la liste de tes quêtes rendues un peu après que l'addon a fait ses calculs. L'écran Donjon (et les « ! » de la carte, le Guide) gardait alors ses premières réponses tant que ton journal ne bougeait pas. Maintenant, quand cette liste arrive ou change, tout se refait.
- **La taille de la carte réduite va jusqu'à 200 %** (130 % avant) : Réglages › Carte. La carte ne dépasse jamais de l'écran : si elle n'y tient pas à la taille choisie, elle s'arrête à la plus grande qui y tient, sa liste des quêtes à côté. Ses textes et ses boutons gardent leur taille.
- **La liste des quêtes de la carte ne déborde plus** : les tris (Proches, Suivies, Par zone, Tout, entre LB et RB) tiennent dans le panneau, même avec le texte agrandi ou en allemand. Ils rapetissent ensemble, et un nom trop long finit par « … ». Dans l'en-tête, le nom de l'objectif passe avant le lien « Ton chemin », qui se raccourcit à son tour.
- **Carte réduite, le stick droit tourne la caméra sur tout le panneau de droite** : plus seulement sur tes quêtes, aussi quand il montre Ta route, le Guide, le Donjon, l'Équipement, les Métiers ou le Raid.

## 2.4.0

**Des réglages simples : L'essentiel d'abord, le reste bien rangé.** Un `/reload` suffit.

- **`/mmir` a quatre onglets au lieu de sept** : L'essentiel, Réglages, Aide, Découvrir (LB / RB passent de l'un à l'autre). La fenêtre s'ouvre sur L'essentiel.
- **L'essentiel** : huit cartes, un seul choix chacune, et « Plus › » qui ouvre la rubrique qui va avec dans Réglages.
  - Ta carte : le style (Épurée, Équilibrée, Complète ; « Personnalisée » si tu as changé un calque sur la carte).
  - Itinéraires : la façon de marcher (Équilibrée, Par les routes, La plus rapide).
  - La Boussole ; le suivi des quêtes (grisé avec l'objectif Aucun) ; Jouer en groupe (tes destinations et tes épingles partent vers ton groupe).
  - Couleurs (les sept thèmes, en pastilles comme dans les autres addons) ; Taille du texte (de 80 à 150 %).
  - Manette et clavier : la manette sur la carte, et ta touche Objectif.
  - En bas, un seul bouton remet tout à l'origine, le style de la carte compris (Équilibrée). Tes épingles et ton chemin restent.
- **Réglages** : à gauche, huit rubriques (Carte, La minimap, Itinéraires, Le suivi des quêtes, Groupe et partage, Objectifs, Manette, Interface) ; à droite, la rubrique choisie. Chaque réglage n'a qu'une place : plus de doublon d'un onglet à l'autre.
  - Carte : à l'ouverture, la taille de la carte réduite, le zoom maximal, la taille des icônes, les zones inexplorées, ce qu'elle écrit (niveaux des zones, grottes), Ctrl+clic au chemin, les donjons, les quêtes cachées.
  - Itinéraires : le son et la vibration ne font plus qu'une case, « Un signal à chaque étape ».
  - Objectifs : le module Guide, Questie, le choix au démarrage, et tes objectifs avec « Régler › ».
- **Ce que montre la carte se règle sur la carte**, au rail des calques : l'onglet Carte de `/mmir` est parti. En haut du panneau des calques, **Style : …** règle tous les calques d'un coup ; « Réglages de la carte… » ouvre Réglages › Carte.
- **Le calque Quêtes en trois niveaux** au lieu de 17 cases : Les miennes (objectifs, où rendre, zones de chasse, camps), Aussi celles à prendre (+ les quêtes à prendre, de donjon, bientôt prêtes), Tout (+ les grises, et celles de toutes les zones). Restent en cases : sur la minimap, dans le monde (info-bulles et plaques de nom), les boutons de la quête (objet et cible), les icônes de Questie.
- **Près de trente réglages partent pour de bon.** Chez qui les avait changés, ils reprennent une fois leur valeur d'origine :
  - l'aspect de la carte : icônes à partir de, accord des couleurs, désaturation, force et teinte de l'ombre, ta propre ombre, adoucir, la flèche du joueur (toujours là) ; la minimap mêlée à la carte (mélange, à partir de, profondeur, en ville, dans les trous) ; la minimap qui tourne (c'est un réglage du jeu) ; la source des quêtes des donjons ; « Seulement les suivies » (le tri du suivi le fait) ;
  - les itinéraires contournent toujours les obstacles et suivent ta vitesse du moment (à pied ou monté) ; une destination envoyée au groupe s'écrit toujours dans sa discussion ; « Essayer une alerte » part ;
  - le suivi des quêtes : son opacité, sa taille (il suit la taille du texte), le côté de ses objets (vers le centre de l'écran), le verrou (il se déplace toujours) ;
  - la manette : le rayon de l'aimant (moyen), le clavier AZERTY ou QWERTY (d'après la langue du jeu).
- L'Aide, les info-bulles et les messages donnent les nouvelles places.
- Le bouton de la minimap s'appelle comme celui des autres addons « … Is Rich » : dans le tiroir à boutons de My Interface Is Rich, il dit « My Map Is Rich » au lieu de « MyMapIsRichPlus ».

## 2.3.6

**La taille du texte et de la carte, à ton choix.** Un `/reload` suffit.

- **Taille de la carte réduite**, de 70 à 130 % : dans `/mmir`, onglet Affichage, section La fenêtre de la carte. La carte en fenêtre grandit ou rapetisse ; ses textes, ses boutons et ses icônes gardent leur taille. La liste des quêtes, à côté, garde sa largeur et prend toute la hauteur de la carte : à 130 %, on voit plus de quêtes.
- La carte et sa liste restent à l'écran : agrandie près d'un bord, la carte s'en écarte. En combat, la taille change à la fin du combat. Le plein écran ne change pas, et `/mmir carte replacer` rend à la carte sa place et sa taille d'origine.

- **Taille du texte**, de 80 à 150 % : dans `/mmir`, onglet Affichage, section Interface, et dès l'étape 2 du tutoriel (« Tu joues avec… »), sous le choix manette ou souris. À la manette, la croix gauche / droite fait bouger le curseur.
- Tout le texte de l'addon grossit ensemble, un instant après le dernier cran : les fenêtres, le panneau de la carte (la liste des quêtes, Ta route, Donjon, Équipement, Métiers, Raid), le suivi des quêtes, la Boussole, les noms des vols et les légendes de l'itinéraire sur la carte, les champs de recherche.
- **Les fenêtres grossissent en entier** avec le texte (`/mmir`, Tes objectifs, Aller à…, les écrans Niveau, Donjon, Équipement, Métiers et Raid, le tutoriel, les Nouveautés, les épingles, le menu, la roue, la barre d'aide), sans jamais dépasser de l'écran : rien ne s'y chevauche. Sur la carte, ses bandes (le titre, la recherche, les calques, les boutons) et la carte d'un donjon grossissent de même.
- **La liste des quêtes, les panneaux d'objectif, le suivi et la Boussole** gardent leur largeur : leurs lignes grandissent avec le texte, et un nom très long finit en « … » un peu plus tôt. Le Guide, dans la liste ou le suivi, grossit d'un bloc à sa place. Sous 100 %, les lignes gardent leur hauteur.
- Ne changent pas : les noms des zones et des continents peints sur la carte, les numéros dans les ronds du chemin, les lettres des boutons de manette.
- En russe, en coréen et en chinois aussi : la police du jeu suit la taille.
- La taille du suivi des quêtes (onglet Trajets) reste à part et s'ajoute à celle du texte.

## 2.3.5

**Ce qui n'allait pas ensemble, remis d'aplomb.** Un `/reload` suffit.

- **Tes quêtes, quel que soit l'objectif** : en Donjon, Équipement, Métiers ou Raid, le journal du jeu (L, ou sa croix droite) montre tes quêtes par-dessus le panneau de l'objectif ; un second appui, ou B, y revient. Les étapes que tu as ajoutées à la main ont leur lien « Ton chemin » en haut du panneau (Menu en Équipement, Métiers et Raid), et `/mmir chemin` les ouvre.
- **Les mêmes boutons partout** : A agit, Y l'itinéraire, View le chemin, X la taille de la carte, LT Objectif.
  - Écrans Niveau, Donjon, Équipement : A sur une ligne fait le bouton marqué A (reprendre ou mettre au chemin, la carte du donjon, ★ Ma liste).
  - Raid : LT / RT règlent la quantité, LT sous 1 retire l'objet.
  - Fiche d'une quête : partager et abandonner passent dans le menu de la quête (Y dans la liste) ; LT ouvre Objectif.
  - Aller à… › Rechercher : A montre le lieu, Y l'itinéraire, comme les autres onglets.
  - Accueil du Guide : View ajoute la proposition au chemin, Y lance l'itinéraire, « Ta route de 1 à 60 » est dans le Menu.
  - Aperçu d'un itinéraire : A sur un style de marche le choisit, A de nouveau part.
  - Dans la roue, avec la plume et sur la carte d'un donjon, la barre d'aide dit que B ferme la carte (le jeu le garde là).
- **Un objectif fini reste choisi** : la Boussole dit « C'est fait » (Donjon prêt, ta liste ★ complète, rien ne manque au raid, but du métier atteint), et Tes objectifs aussi.
- **Ton chemin** : dans Ta route, LT / RT montent ou descendent une de tes étapes ; son menu a « Tout mon journal au chemin ». Une étape de l'objectif au même endroit qu'une des tiennes n'est plus en double.
- **Les titres du panneau** : « Récolte » pour Minage et Herboristerie, « Courses » pour un métier qui fabrique et pour le Raid.
- **Le tutoriel** se montre une fois par personnage ; son étape 3 propose les six objectifs, en deux colonnes.
- **Raid** : la recherche trouve tout objet que l'addon connaît (ce que fabriquent les recettes, les composants), plus seulement les préréglages.
- **`/mmir guide`** passe en montée guidée et le dit ; depuis la montée guidée, il revient aux quêtes libres.
- **« Aucun »** : la case « Suivi des quêtes » est grisée, et `/mmir suivi` explique que c'est le suivi du jeu. « Au démarrage : Aucun » ne joue plus qu'à la connexion, pas au `/reload`.
- **« Régler › »** à la manette, carte fermée, ouvre d'abord la carte : l'écran se joue alors à la manette.
- Les boutons de la quête (objet, cible) s'effacent en Métiers, Équipement et Raid, comme les repères.
- L'onglet Objectifs de `/mmir` montre les sept objectifs, « Aucun » compris. « Réglages par défaut » dit dans son info-bulle tout ce qu'il remet.
- Le panneau de trajet est parti : la Boussole et le suivi disaient déjà le trajet ; Boussole coupée, les étapes s'écrivent dans la discussion. « Remettre la Boussole en place » est retiré, `/mmir boussole` remet le suivi en place.
- Les listes vides du suivi disent pourquoi (Équipement, Métiers, Raid).
- Les textes : les renvois vers des onglets disparus, les commandes de `/mmir aide`, tous les objectifs cités, « Aller à… » partout, l'Aide des boutons, dans les 10 langues.

## 2.3.4

**Une vraie aide pour monter un métier.** Après la mise à jour, **relance le jeu** : un fichier s'ajoute, un `/reload` ne le charge pas.

- **Quoi faire maintenant** : en objectif Métiers, la Boussole (et sans elle, la carte « où aller » du suivi) dit à chaque instant ce que ferait quelqu'un qui monte son métier, dans l'ordre : **apprendre** (le rang suivant, la recette, chez le maître ou chez son marchand), **réunir** les composants, **fabriquer** : « Fais 13 × Rouleau d'étoffe runique » / « Tu peux en faire 13 · jusqu'à 260 », puis « Ensuite : … ». Une recette dans tes sacs : « Apprends-la ». Ton but atteint : la Boussole le dit.
- **Ta tournée jusqu'au maître** : le suivi et le panneau de la carte donnent tout ce qu'il faut réunir jusqu'à ton prochain passage obligé chez le maître, **rangé par arrêt** : un marchand (tout ce qu'il vend en un seul arrêt), l'hôtel des ventes (un arrêt, avec le prix), un filon ou une plante, un monstre ; un clic sur un arrêt lance le chemin. Un composant que tu sais faire se fabrique (ses composants s'ajoutent), et ce qu'une tranche fabrique sert aux suivantes (les rouleaux d'étoffe, les barres). Les prix de l'hôtel des ventes se relèvent pour toute la tournée.
- **L'Atelier**, contre la fenêtre de ton métier (celui que tu vises) : la recette à faire, combien tu peux en faire avec tes sacs, ce qui manque, la suite, et **Fabriquer**, qui fabrique la recette conseillée au nombre dit, sur ton clic ; à la manette, **Y**. Rien n'est choisi dans la fenêtre du jeu.
- **Le plan suit le jeu en direct** : chaque point gagné compte tout de suite, une recette apprise chez le maître (ou par une recette lue) aussi, sans rouvrir le métier.
- **Minage et Herboristerie** : au plafond de ton rang, ton chemin passe d'abord par le maître ; la Boussole dit quels nœuds viennent ensuite (« Puis : filon d'étain, dès 65 »).
- **Les quêtes s'effacent** en objectif **Métiers, Équipement et Raid** : plus de repères de quête sur la carte, la minimap, ni au-dessus des PNJ ; le suivi reste affiché même sans quête. Revenir à Niveau ou à Donjon les rend. Le calque Quêtes le dit. Les icônes de Questie, s'il est installé, ne dépendent pas de My Map Is Rich.
- **Le vrai plan sur Forever** : l'écran Métiers montrait encore l'ancien plan de secours (tes recettes, « × 10 », « × 14 », sans plage) et « Il te faut » restait vide. Les composants de tes recettes sont maintenant lus quelle que soit leur sorte, tes recettes sont reliées à la base par leur nom si le jeu les numérote autrement, et une erreur du plan n'est plus avalée : `/mmir sonde metiers` dit combien de tes recettes la base connaît et combien de lignes a le plan.
- **Plus de transmutations ni d'étoffe lunaire dans le plan** : elles ont un temps de recharge et ne montent pas un métier (le plan proposait « Fer en Or × 47 »).
- **Ton but par défaut est 300**, comme la maquette : au plafond de ton rang, le plan t'envoie au maître pour le rang suivant au lieu de s'arrêter.
- Le suivi : chaque tranche du plan a sa plage « 245 › 260 » et sa couleur ; la barre va jusqu'à ton but.
- L'Aide (sujet Les objectifs) en parle.
- **Le jeu du 5 décembre** n'a plus les anciennes fonctions des objets : les noms, les icônes et le compte de tes sacs se lisent à la nouvelle manière. Le suivi, le panneau de la carte et les écrans Métiers, Équipement et Raid s'arrêtaient sur une erreur à chaque objet, et tes sacs comptaient pour rien.
- Les panneaux Donjon, Équipement, Métiers et Raid de la carte ne s'arrêtent plus au premier titre de section.

## 2.3.3

**Les métiers de WoW Forever, et non plus ceux de Classic Era.** Un `/reload` suffit.

- **Le plan de l'écran Métiers prend les recettes de Forever lui-même** : ses tables, dans ta version exacte (1.60.1). Forever a refait ses métiers : des centaines de recettes nouvelles (2 344 en tout), d'autres couleurs, et les potions de soins sont passées au Secourisme. La 2.3.2 se fondait sur Classic Era et sur cMaNGOS classic-db : ces données sont parties.
- **Ce qu'enseigne un maître** (le niveau requis et le prix de chaque recette) n'est dans aucun fichier du jeu : l'addon le lit **quand tu ouvres la fenêtre d'un maître de métier**, et s'en souvient pour tous tes personnages. D'ici là, une recette de maître compte dès son palier jaune, marquée « à apprendre ». Un maître dont la liste montre aussi les recettes trop hautes pour toi, et qui n'enseigne pas une recette, l'écarte du plan.
- **La recette à acheter** : 1 945 recettes s'apprennent par un objet ; le plan prend le niveau qu'il demande, et ton chemin mène à son marchand.
- **La fenêtre de ton métier** : sur Forever, le jeu y donne toutes les recettes du métier, même celles que tu ne connais pas. Le plan s'en tient à celles-là : c'est ton jeu qui dit ce qui existe (les recettes de Season of Discovery restées dans ses fichiers ne comptent que s'il les liste).
- **Les écrans d'objectif sont des fenêtres comme les autres** (Niveau, Donjon, Équipement, Métiers, Raid, et Tes objectifs) : plus d'écran assombri derrière eux, le jeu reste visible et se clique autour. Ils ont le fond et le liseré des autres fenêtres, **se déplacent en les tirant par leur en-tête**, et gardent leur place quand tu passes de l'un à l'autre par leurs onglets.
- **Les objectifs de tes quêtes, partout** : ce qu'il faut tuer ou ramasser (« Voleurs défias tués : 4/15 ») s'affiche sous chaque quête en cours, dans les quatre tris du suivi (Proches, Suivies, Par zone, Tout) et dans la liste des quêtes de la carte. Un objectif fait passe au vert. À la manette, la croix va toujours de quête en quête.
- **À la manette, du panneau de droite à la carte et retour, quel que soit l'objectif** : dans le panneau, la croix gauche donne le curseur à la carte dès qu'il n'y a plus rien à sa gauche (elle va encore d'un bouton à l'autre sur une même ligne) ; sur la carte, la croix droite ramène dans le panneau à chaque appui, et non plus un appui sur deux. Avant, seule la liste des quêtes le faisait, et le Guide, Ta route, Donjon, Équipement, Métiers et Raid gardaient la croix gauche.
- **Tout le plan d'un métier dans le suivi** : l'objectif Métiers montre toutes les recettes qui te font monter jusqu'à ton but, chacune avec ses composants dessous (ce que tu as / ce qu'il faut ; tes sacs servent d'abord aux premières recettes). **Un clic sur un composant** lance le chemin vers le plus proche endroit où le ramasser (un filon, une plante, un coffre), ou sinon où l'avoir (un marchand, un monstre, l'hôtel des ventes). Le pied du suivi ouvre l'écran Métiers.

## 2.3.2

**Un vrai guide pour monter un métier, et les Métiers qui ne rament plus.** Après la mise à jour, **relance le jeu** : deux fichiers s'ajoutent, un `/reload` ne les charge pas.

- **Le plan de l'écran Métiers prend toutes les recettes de ton métier**, pas seulement celles que tu connais : leurs couleurs (orange, jaune, vert, gris) et leurs composants viennent des tables du jeu, et ce que chaque maître enseigne (à quel niveau, à quel prix) de cMaNGOS classic-db. Il va de ton niveau à ton but **en tranches**, comme la maquette : « 245 › 260 · Rouleau d'étoffe runique × 18 », la tranche à la couleur de son départ. Chaque point est fait avec la recette qui coûte le moins : ce que tu as déjà ne coûte rien, puis le prix relevé à l'hôtel des ventes, celui du marchand, ou une estimation.
- **Les recettes à apprendre** sont marquées « à apprendre » : ton chemin passe d'abord par le maître qui l'enseigne (les maîtres d'artisan compris) ou par la recette à acheter. **Les rangs** (Compagnon, Expert, Artisan) ont leur ligne, avec le niveau de personnage qu'il faut ; en Secourisme et en Cuisine, le rang Expert est un livre, et ton chemin mène à son marchand. Une recette qu'on ne trouve que sur un monstre n'est proposée que si rien d'autre ne donne de points.
- **Choisir Métiers ne fait plus ramer le jeu** : le calque Récolte montre les 150 filons et plantes les plus proches de toi, et non plus des milliers. **Tes métiers sont lus** dès que leur fenêtre est prête (le jeu met parfois une seconde à les donner).
- `/mmir sonde metiers` : ce que le jeu dit de tes métiers, et combien de recettes la base connaît pour chacun.

## 2.3.1

**Le raid sur la carte et en jeu, d'après les maquettes de la 2.0.** Après la mise à jour, **relance le jeu** : un fichier s'ajoute, un `/reload` ne le charge pas.

- **Le panneau de droite de la carte**, quand Raid est ton objectif : le raid et « 3 sur 7 prêts · 2 arrêts · 96 po », Régler › (l'écran Raid), puis tes courses **par arrêt** (l'hôtel des ventes, un marchand…), chaque objet avec ce qui manque et son prix ; ce qui n'a pas de source connue, en gris à la fin. Y : l'itinéraire vers l'objet choisi ; View : passer l'étape ; A : l'écran Raid.
- **Le suivi des quêtes** : le raid, la barre des objets prêts et ce qui reste à dépenser, **Il te manque**, et, déplié, **C'est prêt**.
- **L'Aide**, sujet Les objectifs : un paragraphe sur le raid.

## 2.3.0

**L'objectif Raid, d'après la maquette de la 2.0 : ta liste de courses pour un raid.** Après la mise à jour, **relance le jeu** : deux fichiers s'ajoutent, un `/reload` ne les charge pas.

- **L'écran Raid** (`/mmir raid`, Tes objectifs, ou LB / RB depuis les autres écrans d'objectif), en trois colonnes. **Ce que tu vises** : les raids, les soirées à couvrir, ton rôle, et **Préparer ce raid** (Menu), qui en fait ton objectif. **Ce qu'il faut réunir** : ta liste, qui part des préréglages de ta classe et de ta spécialisation (flacons, élixirs, potions, nourriture) et des protections que demande le raid (le feu au Cœur du Magma…) ; tu ajoutes un objet par son nom, tu règles la quantité par soirée (LT / RT, ou − / +), X le retire ; ce que tu as (sacs et banque), ce qui manque, le coût aux prix relevés. La liste est gardée pour chaque raid ; « Remettre les préréglages » repart de zéro. **Où l'avoir** : toi-même si un de tes métiers sait le faire, un marchand, un monstre, l'hôtel des ventes, et le trajet.
- L'objectif Raid fait passer ton chemin par les sources de ce qui manque. Les prix de l'hôtel des ventes se relèvent aussi pour ta liste.

## 2.2.1

**Les Métiers sur la carte et en jeu, d'après les maquettes de la 2.0.** Après la mise à jour, **relance le jeu** : trois fichiers s'ajoutent, un `/reload` ne les charge pas.

- **Le panneau de droite de la carte**, quand Métiers est ton objectif : « Couture 245 → 300 » et sa barre, Régler › (l'écran Métiers), ce que tu dois faire maintenant, puis **Il te manque** (ce que tu as / ce qu'il faut) et **Le plus près** (la source la plus proche de chaque composant). Y : l'itinéraire vers la ligne choisie ; View : passer l'étape ; A : l'écran Métiers.
- **Minage et Herboristerie** se montent en récoltant : ils sont dans tes métiers même sans fenêtre lue, et le panneau montre **Autour de toi** les filons ou les plantes les plus proches qui donnent encore des points, à ta couleur (orange, jaune, vert). **La boucle au chemin** (View) les met tous dans ton chemin.
- **Le calque Récolte** (le rail des calques, sous À ton niveau), quand Métiers est ton objectif : les filons et les plantes de tes métiers de récolte, aux mêmes couleurs ; ses détails : filons, plantes, seulement ceux de ton niveau de métier.
- **Le suivi des quêtes** : le titre et la barre de ton métier, Il te manque (ou Autour de toi), et, déplié, le plan.
- **Plus aucune recette ne donne de points** : ton chemin mène au maître de ton métier le plus proche.
- **L'Aide**, sujet Les objectifs : un paragraphe sur les métiers.

## 2.2.0

**L'objectif Métiers, d'après la maquette de la 2.0 : monter un métier, pas à pas.** Après la mise à jour, **relance le jeu** : trois fichiers s'ajoutent, un `/reload` ne les charge pas.

- **Ouvre une fois la fenêtre d'un de tes métiers** (Couture, Minage…) : My Map Is Rich lit ses recettes, leurs composants et leur couleur, et les relit à chaque ouverture. Ton niveau se suit ensuite tout seul.
- **L'écran Métiers** (`/mmir metiers`, Tes objectifs, ou LB / RB depuis les autres écrans d'objectif), en trois colonnes. **Ce que tu vises** : tes métiers et leur niveau, « Monter jusqu'à » (LT / RT, de 5 en 5), et **Monter ce métier** (Menu), qui en fait ton objectif. **Ce qu'il faut réunir** : le plan, pas à pas, les recettes qui donnent encore des points (orange, un point sûr ; jaune, souvent ; vert, parfois), la moins chère d'abord, avec le nombre de fabrications ; ce qu'il te faut pour la première (ce que tu as dans tes sacs et ta banque, ce qui manque) ; le coût à l'hôtel des ventes, aux prix relevés. **Où l'avoir** : pour le composant choisi, le filon, la plante ou le coffre le plus proche, un marchand, l'hôtel des ventes, un monstre, et le trajet ; View le met au chemin, Y le montre sur la carte.
- L'objectif Métiers fait passer ton chemin par les sources de ce qui te manque. Les prix de l'hôtel des ventes se relèvent aussi pour ces composants.
- Les sources viennent de la base des quêtes (QuestieDB) : 428 composants, avec les filons et les plantes qui les donnent.

## 2.1.2

**Les prix de l'hôtel des ventes, relevés par l'addon.** Après la mise à jour, **relance le jeu** : un fichier s'ajoute, un `/reload` ne le charge pas.

- Quand tu regardes à l'hôtel des ventes un objet de ta liste ★ (le résultat d'une recherche, ou l'objet ouvert), My Map Is Rich garde son prix le plus bas à l'unité et le moment où il l'a vu, pour ce royaume et ta faction. Rien à installer, rien de demandé au serveur : l'addon lit ce que le jeu te montre déjà. Un prix de plus de 14 jours ne compte plus.
- **L'objectif Équipement** propose alors l'**hôtel des ventes** comme source, après une quête et un marchand, avant un donjon : le prix, depuis quand, une coche si tu as de quoi payer, et le trajet jusqu'au commissaire-priseur de ta faction le plus proche. Dans le panneau de la carte : « à l'hôtel des ventes : 12 po ».

## 2.1.1

**L'objectif Équipement sur la carte et en jeu, d'après les maquettes de la 2.0.** Après la mise à jour, **relance le jeu** : un fichier s'ajoute, un `/reload` ne le charge pas.

- **Le panneau de droite de la carte**, quand l'Équipement est ton objectif : « Ta liste · 4 objets » et Régler › (l'écran Équipement), puis tes objets rangés par endroit, du plus proche au plus loin (« Les Mortemines · 8 min »). Chaque objet a le numéro de son étape, celui du calque Ton chemin, son gain, et dessous sa source (« lâché par Trancheur »). Y : l'itinéraire vers l'objet choisi ; View : passer cet objet (ou reprendre le chemin en pause) ; A : l'écran Équipement.
- **Le suivi des quêtes** : « Ta prochaine amélioration » (la Boussole, ou la carte « maintenant » avec la source et le gain), puis Ta liste (les objets suivants, leur gain, où les avoir) ; le pied « Aussi pour toi » déplie les meilleures améliorations qui ne sont pas dans ta liste.
- **L'Aide**, sujet Les objectifs : un paragraphe sur l'Équipement.

## 2.1.0

**L'objectif Équipement, d'après la maquette de la 2.0 : ta meilleure amélioration, et où l'avoir.** Après la mise à jour, **relance le jeu** : quatre fichiers s'ajoutent, un `/reload` ne les charge pas.

- **L'écran Équipement** (`/mmir equipement`, Tes objectifs, ou LB / RB depuis les écrans Niveau et Donjon), en trois colonnes. **Ton équipement** : ce que tu portes, emplacement par emplacement, et combien d'objets font mieux. **L'emplacement choisi** : ce qui y va et que ta classe peut porter, autour de ton niveau (Menu : tous les niveaux), classé pour ta spécialisation (l'arbre où tu as mis le plus de talents) : deux flèches vertes pour un gros gain, une pour un petit, = pareil, rouge moins bien, et le gain en %. La recherche par nom. **Où l'avoir** : ce qui change (les caractéristiques en plus ou en moins), la meilleure source (une quête d'abord, elle est sûre ; puis un marchand, un donjon ou un raid, un monstre, un objet à ramasser, le butin du monde) et le trajet.
- **Ma liste ★** : X, ou un clic sur l'étoile, y met un objet. **Toute ma liste au chemin** (Menu, dans Ma liste) fait de l'Équipement ton objectif : ton chemin passe par les sources des objets que tu n'as pas encore, du plus proche au plus loin. View met la source de l'objet choisi au chemin, Y la montre sur la carte.
- Les objets viennent de la base des quêtes (QuestieDB) : 8 365 armes et armures qui ont une source connue. Leur emplacement et leurs caractéristiques viennent du jeu, qui doit d'abord les charger (« en chargement »). Les poids des caractéristiques sont une table à nous, simple, par spécialisation. Les chances de butin ne sont pas connues ; l'hôtel des ventes et l'artisanat viendront.
- `/mmir sonde equipement` dit ce que le jeu donne de ton équipement : ta spécialisation, chaque objet porté, ses caractéristiques et son score.

## 2.0.0

**My Map Is Rich 2.0 : un objectif, un chemin.** Tu choisis ce que tu fais, l'addon te trace le chemin. Cette version réunit ce qu'ont apporté les 1.8.0 à 1.16.4 (le détail est plus bas) et y met les finitions. Après la mise à jour, **relance le jeu** si tu viens d'une version d'avant la 1.16.2 : des fichiers s'ajoutent, un `/reload` ne les charge pas. Depuis la 1.16.2 ou après, un `/reload` suffit.

- **Un objectif à la fois** : Niveau · montée guidée (le module Guide), Niveau · quêtes libres, Donjon, ou Aucun (le suivi des quêtes du jeu revient). La fenêtre Tes objectifs le change : LT dans le panneau de la carte, le menu du suivi, ou **ta touche Objectif**, à choisir dans `/mmir`, onglet Manette et touches.
- **Ton chemin** : tes étapes, puis celles de ton objectif, que le trajet suit d'une étape à l'autre. Il est sur la carte (le calque Ton chemin, aussi sur la minimap), dans le panneau de droite (Ta route) et dans le suivi des quêtes, sous la minimap, avec la Boussole en haut.
- **Tout est refait d'après les maquettes** : le suivi et la Boussole, le panneau de trajet, tes quêtes et leur fiche, l'Accueil du Guide et l'écran Niveau, l'objectif Donjon et la carte d'un donjon (« Pour toi »), Aller à… en quatre onglets, Signaler un problème, la fenêtre `/mmir` en sept onglets, l'Aide en quatorze sujets, et le tutoriel, remontré une fois à tous.
- **L'allure Rich UI**, commune aux addons « … Is Rich » : la police Marcellus et sept thèmes.
- **Les finitions** : la description de l'addon et du module Guide, dans la liste des AddOns du jeu, parle de la 2.0, dans les 11 langues ; 81 textes que plus rien n'affichait sont retirés des 10 langues (dont les nouveautés des anciennes versions) ; la fenêtre Nouveautés présente la 2.0.

## 1.16.4

**Le tutoriel, d'après la maquette de la 2.0.** Un `/reload` suffit. Il se montre **une fois à tous**, même à qui l'avait déjà vu : la 2.0 change trop de choses.

- **Sept étapes**, l'image à gauche, dessinée par l'addon, et le texte à droite ; en bas, sept points pour savoir où tu en es, Précédent et Suivant.
- **Bienvenue**, puis **tu joues avec** la manette ou le clavier et la souris : ton choix allume ou coupe la manette sur la carte.
- **Ton objectif** : monter guidé, quêtes libres ou un donjon ; il devient ton objectif tout de suite.
- **Ta carte et ton chemin**, puis **le suivi en jeu** : ce que montre chacun, selon ton objectif.
- **Ta touche Objectif** : appuie sur une touche du clavier, ou prends une idée (O, J, F5, Maj-O). Si le jeu s'en sert déjà, il te le dit et demande « Remplacer ». Hors combat seulement.
- **C'est parti** : un récapitulatif (ton objectif, ta touche, ta prochaine étape), la case du suivi des quêtes, et les addons qui font la même chose (Questie, une autre carte, un autre suivi…), cochés pour être coupés ; Terminer les coupe et recharge l'interface.
- À la manette, carte fermée : la croix va d'un élément à l'autre, A appuie, B revient d'une étape (à la première, il ferme). Il se revoit dans Réglages › Aide, ou par `/mmir tuto`.

## 1.16.3

**L'onglet Aide, d'après la maquette de la 2.0.** Un `/reload` suffit.

- **Quatorze sujets** à gauche : bien démarrer, les quatre boutons, la carte à la manette, la carte à la souris, ton chemin, la carte et tes objectifs, tes quêtes, les objectifs, le suivi en jeu, Aller à… et la fiche d'un point, les itinéraires, le groupe, épingles et plume, commandes. À droite, le sujet choisi : son titre en or, puis ses paragraphes, les mots importants en or ; il défile s'il est long.
- **En haut**, Nouveautés et Revoir le tutoriel. **Sous les sujets**, Crédits et **Signaler**, qui ouvre Signaler un problème (`/mmir signaler` aussi, que les commandes de l'Aide nomment désormais).
- Les textes suivent la 2.0 : l'objectif, ton chemin, le suivi selon l'objectif, l'écran Niveau et l'écran Donjon, la carte d'un donjon (LT / RT les étages, LB / RB les onglets).

## 1.16.2

**Signaler un problème revient, d'après la maquette de la 2.0.** Après la mise à jour, **relance le jeu** : un fichier s'ajoute, un `/reload` ne le charge pas.

- **`/mmir signaler`** (la carte s'ouvre d'abord) entoure d'or l'endroit que regarde la carte : c'est l'étape 1, faite.
- **Ce qui ne va pas** : une icône mal placée, un nom faux, un trajet bizarre, autre chose ; et, si tu veux, une phrase.
- **Le code** dit où tu regardais (la zone, l'endroit, le zoom), la sorte de problème et ta phrase, avec la version de l'addon et ta langue. **Copier le code** le choisit : Ctrl+C, puis colle-le dans un nouveau signalement, dont le lien est juste dessous. L'addon n'envoie rien.
- Les dix derniers codes sont gardés pour ce personnage.

## 1.16.1

**Aller à… en quatre onglets, d'après les maquettes de la 2.0.** Un `/reload` suffit.

- **Rechercher** : tape un lieu, un PNJ, un objet, une quête de ton journal ou une épingle. Les filtres **Tout, Lieux, PNJ, Objets, Quêtes, Épingles** (un clic, ou LT / RT) ne gardent qu'un genre. Chaque résultat a un point à la couleur de son genre, son nom, son genre et sa zone, et sa distance ; parmi les meilleurs, les plus proches viennent d'abord. A part vers lui, Y montre l'endroit sur la carte, View l'ajoute au chemin.
- **Parcourir**, en trois colonnes : le continent, la zone avec ses niveaux aux couleurs de ton niveau, le lieu (la zone entière, ses donjons, ses maîtres de vol). En haut, où tu en es (« Monde › Royaumes de l'Est › Forêt d'Elwynn ») et **Ma position**.
- **Récents** : les derniers lieux choisis, de la même façon.
- **Épingles** : tes épingles, de la plus proche à la plus loin, avec leur zone, leurs coordonnées, « suivie », « dessin », « de Morwen » et la distance. A (ou un clic) ouvre leur fiche, Y l'itinéraire, View le chemin ; **Importer un code…**, **Tout envoyer…**.
- **Près de moi** et **Où aller** s'en vont (le calque Citadins et l'objectif Aucun font ce travail), et **l'onglet Chemin** aussi : ton chemin est dans le panneau de droite de la carte. En quêtes libres, **Menu** ou le lien **Ton chemin · 3 ›** en haut du panneau l'ouvre, et **B** revient à tes quêtes. `/mmir chemin` l'ouvre aussi.

## 1.16.0

**La fenêtre /mmir en sept onglets, d'après les maquettes de la 2.0.** Après la mise à jour, **relance le jeu** : un fichier s'ajoute, un `/reload` ne le charge pas.

- **Les onglets** : Carte, Affichage, Trajets, Objectifs, Manette et touches, Aide, Découvrir. LB / RB passent de l'un à l'autre. Les onglets Réglages, Quêtes et Guide s'en vont : leurs réglages sont rangés dans les nouveaux.
- **Carte** : à gauche, les calques, les mêmes que le rail de la carte (un point vert quand il est montré). À droite, celui que tu choisis : ce qu'il montre, « Montré sur la carte », tous ses détails, et les réglages qui vont avec lui (les épingles partagées, les cartes des donjons, Ctrl+clic au chemin, les quêtes cachées).
- **Affichage** : le zoom et les icônes, les couleurs, les zones inexplorées, ce qui est écrit sur la carte ; la carte à l'ouverture ; la minimap mêlée à la carte de près, le bouton de la minimap ; le thème, la police, les distances, les nouveautés ; les curseurs et les réglages par défaut.
- **Trajets**, en trois colonnes : les itinéraires ; le guidage (la Boussole, le panneau de trajet, la minimap, les vibrations, les sons, et tout le suivi des quêtes) ; le groupe et le partage.
- **Objectifs** : le module Guide (le couper ou le remettre), ce que Questie ajoute (l'addon n'en a pas besoin), tes objectifs avec leur état et « Régler › », qui ouvre leur écran sans les changer, et **Au démarrage** : reprendre le dernier objectif, ou aucun.
- **Manette et touches** : la manette sur la carte (dont la caméra au stick droit, qui n'avait pas de case), l'aimant, les icônes des boutons, le clavier ; **la touche Objectif**, que tu choisis en cliquant puis en appuyant sur une touche (une touche déjà prise par le jeu demande « Remplacer ») ; la liste des boutons sur la carte ; « Tester ma manette ».
- Le rythme du Guide, sa difficulté et ses donjons se règlent dans l'écran Niveau (1.14.0).

## 1.15.2

**« Pour toi » dans la carte d'un donjon, d'après la maquette de la 2.0.** Un `/reload` suffit.

- **Pour toi** est le premier onglet du panneau de la carte d'un donjon : **ce qui t'intéresse ici**.
  - Tes quêtes du donjon : celles de ton journal, qui se finissent dedans, et combien sont à prendre avant d'entrer, dont combien après une chaîne. Les quêtes faites, ou pour une autre classe, ne comptent pas.
  - Le groupe conseillé et les niveaux, aux couleurs du jeu.
  - **Préparer ce donjon** ouvre l'écran Donjon sur ce donjon, même s'il n'est pas encore à ta portée : toutes ses quêtes, la chaîne à faire avant, et tout ajouter au chemin d'un coup. Pas pour un raid : son objectif viendra plus tard.
- **L'onglet Étages s'en va** : les étages se choisissent en haut, entre les deux flèches (un clic sur le nom en donne la liste).
- **À la manette, LT / RT changent maintenant l'étage, et LB / RB l'onglet**, comme la barre d'aide des maquettes. L'aide (Donjons) le dit.

## 1.15.1

**L'objectif Donjon sur la carte et dans le suivi des quêtes, d'après les maquettes de la 2.0.** Après la mise à jour, **relance le jeu** : un fichier s'ajoute, un `/reload` ne le charge pas.

- **Sur la carte, le panneau de droite** montre le Donjon quand c'est ton objectif :
  - en haut, « Préparer Les Mortemines » à la couleur de l'objectif, « Régler › » (l'écran Donjon), « 2 sur 6 prêts · ≈ 40 min encore » et la barre des prêts ;
  - **Avant d'entrer** : la coche verte pour ce qui est prêt, › pour l'étape en cours, et l'état à droite (« tu es 15 », « à monter », « 8 min ») ;
  - **Les PNJ à voir** : les donneurs de tes étapes et leur distance, puis l'entrée et le temps pour y aller ; la croix ou la souris en choisit un ;
  - **Voir le butin du donjon** (Menu) ouvre la carte du donjon à son onglet Butin ;
  - **Itinéraire** (Y) vers le PNJ choisi ; **Passer l'étape** (View), ou **Reprendre le chemin** quand il est en pause ; l'écran Donjon (A).
  - Aucun donjon choisi : le panneau le dit, et **Choisir un donjon** ouvre l'écran Donjon.
- **Dans le suivi des quêtes** : « 2 / 6 prêts », le titre, la barre des prêts à la couleur de l'objectif (« Avant d'entrer · ≈ 40 min encore »), la Boussole, puis **Avant d'entrer**. Le pied « Dedans : 6 boss » déplie les boss du donjon dans l'ordre du jeu.
- **L'entrée compte maintenant parmi ce qui est prêt** (« tu y es » quand tu l'atteins, ou dedans) : c'est aussi l'état de Tes objectifs.

## 1.15.0

**L'objectif Donjon, d'après les maquettes de la 2.0 : préparer un donjon, ses quêtes et sa chaîne, jusqu'à l'entrée.** Après la mise à jour, **relance le jeu** : trois fichiers s'ajoutent, un `/reload` ne les charge pas.

- **Dans Tes objectifs**, une ligne de plus : **Donjon** (le losange violet), avec son état en direct (« Les Mortemines · 2 / 6 prêts »). « Régler › » ouvre **l'écran Donjon**. Depuis l'écran Niveau, LB / RB (ou les onglets en haut) passent de l'un à l'autre.
- **1 · Les donjons à ta portée** : ceux de quelques niveaux sous toi à quelques niveaux au-dessus, avec leurs niveaux aux couleurs du jeu, la zone, le nombre de quêtes, « plus tard » ou « loin ». Celui de ton objectif est choisi d'office à l'ouverture. En dessous, le donjon choisi : sa zone, ses niveaux, le temps jusqu'à l'entrée, le compte de ses quêtes.
- **2 · Ce qu'il faut réunir** :
  - **Avant d'entrer** : le niveau conseillé, les chaînes à faire avant, les quêtes à prendre, un groupe de 5, chacun coché quand c'est bon ;
  - **Toutes les quêtes du donjon**, avec leur état (au journal, à prendre, chaîne avant) ; LT / RT montre aussi celles faites ou qui ne sont plus pour toi.
- **3 · Où la prendre, comment y aller** : le donneur de la quête choisie et sa zone, pourquoi (« à prendre en passant », « une chaîne avant »…), la chaîne étape par étape, le trajet jusqu'à lui (ou jusqu'à l'entrée). **Cette quête au chemin** (View), **La carte du donjon** (A).
- **Préparer ce donjon** : **Tout ajouter au chemin** (Menu) en fait ton objectif. Ton chemin prend la chaîne d'abord, puis les quêtes à prendre, puis l'entrée ; il se refait quand ton journal change. Le panneau de la carte et le suivi des quêtes le montrent comme Ta route.
- L'objectif Donjon est au cœur : il marche **le module Guide décoché**. L'addon ne monte pas ton groupe, et ne prend ni ne rend de quête à ta place.

## 1.14.0

**L'écran Niveau, d'après la maquette de la 2.0 : ce que tu vises, ta feuille de route zone par zone, et la zone choisie.** Après la mise à jour, **relance le jeu** : un fichier s'ajoute au module Guide, un `/reload` ne le charge pas.

- **Il s'ouvre** par « Régler › » (Tes objectifs, en montée guidée comme en quêtes libres ; Ta route), par « Pourquoi ? » et « Ta route de 1 à 60 › » de l'Accueil. Une grande fenêtre par-dessus l'écran assombri ; en haut, ton nom, ta race, ta classe et ton niveau, l'objectif Niveau, ta zone, et ×.
- **1 · Ce que tu vises** :
  - ton niveau, l'XP qui reste, la barre ;
  - **Montée guidée** ou **Quêtes libres** : c'est ton objectif, il change d'un clic ;
  - **Jusqu'au niveau** (de 20 à 60) : la feuille de route s'y arrête ;
  - **le rythme** en trois boutons, avec ce qu'il veut dire ;
  - **le niveau des monstres**, dix cases de −6 à +3 aux couleurs du jeu, la fourchette allumée, « niveau 9 à 18 » en clair ; les deux bornes se règlent (c'est le même réglage que le calque « À ton niveau » et l'onglet Guide) ;
  - **Proposer les donjons de ton niveau** et **Rappels : vols à apprendre** (les rappels de l'Accueil aussi).
- **2 · Ta feuille de route** : une ligne par tranche de niveaux, sur une frise (le point d'or pour ta tranche) : la tranche, la zone, ses quêtes. **« ou … »** prend l'autre zone de cette tranche, et la suite se recalcule ; encore une fois, la zone d'avant revient. En bas, les donjons de ta route.
- **3 · La zone choisie** : pourquoi le Guide la choisit (en vert et rouge), ce qu'il y fait (tes prochaines étapes, ou ses propositions) ou ce que tu y feras, les rappels, **comment y aller** (le trajet, par étapes, avec leur durée) ; **Reprendre le chemin** ou **Mettre au chemin** (A), **Voir sur la carte** (Y).
- À la manette (carte ouverte) : la croix d'un élément à l'autre, A les presse, Y voir sur la carte, View au chemin, LT / RT l'autre zone, B ferme.
- L'onglet Guide de `/mmir` reste, avec les mêmes réglages, jusqu'aux nouveaux réglages (1.16.0).

## 1.13.4

**Ton chemin sur la carte et sur la minimap, et « Ton objectif » en haut de la carte, d'après les maquettes de la 2.0.** Un `/reload` suffit.

- **Le calque Ton chemin** (il s'appelait Chemin) :
  - le tracé part **de toi**, puis va d'étape en étape : des **tirets d'or** sur un trait noir ;
  - **l'étape en cours** : un rond d'or de 30 px, cerclé de noir, son numéro sombre, un halo d'or ;
  - **les suivantes** : des ronds sombres cerclés d'or, leur numéro en or ;
  - **les deux dernières étapes faites** de la montée guidée : un rond cerclé de vert et une coche ;
  - carte ouverte, le tracé depuis toi suit tes pas.
- **Le premier calque du rail**, avec trois détails (clic droit, ou Y à la manette) : **Étapes numérotées**, **Le tracé qui les relie**, **Le chemin sur la minimap**.
- **Sur la minimap**, les étapes de ton chemin en vue, en petits ronds numérotés (l'étape en cours en or) ; hors de vue, l'étape en cours se pose au bord, dans sa direction.
- **Ton objectif**, le premier des boutons en haut à droite de la carte : il ouvre ou ferme le panneau de droite (allumé quand le panneau est là). À la manette, la croix droite le fait aussi ; au clavier, L.

## 1.13.3

**Tes quêtes et leur fiche, refaites d'après la maquette « Carte-Journal » de la 2.0.** Un `/reload` suffit.

- **La liste** (le panneau de droite de la carte, en quêtes libres) :
  - un **losange d'or** marque les quêtes de ton chemin, entre leur avancée et leur distance ;
  - les zones et les rubriques sont de **petites lignes d'or** avec leur nombre en pâle et un trait d'or léger, à la place du grand bandeau ;
  - le tri **Suivies** dit combien tu en suis (« Suivies 4 ») et met **les quêtes à rendre en tête**, puis les plus proches ;
  - **Tout** se range en **À rendre** et **En cours**, par niveau ;
  - **Ctrl+clic** sur une quête l'ajoute à ton chemin, comme sur la carte ;
  - la petite case « suivre » quitte les lignes (la maquette n'en a pas) : Suivre est dans la fiche et dans le menu de la quête (clic droit, Y à la manette).
- **La fiche d'une quête** :
  - **×** en haut à droite ferme le panneau (Abandonner passe juste à sa gauche) ;
  - sous la zone, le temps depuis toi dit aussi **« étape 3 de ton chemin »** quand la quête y est ;
  - le bouton du chemin dit **« Déjà dans ton chemin »** (grisé) à la place de Ajouter au chemin quand elle y est.

## 1.13.2

**L'Accueil du Guide, refait d'après la maquette de la 2.0 : plus d'onglets.** Un `/reload` suffit.

- **L'Accueil** (aucun objectif, ou la montée guidée sans circuit ; sur la carte, et dans le suivi des quêtes carte fermée) :
  - ton nom et ton niveau, l'XP qu'il te reste avant le niveau suivant, la barre d'XP ;
  - **Rythme** en trois boutons : Le plus rapide, Équilibré, Toutes les quêtes (LB / RB à la manette) ;
  - **jusqu'à quatre propositions numérotées**, en cartes basses : leur nature en couleur (Rester ici en or, Préparer un donjon en violet, Changer de zone en bleu), leur titre en or, le temps à droite, et dessous ce qu'elles donnent. Un clic, ou la croix, en choisit une ; elle n'est plus lancée d'un simple clic ;
  - **Commencer** (A) lance son circuit, **Ajouter au chemin** (Y) met ses étapes dans ton chemin, **Pourquoi ?** dit ses raisons ; un clic droit la montre sur la carte ;
  - **Rappels** : les maîtres de vol pas encore appris près de toi, avec leur distance (seulement une fois que la liste de tes vols a été vue chez un maître de vol) ;
  - en bas, **Ta route de 1 à 60 ›** (View) ; à droite, **Menu : à prendre, donjons** (le bouton Menu) ouvre ces deux pages.
- **Plus d'onglets dans le Guide.** Le circuit lancé est dans « Ta route » (1.13.1) ; Ta route de 1 à 60, À prendre et Donjons s'ouvrent depuis l'Accueil, sous un lien « ‹ Que faire maintenant ? » ; B y revient.
- « Donjon » s'appelle maintenant « Préparer un donjon » dans les propositions.

## 1.13.1

**Ta route : en montée guidée avec un circuit, le panneau de droite de la carte montre ton chemin, d'après la maquette de la 2.0.** Après la mise à jour, **relance le jeu** : un fichier s'ajoute, un `/reload` ne le charge pas.

- **En haut**, ta zone, ton niveau et ton XP (« Marche de l'Ouest · niveau 15 · 62 % »), « Régler › » (l'onglet Guide de `/mmir`), la barre d'XP, et en gris « ≈ 38 min en tout · niveau 16 à l'étape 5 ».
- **Les étapes**, une ligne chacune : un rond (coché en vert quand c'est fait ; plein d'or, son numéro sombre, pour celle en cours ; son numéro en or pour les suivantes), la nature (« Tuer »), la chose (« Voleurs défias »), le compte à droite (« 4 / 15 », « 2 quêtes »). Les deux dernières étapes faites restent, barrées ; tes propres étapes (View, Ctrl+clic) passent en tête.
- **L'étape choisie**, dans une case dessous : sa nature et la chose en or, son temps (« ~ 4 min », « fait ») ; où (« Mine de Jango, 190 m au nord-ouest ») ; **Pourquoi**, en vert, quand on le sait (plusieurs quêtes au même endroit, plusieurs quêtes rendues d'un coup, le niveau que tu y prends) ; et trois boutons : **Itinéraire** (Y), **Passer l'étape** ou **Retirer** une de tes étapes (View), **Fiche** de sa quête (A).
- **En bas** : « Se refait tout seul quand ton journal change. Menu : ranger, vider. » Le bouton **Menu** de la manette, ou un clic droit sur une étape, range ou vide tes étapes, ou arrête le circuit.
- À la manette (RT entre dans le panneau) : la croix choisit l'étape, A sa fiche, Y l'itinéraire, View passer ou retirer, Menu le menu, LT tes objectifs, B ou RT revient à la carte.
- Sans circuit, le Guide propose toujours quoi faire, comme avant ; l'onglet Chemin d'Aller à… reste jusqu'à la refonte d'Aller à….

## 1.13.0

**Tes objectifs et l'en-tête du panneau de la carte, refaits d'après les maquettes de la 2.0.** Un `/reload` suffit.

- **La fenêtre Tes objectifs** (sur la carte : le bouton rouge **Objectif** en haut du panneau, ou LT) passe à 520 px, le reste de l'écran assombri. Une phrase, puis une ligne par objectif :
  - son signe dans un rond à sa couleur (la flèche pour la montée guidée, « ! » pour les quêtes libres, « · » pour Aucun) ;
  - son nom, et dessous **son état en direct** : « Marche de l'Ouest · étape 3 / 7 » (ou « le Guide propose la suite »), « 8 quêtes au journal », « suivi du jeu » ;
  - celui que tu suis a un trait à sa couleur, son nom en or et « suivi maintenant » ;
  - **Régler ›** à droite : l'onglet de `/mmir` qui le règle (Guide pour la montée guidée, Quêtes pour les quêtes libres).
  - À la manette : la croix choisit, **A** suit l'objectif, **Y** le règle, **B** ferme ; ces boutons sont rappelés en bas de la fenêtre. Un clic hors de la fenêtre la ferme.
- **Dans le suivi des quêtes**, en jeu, le bouton rouge **Objectif** ouvre la même liste **en menu, dans le suivi** : une ligne par objectif, son état, « Régler › », et une note qui dit ta touche. À la manette, tant que le menu est ouvert (hors combat) : la croix choisit, A suit, Y règle, B ferme ; un combat le ferme. Le raccourci « tes objectifs » (raccourcis du jeu, sans touche d'office) ouvre ce menu carte fermée, la fenêtre carte ouverte.
- **Aucun** s'appelle maintenant « Aucun », avec « suivi du jeu » pour état.
- **Le panneau de droite de la carte** prend l'en-tête des maquettes, sur deux lignes : ton objectif en petites capitales à sa couleur (« Aucun objectif choisi » en gris), puis le titre en or : **Ta route** (montée guidée avec un circuit), **Tes quêtes**, ou **Que faire maintenant ?**. À droite, le bouton rouge **Objectif** (avec LT à la manette) et **×**, qui ferme le panneau jusqu'à la prochaine ouverture de la carte (RT ou L le rouvrent). Le nombre de quêtes reste à côté de « Tes quêtes » en attendant le résumé de la 1.13.3.
- **Les capitales gardent leurs accents** : les rubriques et les zones du suivi s'écrivent maintenant en capitales, comme la maquette (« FORÊT D'ELWYNN · 2 »), le cyrillique aussi.

## 1.12.1

**Le panneau de trajet, refait d'après sa maquette de la 2.0, et la grande flèche revenue dessous.** Un `/reload` suffit.

- **Le panneau** : « Itinéraire » (ou « En vol », « Retour au corps », « Ralliement ») en or, « vers … » à droite ; l'étape en retrait, avec sa pastille à la couleur du tracé, et la distance qu'il reste à droite ; le temps qu'il reste en grand et l'heure d'arrivée ; la barre découpée par étape. Il se pose en haut à gauche, un peu plus haut qu'avant ; si tu l'avais déplacé, il reste où tu l'as mis.
- **En vol**, l'alerte « Atterrissage dans 20 s » arrive un peu plus tôt (20 s au lieu de 10), dans un cadre doré.
- **Le bas du panneau dit toujours la suite** :
  - à pied : « Ensuite : Colline des Sentinelles, puis 2 autres étapes de ton chemin » ;
  - en vol : « À l'atterrissage : va jusqu'aux Mortemines… » ;
  - en fantôme : ton trajet reprendra après ta résurrection ;
  - en ralliement : qui a proposé le point ;
  - comme avant, l'heure de départ d'un bateau, « Calcul du chemin… », un camp de l'autre faction ou une destination hors d'atteinte passent devant.
- **Le ralliement** : un trait, « Ralliement · … » en or, puis une ligne par membre du groupe, sa barre en or, son temps, « arrivé » en vert, « sans l'addon » en pâle.
- **La grande flèche revient sous le panneau** pendant un trajet, à pied et en fantôme (pas en vol) : la Boussole en grand. Le réglage « Boussole » (onglet Trajets) la coupe avec la Boussole.
- **La flèche qui repliait le panneau quitte son coin** (la maquette n'en a pas) : le bouton « Replier / déplier le panneau » de l'onglet Trajets et `/mmir panneau replier` le font toujours.

## 1.12.0

**Le suivi des quêtes et la Boussole, refaits d'après les maquettes de la 2.0 : une seule colonne sous la minimap.** Un `/reload` suffit.

- **Le suivi des quêtes** se range sous la minimap, en une colonne de 276 px. Si tu l'avais déplacé, il reste où tu l'as mis ; « Remettre à sa place » (onglet Quêtes) le ramène sous la minimap.
  - **En tête** : l'étiquette de ton objectif, à sa couleur, et le bouton rouge **Objectif**, qui ouvre la fenêtre Tes objectifs. Dessous, en gris, l'étape où tu en es (« étape 3 / 7 ») ou tes quêtes (« 8 au journal · 4 suivies »), puis le titre.
  - **La Boussole y loge**, sous le titre : sa flèche dans un rond, ce qu'il faut faire (« Tuer · Voleurs défias »), le compte, le lieu et la direction (« 4 / 15 · Marche de l'Ouest, au nord-ouest »), la distance à droite, et en dessous les traits de ton chemin : faits, en cours, à venir.
- **En montée guidée, avec un circuit** : la barre d'XP (« Niveau 15 · 62 % · niveau 16 à l'étape 5 »), la Boussole, puis **La suite : 4 étapes ≈ 34 min**. Un clic déplie les étapes d'après (le temps de chacune, où tu prends un niveau), puis **Ensuite**, la zone d'après ; **Replier** les range. Sans circuit, le Guide te propose quoi faire, comme avant. La « Feuille de route » de la 1.11.1 laisse sa place à La suite.
- **En quêtes libres**, quatre tris sur toute la largeur :
  - **Proches** : les 7 plus proches, puis « + 2 autres, plus loin » ;
  - **Suivies** (d'office) : À rendre d'abord, puis par zone, avec leurs objectifs ;
  - **Par zone** : toutes tes quêtes, la zone où tu es d'abord, leur avancée à droite (une zone se replie d'un clic) ;
  - **Tout** : À rendre, puis En cours, par niveau.
  - Le titre de chaque quête est à la couleur de son niveau (vert quand elle est à rendre). Un petit losange d'or marque celles qui sont dans ton chemin. En bas, **Toutes tes quêtes, sur la carte** ouvre la carte. Le réglage « Tri » de l'onglet Quêtes s'en va : Par zone le remplace.
- **Ce que dit la Boussole** :
  - **sur place** : ce qu'il reste à faire, et une barre d'or pour le compte ;
  - **une étape faite** : « Fait · … » en vert, puis « Ensuite : … », avec un son et la vibration de la manette, même quand l'étape se fait sans trajet (des monstres, un objet) ;
  - **un nouvel objectif** : son nom à sa couleur, et sa première étape ;
  - **hors du chemin** : si tu t'éloignes de ton étape, « Tu t'éloignes du chemin » en orange, une seule fois avec un son. Au bout de 2 minutes, le chemin se met en pause : il ne lance plus de trajet tant que tu ne reviens pas vers lui ;
  - **un itinéraire lancé hors de ton chemin** : en blanc, l'étape du trajet (« À pied · maître de vol ») et « Étape 1 / 3 vers … · arrivée 21:44 » ;
  - **une destination du groupe** : en bleu, « Morwen te propose : … », et trois réponses : **Y aller**, **Au chemin**, **Non**. Un clic, ou à la manette **A**, **X** ou **B**, même carte fermée, pendant 12 secondes et hors combat ; ensuite, la carte ouverte répond comme avant ;
  - en quêtes libres, la quête suivie la plus proche ne s'y montre plus : la liste dessous le fait. Le suivi coupé, la Boussole revient seule en haut de l'écran et la montre.
- **En combat**, le suivi passe à 60 % : l'en-tête, le titre et la Boussole restent ; les tris, la barre, la liste et le pied s'effacent. S'il montre des objets de quête, rien ne bouge (ils ne peuvent pas bouger en combat) : la liste reste, le reste s'efface sur place. Le choix de l'onglet Quêtes (« En combat » : replié, il reste ou caché) est le même.
- **Aucun · suivi du jeu**, nouveau dans Tes objectifs : le suivi de My Map Is Rich s'efface et celui du jeu revient. La carte, les itinéraires et la Boussole restent. Sur la carte, le panneau de droite te propose quoi faire.
- **Finir ou arrêter un circuit** garde la montée guidée : le Guide propose la suite. Si tu avais « aucun objectif » (le Guide qui propose), tu passes en montée guidée, qui fait la même chose.
- Corrigé : « étape 3 / ? » dans le suivi de la 1.11.1 (le nombre d'étapes manquait).

## 1.11.1

**Le suivi des quêtes en montée guidée : où aller, tout simplement ; et replié en combat.** Un `/reload` suffit.

- **En montée guidée, avec un circuit en cours**, le suivi (carte fermée) montre une carte simple, « où aller » :
  - la prochaine étape, en grand ;
  - sa distance et sa place dans le circuit (« étape 3 / 12 ») ;
  - ce qu'il reste à y faire, coché en vert quand c'est fait.
- **Feuille de route**, dans l'en-tête du suivi, déplie le Guide entier, comme avant ; **Où aller** le replie. Le choix est gardé.
- **En combat, le suivi se replie** sur son en-tête et se déplie à la fin du combat. Il ne se replie pas s'il montre des objets de quête : en combat, le jeu ne permet ni de les cacher ni de les déplacer, et tu en as besoin.
- **Onglet Quêtes de `/mmir`** : la case « Caché en combat » devient « En combat », un choix entre **Replié** (d'office), **Il reste** et **Caché**. Si tu avais coché « Caché en combat », il reste caché.

## 1.11.0

**La Boussole : en jeu, une flèche vers ce que tu suis, avec son nom et la distance.** Après la mise à jour, **relance le jeu** : un fichier s'ajoute, un `/reload` ne le charge pas.

- **La Boussole** est une petite bande, en haut de l'écran par défaut. Sa flèche montre la direction de ce que tu suis, par rapport à là où tu regardes, et passe au vert quand tu vas dans la bonne direction. À côté : le nom et la distance ou le temps qu'il reste.
- **Ce qu'elle suit**, du plus pressant au moins :
  - une destination proposée par le groupe (ouvre la carte pour répondre) ;
  - ton trajet en cours, à la couleur de ton objectif, en blanc pour tes propres étapes, en **bleu** pour un trajet lancé hors de ton chemin ;
  - sinon, la prochaine étape de ton chemin, droit vers elle, avec « sans itinéraire » ; une coche quand tu y es ;
  - en quêtes libres, sans chemin, la quête suivie la plus proche.
- **Quelques secondes** : une coche « Étape faite » à chaque arrivée ; « Nouvel objectif : … » à sa couleur quand tu en changes.
- **En combat**, la flèche seule, sans texte. La carte plein écran la cache.
- **Elle remplace la flèche GPS** qui était sous le panneau de trajet. La case des réglages est la même (onglet Trajets), elle s'appelle maintenant « Boussole ». Glisse la Boussole à la souris ; `/mmir boussole` la remet à sa place.

## 1.10.0

**Le panneau de droite de la carte suit ton objectif, et la fenêtre « Tes objectifs » le change.** Après la mise à jour, **relance le jeu** : un fichier s'ajoute, un `/reload` ne le charge pas.

- **En haut du panneau**, ton objectif : sa pastille de couleur, son nom et, avec la liste, le nombre de tes quêtes. **Changer** (LT à la manette) ouvre **Tes objectifs**. Les deux onglets Quêtes / Le Guide s'en vont.
- **Tes objectifs** : « Niveau · montée guidée » (le Guide) ou « Niveau · quêtes libres » (ta liste de quêtes). Un clic, ou A, l'active tout de suite ; B ou la croix ferment. Sans le module Guide, une ligne grise dit qu'il n'y a pas de montée guidée. Métiers, Donjon, Raid et Équipement viendront.
- **Ce que montre le panneau** : en quêtes libres, la liste ; en montée guidée, le Guide, sur son circuit s'il en a un, sinon sur « Que faire ? ». Un circuit fini ou arrêté te laisse sans objectif : « Que faire ? » te propose la suite.
- **Rien ne change pour toi la première fois** : si tu voyais la liste de tes quêtes, te voilà en quêtes libres ; si tu voyais le Guide, il est toujours là ; un circuit en cours te met en montée guidée. Chaque personnage a son objectif.
- **Quatre tris pour tes quêtes**, sur leur ligne sous l'en-tête, à **LB / RB** à la manette : Proches, Suivies, Par zone, Toutes (dans l'ordre du journal). Le tri est gardé d'une session à l'autre. Sans quête suivie, la liste dit comment en suivre une.
- **Le suivi des quêtes**, carte fermée, montre lui aussi le nom de ton objectif ; un clic dessus ouvre Tes objectifs. Il montre le Guide ou tes quêtes selon l'objectif, comme le panneau.
- **Dans le Guide**, ses onglets (Que faire ?, Circuit, À prendre, Ta route, Donjons) passent à **LB / RB** ; LT ouvre Tes objectifs, B et RT reviennent à la carte.
- **Dans la fiche d'une quête**, **View l'ajoute à ton chemin**, comme partout ; **Abandonner** passe sur **RB** (toujours deux appuis).
- **Un raccourci du jeu** ouvre Tes objectifs de partout, carte ouverte ou non : Raccourcis > My Map Is Rich, « tes objectifs ». Il n'a pas de touche d'office : O ouvre déjà la fenêtre Social du jeu.

## 1.9.0

**La file devient ton chemin : tes étapes, puis celles de ton objectif, que le trajet suit d'une étape à l'autre. C'est le moteur de la 2.0.** Après la mise à jour, **relance le jeu** : trois fichiers s'ajoutent, un `/reload` ne les charge pas.

- **Ton chemin** : d'abord les étapes que tu ajoutes, puis celles de ton objectif. Pour l'instant, ton objectif, c'est un circuit du Guide quand tu en lances un : « Niveau · montée guidée ». La fenêtre pour en choisir un autre arrive avec la 1.10.
- **On ajoute une étape** comme avant, par View sur un lieu, une fiche ou une quête, « Ajouter au chemin » dans la roue ou le menu d'une quête, ou maintenant **Ctrl+clic** sur la carte ou sur une icône.
- **Le trajet suit le chemin** : à l'arrivée, il part vers l'étape suivante, et quand une étape du Guide est faite, il va à la suivante. Un trajet que tu lances toi-même (Maj+clic, R3, Itinéraire) n'est jamais remplacé, et le chemin reprend à ton arrivée.
- **Lancer un circuit du Guide n'efface plus tes étapes** : elles passent d'abord, puis le circuit.
- **Une étape ajoutée va au bout** et l'ordre que tu as fait reste ; avant, chaque ajout retriait toute la file. « Ordre le plus rapide » (Y dans l'onglet Chemin) range tes étapes quand tu le demandes. « Tout mon journal au chemin » range les quêtes entre elles si tu n'avais pas d'étapes.
- **Le calque Chemin**, allumé d'office, est le dernier du rail des calques. Il montre les étapes numérotées sur la carte, reliées par un trait : les tiennes en blanc, celles du Guide en or. Un clic sur son bouton le cache.
- **L'onglet Chemin** des lieux (LB sur la carte), l'ancien onglet File, liste tout le chemin. A part vers une étape. View retire une de tes étapes, ou passe celle du Guide. LT / RT déplacent une de tes étapes.
- **Les commandes** : `/mmir chemin` ouvre cet onglet et `/mmir chemin vider` retire tes étapes ; `/mmir file` marche toujours. `/mmir etat` dit ton objectif et la prochaine étape.
- **Ctrl+clic ne pose plus d'épingle.** Pour en poser une : Alt+clic, ou la roue. La case de l'onglet Carte devient « Ctrl+clic ajoute au chemin ». Si tu l'avais décochée pour laisser le Ctrl+clic à un autre addon (Map Pin Enhanced), elle reste décochée.
- **X garde la taille de la carte**, et « Ajouter au chemin » reste sur View : tes gestes à la manette ne changent pas.

## 1.8.0

**L'allure Rich UI, commune aux addons « … Is Rich » : sa police et ses sept thèmes. C'est le premier pas vers la 2.0.** Après la mise à jour, **relance le jeu** : la police est un fichier nouveau, un `/reload` ne la trouve pas.

- **La police Marcellus** habille les fenêtres de l'addon : la fenêtre `/mmir`, le panneau des quêtes, le suivi des quêtes, les fiches, la barre d'aide. Tu préfères la police du jeu ? `/mmir`, onglet Réglages, colonne Apparence : décoche « Police Rich UI ». Le changement est immédiat. Le dessin de la carte, ses noms de lieux et les champs de saisie gardent la police du jeu. En russe, en coréen et en chinois, la police du jeu reste partout (Marcellus n'écrit que l'alphabet latin) et la case n'apparaît pas.
- **Sept thèmes**, ceux de Rich UI : Brun, Gris clair, Gris foncé, Bleu foncé, Vert foncé, Violet foncé et Rose (même endroit, les pastilles sous « Thème »). Le Gris clair est nouveau et vraiment clair ; si tu avais le Gris, te voilà en Gris foncé, presque les mêmes couleurs. Les autres thèmes prennent les couleurs exactes de Rich UI.
- **La barre d'aide en bas de la carte** suit ce dont tu t'es servi en dernier : quand tu prends la souris, elle dit les clics et les touches ; quand tu reprends la manette, ses boutons.
- **La base des quêtes suit QuestieDB 1.1.10** (11 quêtes, 9 PNJ, 8 objets du monde et 14 objets de quête de plus, quelques chaînes corrigées).

## 1.7.2

**Le bouton cible de la quête se cache à part (votre demande sur CurseForge), et « Suivre » se voit de nouveau.** Un `/reload` suffit.

- **« Suivre » se voit de nouveau**, depuis le menu du suivi des quêtes (clic droit sur une quête) comme depuis la liste des quêtes de la carte : la quête apparaît dans le filtre « Suivies », et son menu propose ensuite « Ne plus suivre ». La quête était bien suivie par le jeu, mais My Map Is Rich ne le voyait pas : il le demandait par une fonction que le client de Forever n'a pas (ou par celle que Questie pose à la place, qui dit son propre suivi). Il lit maintenant le type de suivi du jeu, comme Questie et EllesmereUI sur Forever. La case et le bouton de la fiche, les marqueurs « seulement les suivies » et le choix du bouton objet ou cible suivent aussi.

- **Le bouton cible de la quête** (le viseur sous le milieu de l'écran, qui cible le monstre de ton objectif sans l'attaquer) a maintenant sa propre case, à côté de celle du **bouton objet de la quête** : cache l'un, garde l'autre. Les deux cases sont dans les détails du calque Quêtes (clic droit sur le calque dans les Calques de la carte, Y à la manette). Un bouton caché n'a plus de raccourci non plus. Si tu avais décoché l'ancienne case, qui cachait les deux, ils restent cachés tous les deux.

## 1.7.1

**Des chemins à pied calculés plus vite, une base des quêtes plus légère ; la carte du jeu sur l'île de Zephras, « Suivre » qui met la quête en avant, et la taille du suivi des quêtes (vos demandes sur CurseForge).** Un `/reload` suffit.

- **Sur l'île de Zephras**, la carte du jeu s'ouvre à la place de la nôtre : l'île, ajoutée par Forever, n'est pas encore sur la carte d'un seul tenant, et tu n'avais qu'une carte sans toi dessus. Un message le dit une fois, et `/mmir carte status` aussi. De retour sur un continent, la carte de My Map Is Rich revient d'elle-même.
- **« Suivre » met aussi la quête en avant pour le jeu** : sa flèche, son icône dorée sur la carte, et les addons qui la suivent (WaypointUI…). C'est A sur la fiche d'une quête de la liste de la carte, sa case dans la liste, son menu (Y), ou le menu du suivi des quêtes, comme un clic sur son icône de la carte. « Ne plus suivre » la retire, si c'était elle.
- **La taille du suivi des quêtes** se règle : `/mmir`, onglet Quêtes, « Taille », de 80 à 150 %. Le texte et les objets de quête grossissent ensemble ; le suivi garde sa place.

- **La recherche d'un chemin à pied** trouve exactement le même chemin en un cinquième de temps en moins environ : le code et le terrain de chaque case ne sont plus relus pour chacune des huit directions, et la dernière tuile de la grille lue est gardée sous la main.
- **La base des quêtes pèse environ 1,5 Mo de moins** une fois chargée : ses champs sont rangés du plus souvent rempli au plus rare, pour que les champs vides de la fin ne soient plus écrits, et les lieux d'un PNJ ou d'un objet tiennent en une seule ligne au lieu d'une petite table chacun. Les « ! », les marqueurs et le Guide sont les mêmes. Pour un PNJ présent sur plusieurs cartes, ses lieux sont maintenant rangés par carte : la fiche d'un donneur peut montrer un autre de ses lieux en premier.

## 1.7.0

**Beaucoup moins de mémoire.** Après la mise à jour, **relance le jeu** : deux petits addons sont ajoutés, un `/reload` ne les charge pas.

- **La grille de marche de chaque continent est un petit addon à part**, chargé seulement quand il sert : « My Map Is Rich - Grille de marche : Royaumes de l'Est » et « … : Kalimdor », rangés sous My Map Is Rich dans la liste des AddOns. **Laisse-les cochés.** Celle de ton continent se charge quelques secondes après ton arrivée, hors combat ; celle de l'autre seulement si un itinéraire y passe (un petit temps d'arrêt la première fois). Décochées, les itinéraires restent, mais la marche suit les routes et la ligne droite, sans contourner les obstacles.
- **Ce qu'un itinéraire décode de la grille est sept fois plus léger**, et après chaque recherche, seules les tuiles qui viennent de servir restent au-delà d'un seuil : la mémoire ne grimpe plus de trajet en trajet. Les tracés sont exactement les mêmes.
- **Pendant un itinéraire, quand tu coupes à côté du tracé** (40 yards, quelques secondes), seul le bout de toi jusqu'au tracé, 200 yards devant, est recalculé ; la suite est gardée, comme un GPS. Avant, toute la marche l'était, parfois sur plusieurs kilomètres, jusqu'à toutes les 8 secondes : c'était l'essentiel du temps de l'addon en jeu. Ce petit bout a un plafond : s'il ne rejoint pas vite le tracé, le tracé reste, et rien n'est retenté pendant 30 secondes.
- **Loin du chemin** (plus de 150 yards, une quête à côté), l'itinéraire est recalculé de moins en moins souvent tant que tu y restes : 10, 20, 40, puis 60 secondes ; le rythme revient dès que tu retrouves le chemin ou passes une étape.
- **Une recherche de chemin ne prend plus que 5 ms par image** (1,5 ms en combat), au lieu de ~26 : un long trajet se précise un peu moins vite, mais n'enlève plus d'images.
- **La base des quêtes ne garde que ta faction** : les quêtes de l'autre faction, et ses PNJ et objets qui ne servent à aucune des tiennes, sont laissés de côté à la connexion. Les monstres et les PNJ neutres restent tous. Et les quêtes ne sont plus recopiées une à une : les mêmes « ! », les mêmes marqueurs, moitié moins de mémoire pour la base.
- **Le calque « À ton niveau »** ne garde plus les lieux des milliers de monstres qu'il passe en revue : il les lit en passant.
- **Les sauvegardes s'allègent** : les noms de PNJ appris en jeu ne sont gardés que s'ils diffèrent de ceux de la base, et les « ! » démentis d'un niveau passé sont oubliés.
- **`/mmir sonde processeur`** mesure pendant une minute ce que fait l'addon pendant que tu joues, puis dit dans la discussion combien il a pris, par seconde, et ses plus gros morceaux. Si l'addon pèse encore sur ton processeur, envoie cette ligne : elle dit où chercher, et compte aussi les recherches de chemin à pied (qui les a lancées, leur temps, comment elles ont fini). `/mmir sonde memoire` dit aussi quelle grille est chargée.

## 1.6.1

**Plus léger pendant que tu joues, et le Guide prêt quand tu ouvres la carte.** Un `/reload` suffit.

- **Un monstre tué ne refait plus tout.** Tant qu'il n'achève pas un objectif, les marqueurs de quêtes, les « ! » et le Guide restent tels quels : seuls les compteurs bougent, dans le suivi et dans les info-bulles (lus au moment où tu survoles). Un objectif fini, une quête prise, finie ou rendue, un niveau : là, tout se met à jour, en arrière-plan, jamais pendant un combat (le travail en arrière-plan y ralentit aussi).
- **La minimap au repos** : ses marqueurs de quêtes ne se redessinent que si tu bouges, tournes ou changes de zoom, et ne regardent que les points autour de toi. Les points du trajet sur la minimap et la flèche GPS font de même.
- **Le suivi des quêtes** ne relit plus les distances quand tu ne bouges pas (les minuteries continuent), et ne se redessine plus à chaque sous-zone, sauf avec le filtre « Cette zone ».
- **Le Guide est prêt quand tu ouvres la carte** : ses propositions se préparent en arrière-plan peu après ce qui les change, carte fermée, hors combat, pas en vol. Elles attendent ta route de zones au lieu de se calculer deux fois, et les temps de trajet calculés sont gardés jusqu'à un niveau, un vol appris ou un réglage changé. La pastille « 3 idées » ne lance plus le calcul : elle apparaît quand il est prêt. L'onglet À prendre se remet dans l'ordre quand tu as bougé.
- **La zone d'un PNJ ou d'un objet** n'est plus redemandée au jeu à chaque fois : elle est gardée.
- **`/mmir sonde memoire`** fait un nettoyage de la mémoire, puis dit celle de My Map Is Rich et du Guide, et ce que gardent leurs caches. **`/mmir carte temps`** ajoute une ligne : depuis ta connexion, combien de fois les quêtes ont changé, et les travaux en arrière-plan qui ont pris le plus de temps. Joins ces lignes à ton message si l'addon pèse encore.

## 1.6.0

**Le Guide a un onglet Donjons, pour se préparer avant d'y aller.** Après la mise à jour, **relance le jeu** : le module Guide a un fichier de plus, un `/reload` ne le charge pas.

- **Tous les donjons et raids, par niveau**, dans le 5e onglet du Guide, après Ta route (LT / RT à la manette). Pour chacun : ses niveaux, « Raid », et tes quêtes faites sur le total, avec une petite barre en quatre couleurs : vert les faites, or celles de ton journal, blanc celles à prendre, gris celles que tu ne peux pas encore prendre. Les donjons de ton niveau ont un trait d'or à gauche, et la liste s'ouvre sur eux. Un donjon sans quête pour toi reste dans la liste, en gris. Les ailes d'un même donjon (le Monastère écarlate, Hache-Tripes, le pic Rochenoire) n'en font qu'un.
- **Un clic sur un donjon** (A à la manette) : ses quêtes, rangées par ce qu'il te reste à faire, comme dans le suivi : dans ton journal, à prendre, pas encore, faites. À droite de chacune, ce qui compte : où la prendre, ce qu'il te reste, « après 4 quêtes » ou le niveau qu'il te faut. En bas, combien de quêtes du donjon sont pour une autre faction, race ou classe ; « Voir l'entrée » et « Itinéraire vers l'entrée ». « < Donjons » (ou B) remonte.
- **Un clic sur une quête : sa feuille de route.** Pour une quête que tu n'as pas, le Guide remonte sa chaîne jusqu'à ce que tu peux prendre maintenant, et en fait les étapes, comme un circuit : prendre, faire, rendre, chaque quête prise après avoir rendu celle d'avant, puis prendre la quête du donjon. Tu vois le nombre d'étapes, le temps et l'XP de la route, les autres quêtes du donjon que la même route ouvre, et « Lancer le circuit » (le bouton rouge, ou A) : l'onglet Circuit prend la suite. Si la route demande un niveau que tu n'as pas, l'étape est en rouge et le circuit attend. Si une quête de la chaîne commence par un objet à trouver (souvent dans le donjon), la feuille le dit et liste les quêtes, sans circuit. Une quête à prendre : « Y aller » ; une quête de ton journal : ce qu'il te reste à faire, sa fiche et l'itinéraire vers l'entrée.
- **Le groupe** : sur un donjon, le bouton « Le groupe » (View à la manette) montre, pour chaque quête, une case par membre dans la couleur de sa classe : pleine s'il l'a dans son journal, cochée s'il l'a faite. Il faut My Map Is Rich chez eux, en 1.6.0 pour les quêtes faites ; ceux qui ne l'ont pas sont nommés en gris. La feuille d'une quête dit aussi qui l'a dans son journal.
- **Dix donjons montraient zéro ou deux quêtes** : Kraal de Tranchebauge, Uldaman, le temple d'Atal'Hakkar, Gnomeregan, Zul'Farrak (leurs quêtes sont rangées sous une autre zone que celle du donjon), et les cinq donjons de Forever (The Drowned City, Blackmaw Hold, Alcaz Prison, Shaper's Terrace, Krol'dok Stronghold). Ils ont maintenant toutes leurs quêtes, dans l'onglet Donjons comme dans l'onglet Quêtes de la carte d'un donjon, et leurs « ! » sont orange comme les autres quêtes de donjon.
- Le Guide ne prend ni ne rend jamais une quête à ta place : il montre et emmène.

## 1.5.2

**Le Guide s'affiche à la place des quêtes.** Un `/reload` suffit.

- **Le Guide a son onglet, à côté de Quêtes.** Sur la carte, le haut de la liste des quêtes devient deux grands onglets : « Quêtes 12/20 » et « Le Guide ». Une pastille d'or sur l'onglet du Guide dit combien d'idées il a pour toi (« 3 idées »). En jeu, l'en-tête du suivi des quêtes a les mêmes onglets, « Quêtes » et « Guide ». L'onglet du Guide remplace la liste par le Guide : ses quatre onglets, Que faire ?, Circuit, À prendre et Ta route.
- **Pour revenir aux quêtes** : l'onglet Quêtes. La recherche et le tri de la liste de la carte sont maintenant sur la même ligne, sous les onglets.
- **Un seul choix pour la carte et le suivi**, gardé d'une session à l'autre. Le Guide montré dans le suivi, tu ouvres la carte : il passe dans sa liste de droite. Tu la fermes : il revient dans le suivi, qui s'élargit pour lui (400 px au lieu de 300, vers la gauche). Avec la carte réduite, le Guide est dans la liste de la carte et le suivi garde tes quêtes.
- **À la manette**, sur la carte : RT entre dans la liste comme avant. **LB / RB passent d'un onglet du haut à l'autre** : RB le Guide, LB les quêtes (leurs pastilles sont sur les onglets). **Dans le Guide, LT / RT changent d'onglet** (Que faire ?, Circuit, À prendre, Ta route), A lance, Y montre sur la carte, B revient aux quêtes et un deuxième B à la carte. Le rythme se change par la croix jusqu'au bouton Rythme, puis A. **Suivre une quête de la liste** ne se fait plus par RB : par son menu (Y), ou par A dans sa fiche. Dans le suivi, carte fermée, le Guide se joue à la souris : la manette reste au jeu.
- La roue des actions (View, puis « Le Guide »), « Où aller » des lieux et `/mmir guide` montrent aussi le Guide à la place des quêtes. Si le suivi des quêtes est coupé, `/mmir guide` carte fermée te dit que le Guide est dans la liste des quêtes de la carte.
- **Retirés** : la fenêtre à part du Guide (à gauche de la carte, ou sur le côté de l'écran en jeu), son bouton en haut à droite de la carte et celui du panneau de trajet.

## 1.5.1

**La carte n'attend plus les quêtes pour s'ouvrir.** Un `/reload` suffit.

- **Les marqueurs de quêtes** (les « ! », les objectifs, les zones de chasse) ne se calculent plus dans l'image où la carte s'ouvre. Après un monstre tué, un objet ramassé, une quête prise ou rendue, ils se préparent pendant que tu joues, quelques millisecondes par image (jamais lancés pendant un combat). Si tu ouvres la carte juste après, elle montre les marqueurs d'avant et les met à jour un instant plus tard.
- **Le calque « À ton niveau »** fait de même : ses teintes sont prêtes avant la première ouverture, et le nombre de quêtes à prendre par zone arrive avec les marqueurs, sans arrêter la carte.
- **À chaque ouverture**, les touches qui ferment la carte ne sont plus cherchées deux fois de suite.
- **`/mmir carte temps`** dit ce qui a pris du temps à la dernière ouverture de la carte, et à la pire depuis ta connexion : l'image la plus longue de sa première seconde, le temps passé par l'addon, puis ses étapes les plus longues. Si la carte rame encore, joins ces deux lignes à ton message : elles disent où chercher.

## 1.5.0

**Le Guide : de 1 à 60, quoi faire maintenant, où aller et pourquoi.** C'est un module à part, « My Map Is Rich - Guide », rangé sous My Map Is Rich dans la liste des AddOns : décoche-le si tu n'en veux pas.

Après la mise à jour, **relance le jeu** : un module et un fichier sont ajoutés, un `/reload` ne les charge pas.

- **Le panneau du Guide**, sur la carte, à côté du rail des calques. Il s'ouvre par son bouton en haut à droite de la carte (à gauche des autres), par la roue des actions (View à la manette, puis « Le Guide »), par « Où aller » des lieux (la première ligne), ou par `/mmir guide`. Il reste ouvert quand tu lances un itinéraire ou montres un lieu : B ou sa croix le ferment.
- **En jouant**, sans ouvrir la carte : le petit bouton du panneau de trajet (ou `/mmir guide`, carte fermée) ouvre le Guide **en fenêtre sur le côté de l'écran**. Glisse-la par sa barre de titre : elle garde sa place. Tu ouvres la carte, elle passe dessus ; tu la refermes, elle revient sur le côté. « Voir sur la carte » (clic droit) retient l'endroit : la carte le montre quand tu l'ouvres. Cette fenêtre se joue à la souris : tant que la carte est fermée, la manette reste au jeu.
- **Que faire ?** : ta barre d'XP, ta difficulté, ton rythme, puis deux ou trois propositions. **Rester ici** (les quêtes à prendre dans ta zone et celles de ton journal à y finir ou à rendre), **changer de zone** (celle qui rapporte le plus pour le temps, trajet compris), **un donjon** de ton niveau avec ses quêtes. Chacune dit son temps, l'XP, les niveaux gagnés et une raison ; la meilleure est marquée « Conseillé ». Son info-bulle donne tout le « Pourquoi » : ce qui joue pour (le trajet, les quêtes, les chaînes commencées, l'XP par heure) et contre (les quêtes laissées parce que trop dures ou trop faciles, les élites).
  - Un clic (A à la manette) lance **son circuit** : tout ce qu'il y a à faire, enchaîné dans l'ordre le plus court. Prendre chez chaque donneur, tuer, ramasser, utiliser ou explorer chaque objectif (deux quêtes qui demandent le même monstre n'en font qu'une étape), rendre chez chaque preneur. Une quête est toujours prise avant ses objectifs, et ses objectifs faits avant de la rendre. Les quêtes de ton journal y sont aussi, là où il reste à faire. Un clic droit (Y) montre la proposition sur la carte.
- **L'onglet Circuit** : les étapes dans l'ordre, la faite cochée, celle en cours en or, le temps qu'il reste. L'itinéraire va à l'étape en cours, et le circuit passe à la suivante **quand elle est faite** (la quête prise, l'objectif rempli, la quête rendue), pas quand tu arrives. Une étape déjà faite, ou devenue inutile, est passée. Un clic sur une étape y va, « Passer l'étape » (View à la manette) saute celle en cours, « Arrêter le circuit » l'arrête. Le circuit remplace la file du trajet, et il reprend après un `/reload`.
  - **Tout s'enchaîne** : une étape réussie sonne et vibre, comme une étape du trajet, et l'itinéraire part tout seul vers la suivante. Après un `/reload` ou une connexion, il repart vers l'étape en cours.
  - **Sous l'étape en cours, où tu en es** : chaque quête à prendre (cochée une fois prise) ou à rendre (en vert quand elle est prête), chaque objectif avec le texte du jeu (« Gnoll tués : 4/10 »), mis à jour à chaque monstre tué.
- **À prendre** : les donneurs des quêtes que tu peux prendre et que tu n'as pas encore, dans ta difficulté, du plus proche au plus loin, avec leur zone et la distance. Leur info-bulle dit leurs quêtes et l'XP de chacune. Un clic y va, un clic droit les montre.
- **Ta route** : tes zones jusqu'au niveau 60, calculées d'après ta zone, ton niveau et les quêtes qui te restent (pas une liste écrite d'avance : elle se refait quand tu fais une quête ailleurs). Chaque étape a son autre choix (« ou les Paluns ») ; dessous, les donjons de la route.
- **La difficulté** : le niveau des monstres que tu veux combattre, de 6 niveaux sous le tien à 3 au-dessus au départ. Le guide ne propose que les quêtes dont les monstres sont dans cette fourchette. C'est la même que celle du calque « À ton niveau » : elle passe de l'onglet Réglages au nouvel onglet **Guide** de `/mmir`.
- **Le rythme** : Le plus rapide (le plus d'XP à l'heure), Équilibré (le défaut : un plus pour les chaînes commencées et pour ta route), Toutes les quêtes (chaque zone vidée). LT / RT ou le bouton Rythme du panneau, ou l'onglet Guide.
- **L'onglet Guide** de `/mmir` : le module (actif ou coupé, et le bouton qui le coupe ou le remet, avec le rechargement), la difficulté, le rythme, « Proposer les donjons ».
- **L'XP de chaque quête** (celle de Forever, mesurée en jeu par la communauté de Questie) s'affiche à ton niveau dans les info-bulles des marqueurs de quêtes et sur la fiche d'un « ! ». Elle baisse comme dans le jeu quand la quête est sous ton niveau.
- Le guide montre et emmène : il ne prend ni ne rend jamais une quête à ta place.
- `/mmir guide pourquoi` écrit les propositions et leurs raisons dans la discussion ; `/mmir guide sonde`, la route.

**Et aussi : les itinéraires descendent dans les grottes.** Un monstre ou un PNJ qui vit sous la montagne (les incendosaures du Puits des scories, les mineurs d'une mine) n'est plus visé sur la montagne au-dessus de lui.
- Une quête, une étape du circuit ou un PNJ cherché dans les lieux sont **visés dessous** quand il y a une grotte sous leur point. Le chemin passe alors par l'entrée de la grotte.
- **Sur la carte**, la partie sous terre du tracé est en pointillés, et l'entrée de la grotte a un rond doré. Le panneau de trajet dit « Entrée de la grotte dans 120 yd ».
- **Si c'était le dessus**, le bouton à flèche du panneau de trajet, ou « Viser dessus » dans la roue des actions (View sur la carte), refait le chemin vers la surface. « Viser dessous » fait l'inverse, même pour un point cliqué sur la carte.
- Dans une grotte ou une maison, le trajet part de l'intérieur, et l'arrivée sous terre ne se dit qu'une fois dedans, plus en passant au-dessus.
- **Plus d'équerre quand tu coupes tout droit** : le tracé (carte et minimap) te rejoint en biais, un peu plus loin devant toi, au lieu de partir à angle droit vers le point le plus proche. Si tu restes à plus de 40 yd du chemin pendant 3 secondes, la marche est refaite depuis là où tu es, sans bruit (avant, il fallait t'en écarter de 150 yd).
- Parti d'une pente, le chemin ne la quitte plus à angle droit avant de tourner : près du départ et de l'arrivée, une pente compte comme le sol, et le premier bout du tracé va en ligne droite s'il ne coûte qu'un peu plus.
- Le chemin saute les petits rebords au lieu d'en faire le tour, et une destination qu'il n'atteint pas (un plateau, le fond d'un trou) est dite en rouge dans le panneau de trajet, « Hors d'atteinte ».
- La liste des quêtes de la carte lance l'itinéraire vers l'apparition la plus proche, celle dont elle affiche la distance.
- La grille de marche suit la dernière version de Shortest Path Forever ; les ascenseurs des Pitons-du-Tonnerre y restent reliés.

**Et aussi : la minimap peut tourner avec toi.** Dans `/mmir`, onglet Réglages, rubrique Apparence, coche « La minimap tourne avec toi » : ce qui est devant toi reste en haut. C'est le réglage du jeu lui-même (celui que pose SexyMap), et l'itinéraire et les quêtes de la minimap tournent avec elle.

## 1.4.9

**La carte montre où aller à ton niveau.** Dès qu'elle s'ouvre, tu vois les zones et les monstres faits pour toi, et combien de quêtes t'y attendent.

Après la mise à jour, **relance le jeu** : un fichier est ajouté, un `/reload` ne le charge pas.

- **De loin** (le monde, un continent), les zones à ton niveau sont teintées aux couleurs des quêtes du jeu : vert, jaune, orange. Au milieu de chacune, le nombre de quêtes que tu peux y prendre (« 12 quêtes », sans les grises). Son info-bulle dit la zone et ses niveaux. Les autres zones sont assombries : les tiennes ressortent, même quand leur teinte est jaune sur le parchemin de la carte.
- **En zoomant**, la teinte s'efface et des taches douces montrent où vivent les monstres de ton niveau, chacune à la couleur de leur niveau. Ce sont les monstres normaux hostiles à ta faction que la base des quêtes connaît : ceux qu'une quête envoie chercher. Les élites et les rares n'y sont pas.
- **Ta fourchette** : 6 niveaux en dessous du tien et 3 au-dessus, au départ. Elle se règle dans l'onglet Réglages (« Niveaux sous le tien », « Niveaux au-dessus du tien »). Tout se refait quand tu gagnes un niveau.
- **Le calque « À ton niveau »** est dans le rail de la carte, sous Quêtes, allumé par défaut. Un clic l'éteint ; ses détails (clic droit, ou Y à la manette) gardent seulement les zones ou seulement les monstres.

## 1.4.8

- **Onglet Découvrir** : My Minigame Is Rich, cinq mini-jeux à jouer en groupe (pour l'or ou pour le fun), rejoint « Mes projets », avec le lien de sa page CurseForge (https://www.curseforge.com/wow/addons/my-minigame-is-rich-forever). Les rangées sont un peu plus serrées pour que les cinq projets tiennent.

## 1.4.7

**Les quêtes de donjon et de raid se voient, et les distances s'écrivent en mètres si tu veux.** Deux demandes de joueurs sur CurseForge.

Après la mise à jour, un `/reload` suffit.

- **Un « ! » orange** marque, sur la carte et la minimap, un donneur qui n'a que des quêtes de donjon ou de raid. Il a des quêtes ordinaires aussi ? Son « ! » reste jaune, et son info-bulle dit lesquelles sont de donjon.
- **L'info-bulle** dit « Donjon » ou « Raid », en orange, après le titre de ces quêtes. Jusqu'ici, elle ne disait jamais « Raid ».
- **Les cacher** : décoche « ... donjons et raids compris » dans les détails du calque Quêtes (clic droit ou Y sur le calque, dans le rail de la carte). Elles sont montrées par défaut. `/mmir pourquoi` dit pourquoi une quête cachée ainsi n'a pas de « ! ».
- Une quête est de donjon ou de raid d'après la base des quêtes : son étiquette (corrigée par Questie) ou sa zone, celle d'un donjon. Le mot « Raid » vient de son étiquette.
- **Le réglage « Distances »** (onglet Réglages, rubrique Apparence, sous « Icônes des boutons ») passe toutes les distances de l'addon des yards aux mètres : le panneau de trajet, le suivi des quêtes, la liste des quêtes de la carte, les lieux, le filtre « Les plus proches ». Au-delà de 1 000 m, elles s'écrivent en kilomètres (« 1,2 km »). Les yards restent le choix par défaut : c'est l'unité du jeu (la portée des sorts, par exemple).
- En russe, les yards s'écrivaient « м », comme le jeu le fait : ils s'écrivent maintenant « ярд. », pour ne pas les confondre avec les vrais mètres.
- La base des quêtes passe à QuestieDB 1.1.7 (liste noire et étiquettes de Questie 12.16.0).

## 1.4.6

**La carte se rapproche deux fois plus.** Jusqu'ici, le zoom s'arrêtait à ×48 par défaut et le réglage ne dépassait pas ×192.

Après la mise à jour, un `/reload` suffit.

- **Le zoom va jusqu'à ×96 par défaut**, au lieu de ×48. Les capitales vont toujours moitié plus loin (×144).
- **Le réglage « Zoom maximal »** (onglet Carte, « Le zoom et les icônes ») monte jusqu'à ×384, au lieu de ×192. Au-delà de ×48 environ, l'image est seulement agrandie, sans plus de détail.
- Un réglage resté à ×48, ou remis à ×48 par le bouton du bas de l'onglet, passe une fois à ×96. Un autre choix reste le tien : si la carte ne se rapproche toujours pas assez, monte ce curseur.
- **La carte d'un donjon** se rapproche jusqu'à ×8, au lieu de ×4.

## 1.4.5

**La carte garde ton zoom.** Jusqu'ici, recentrée sur toi, elle rouvrait toujours sur ta zone entière.

Après la mise à jour, un `/reload` suffit.

- **À chaque ouverture**, la carte reprend le zoom que tu avais en la fermant : centrée sur toi avec le réglage « Centrer sur moi à l'ouverture de la carte » (actif par défaut, onglet Réglages), sinon là où tu l'avais laissée.
- **Gardé pour chaque personnage**, même après un `/reload` ou à la connexion. La toute première fois, la carte montre ta zone entière.
- À la manette, le recentrage qui suit l'ouverture ne change plus le zoom.

## 1.4.4

**Les quêtes élites se voient.** Jusqu'ici, rien ne les distinguait des autres dans les listes de quêtes.

Après la mise à jour, un `/reload` suffit.

- **Le mot « Élite », en rose vif**, suit le titre d'une quête élite : dans le suivi des quêtes (à la place du « (Élite) » gris du jeu ; son info-bulle ajoute « des ennemis coriaces, mieux vaut un groupe »), dans la liste des quêtes de la carte (juste avant la progression : un titre trop long se coupe avant lui), dans la fiche d'une quête (avant le niveau, et sur les étapes élites de sa chaîne).
- **Avant même de la prendre** : les info-bulles des icônes de quêtes sur la carte, la minicarte et les PNJ le disent, comme la fiche d'une quête à prendre.
- Les quêtes de donjon et de raid gardent leur étiquette. Ce qui est élite vient du jeu, corrigé par la liste de Questie là où le jeu se trompe (333 quêtes de la base).

## 1.4.3

**La carte réduite se déplace.** Une demande venue d'un commentaire sur CurseForge.

Après la mise à jour, un `/reload` suffit.

- **Tirer la carte réduite** : tiens le clic gauche sur sa liste des quêtes (le fond, l'en-tête ou une ligne) et glisse. La carte et sa liste restent entières à l'écran ; une quête tirée ne s'ouvre pas. Hors combat seulement ; en plein écran, rien ne bouge.
- **Sa place est gardée** d'une ouverture à l'autre et après un `/reload`. `/mmir carte replacer` la remet là où le jeu la pose.
- L'info-bulle du bouton Taille et l'aide des commandes le disent.

## 1.4.2

**Les objets de quête dans le suivi des quêtes, en face de leur quête.** Une idée venue d'un commentaire sur CurseForge.

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : un fichier s'ajoute).

- **Les objets de quête** : dans le suivi des quêtes à droite de l'écran, une quête qui a un objet à utiliser (une torche, une fiole…) a sa case en face de son titre. Un clic l'utilise, le temps de recharge s'y dessine, et le survol montre l'objet et sa quête. Une case n'apparaît que si sa quête est visible dans la liste.
- **Du côté que tu veux** : dans l'onglet Quêtes de `/mmir`, la rubrique « Objets de quête » les place « Côté du centre » (le bord du suivi tourné vers le centre de l'écran, par défaut), « À gauche du suivi » ou « À droite du suivi ». « Montrer les objets de quête » les coupe.
- **En combat**, le jeu ne laisse pas déplacer ces cases : tant qu'il y en a, la liste du suivi garde son ordre jusqu'à la fin du combat. Avec « Masquer en combat », elles partent avec le suivi.
- À la manette, l'objet de la quête de l'itinéraire garde son raccourci (Raccourcis > My Map Is Rich).

## 1.4.1

**Les chemins à pied suivent de nouveau le terrain, même longs, et ne passent plus par les camps de l'autre faction.**

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : un fichier s'ajoute).

- **La grille de marche revient** : la 1.4.0 l'avait perdue, et chaque marche passait en ligne droite par-dessus les montagnes. Le portail de Darnassus et le tram des Profondeurs reviennent avec elle.
- **Les longues marches** (Marche de l'Ouest → Baie-du-Butin, le Carrefour → les Pitons-du-Tonnerre…) se calculent en entier, en une seconde environ, au lieu de retomber sur une ligne droite. Tant que le calcul n'est pas fini, la marche se dessine pâle et le panneau de trajet dit « Calcul du chemin… ».
- **Les camps de l'autre faction sont fermés** : ses capitales, ses villes et ses camps, ceux sans maître de vol compris (Brill, Comté-de-l'Or, Kharanos, Sabot-de-Sang, Dolanaar…), avec leurs abords. Un itinéraire n'y entre que si tu en pars ou t'y rends. S'il n'existe vraiment aucun autre chemin, le panneau de trajet le dit en rouge.
- `/mmir trajet` dit pour chaque marche comment elle a été calculée, et pourquoi elle aurait échoué.

## 1.4.0

**Des itinéraires plus justes : trois styles de marche, des voyages plus malins, un bouton pour l'étape à faire, et les horaires des bateaux.** La liste des quêtes sait aussi écouter Spoken.

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : des fichiers s'ajoutent).

- **Trois styles de marche** : **Le plus rapide** (le chemin le plus court, par les collines et à travers champs), **Équilibré** (les routes quand elles sont à peine plus longues, en contournant les collines ; le réglage par défaut) et **Routes** (sur les routes même plus longues, le plus sûr). Le choix se fait dans l'onglet Trajets (« Chemin à pied »), et l'ancien réglage est repris de lui-même.
- **Les chemins à pied connaissent le terrain** : les pentes douces et raides, l'intérieur des bâtiments et des grottes (sauf dans les capitales), en plus des routes, de l'eau et des villes de l'autre faction (maintenant vraiment évitées). `/mmir sonde terrain` dit le terrain là où tu es.
- **L'aperçu d'un itinéraire** (Y sur un point) montre les trois styles avec leur durée, celui du réglage en tête. A sur un style le choisit, A de nouveau part avec lui, et l'itinéraire le garde jusqu'à la destination.
- **Des voyages plus malins** :
  - les **téléportations de classe** du mage (vers les capitales, avec une rune de téléportation) et Reflet-de-Lune du druide entrent dans les itinéraires, quand elles font vraiment gagner du temps ;
  - **les zones trop hautes pour toi sont évitées** : un chemin en fait le tour plutôt que de traverser une zone de 10 niveaux de plus ;
  - **les vols** jamais pris sont mieux estimés, saut par saut ;
  - **un itinéraire recalculé en chemin** ne change de vol ou de bateau que pour un vrai gain (20 s) ;
  - **« plus rapide si tu avais le vol de… »** : l'aperçu et le panneau de trajet disent quand un maître de vol que tu n'as pas encore ferait gagner du temps.
- **Le bouton de voyage** (onglet Trajets) apparaît quand une étape demande d'agir : il lance la téléportation de l'étape, ou, chez le maître de vol, prend le vol prévu. **Clic droit** (ou `/mmir trajet passer`) : passer l'étape, l'itinéraire est refait sans elle. Son raccourci se pose dans Raccourcis > My Map Is Rich, à la manette aussi ; Maj+glisser le déplace.
- **Chez le maître de vol**, un panneau à côté de sa carte dit la prochaine étape de l'itinéraire et le temps du vol, avec **Prendre ce vol**, et un anneau doré marque la destination.
- **Les bateaux et les zeppelins** : leurs horaires s'apprennent en les prenant (une traversée suffit). L'itinéraire compte alors l'attente réelle au quai, et le panneau de trajet dit **« Départ dans 1 min 20 »**. **Les alertes** (onglet Trajets, avec **Essayer**) : avant que ton bateau n'arrive au quai, et avant ton arrêt, un bandeau, la cloche du bateau ou la corne du zeppelin, et l'icône du jeu qui clignote.
- **La pierre de foyer ne fait plus partie des itinéraires**, et son réglage s'en va.
- **Écouter avec Spoken** : si Spoken est installé et double une quête, la liste des quêtes de la carte la lit à voix haute (le haut-parleur de sa ligne, Écouter dans sa fiche, ou son menu : Y à la manette). Ses propres boutons de lecture, cachés sous notre liste, ne sont plus nécessaires.

## 1.3.2

**Des quêtes qu'on suit d'un geste, les manettes PlayStation reconnues, et la carte qui se ferme sans rien bloquer.** Ce sont les premières demandes des joueurs sur CurseForge.

Après la mise à jour, un `/reload` suffit.

- **Dans la liste des quêtes de la carte**, à droite, les onglets ne sont plus coupés à deux lettres : on lit de nouveau **Par zone** et **Les plus proches**.
- **Chaque quête de la liste a une case** au début de sa ligne, d'or quand la quête est suivie. Un clic sur la case la suit ou ne la suit plus, sans ouvrir sa fiche. À la manette, **RB** fait la même chose sur la quête choisie, et la barre d'aide le dit (« Suivre » ou « Ne plus suivre »).
- **Les manettes PlayStation sont reconnues d'elles-mêmes** : avec « Icônes des boutons » sur Automatique (onglet Réglages), une manette Sony branchée donne les symboles PlayStation, sans passer par My Gamepad Is Rich.
- **En PlayStation, View n'a plus l'air d'un bouton « retour »** : il montre le bouton Share / Create, ou, si le jeu n'a pas cette icône, une pastille « Share ». `/mmir focus` dit la manette lue et l'icône trouvée.
- **M referme la carte par la croix de la carte elle-même** : c'est le jeu qui la ferme, plus l'addon. Le ciblage à la manette n'est plus bloqué ensuite.
- Le message « le jeu a bloqué… » n'est plus répété : une fois par fonction suffit, le blocage dure jusqu'au `/reload`.
- Les épingles, la plume et les raccourcis de l'addon qui ouvrent la carte passent par la même garde : si le jeu vient de bloquer l'ouverture, ils n'insistent pas.

## 1.3.1

**Le ciblage à la manette n'est plus bloqué, et le suivi des quêtes ouvre une quête dans le journal.**

Après la mise à jour, un `/reload` suffit.

- **Le message « le jeu a bloqué My Map Is Rich (SetPreferredGamepadInteractTarget()) » ne revient plus.** Il venait du suivi des quêtes du jeu, que l'addon fermait sous le nôtre après chaque combat et à chaque quête acceptée : l'interface manette du jeu s'en trouvait brouillée, et le ciblage à la manette restait bloqué jusqu'au `/reload`. Le suivi du jeu est maintenant seulement rendu invisible, jamais fermé. Seul revers : là où il se trouve, ses boutons invisibles répondent encore à la souris.
- **Dans le suivi des quêtes**, à droite de l'écran, le clic droit commence par **« Voir dans le journal »** : la carte s'ouvre sur la fiche de la quête, avec son texte, ses objectifs et ses récompenses (cette entrée s'appelait « Voir sur la carte »).

## 1.3.0

**Un tutoriel pour bien démarrer, une aide en étapes, et la carte qui te montre mieux.**

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : des fichiers s'ajoutent).

- **Le tutoriel du premier lancement** : en quelques étapes, la carte d'un seul tenant, la base des quêtes, les itinéraires, puis tes premiers choix (la carte en plein écran ou réduite, les marqueurs de quêtes, ce qui accompagne un trajet, le thème, les icônes des boutons). Chaque choix compte tout de suite. Il repère aussi **les addons qui font la même chose** (OpenMap, Questie, Leatrix Maps…) et les désactive d'un bouton pour ce personnage. Il se joue à la manette, carte fermée. `/mmir tuto`, ou « Revoir le tutoriel » dans l'onglet Aide.
- **L'onglet Aide devient un guide en 13 étapes** : la carte, les icônes et leur fiche, les itinéraires, les lieux, la file, les quêtes, le suivi, le groupe, les épingles, les donjons, la manette, les fenêtres, les commandes. On y trouve aussi les Nouveautés et les Crédits.
- **Ton corps sur la carte** : mort ou en fantôme, la pierre tombale du jeu marque l'endroit où tu es tombé.
- **Ta flèche est plus grande**, avec un halo doré qui pulse doucement : tu te trouves d'un coup d'œil.
- **La fiche d'un marqueur de quête** a « Voir la quête » : sa fiche s'ouvre dans le panneau des quêtes. Un « ! » a maintenant **sa fiche** : le niveau de la quête, ce qu'elle a de particulier, ce qui te manque encore, qui la donne et qui la reprend, ses objectifs et sa chaîne, avec l'itinéraire et la file. Un marqueur qui porte plusieurs quêtes a un bouton par quête.
- **Les citadins du rail** viennent de la base des quêtes de l'addon, sans Questie : marchands, maîtres de classe et de métier, esprits soigneurs, monstres rares, boîtes aux lettres.
- **Un « ! » démenti** s'efface aussi quand le PNJ ouvre tout de suite une quête ou une liste.
- **Le thème se choisit en pastilles**, comme dans My Guild Is Rich et My Gamepad Is Rich : une pastille par thème, aux couleurs du thème, la choisie cerclée d'or (onglet Réglages et tutoriel).
- Au plus près, **les grottes se zooment de nouveau plus loin**, et les villes sont revues à chaque ouverture de la carte.
- **Les 10 langues sont complètes** : les textes qui manquaient sont traduits.

## 1.2.0

**Un suivi des quêtes à nous.** À droite de l'écran, à la place de celui du jeu : tes quêtes, la plus proche d'abord, avec ce qu'il reste à faire et où aller.

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : des fichiers s'ajoutent).

- **La plus proche d'abord** : chaque quête dit sa distance, jusqu'au plus proche de ce qu'il reste à faire (un monstre, un objet, un lieu à explorer, d'après la base des quêtes de l'addon), ou jusqu'à celui qui la reprend une fois finie. La liste se range toute seule quand tu marches ; elle ne bouge pas sous la souris. Le bouton de l'en-tête passe au tri **par zone** (la tienne d'abord, chaque zone repliable d'un clic sur son nom).
- **À rendre**, en tête : à qui rendre la quête, et où (« Rendre à Dunston Willis · Bolder'ok »).
- **Des filtres** sous l'en-tête : Toutes, Suivies, Zone, Proches (moins de 800 yd). Dans un donjon, le filtre **Donjon** se choisit tout seul, avec ses quêtes ; à la sortie, on revient au filtre d'avant.
- Sous chaque quête, ses objectifs (celui qui avance s'allume d'or), « (Élite) » ou « (Donjon) », et le temps qui reste à une quête minutée. La quête de ton itinéraire porte une barre d'or.
- **À la souris** : un clic, l'itinéraire jusqu'au plus proche (encore un clic : annulé) ; Maj+clic, le lien dans la discussion ; clic droit, le menu (itinéraire, file, voir sur la carte, suivre, masquer du suivi, partager, lien).
- **Le progrès du groupe** : sous une quête que vous avez en commun, l'avancée des membres du groupe qui ont My Map Is Rich (« Pam : 3/8 »), aussi dans un donjon.
- **Masquer une quête du suivi** : par son menu, ou par celui de la liste des quêtes de la carte (à la manette aussi). « 3 quêtes masquées », en bas du suivi, les montre.
- Le suivi se déplace par son en-tête et se replie par sa flèche. La carte plein écran le cache (sa liste des quêtes fait la même chose) ; la carte réduite le laisse.
- **Un nouvel onglet Quêtes** dans `/mmir` : le suivi, son tri, ce qu'il montre, l'opacité de son fond, le progrès du groupe, masquer en combat, verrouiller, le remettre en place, remettre les quêtes masquées.
- **EllesmereUI ou Questie** : si leur suivi des quêtes est actif, celui de My Map Is Rich s'efface et l'onglet Quêtes le dit, avec un bouton pour passer au nôtre (EllesmereUI Quest Tracker coupé pour ce personnage, puis recharger l'interface).
- `/mmir suivi` le montre ou le coupe (coupé, celui du jeu revient) ; `/mmir suivi replacer` le remet en place.
- La liste des quêtes de la carte dit la même distance que le suivi.
- Les textes du panneau de trajet (temps, distances, fantôme, ralliement) sont complétés dans les 8 autres langues.

## 1.1.0

**Des quêtes partout, et des trajets plus courts.** Vingt idées reprises des autres addons Forever (cartes et quêtes), à la façon de My Map Is Rich : à la souris comme à la manette, sans Questie.

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : des fichiers s'ajoutent).

- **Les marqueurs de quêtes**, dans les détails du calque Quêtes (clic droit ou Y sur le rail) :
  - **les camps** : les apparitions proches d'un monstre font une seule icône, qui dit combien il y en a, et **les zones de chasse** sont tracées autour ;
  - **seulement les quêtes suivies**, et **les autres estompées** quand tu choisis une quête (sa fiche ouverte, ou la manette sur elle dans la liste) ;
  - **les quêtes bientôt prêtes** (dans un ou deux niveaux, ou une étape avant) : un « ! » violet et pâle, son info-bulle dit ce qui manque (éteint d'office) ;
  - un « ! » dit ce que sa quête a de particulier : ta classe, un donjon, répétable (un « ! » bleu), « Chaîne 2/5 ».
- **Cacher un marqueur** : sa fiche (A ou un clic dessus) a « Cacher ce marqueur ». L'onglet Carte de `/mmir`, rubrique Les quêtes, les rend.
- **Les quêtes hors de la carte**, chacune avec sa case dans les détails du calque :
  - sur **la minimap** ;
  - dans **les info-bulles** : un monstre, un PNJ, un objet du monde ou de tes sacs dit à quelle quête il sert et où tu en es (« 3/10 ») ;
  - en **icônes sur les plaques de nom** : une épée, un sac, un « ! », un « ? » (pour les PNJ amicaux, leurs plaques de nom doivent être affichées dans les options du jeu) ;
  - **deux boutons à l'écran** : l'objet de quête à utiliser et le monstre à cibler, pour la quête de ton itinéraire, sinon celle que tu suis. Maj+glisser les déplace ; leurs raccourcis sont dans Raccourcis > My Map Is Rich (la manette aussi).
- **Les lieux (LB)** ont deux onglets de plus :
  - **Près de moi** : l'aubergiste, le réparateur, le maître de vol, le maître de ta classe, le banquier, le maître des écuries et le commissaire-priseur les plus proches, avec le temps pour y aller ; Y ou A l'itinéraire ;
  - **Où aller** : les zones où tu as le plus de quêtes à prendre, avec leurs niveaux ; l'itinéraire mène au donneur qui en a le plus.
  - Dans l'onglet File, en bas : **Tout mon journal dans la file** (chaque objectif, ou à qui rendre une quête finie, dans l'ordre le plus court).
- **La pierre de foyer** compte dans les itinéraires quand elle est prête et fait gagner du temps : « Utilise ta pierre de foyer » est alors la première étape. L'auberge s'apprend là où tu la lies, ou la première fois que la pierre t'y emmène (onglet Trajets : « Utiliser la pierre de foyer »).
- **La fiche d'une quête** montre sa chaîne : les étapes faites cochées, celle-ci, la suivante et qui la donne. **Son menu** (Y ou clic droit) peut abandonner toutes les quêtes grises, après confirmation.
- **L'onglet Quêtes de la carte d'un donjon** vient maintenant de la base des quêtes de l'addon : à prendre, dans ton journal, faites ; un clic, l'itinéraire jusqu'au donneur. L'entrée du donjon dit combien sont à prendre. Questie, Dungeon Journal et NeedRoll restent au choix (onglet Carte, « Quêtes des donjons »).
- **Ce que la base ne sait pas** : une quête de Forever absente de la base est apprise quand tu la prends (ses autres personnages de ta faction voient son « ! »), et un « ! » qu'un PNJ dément s'efface jusqu'à ton prochain niveau.
- **Deux commandes** : `/mmir pourquoi <quête>` (son numéro ou son nom) dit pourquoi une quête n'a pas de « ! » ; `/mmir quetes export` donne les quêtes apprises, à copier.
- Les traductions de l'itinéraire, de la file et des lieux sont complétées dans les 8 autres langues.
- **Corrigé** : la touche qui ouvre la carte la referme aussi, carte ouverte, même quand un autre addon la pose (un bouton en plus de la manette lié à « Ouvrir la carte » dans My Gamepad Is Rich).

## 1.0.0

**My Map Is Rich se passe d'OpenMap.** De la 0.5.0 à aujourd'hui, le code d'OpenMap a été remplacé par le nôtre, une version par étape. Avec la 1.0.0, il ne reste plus rien de lui qui tourne à part.

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : des fichiers ont changé de place).

- **Rien ne devrait changer à l'écran** : la carte, ses icônes, la manette, les itinéraires et les réglages marchent comme avant.
- **Tes épingles, tes dessins, tes maîtres de vol appris et tes réglages de la carte** sont repris une fois, comme à chaque étape. Les anciennes sauvegardes ne sont pas effacées : un personnage que tu n'as pas joué depuis retrouve les siennes à sa connexion.
- **La veille** : si OpenMap ou OpenMap On Gamepad est activé aussi, My Map Is Rich n'accroche toujours rien et le dit dans la discussion.
- **`/mmir carte status`, `pins`, `draw` et `forgetflights`** marchent comme avant.
- **Tes réglages sont mieux protégés** : un nombre que le jeu ne saurait pas relire est retiré de tes sauvegardes à la déconnexion, au lieu de faire perdre tout le fichier.
- Le dessin de la carte et son zoom rapproché restent ceux d'OpenMap, portés dans l'addon, et ses données restent celles de ses outils (licence MIT, crédits dans l'onglet Aide).
- **X à la manette ne sert plus qu'à une chose : plein écran ou carte réduite**, où que tu sois sur la carte (la carte, la liste et la fiche des quêtes, la fiche d'un point, les lieux, le rail des calques, la plume, un donjon). Ce qu'il faisait d'autre passe sur **View** :
  - ajouter à la file (liste des quêtes, fiche d'un point, lieux) ; dans l'onglet File, retirer ;
  - les détails d'un calque (rail des calques) ; le clic droit dans une fenêtre posée sur la carte.
  La plume se range par View puis « Terminé », la carte d'un donjon se quitte par son bouton « < … » en haut à gauche (le curseur dessus, A). Le clavier à l'écran (effacer) et l'invitation du groupe (plus tard) gardent leur X. Sur la carte réduite, la croix bas (celle du jeu) met aussi la carte en vrai plein écran, comme X, et la croix haut la ramène en carte réduite ; un plein écran choisi par X n'est pas défait par la croix haut.
- **LT / RT sur la carte** : l'icône précédente / suivante autour du curseur. RT n'ouvre plus la liste des quêtes, toujours affichée : la croix du jeu y amène (dans la liste, RT revient toujours à la carte).
- **L'onglet Découvrir** donne maintenant la page CurseForge de My Map Is Rich (https://www.curseforge.com/wow/addons/my-map-is-rich-forever), à copier.
- **Revenus dans l'onglet Carte** (`/mmir carte`), des réglages d'OpenMap qui n'avaient plus de case :
  - « Ctrl+clic pose une épingle » (rubrique Épingles) : éteins-le si un autre addon pose la sienne au Ctrl+clic (Map Pin Enhanced) ;
  - « Minimap dans les trous (essai) » (rubrique Au plus près) ;
  - « Niveaux des zones » et « Couleur de l'assombrissement » (nouvelle rubrique Les détails) : la couleur par défaut, sépia, bleu nuit, gris, ou celle que tu avais choisie sous OpenMap.
- **Corrigé** :
  - une zone que tu viens d'explorer, ou une ville où tu entres, s'éclaircit sur la carte sans attendre un `/reload`, et les lieux « seulement trouvés » de cette zone apparaissent ;
  - un code d'épingles (`OMPINS1:`) dont une note a des espaces s'importe en entier, ceux d'OpenMap compris ;
  - la gomme de la plume met à jour le nombre de traits d'une épingle ; retirer une épingle sur laquelle on dessine range la plume ;
  - l'onglet Quêtes de la carte d'un donjon suit le journal quand une quête est acceptée ou rendue ;
  - à la manette, sur la carte réduite, la liste des quêtes défile jusqu'au bout : la manette du jeu qui y entre passe dans notre liste au lieu de s'arrêter à sa dernière ligne visible ;
  - à la manette, remonter dans la liste des quêtes la fait défiler jusqu'à la première quête, au lieu de sauter à la recherche ou aux boutons du dessus (plein écran comme carte réduite) ;
  - à la manette, un seul appui sur la croix gauche passe de la liste des quêtes au curseur de la carte (il en fallait deux) ;
  - `/mmir on` après un `/reload` fait avec l'addon coupé remet la carte de l'addon sans un autre `/reload` ;
  - en veille, l'addon ne fait plus rien : plus de trajet vers ton corps, de destinations du groupe, de page dans les Options ni de menu dans la liste des addons de la minimap.

## 0.15.0

**Le zoom rapproché passe dans le code de My Map Is Rich.**

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : l'addon a un fichier nouveau).

- **Le zoom rapproché** (la minimap du jeu qui se mêle à la carte quand tu zoomes, les capitales, les grottes et les entrées de donjon, les trous de la carte comblés) est maintenant dans l'addon lui-même. Il marche comme avant : rien ne devrait changer à l'écran.
- **Tes réglages** de l'onglet Carte, rubrique « Au plus près » (détail de la minimap, son mélange, le zoom d'où elle vient, sa profondeur, la minimap dans les capitales, « Adoucir, grain de papier », les grottes), sont repris une fois. Les anciens restent en place.
- **Tout le moteur de la carte** est désormais le code de My Map Is Rich. Il reste d'OpenMap ses sauvegardes, la veille et `/mmir carte`, qui partiront avec la 1.0.0.

## 0.14.0

**Le dessin de la carte passe dans le code de My Map Is Rich.**

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : l'addon a un fichier nouveau).

- **Le dessin de la carte** (les zones assemblées, la mer, les noms des continents et des mers, les villes, les zones inexplorées montrées, assombries ou cachées, les couleurs harmonisées) est maintenant dans l'addon lui-même. C'est le même dessin qu'avant, repris tel quel : rien ne devrait changer à l'écran.
- **Corrigé** : depuis la 0.13.0, l'addon pouvait rester en veille au chargement (« My Map Is Rich est désactivé »), parce qu'il cherchait encore une fonction des icônes partie avec elles.

## 0.13.0

**Les icônes de la carte, en code de My Map Is Rich.**

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : l'addon a un fichier nouveau).

- **Toutes les icônes de la carte** passent par notre propre moteur : les entrées de donjon, les quais, les maîtres de vol, les quêtes, les citadins, ton groupe, tes épingles, tes dessins, le point de destination et ta flèche. À l'écran, rien ne devrait changer : elles gardent leur taille quand on zoome, seules celles près de la vue sont dessinées, et chaque calque se montre à son zoom.
- **Les quais** (bateaux, tours des zeppelins, dirigeables) : leur info-bulle dit où va la traversée, dans la langue du jeu ; un clic glisse jusqu'à l'autre bout.
- « Seulement les lieux trouvés », la taille des icônes, le zoom d'où viennent celles des lieux et « Cacher les épingles du monde en instance » marchent comme avant.

## 0.12.0

**La vue de la carte, en code de My Map Is Rich.**

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : l'addon a des fichiers nouveaux).

- **La carte plein écran et la carte réduite** sont désormais notre propre vue. À l'écran, rien ne devrait changer :
  - à la souris : la molette, tirer, le clic gauche pour entrer dans une zone, le clic droit pour en sortir, le bouton du milieu pour te localiser ;
  - à la manette : le curseur jusqu'aux bords, le stick droit pour zoomer, A et X, le stick gauche enfoncé pour le point de destination ;
  - ta flèche, la zone d'une quête, les icônes de Questie et des autres addons (TomTom…) avec leurs info-bulles, les chemins des monstres de Questie.
- **Les réglages de l'aspect de la carte** (onglet Carte, rail des calques) sont repris : zones inexplorées (pour le compte ou ce personnage), assombrissement, couleurs, taille et zoom des icônes, zoom le plus profond, ta flèche, « seulement les lieux trouvés », « Cacher les épingles du monde en instance ».
- « Cacher les épingles du monde en instance » suit maintenant chaque entrée et sortie d'instance, carte fermée aussi.
- `/mmir carte status` dit où en est la vue (`/mmir carte padview` fait de même). `/mmir carte warm` est parti avec l'ancien code.

## 0.11.0

**La plume, en code de My Map Is Rich, et son plateau aux couleurs de l'addon.**

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : l'addon a un fichier nouveau).

- **Le plateau de la plume** (la roue, la fiche d'un point, le raccourci du jeu, `/mmir carte draw`), refait aux couleurs de l'addon :
  - les outils : stylo, ligne, flèche, cercle, marques de raid, gomme ;
  - six encres et trois épaisseurs ;
  - Défaire, Effacer (deux clics) et Terminé ;
  - en bas, le nombre de tes dessins.
- **À la souris, sur la carte plein écran** : on dessine en tirant (avant, il fallait cliquer, bouger, cliquer), tirer au clic droit déplace la carte, et la molette zoome. Ctrl+Z défait, Échap range la plume.
- **À la manette**, comme avant : A pose la plume puis la lève, X la range, View passe dans le plateau. Nouveau : A sur la marque de raid déjà choisie passe à la marque suivante (avant, il fallait un clic droit).
- **Sur une épingle** (« Dessiner » sur sa fiche), le plateau s'ouvre sous la fiche. Le dessin part avec l'épingle et se cache avec tes épingles.
- **Sur la carte d'un donjon**, la plume dessine sur l'étage, comme avant.
- Tous tes dessins sont repris, ceux des donjons aussi, avec le réglage « Tes dessins » du rail des calques.

## 0.10.0

**Les donjons, en code de My Map Is Rich, et leur carte aux couleurs de l'addon.**

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : l'addon a des fichiers nouveaux).

- **Les entrées de donjon et de raid** sur la carte : leur icône, leurs niveaux dessous, colorés pour ton niveau ; au survol, le nom de chaque donjon, ses niveaux, son nombre de boss, et ce que fera le clic. Plusieurs donjons à une même entrée (Hache-Tripes, le Monastère écarlate) : le clic ouvre le menu de la carte pour choisir.
- **La carte d'un donjon**, refaite :
  - en haut, **Retour** vers la zone de l'entrée, l'étage entre deux flèches (un clic sur son nom : la liste des étages), la croix ;
  - à gauche, la carte de l'étage, ses boss numérotés et tes dessins de la plume ; la molette zoome, tirer déplace, un clic droit revient au monde ;
  - à droite, le panneau du donjon : ses niveaux et les onglets **Étages** (chaque étage en vignette), **Boss**, **Quêtes** (avec Questie, celles que tu peux prendre, faites ou dans ton journal ; avec Dungeon Journal ou NeedRoll, un bouton pour les ouvrir) et **Butin** (NeedRoll) ;
  - sans carte de ce donjon dans le jeu, la page le dit, et le panneau reste.
- **À la manette**, comme avant : LB / RB pour les étages, LT / RT pour les onglets, View pour passer dans le panneau, le stick droit pour zoomer, X pour revenir au monde.
- **Dans un donjon**, la carte ouverte montre de nouveau la sienne (réglage « Carte du donjon à l'intérieur », onglet Carte de `/mmir`), sauf là où Dungeon Journal ou NeedRoll montrent la leur. Revenir au monde le montre autour de l'entrée.
- **Un donjon où tu es entré compte comme trouvé** (« Seulement les lieux trouvés ») : son entrée reste visible même si le sol autour n'est pas exploré. Ce personnage s'en souvient.
- Tes réglages des donjons, l'onglet choisi et les boss que tu avais placés à la main sont repris.
- Partis avec `Map/Dungeons.lua` : `/mmir carte entrance`, `/mmir carte dungeons` et `/mmir carte bosses`, des outils d'OpenMap qui ne marchaient plus sur la carte plein écran.

## 0.9.0

**Les quêtes, les citadins, le groupe et le point de destination, en code de My Map Is Rich.**

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : l'addon a des fichiers nouveaux).

- **Les quêtes sur la carte** (le calque Quêtes) : celles de ton journal, dans toutes les zones et à tous les zooms (le détail « toutes les zones » éteint : seulement la zone où est la carte du jeu). La quête suivie a son icône dorée et sa zone en ombre ; le survol d'une quête montre sa zone et ses objectifs ; un clic la suit et zoome dessus. Les « ! » des quêtes à commencer dans la zone sont là aussi. Les zones se lisent quelques-unes par image : la carte ne fige pas à l'ouverture.
- **Les citadins et les monstres rares** (le calque Citadins, avec Questie) : vendeurs, réparation, aubergistes, écuries, banquiers, boîtes aux lettres, maîtres de classe et de métier, esprits soigneurs, monstres rares ; chaque sorte se construit la première fois qu'on l'allume.
- **Ton groupe et ton raid** : un point à la couleur de la classe de chacun, cerclé d'or ; pâle, sous le milieu de sa zone, quand le jeu tait sa place. Les points se déplacent au lieu d'être redessinés : leur info-bulle ne clignote plus.
- **Le point de destination** (celui du jeu, sinon le nôtre, et celui de TomTom) : son icône sur toute la carte, sauf s'il est sur une de tes épingles ; un clic l'efface, Maj+clic met son lien dans la discussion. Celui de chaque personnage est repris.
- **Me localiser** (le bouton de l'habillage, la croix, les lieux, le raccourci du jeu) et **le mode « poser une épingle »** (la roue, puis A sur la carte).
- **Le nom du lieu**, en haut à gauche de la carte : avec les niveaux de la zone, colorés pour ton niveau, et la pêche pour qui la connaît.
- **La réouverture de la carte** se simplifie : avec « Centrer sur moi à l'ouverture de la carte » (onglet Réglages), elle rouvre sur toi, à la taille de ta zone ; sans, là où tu l'avais laissée. Les autres choix d'OpenMap (garder le zoom, toute ta zone, garder la vue si tu y es encore) ne sont plus là.
- Tes réglages de ces calques sont repris.
- Partis avec `Map/Nav.lua` : sa recherche (celle des lieux, LB ou Aller à…, la remplace depuis la 0.6.0) et le repère qui marquait un lieu trouvé.

## 0.8.0

**Les maîtres de vol, les bateaux et les zeppelins, en code de My Map Is Rich.**

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : l'addon a des fichiers nouveaux).

- **Les maîtres de vol** de ta faction (et ceux de ta classe, comme Havre-du-Nord pour les druides) : en couleur ceux que tu as appris, en gris les autres, que le bouton « découverts seulement » du rail cache. Un maître de vol est appris quand tu l'as vu connu chez un maître de vol : la liste est gardée par personnage.
- **Le trajet en vol** : sur la fiche d'un maître de vol, son action (« Les vols depuis ce maître de vol ») le choisit, cerclé d'or ; la même action sur un autre dessine le trajet le long des vrais chemins des vols, avec ses escales et son temps. Le temps est celui de tes propres vols directs quand tu les as faits, sinon une estimation (« environ »). Un trajet qui passe par des maîtres de vol que tu n'as pas appris est pâle et le dit.
- **Les routes des bateaux et des zeppelins** (le détail « Routes » du calque Bateaux et zeppelins) : des points réguliers le long du vrai trajet, plus serrés quand on zoome ; bleu pour l'Alliance, rouge pour la Horde et les ports gobelins. Une route s'éclaire et dit d'où à où elle va quand le curseur en approche : désormais **aussi à la souris** sur la carte plein écran (avant, seulement au curseur de la manette).
- **Tout est repris** : les maîtres de vol appris de chaque personnage (à sa prochaine connexion) et les temps de vol mesurés. Les itinéraires (R3) s'en servent comme avant.
- `/mmir carte forgetflights` (oublier les vols appris de ce personnage, si l'un est compté à tort) remarche sur la carte plein écran.
- Corrigé : sur la fiche d'un quai de bateau ou de zeppelin, l'action du quai (l'autre bout de la traversée) avait disparu depuis la 0.5.0.

## 0.7.0

**Tes épingles, refaites aux couleurs de l'addon, et des coordonnées qui sont les nôtres.**

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : l'addon a des fichiers nouveaux).

- **La fiche d'une épingle** s'ouvre quand tu en poses une (Ctrl+clic sur la carte, Poser une épingle dans la roue ou sur la fiche d'un point) ou quand tu cliques dessus :
  - sa note (à la manette, A sur le champ ouvre le clavier virtuel) et sa couleur (or, rouge, vert, bleu, violet), vues tout de suite sur la carte ;
  - Suivre ou Ne plus suivre : le point de destination du jeu et sa flèche (et celui de TomTom) ;
  - Dessiner sur la carte : la plume, attachée à l'épingle (retirer l'épingle retire son dessin) ; la fiche dit combien de traits elle porte ;
  - la partager à ton groupe, ta guilde ou ta cible, ou en code ; la retirer ; Fini (aussi Entrée, la croix ou B) garde la note.
- **La liste des épingles** (les épingles de la roue, `/mmir carte pins`) : chaque épingle avec sa couleur, sa zone, sa note, et si elle est suivie ou porte un dessin. Un clic fait glisser la carte jusqu'à elle, un clic droit (X à la manette) ouvre sa fiche, Maj+clic la met dans la discussion, Alt+clic la retire. En bas : Importer un code, Tout partager (en code, au groupe, à la guilde), Tout retirer (après confirmation). Plus de 12 épingles : la molette, ou LB / RB à la manette, tournent les pages.
- **Les épingles qu'on te partage** arrivent dans une petite fenêtre : Les ajouter ou Ignorer (celles du groupe sans demander, si tu l'as réglé dans l'onglet Carte).
- **Tout ce que tu avais est repris** : tes épingles, leurs notes, couleurs et dessins, et leurs réglages. Le partage reste lisible par OpenMap, dans les deux sens, comme les codes d'épingles.
- Les fenêtres des épingles ont l'allure de l'addon (fini les boutons et le cadre d'OpenMap) et se jouent à la manette comme les autres : la croix, A, X, B.
- **Sous le capot** : les coordonnées de la carte (où est une zone, quelle carte est sous un point, les mètres du jeu) sont celles de My Map Is Rich. `/mmir sonde carte` les compare à celles d'OpenMap, encore là pour dessiner la carte : elles doivent être identiques.

## 0.6.0

**Les réglages de la carte dans la fenêtre de l'addon, et la fin du menu d'OpenMap.**

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : l'addon a des fichiers nouveaux).

- **Un nouvel onglet Carte** dans la fenêtre `/mmir`, entre Réglages et Trajets. On y arrive aussi par l'engrenage de la carte (sur le rail des calques et en haut à droite), la roue (View), le menu d'Alt+clic, Y dans une fenêtre et `/mmir carte`. Trois panneaux, aux couleurs de l'addon :
  - **L'aspect** : les zones inexplorées (montrées, assombries ou cachées, aussi pour ce personnage seulement), l'assombrissement, l'harmonie des couleurs, moins de couleur ; le zoom le plus profond, la taille des icônes, le zoom dès lequel elles s'affichent, ta flèche ; un bouton remet les curseurs à leur valeur d'origine ;
  - **Au plus près** : le détail de la minimap du jeu (sa force, dès quel zoom, au plus fort, dans les capitales), l'adoucissement et le grain de papier, les grottes et les entrées de donjon ;
  - **Les épingles et les donjons** : les épingles des autres (et celles du groupe sans demander), envoyer les tiennes au groupe, suivre les nouvelles ; la carte du donjon à l'intérieur, les donjons d'après la minimap, les entrées vers Dungeon Journal, d'où viennent les quêtes des donjons.

  Chaque réglage a son info-bulle et agit tout de suite. Ouverte depuis la carte, la fenêtre passe par-dessus, et la manette la mène comme les autres fenêtres de l'addon : la croix va d'un réglage à l'autre, A coche ou change un choix, gauche et droite font glisser un curseur, LB et RB changent d'onglet, B ferme. Ce que la carte montre reste sur le rail des calques.
- **Le menu de la carte d'OpenMap et sa fenêtre de réglages ne sont plus là**, ni les bibliothèques Ace3 qui la dessinaient. Ses réglages qui ne servaient qu'à la carte classique sont partis avec elle (le passage d'une zone à l'autre au repos, la surbrillance, la cadence d'images, le fondu en marchant…). Le calque Groupe s'appelle désormais « Groupe et raid ».
- **Les raccourcis du jeu** (Raccourcis > My Map Is Rich) marchent sur la carte plein écran : me localiser, poser une épingle, les épingles, la plume et (nouveau) les réglages de la carte. La carte s'ouvre d'abord si elle est fermée (pas en combat). Le raccourci du journal de quêtes est retiré : la liste des quêtes est toujours à droite de la carte.
- **Les crédits** : un bouton Crédits dans l'onglet Aide (qui a fait la carte, ses données, ses images).
- **Le menu des addons de la minimap** et **Titan Panel** (ou un autre afficheur LibDataBroker) ouvrent la fenêtre de l'addon ; clic droit, la manette sur la carte en marche ou à l'arrêt, comme le bouton de la minimap. L'ancien bouton de minimap d'OpenMap est retiré : celui de l'addon reste.
- L'aide (onglet Aide, `/mmir aide`) et les info-bulles de la roue sont maintenant traduites dans toutes les langues.

## 0.5.0

**Le début de la fin d'OpenMap : une carte plus légère, et notre propre accès à la carte.**

Après la mise à jour, **relance le jeu** (un `/reload` ne suffit pas : l'addon a des fichiers nouveaux).

- **Plus de 300 Mo de moins.** Ce qui venait d'OpenMap sans servir à la carte plein écran est parti :
  - **la carte classique** (la carte d'OpenMap dessinée dans la fenêtre de carte du jeu) et son réglage « Carte classique » dans `/mmir`, avec ce qui n'existait que pour elle : la carte marine, la luminosité, le redimensionnement de la fenêtre du jeu, les réglages de compatibilité avec les autres cartes ;
  - **les amis et la guilde sur la carte**, et le partage de sa position (le calque Groupe garde ton groupe et ton raid) ;
  - les fenêtres **Nouveautés** et **Signaler un problème** d'OpenMap (les nouveautés sont celles de `/mmir news`), son écran d'accueil, ses outils de mesure ;
  - **les dessins de Santiago Reyes**, faits pour OpenMap : les terres peintes entre les zones (du papier de carte vierge à la place), la carte marine et les cartes dessinées des donjons propres à Forever (une page vide quand le jeu n'a pas de carte du donjon) ;
  - le cache d'images des zones : elles sont dessinées en direct, comme le faisaient déjà les clients français, allemand, espagnol, italien, coréen et chinois ;
  - l'icône d'OpenMap : celle de My Map Is Rich la remplace dans le menu de la carte et le bouton de la minimap.
- `/mmir carte` perd les commandes parties avec ces fonctions (`news`, `notes`, `debug`, `bench`, `welcome`, `reset`…).
- **Le menu d'une quête** : Y, ou un clic droit, sur une quête de la liste ouvre son menu, sans passer par la fiche : voir la quête, itinéraire, file, suivre, partager, lien dans la discussion, abandonner (après confirmation).
- **La marche** :
  - le réglage « Suivre les routes » devient **« Chemin à pied »**, dans l'onglet Trajets : routes au maximum, routes si possible, à travers champs ;
  - moins de détours et de zigzags : un chemin ne fait plus de crochet vers un petit bout de route ;
  - l'eau et les villes de l'autre faction sont évitées (sauf au départ et à l'arrivée) ;
  - le temps d'un trajet suit ta vitesse du moment (à pied, en monture, en forme de voyage).
- Sous le capot : tout ce que l'addon demande à la carte passe désormais par un seul fichier (`Plus/Map/Api.lua`). Les prochaines versions y remplaceront, morceau par morceau, le code d'OpenMap par le nôtre (épingles, vols, quêtes, donjons, plume, puis le dessin de la carte), avec des fenêtres à la charte de l'addon.

## 0.4.0

**Tes quêtes sur la carte, plein écran ou réduite.**

- **Toujours affichées** avec la carte, à droite : rien ne les cache, la carte qui se ferme seulement. Il n'y a plus de bouton Quêtes, et L ne fait qu'ouvrir la carte.
  - À la manette, **RT** entre dans la liste (Start reste au menu en cercle). Dans la liste, le curseur de la carte s'efface : **la croix** va de quête en quête, et la carte glisse vers chacune. LT y change le tri ; **B**, RT ou la croix gauche reviennent à la carte, et la croix gauche du jeu (« Carte ») lui redonne le curseur, comme dans le jeu. Sur la carte plein écran, à l'ouverture, la manette est déjà dans la liste si la carte n'a pas son curseur ; **A** sur une quête, au curseur, entre aussi dans la liste.
  - Sur la carte plein écran, **LT** saute d'icône en icône autour du curseur (c'était RT).
- **Le panneau, à droite**, sur toute la hauteur :
  - tes quêtes par zone ou les plus proches (LT à la manette), avec une recherche ;
  - chacune avec son niveau en couleur, sa progression et sa distance ;
  - **A, ou un clic, ouvre la fiche d'une quête** à la place de la liste, comme dans le journal du jeu : ses objectifs, son histoire, ses récompenses (les objets au choix ou donnés, avec leur info-bulle, l'argent, l'expérience) et le temps pour y aller depuis toi. **B** (ou Retour) revient à la liste ;
  - à la manette, dans la fiche : la croix haut / bas fait défiler, gauche / droite va de récompense en récompense, A suit la quête, Y l'itinéraire, X la file, LT la partage.
- **Choisir une quête** fait glisser la carte jusqu'à elle et montre sa zone. Itinéraire (Y) part tout de suite, depuis où tu es, sans aperçu à confirmer ; Ajouter à la file (X), Suivre, Partager au groupe. À la souris : Maj+clic sur une quête part aussi tout de suite, clic droit l'ajoute à la file.
- **Plein écran ou carte réduite.** Le nouveau bouton en haut à droite (à côté de la croix), ou **X** à la manette, réduit la carte : le jeu reste visible autour et ton personnage peut bouger, comme avec la carte en fenêtre du jeu. La carte réduite se joue comme le plein écran : le même rail des calques (s'il manque de hauteur, il garde les boutons qui tiennent ; le clic droit sur un calque, ou Y, ouvre le panneau de tous les calques), la même aide (raccourcie pour tenir dans la carte), « Aller à… » ouvert sur la carte ; seules tes quêtes passent dehors, collées à son bord droit. Le même geste la remet en plein écran (la croix bas du jeu, qui agrandit sa propre carte, y met aussi celle de l'addon). Le choix est retenu pour la fois suivante. Pas en combat. (X ferme toujours d'abord une fenêtre de la carte ouverte, comme la carte d'un donjon ou la plume ; le stick droit zoome.)
- **Le panneau de trajet** ne s'affiche plus sur la carte plein écran (le tracé et la fiche y disent déjà le trajet). Avec la carte réduite, où l'on marche carte ouverte, il reste à sa place, avec sa flèche GPS, et se déplace toujours à la souris. En jeu, **il se replie** : la flèche de son coin ne laisse que l'en-tête et le temps qu'il reste. À la manette : le bouton « Replier / déplier le panneau » de l'onglet Trajets (`/mmir`), ou `/mmir panneau replier`. **La flèche GPS** sous le panneau est redessinée : une flèche nette, dorée (verte dans la bonne direction), dans un disque sombre marqué d'un cran doré pour « devant toi ».
- **Le rail des calques passe à gauche**, sous la zone. Son bouton « ··· » laisse la place à deux boutons : **les maîtres de vol découverts seulement** (gryphon ou wyverne), et **les réglages de la carte** (engrenage). La fiche d'un point et l'aperçu d'un itinéraire se posent à sa droite.
- **Sur la carte plein écran, ton personnage ne bouge plus.** Les touches de déplacement font glisser la carte ; le saut, la course automatique et s'asseoir ne font rien. En combat, tout redevient normal. À la manette, le stick droit n'y tourne plus la caméra, et **le stick gauche ne fait plus marcher ton personnage** : tant que la carte n'a pas son curseur, la manette est dans tes quêtes et le stick y va de quête en quête, comme la croix (dans la fiche d'une quête, il la fait défiler). Sorti de la liste, le stick ou RT y ramène, et la croix gauche du jeu donne le curseur à la carte.

## 0.3.0

Deuxième étape de la nouvelle interface : **la fiche d'un point, l'aperçu d'un itinéraire et le menu des actions**, sur la carte plein écran.

- **La fiche d'un point** : A, ou un clic, sur une icône de la carte (donjon, maître de vol, quai, épingle, quête, PNJ de ville…) ouvre sa fiche sous le nom de la zone, et le point est cerclé d'or. La fiche dit :
  - ce qu'est le point (le titre et les lignes de son info-bulle) ;
  - sa zone et ses coordonnées ;
  - le temps pour y aller depuis toi, et par où (à pied, vol, bateau…).

  Elle propose : Itinéraire (Y), Ajouter à la file (X), l'action de l'icône (la carte du donjon, les vols du maître de vol, modifier l'épingle), Poser une épingle ici, Envoyer au groupe. B ou la croix la ferment.
- **L'aperçu de l'itinéraire** : Itinéraire (Y) sur la fiche montre tout le trajet avant de partir : le temps, l'heure d'arrivée, une barre par étape, la liste des étapes. Partir (A), Ajouter à la file (X), Annuler (B, retour à la fiche). R3 et Maj+clic partent toujours tout de suite, sans aperçu.
- **À la souris**, Alt+clic sur la carte ouvre le menu des actions là où tu as cliqué : itinéraire, file, envoyer au groupe, épingle, liste des épingles, plume, réglages de la carte. Sur une icône, Maj+clic part tout de suite et Ctrl+clic pose une épingle. À la manette, la roue (View) reste la même.
- Avant, une icône faisait son action dès le premier clic ; elle la fait maintenant depuis sa fiche.

## 0.2.0

**La carte s'ouvre en plein écran**, à la souris comme à la manette. C'est la première étape de la nouvelle interface des maquettes.

- **L'habillage de la carte** :
  - en haut à gauche, la zone sous le curseur et son continent ;
  - en haut au milieu, **Aller à…** (LB à la manette, Ctrl+F au clavier), qui ouvre pour l'instant la recherche du navigateur de lieux ;
  - en haut à droite, Me localiser, Me suivre, le menu de la carte et Fermer ;
  - en bas à droite, tes coordonnées et celles du curseur ;
  - au bord, « Toi » quand ta flèche sort de la vue (un clic recentre).
- **Le rail des calques**, à droite : donjons, maîtres de vol, bateaux et zeppelins, quêtes, citadins, groupe, épingles, dessins. Un clic affiche ou cache un calque, un clic droit montre ses détails. Le dernier bouton, ou Y à la manette, ouvre le panneau des calques avec tous les détails.
- **À la souris** : Maj+clic trace un itinéraire, Ctrl+clic pose une épingle, Alt+clic ouvre les actions, le clic du milieu te retrouve. La barre d'aide, en bas, montre les clics et les touches ; à la manette, elle montre les boutons.
- **À la manette**, le curseur parcourt tout l'écran. A presse les boutons de l'habillage et du rail.
- **L'ancienne carte reste là** : onglet Réglages de `/mmir`, « Carte classique », puis `/reload`. Il lui reste ce que la carte plein écran n'a pas encore : la carte marine, le zoom dans les grottes, la luminosité, le redimensionnement de la fenêtre, et les icônes des addons qui ne passent pas par HereBeDragons.
- Les trajets à pied **ne font plus de détour** pour rejoindre une route : ils vont au plus court en contournant les obstacles. Le réglage « Suivre les routes » ne fait plus que départager deux chemins presque aussi longs.
- Toutes les langues ont maintenant les infos-bulles des réglages et la fenêtre Nouveautés.

## 0.1.0

Première version : **la carte d'OpenMap et tout OpenMap On Gamepad dans un seul addon**.

- **La carte** : celle d'OpenMap 0.8.11, toutes les zones assemblées en une carte du monde d'un seul tenant, avec ses icônes (donjons, maîtres de vol, bateaux et zeppelins, PNJ de ville), les épingles, la plume, les cartes de donjon, les amis et la guilde, les coordonnées et les niveaux des zones. Son code est sous licence MIT (OpenMap contributors) ; il est renommé pour vivre à côté d'OpenMap sans conflit (globaux, sauvegardes, fenêtres, raccourcis clavier).
- **À la manette** (repris d'OpenMap On Gamepad 0.6.0) : R3 l'itinéraire le plus rapide, RB me suivre, LB les lieux (parcourir, rechercher au clavier, récents, la file), View la roue autour du curseur, LT / RT d'icône en icône, la croix dans les fenêtres, le clavier virtuel, les cartes de donjon.
- **Les itinéraires** : à pied par les routes en contournant les obstacles, par les vols appris, les bateaux, les zeppelins, le portail de Darnassus et le tram ; le panneau de trajet, la barre de vol, la flèche GPS, les vibrations ; les trajets en plusieurs étapes ; le retour au corps ; les destinations partagées avec le groupe et le ralliement.
- **Une fenêtre** : `/mmir` (Réglages, Trajets, Aide, Découvrir), avec un bouton « Réglages de la carte » ; `/mmir carte <…>` reprend les commandes de la carte. Un seul bouton à la minimap.
- **Avec OpenMap ou OpenMap On Gamepad activé aussi**, My Map Is Rich reste en veille et le dit : il les remplace tous les deux. Les messages entre joueurs gardent leurs préfixes, si bien que les positions d'amis, les épingles et les destinations passent entre les trois addons.
- Licence **GPL-3.0-or-later** (les données de marche viennent de Shortest Path Forever, de cjber).
