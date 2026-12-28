-- Cœur de My Map Is Rich : données sauvegardées, accès à la carte, passage
-- en vue manette, petits outils partagés (messages, événements internes),
-- la veille, commande /mmir.
--
-- Tout le code de l'addon vit dans root.Plus (Plus/Init.lua) ; il atteint la
-- carte par ns.Map (Map/Api.lua). Il ne s'en sert que si son dessin est là :
-- sinon il reste en veille (ns.Ready() faux) et le dit avec /mmir etat.
-- Rien n'est écrit dans les cadres de Blizzard (la carte du monde reste
-- celle du jeu, sécurisée : l'interface manette de Forever n'est jamais
-- bloquée par notre faute).
local ADDON, root = ...
local ns = root.Plus
local L = ns.L

ns.VERSION = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)(ADDON, "Version") or "?"

local PREFIX = "|cffe6b85cMy Map Is Rich|r : "

function ns.Print(msg, ...)
    if select("#", ...) > 0 then msg = msg:format(...) end
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. tostring(msg))
end

---------------------------------------------------------------------------
-- La veille : My Map Is Rich vient d'OpenMap et d'OpenMap On Gamepad. L'un
-- d'eux chargé aussi, il n'accroche rien (la carte leur reste) et le dit.
-- Rend le nom de celui qui est là, sinon false. (Tous les addons ne sont
-- chargés qu'à la connexion : avant, la réponse n'est pas retenue.)
---------------------------------------------------------------------------
local RIVALS = { "OpenMap", "OpenMapOnGamepad" }
local dormant
function ns.Conflict()
    if dormant ~= nil then return dormant end
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    local found = false
    if loaded then
        for _, name in ipairs(RIVALS) do
            local ok, on = pcall(loaded, name)
            if ok and on then found = name break end
        end
    end
    if not IsLoggedIn or IsLoggedIn() then dormant = found end
    return found
end

---------------------------------------------------------------------------
-- Réglages par défaut (MyMapIsRichPlusDB.options)
---------------------------------------------------------------------------
local DEFAULTS = {
    enabled = true,        -- l'addon prend la manette carte ouverte
    mapSmall = false,      -- la carte de l'addon réduite, en fenêtre (sinon en plein écran ; X à la manette, le bouton Taille)
    layerMemory = {},      -- les clés d'un calque à plusieurs clés, allumées quand on l'a éteint (UI/Layers.lua)
    magnet = true,         -- le curseur au repos près d'une icône : la vue s'y recale
    hints = true,          -- la barre d'aide en bas de la carte
    centerOnOpen = true,   -- la carte ouverte : recentrée sur le personnage
    whatsNew = true,       -- les nouveautés, une fois, après une mise à jour (UI/WhatsNew.lua)
    mapCamera = true,      -- carte réduite, curseur hors de la carte : le stick droit tourne la caméra (Pad/Camera.lua)
    mapCameraInvert = false, -- ... l'axe vertical inversé
    glyphs = "auto",       -- icônes des boutons : auto, xbox, ps
    distances = "yards",   -- les distances écrites : yards (l'unité du jeu) ou meters (UI/RouteHud.lua : H.Yards)
    levelBelow = 6,        -- la fourchette du guide, le niveau des quêtes (3.2.1 ; celui des monstres
    levelAbove = 3,        -- avant) : tant de niveaux sous le tien, et au-dessus (l'écran Niveau,
                           -- MyMapIsRich_Guide : Plan.Fit ; 2.7.2 : levelAbove peut être négatif,
                           -- le haut sous ton niveau)
    levelAll = false,      -- (demandé par un joueur, #6) tous les niveaux : le bas de la fourchette au
                           -- niveau 1, et toutes les zones, celles de départ aussi (pour finir les
                           -- zones ; l'écran Niveau, Plan.All)
    guidePace = "balanced", -- le rythme du guide : fast (le plus rapide), balanced (équilibré), all (toutes les quêtes)
    guideDungeons = true,  -- ... un donjon de ton niveau parmi ses propositions
    guideReminders = true, -- ... les rappels (les vols pas encore appris près de toi)
    questElites = true,    -- (2.6.3) la montée de niveau propose les quêtes élites (décoché : ni le Guide
                           -- ni les « ! » de la carte ; Quests/Offers.lua : Offers.EliteOut)
    questsGuide = false,   -- (avant la 1.10.0 : le Guide à la place des quêtes ; lu une fois, pour l'objectif
                           -- de chaque personnage : Goals/Goals.lua)
    questsSort = "zone",   -- le tri de la liste des quêtes de la carte : near, watched, zone, all (UI/QuestPanel.lua)
    goalStart = "last",   -- au démarrage : last (reprendre le dernier objectif) ou none (aucun ; 1.16.0, rubrique Objectifs)
    theme = "brown",       -- un des sept thèmes de Rich UI (UI/Widgets.lua : UI.THEMES)
    richFont = true,       -- la police de Rich UI, Marcellus (sinon celle du jeu ; UI.Font)
    textScale = 1,         -- la taille du texte, de 0.8 à 1.5 (2.3.6 ; UI.TextScale, UI.LineH)
    travel = true,        -- R3 sur la carte : un itinéraire jusqu'au curseur
    travelPath = "balanced",  -- le style de marche (Travel/Nav.lua : Nav.STYLES) : fastest (le plus rapide),
                              -- balanced (équilibré, recommandé), roads (les routes)
    travelAlerts = true,   -- les alertes des bateaux et des zeppelins (Travel/Transit.lua)
    travelButton = true,   -- le bouton de voyage : la téléportation ou le vol de l'étape (UI/TravelButton.lua)
    travelMinimap = true,  -- l'itinéraire aussi sur la minimap
    travelArrow = true,    -- la Boussole (UI/Compass.lua, 1.11.0)
    -- compassPos (3.4.2) : sa place, seule, glissée à la souris ; absente = en haut au centre
    travelRumble = true,   -- la manette vibre à chaque étape (Pad/Rumble.lua)
    travelSound = true,    -- un son à chaque étape et à l'arrivée
    travelCorpse = true,   -- en fantôme : l'itinéraire jusqu'au corps
    travelShare = true,    -- jouer en groupe : les destinations envoyées et reçues (Travel/Share.lua ; L'essentiel, 2.4.0)
    tracker = true,        -- le suivi des quêtes à droite de l'écran, à la place de celui du jeu (UI/Tracker.lua)
    trackerFilter = "watched", -- ... son tri, en quêtes libres : near (les 7 plus proches), watched (suivies),
                           -- zone (par zone), all (tout) ; 1.12.0, maquette « Suivi »
    trackerParty = true,   -- ... l'avancée du groupe sous les quêtes communes (Quests/Party.lua)
    trackerItems = true,   -- ... les objets de quête en face de leur quête (UI/TrackerItems.lua)
    trackerCombat = false, -- ... caché en combat (tenu par trackerCombatMode ; lu par UI/TrackerItems.lua)
    trackerCombatMode = "show", -- ... en combat : show (il reste ; le défaut depuis la 2.7.2, demandé
                           -- par le joueur), fold (replié, 1.11.1 ; pas s'il montre des objets
                           -- de quête), hide (caché)
    trackerNextOpen = false, -- ... en montée guidée : « La suite » dépliée (1.12.0)
    trackerFolded = false, -- ... replié : l'en-tête seul
    trackerWidth = 276,    -- ... sa largeur, de 200 à 700 (2.7.1 : la poignée du bord gauche, Réglages › Suivi des quêtes)
    -- trackerHeight (3.3.4) : sa hauteur au plus, tirée par le bord bas ; absente = 60 % de l'écran
}

-- (2.4.0 : les réglages qui ne se règlent plus ; leur valeur est dans le code)
local REMOVED_OPTIONS = { "magnetRadius", "keyboard", "travelSpeed", "travelTerrain", "travelShareChat",
    "trackerAlpha", "trackerScale", "trackerItemsSide", "trackerLock",
    "guideTarget",    -- (2.6.1 : plus de « Jusqu'au niveau », la route du Guide va jusqu'au 60)
    "questButtonsPos" }   -- (3.4.1 : les boutons de la quête à l'écran sont retirés)

-- Une table de la sauvegarde : elle-même, ou une neuve si elle manque ou si
-- elle est abîmée (un nombre, un texte à sa place)
function ns.Table(t)
    if type(t) == "table" then return t end
    return {}
end

local function Fill(into, from)
    for k, v in pairs(from) do
        -- (une table attendue, autre chose dans la sauvegarde : une sauvegarde
        -- abîmée ; refaite, sinon l'addon reste inerte sur une erreur)
        if type(v) == "table" and into[k] ~= nil and type(into[k]) ~= "table" then into[k] = nil end
        if into[k] == nil then
            if type(v) == "table" then
                into[k] = {}
                Fill(into[k], v)
            else
                into[k] = v
            end
        end
    end
end

function ns.ResetOptions()
    wipe(ns.db.options)
    Fill(ns.db.options, DEFAULTS)
end

-- La valeur d'origine d'un réglage (3.4.0 : le point « modifié » et « Réglages
-- d'origine de… » des écrans de Réglages ; nil si l'origine est l'absence)
function ns.OptionDefault(key)
    return DEFAULTS[key]
end

---------------------------------------------------------------------------
-- Petits événements internes : ns.On(nom, fn), ns.Fire(nom, ...)
-- (READY : la carte trouvée et lancée ; MAP_SHOW / MAP_HIDE ; OPTIONS ;
-- THEME ; CONTEXT : le contexte de la manette a changé ; TRAVEL : un
-- itinéraire lancé, avancé ou fini, la file changée ; TRAVEL_ARRIVED (goal) :
-- arrivé à une destination ; TRAVEL_END (goal) : un trajet arrêté ou
-- remplacé par un autre)
---------------------------------------------------------------------------
local listeners = {}
local Clock = debugprofilestop   -- (ms ; peut manquer : rien n'est alors mesuré)

-- Le temps pris par chaque événement : le dernier, le pire, combien de fois,
-- et en combien d'images (ns.FireSpread) ; /mmir carte status les montre
ns.fireTimes = {}
local function Took(name, ms, frames)
    local t = ns.fireTimes[name] or { worst = 0, n = 0, total = 0 }
    t.last, t.worst, t.n, t.frames = ms, math.max(t.worst, ms), t.n + 1, frames
    t.total = (t.total or 0) + ms
    ns.fireTimes[name] = t
end

---------------------------------------------------------------------------
-- Qui prend combien (1.5.1) : chaque morceau de travail chronométré range sa
-- durée ici (la dernière, la pire, combien de fois), et dans le relevé de
-- l'ouverture de la carte en cours. /mmir carte temps montre la dernière
-- ouverture et la pire depuis la connexion (Map/View.lua : V.Times).
--   ns.Span(nom, ms[, top])  une durée ; top : pas à l'intérieur d'une autre
--                            (elle compte dans le temps de l'addon)
--   ns.Timed(nom, fn, ...)   appelle fn et range sa durée ; rien de mesuré
--                            dans un long travail (ns.Job), qui s'arrête en route
--   ns.Timing(nom, fn)       la même fonction, chronométrée à chaque appel
--                            (un rappel de C_Timer, sans nom sinon)
--   ns.OpenTag(clé, valeur)  une marque sur le relevé en cours
--   ns.OpenBegin(t) / ns.OpenHooked() / ns.OpenFrame(ms) / ns.OpenEnd()   le
--                            relevé d'une ouverture : son image la plus longue,
--                            le temps de l'addon, ses durées ; (2.7.1) ses
--                            premières images une par une, et l'image de
--                            l'ouverture coupée en trois (le jeu avant nous,
--                            nos crochets, l'affichage après nous)
---------------------------------------------------------------------------
ns.spans = {}
ns.openTimes = { n = 0 }        -- last, worst, first : les relevés gardés
local opening                   -- le relevé en cours
local depth = 0                 -- les durées en cours, l'une dans l'autre
local OPEN_FRAMES = 24          -- les premières images d'une ouverture gardées une par une
local OPEN_LONG = 30            -- ms : passé les premières, une image aussi longue est gardée aussi
local OPEN_LOG = 8              -- les premières ouvertures de la session gardées entières
local OPEN_LINE = 500           -- les lignes du fil des deux premières images

function ns.Span(name, ms, top)
    local s = ns.spans[name]
    if not s then
        s = { worst = 0, n = 0 }
        ns.spans[name] = s
    end
    s.last, s.n, s.total = ms, s.n + 1, (s.total or 0) + ms
    if top then s.top = (s.top or 0) + ms end      -- (pas à l'intérieur d'une autre : /mmir sonde processeur)
    if ms > s.worst then s.worst = ms end
    if opening then
        opening.spans[name] = (opening.spans[name] or 0) + ms
        if top then
            opening.ours = opening.ours + ms
            opening.cur = opening.cur + ms          -- (notre part depuis l'image d'avant : ns.OpenFrame)
        end
        -- (le fil de ses deux premières images : « ms depuis le premier crochet, nom, durée », dans l'ordre :
        -- un trou entre deux lignes, c'est du temps que personne ne chronomètre ; une durée prise dans une
        -- autre s'écrit avant elle, précédée d'un « > » par niveau)
        local line = opening.line
        if line and opening.at <= 2 and #line < OPEN_LINE and opening.tIn then
            line[#line + 1] = ("%.0f %s%s %.1f"):format(Clock() - opening.tIn, top and "" or (">"):rep(math.max(1, depth)), name, ms)
        end
    end
end

-- (le chiffre du jeu, s'il le donne, C_AddOnProfiler : le temps d'un addon, ou de tous si addon est nil)
local function ProfGet(addon, metric)
    local P = C_AddOnProfiler
    if not (P and metric) then return end
    local ok, v
    if addon then
        ok, v = pcall(P.GetAddOnMetric, addon, metric)
    elseif P.GetOverallMetric then
        ok, v = pcall(P.GetOverallMetric, metric)
    end
    return ok and type(v) == "number" and v or nil
end

-- (chaque addon chargé : { son image la plus longue, ses images de plus de 500 ms, de plus de 100 ms })
local function ProfSnap()
    local E = Enum and Enum.AddOnProfilerMetric
    local count = C_AddOns and C_AddOns.GetNumAddOns or GetNumAddOns
    local info = C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not (C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric and E and E.PeakTime and count and info) then return end
    local snap = {}
    local ok = pcall(function()
        for i = 1, count() do
            local name = info(i)
            if type(name) == "string" and (not loaded or loaded(i)) then
                snap[name] = { ProfGet(name, E.PeakTime) or 0, ProfGet(name, E.CountTimeOver500Ms) or 0,
                    ProfGet(name, E.CountTimeOver100Ms) or 0 }
            end
        end
    end)
    return ok and snap or nil
end

local function TimedDone(name, t0, ok, ...)
    depth = math.max(0, depth - 1)
    ns.Span(name, Clock() - t0, depth == 0)
    if not ok then error((...), 0) end
    return ...
end

function ns.Timed(name, fn, ...)
    if not Clock or coroutine.running() then return fn(...) end
    depth = depth + 1
    return TimedDone(name, Clock(), pcall(fn, ...))
end

function ns.Timing(name, fn)
    return function(...) return ns.Timed(name, fn, ...) end
end

-- (2.7.1) Le relevé fini est gardé aussi dans les sauvegardes (openTimes : la
-- dernière ouverture, la pire, la première depuis la connexion) : un /reload
-- suffit pour le lire hors du jeu
function ns.OpenEnd()
    local o = opening
    if not o then return end
    opening = nil
    o.cur, o.tIn, o.tOut, o.stamp, o.cnt = nil, nil, nil, nil, nil
    -- (les addons dont une image a été plus longue pendant cette ouverture : le nôtre, ou un autre)
    if o.prof then
        local before, after, parts = o.prof, ProfSnap(), {}
        o.prof = nil
        for name, a in pairs(after or {}) do
            local b = before[name] or { 0, 0, 0 }
            if a[1] > b[1] + 0.5 or a[2] > b[2] or a[3] > b[3] then
                parts[#parts + 1] = ("%s pic %.0f>%.0f, %d>500, %d>100"):format(name, b[1], a[1], a[2] - b[2], a[3] - b[3])
            end
        end
        table.sort(parts)
        o.cpu = table.concat(parts, " ; ")
    end
    local kept = ns.openTimes
    kept.last = o
    -- (la carte du jeu seule, /mmir carte temps nu : ni la première ni la pire des nôtres)
    if not o.bare then
        kept.first = kept.first or o
        if not kept.worst or o.frame > kept.worst.frame then kept.worst = o end
    end
    -- (les premières ouvertures de la session, dans l'ordre : la carte du jeu seule à côté des nôtres)
    kept.log = kept.log or {}
    if #kept.log < OPEN_LOG then kept.log[#kept.log + 1] = o end
    if ns.db then
        local saved = type(ns.db.openTimes) == "table" and ns.db.openTimes or {}
        saved.last, saved.worst, saved.first, saved.log = o, kept.worst, kept.first, kept.log
        ns.db.openTimes = saved
    end
end

-- (une marque sur le relevé en cours : bare, la carte du jeu seule)
function ns.OpenTag(key, value)
    if opening then opening[key] = value end
end

-- (une note datée sur le relevé en cours : « ms depuis le premier crochet, texte » ; le texte, un format et ses valeurs)
function ns.OpenNote(fmt, ...)
    local o = opening
    if not (o and o.tIn and Clock) then return end
    o.notes = o.notes or {}
    if #o.notes < 40 then o.notes[#o.notes + 1] = ("%.0f "):format(Clock() - o.tIn) .. fmt:format(...) end
end

-- (des fichiers d'images posés par le dessin, Map/Art.lua : comptés dans l'image
-- en cours, le cinquième nombre de chaque image du relevé, et au total, files)
function ns.OpenCount(n)
    local o = opening
    if not o then return end
    o.cnt = (o.cnt or 0) + n
    o.files = (o.files or 0) + n
end

-- t : l'heure (Clock) à l'entrée de notre premier crochet de cette ouverture
function ns.OpenBegin(t)
    ns.OpenEnd()
    depth = 0
    ns.openTimes.n = ns.openTimes.n + 1
    local now = Clock and Clock() or 0
    opening = { n = ns.openTimes.n, frame = 0, ours = 0, spans = {}, frames = {}, at = 0, cur = 0,
        tIn = t or now, tOut = now, stamp = GetTime and GetTime() or nil, line = Clock and {} or nil }
    -- (les trois premières de la session : ce que le jeu dit du temps de chaque addon, avant et après)
    if opening.n <= 3 then opening.prof = ProfSnap() end
end

-- Nos crochets de l'ouverture sont passés (le dernier appel compte : la vue,
-- puis MAP_SHOW) ; plus rien une fois la première image venue
function ns.OpenHooked()
    if opening and Clock and opening.at == 0 then opening.tOut = Clock() end
end

-- Une image de l'ouverture : ms, le temps que le jeu donne à l'image d'avant.
-- frames : { rang, ms, notre part chronométrée depuis l'image d'avant, ms
-- écoulées depuis notre premier crochet }. split : l'image où la carte s'est
-- ouverte, { avant nous (le jeu ouvre sa carte), nos crochets, après nous
-- (l'affichage, jusqu'à notre image suivante) }. Cette image-là est donnée au
-- premier appel, ou au second si la vue a tourné dans l'image même de
-- l'ouverture (same : GetTime ne change pas dans une image)
function ns.OpenFrame(ms)
    local o = opening
    if not o then return end
    o.at = o.at + 1
    if ms > o.frame then o.frame = ms end
    local now = Clock and Clock() or 0
    if o.at == 1 then o.same = (o.stamp ~= nil and GetTime() == o.stamp) or false end
    if o.at <= OPEN_FRAMES or ms >= OPEN_LONG then
        local f = { o.at, ms, o.cur, now - o.tIn, o.cnt or 0 }
        -- (ce que le jeu compte pour la dernière image : nous, puis tous les addons)
        if o.prof then
            local E = Enum and Enum.AddOnProfilerMetric
            f[6] = E and ProfGet("MyMapIsRich", E.LastTime) or -1
            f[7] = E and ProfGet(nil, E.LastTime) or -1
        end
        o.frames[#o.frames + 1] = f
    end
    o.cnt = nil
    if Clock and not o.split and o.at == (o.same and 2 or 1) then
        o.split = { math.max(0, ms - (now - o.tIn)), o.tOut - o.tIn, now - o.tOut }
    end
    o.cur = 0
end

-- (d'où vient un écouteur, pour nommer sa durée : « UI/MapChrome.lua:729 »)
local labels = {}               -- nom de l'avis -> { le nom de la durée de chaque écouteur }
-- (le premier fichier de la pile qui n'est pas celui-ci : qui a appelé ns.On)
local function Source()
    if not debugstack then return "?" end
    local stack = debugstack(2, 4, 0)
    if type(stack) ~= "string" then return "?" end
    local own
    for file, line in stack:gmatch("([%w_%-]+[/\\][%w_%-]+%.lua)[\"%]]*:(%d+)") do
        file = file:gsub("\\", "/")
        if file ~= "Plus/Core.lua" then return file .. ":" .. line end
        own = own or (file .. ":" .. line)
    end
    return own or "?"
end

-- /mmir sonde processeur (1.7.0) : les scripts qui tournent souvent (OnUpdate,
-- les événements fréquents du jeu) sont chronométrés seulement pendant une
-- mesure (ns.metering), sous le nom « Tick <fichier:ligne> » ou « Event ... »
-- (Diag.lua les additionne). Hors mesure, une seule comparaison de plus.
-- (2.7.1) Ils le sont aussi pendant la seconde d'une ouverture de la carte :
-- /mmir carte temps dit alors lequel a tourné dans une image longue.
ns.metering = false

-- (un appel chronométré ; ce qu'il appelle compte dedans, pas à côté)
local function MeterCall(name, fn, ...)
    local t0 = Clock()
    depth = depth + 1
    local ok, err = pcall(fn, ...)
    depth = math.max(0, depth - 1)
    ns.Span(name, Clock() - t0, depth == 0)
    if not ok then error(err, 0) end
end

-- frame:GetScript(script) chronométré pendant les mesures ; name : sinon le
-- fichier et la ligne de l'appel
function ns.MeterScript(frame, script, name)
    script = script or "OnUpdate"
    local fn = Clock and frame and frame.GetScript and frame:GetScript(script)
    if not fn then return end
    name = (script == "OnUpdate" and "Tick " or "Event ") .. (name or Source())
    frame:SetScript(script, function(...)
        if not (ns.metering or opening) then return fn(...) end
        MeterCall(name, fn, ...)
    end)
end

-- Le même pour une fonction (un C_Timer.NewTicker)
function ns.Metered(name, fn)
    if not Clock then return fn end
    return function(...)
        if not (ns.metering or opening) then return fn(...) end
        MeterCall(name, fn, ...)
    end
end

function ns.On(name, fn)
    listeners[name] = listeners[name] or {}
    labels[name] = labels[name] or {}
    table.insert(listeners[name], fn)
    table.insert(labels[name], name .. " " .. Source())
end

-- (un écouteur appelé, sa durée rangée)
local function Call(name, at, fn, ...)
    local t0 = Clock and Clock()
    depth = depth + 1
    local ok, err = pcall(fn, ...)
    depth = math.max(0, depth - 1)
    if t0 then ns.Span(labels[name][at] or name, Clock() - t0, depth == 0) end
    if not ok and geterrorhandler then geterrorhandler()(err) end
end

function ns.Fire(name, ...)
    local t0 = Clock and Clock()
    for at, fn in ipairs(listeners[name] or {}) do Call(name, at, fn, ...) end
    if t0 then Took(name, Clock() - t0) end
end

-- Le même, un écouteur par image, pour ne pas tout faire d'un coup (la carte
-- dessinée en arrière-plan : MAP_BUILT). Rien pendant un combat : on attend
-- qu'il finisse. done() une fois tous passés. Rend une fonction qui fait
-- tout le reste maintenant (la carte ouverte avant la fin)
function ns.FireSpread(name, done)
    local list = listeners[name] or {}
    local at, finished, ms, frames = 0, false, 0, 0
    local function One()
        at = at + 1
        local fn = list[at]
        if not fn then return end
        local t0 = Clock and Clock()
        Call(name, at, fn)
        if t0 then ms = ms + Clock() - t0 end
    end
    local function Finish()
        if finished then return end
        finished = true
        if done then
            local ok, err = pcall(done)
            if not ok and geterrorhandler then geterrorhandler()(err) end
        end
        if Clock then Took(name, ms, frames) end
    end
    local function Step()
        if finished then return end
        if InCombatLockdown() then
            C_Timer.After(1, Step)
            return
        end
        frames = frames + 1
        One()
        if at >= #list then Finish() else C_Timer.After(0, Step) end
    end
    C_Timer.After(0, Step)
    return function()
        if finished then return end
        frames = frames + 1
        while at < #list do One() end
        Finish()
    end
end

---------------------------------------------------------------------------
-- Les longs travaux, quelques ms par image (les marqueurs de quêtes : les
-- 6 000 quêtes de la base passées en revue). ns.Job(fn, done) lance fn dans
-- une coroutine, done(son résultat) une fois finie ; fn appelle ns.Slice()
-- là où elle peut s'arrêter, jamais sous un pcall (Lua 5.1 ne cède pas à
-- travers). job.Rush() finit tout maintenant (quelqu'un attend la réponse),
-- job.Cancel() l'abandonne (ce qu'il calculait a changé). Un à la fois, dans
-- l'ordre où ils sont lancés ; ns.Slice() hors d'un travail ne fait rien.
-- ns.Job(fn, done, true) : devant les autres (la carte ouverte attend ses
-- marqueurs : pas derrière les taches des monstres ni le Guide).
-- (1.6.1) Chaque tranche est chronométrée sous le nom « Job <fichier:ligne> »
-- (qui l'a lancé), pour /mmir carte temps ; en combat, 1 ms par image
-- seulement : le jeu d'abord.
---------------------------------------------------------------------------
local JOB_MS, JOB_MS_COMBAT = 3, 1
local jobs, jobOf = {}, {}      -- les travaux en attente ; coroutine -> travail
local runner = CreateFrame("Frame")
runner:Hide()
local jobBudget = JOB_MS
runner:RegisterEvent("PLAYER_REGEN_DISABLED")
runner:RegisterEvent("PLAYER_REGEN_ENABLED")
runner:SetScript("OnEvent", function(_, event)
    jobBudget = event == "PLAYER_REGEN_DISABLED" and JOB_MS_COMBAT or JOB_MS
end)

local function Resume(job)
    job.t0 = Clock and Clock() or 0
    local ok, result = coroutine.resume(job.co)
    -- (la tranche rangée ; celles d'un Rush sont comptées ensemble par lui)
    if Clock and not job.rush then ns.Span(job.name, Clock() - job.t0, depth == 0) end
    if not ok then
        job.dead = true
        if geterrorhandler then geterrorhandler()(result) end
    elseif coroutine.status(job.co) == "dead" then
        job.dead = true
        if job.done and not job.cancelled then
            local okD, err = pcall(job.done, result)
            if not okD and geterrorhandler then geterrorhandler()(err) end
        end
    end
    if job.dead then
        jobOf[job.co] = nil
        if job.inner then jobOf[job.inner], job.inner = nil, nil end
    end
end

runner:SetScript("OnUpdate", function(self)
    while jobs[1] and jobs[1].dead do table.remove(jobs, 1) end
    local job = jobs[1]
    if not job then
        self:Hide()
        return
    end
    Resume(job)
end)

function ns.Slice()
    local job = jobOf[coroutine.running() or 0]
    if job and not job.rush and Clock and Clock() - job.t0 > jobBudget then coroutine.yield() end
end

-- (2.7.1) Un pcall qui peut s'arrêter en route : ns.Sliced(fn, ...) rend
-- « ok, ses résultats » ou « false, l'erreur », comme pcall. Dans un long
-- travail, fn tourne dans sa propre coroutine, rattachée au même travail :
-- quand elle cède (ns.Slice), le travail cède à son tour et la reprend à
-- l'image suivante. Lua 5.1 ne cède pas à travers un pcall : c'est le moyen
-- de protéger un calcul long sans figer l'image (les temps de trajet du
-- Guide : Planner.Find avec opts.slice). Hors d'un travail : un pcall.
local function SlicedNext(job, co, was, ok, ...)
    if ok and coroutine.status(co) == "suspended" then
        coroutine.yield()
        return SlicedNext(job, co, was, coroutine.resume(co))
    end
    jobOf[co] = nil
    job.inner = was
    return ok, ...
end

function ns.Sliced(fn, ...)
    local job = jobOf[coroutine.running() or 0]
    if not job then return pcall(fn, ...) end
    local co = coroutine.create(fn)
    local was = job.inner
    jobOf[co], job.inner = job, co
    return SlicedNext(job, co, was, coroutine.resume(co, ...))
end

function ns.Job(fn, done, first)
    local job = { co = coroutine.create(fn), done = done, name = "Job " .. Source() }
    jobOf[job.co] = job
    if first then table.insert(jobs, 1, job) else jobs[#jobs + 1] = job end
    runner:Show()
    function job.Rush()
        -- (pas depuis lui-même, ni depuis ce qu'il a lancé : il attend déjà)
        if job.dead or coroutine.status(job.co) ~= "suspended" then return end
        job.rush = true
        local t0 = Clock and Clock()
        while not job.dead do Resume(job) end
        -- (tout fini d'un coup : c'est une image longue, /mmir carte temps la montre)
        if t0 and not coroutine.running() then ns.Span("Job.Rush", Clock() - t0, depth == 0) end
    end
    function job.Cancel()
        job.cancelled, job.dead = true, true
        jobOf[job.co] = nil
        -- (un calcul protégé en cours, ns.Sliced : abandonné avec lui)
        if job.inner then jobOf[job.inner], job.inner = nil, nil end
    end
    -- (devant les autres, après coup : quelqu'un l'attend maintenant)
    function job.First()
        for i, other in ipairs(jobs) do
            if other == job then
                table.remove(jobs, i)
                table.insert(jobs, 1, job)
                return
            end
        end
    end
    return job
end

---------------------------------------------------------------------------
-- La carte : tout passe par ns.Map (Map/Api.lua). Ces petits raccourcis
-- restent ceux du reste de Plus.
---------------------------------------------------------------------------
function ns.Why() return ns.Map.Why() end

-- La carte est trouvée et compatible
-- (en veille, OpenMap ou OpenMap On Gamepad chargé aussi : jamais prêt)
function ns.Ready() return ns.Map.Ready() and not ns.Conflict() end

-- Les fonctions de la vue sont là : elle tourne
function ns.ViewReady() return ns.Map.ViewReady() end

-- La vue de la carte est là et montrée
function ns.ViewOn() return ns.Map.On() end

-- L'interface manette de Forever est active
function ns.PadUI() return ns.Map.PadUI() end

-- Un appel protégé : rend ok, résultats
function ns.Call(fn, ...)
    if type(fn) ~= "function" then return false end
    return pcall(fn, ...)
end

function ns.MapShown()
    local map = _G.WorldMapFrame
    return map and map:IsShown() or false
end

-- La carte plein écran (ou réduite) de l'addon est-elle là ?
function ns.FullMap() return ns.Map.Full() end

-- La carte de l'addon réduite : une fenêtre, le jeu visible autour, le
-- personnage libre de bouger (ns.db.options.mapSmall ; sinon, le plein
-- écran). Le bouton Taille de l'habillage ou X à la manette passent de l'une
-- à l'autre (UI/MapChrome.lua) ; pas en combat (la croix sécurisée de la
-- carte se déplace avec elle). La carte se pose en conséquence, puis
-- « MAP_SIZE » prévient l'habillage.
function ns.MapSmall()
    return ns.FullMap() and ns.db and ns.db.options.mapSmall and true or false
end

function ns.SetMapSmall(on)
    if not (ns.db and ns.FullMap()) then return end
    on = on and true or false
    if InCombatLockdown() then
        ns.Print(L.MAP_SIZE_COMBAT)
        return
    end
    ns.db.options.mapSmall = on
    ns.Map.SetSmall(on)
    ns.Fire("MAP_SIZE", on)
end

function ns.ToggleMapSize() ns.SetMapSmall(not ns.MapSmall()) end

-- X à la manette : la taille de la carte. L'appui arrive par deux chemins,
-- le X du jeu sur sa carte (le gestionnaire de sortie de la vue) et la
-- lecture de la manette (Pad/MapNav.lua) ; le jeu ne l'envoie pas toujours
-- (sa carte en fenêtre), et les deux à la fois annuleraient le changement :
-- un seul compte
local SIZE_PRESS_GAP = 0.4   -- s : un second appui plus proche est le même
local sizePressAt = -10
function ns.PadToggleMapSize()
    local now = GetTime()
    if now - sizePressAt < SIZE_PRESS_GAP then return end
    sizePressAt = now
    ns.ToggleMapSize()
end

-- X à la manette, carte ouverte : la taille de la carte, et rien d'autre,
-- quel que soit l'écran posé sur la carte (la liste des quêtes, la fiche d'un
-- point, les lieux, le rail des calques, la plume, un donjon...). Seuls le
-- clavier à l'écran et l'invitation du groupe gardent leur X. L'action et
-- son libellé, pour chaque contexte de la manette
function ns.PadMapSize()
    if ns.FullMap() and ns.MapShown() then ns.PadToggleMapSize() end
end
function ns.PadMapSizeHint()
    if not (ns.FullMap() and ns.MapShown()) then return nil end
    return ns.MapSmall() and "HINT_MAP_FULL" or "HINT_MAP_SMALL"
end

---------------------------------------------------------------------------
-- Les messages des autres joueurs (Travel/Share.lua, Quests/Party.lua,
-- Layers/MyPins.lua)
---------------------------------------------------------------------------
-- Le prénom seul : sur Forever, un personnage a un prénom et un nom
-- (« Pam Aleybzez »), et le jeu ne les donne pas toujours ensemble (UnitName :
-- le prénom ; l'expéditeur d'un message : peut-être les deux, et le royaume).
-- Comparés par le prénom, les deux se retrouvent
function ns.ShortName(name)
    if type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then return "" end
    if Ambiguate then
        local ok, s = pcall(Ambiguate, name, "short")
        if ok and type(s) == "string" then name = s end
    end
    return name:match("^[^%s%-]+") or name
end

-- Toi ? (ton prénom, celui que donne UnitName)
function ns.IsMe(name)
    local me = UnitName and UnitName("player")
    return name ~= nil and ns.ShortName(name) ~= "" and ns.ShortName(name) == ns.ShortName(me)
end

-- Un message venu de ton groupe : envoyé au groupe, au raid ou à l'instance,
-- par quelqu'un qui en est (un chuchotement, la guilde ou un inconnu : non)
local GROUP_CHANNELS = { PARTY = true, RAID = true, INSTANCE_CHAT = true }
function ns.FromGroup(channel, sender)
    if not GROUP_CHANNELS[channel] then return false end
    local who = ns.ShortName(sender)
    if who == "" then return false end
    local raid = IsInRaid and IsInRaid()
    local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
    for i = 1, n do
        local unit = raid and ("raid" .. i) or ("party" .. i)
        if UnitExists(unit) and not UnitIsUnit(unit, "player") then
            local ok, name = pcall(UnitName, unit)
            if ok and ns.ShortName(name) == who then return true end
        end
    end
    return false
end

---------------------------------------------------------------------------
-- Les gestes de l'addon qui touchent à l'interface du jeu (rendre la manette
-- à sa carte, choisir une quête dans son journal, reposer nos raccourcis
-- après les siens) : chacun est noté juste avant (ns.Risky). Si le jeu bloque
-- l'addon (« bloqué à cause d'une action qui n'est utilisable que par l'IU de
-- Blizzard ») dans la seconde qui suit, ce geste est coupé jusqu'au /reload,
-- et la discussion dit lequel : la fenêtre du jeu ne revient plus pour lui.
---------------------------------------------------------------------------
local RISKY_WINDOW = 1.0
local RISKY_HINT = 600       -- s : un blocage plus tardif dit quand même le dernier geste (2.8.1)
local riskyAt, riskyOff = {}, {}
local blockedSaid = {}       -- les fonctions bloquées déjà dites (le blocage dure jusqu'au /reload : une fois suffit)

-- (vrai : le geste peut se faire, et il est noté ; faux : il a été coupé)
function ns.Risky(name)
    if riskyOff[name] then return false end
    riskyAt[name] = GetTime()
    return true
end

local blockedEvents = CreateFrame("Frame")
blockedEvents:RegisterEvent("ADDON_ACTION_BLOCKED")
blockedEvents:RegisterEvent("ADDON_ACTION_FORBIDDEN")
blockedEvents:SetScript("OnEvent", function(_, _, addon, fn)
    if addon ~= ADDON then return end
    local now, culprit, at = GetTime(), nil, -1
    for name, t in pairs(riskyAt) do
        if now - t <= RISKY_WINDOW and t > at and not riskyOff[name] then culprit, at = name, t end
    end
    if culprit then
        riskyOff[culprit] = true
        ns.Print(L.BLOCKED_CUT, tostring(fn or "?"), culprit)
    elseif not blockedSaid[tostring(fn or "?")] then
        blockedSaid[tostring(fn or "?")] = true
        -- (un blocage en retard : le dernier geste noté, s'il date de moins de
        -- RISKY_HINT, est dit comme indice ; rien n'est coupé)
        local last, lastAt = nil, -1
        for name, t in pairs(riskyAt) do
            if now - t <= RISKY_HINT and t > lastAt then last, lastAt = name, t end
        end
        if last then
            ns.Print(L.BLOCKED_SEEN_MAYBE, tostring(fn or "?"), last, math.floor(now - lastAt))
        else
            ns.Print(L.BLOCKED_SEEN, tostring(fn or "?"))
        end
    end
end)

---------------------------------------------------------------------------
-- Les maîtres de vol appris (apprendre un maître de vol, mesurer un vol) :
-- seule la carte classique d'OpenMap mettait ce suivi en place ; on le fait
-- nous-mêmes, une fois la carte lancée (ns.Map.Flights.Setup)
---------------------------------------------------------------------------
function ns.EnsureFlights() return ns.Map.Flights.Setup() end
function ns.FlightsTracked() return ns.Map.Flights.Tracked() end

-- La vue de la carte, lancée si elle attend (l'addon allumé, hors combat)
local function StartPadView()
    if not (ns.Ready() and ns.db.options.enabled) then return end
    ns.Map.Start()
    ns.EnsureFlights()
end
ns.StartPadView = StartPadView
-- (l'addon remis en marche, /mmir on ou le bouton de la minimap : la vue mise en place sans /reload)
ns.On("OPTIONS", function()
    if ns.db and ns.db.options.enabled and not InCombatLockdown() then StartPadView() end
end)

---------------------------------------------------------------------------
-- Chargement
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, arg)
    if event == "ADDON_LOADED" and arg == ADDON then
        -- (rien de sauvegardé : l'addon vient d'être installé, pas mis à jour
        -- ; UI/WhatsNew.lua ne montre alors rien)
        ns.freshInstall = MyMapIsRichPlusDB == nil
        -- (une sauvegarde abîmée, autre chose qu'une table : refaite, ns.Table)
        MyMapIsRichPlusDB = ns.Table(MyMapIsRichPlusDB)
        ns.db = MyMapIsRichPlusDB
        -- (3.0.0 : installé à l'instant, la version est retenue tout de suite.
        -- Sinon, un rechargement pendant le tutoriel (Couper et recharger) ou
        -- en veille la laissait vide, et Bienvenue dans la 3 s'ouvrait à un
        -- nouveau joueur : UI/Tour.lua, R.ChangesPending)
        if ns.freshInstall and ns.db.lastVersion == nil then ns.db.lastVersion = ns.VERSION end
        ns.db.options = ns.Table(ns.db.options)
        -- (l'ancienne case « Suivre les routes » décochée : à travers champs)
        if ns.db.options.travelRoads ~= nil then
            if ns.db.options.travelRoads == false and ns.db.options.travelPath == nil then ns.db.options.travelPath = "fields" end
            ns.db.options.travelRoads = nil
        end
        -- (1.4.0 : les styles de marche de Polestar ; à travers champs devient le
        -- plus rapide, routes si possible l'équilibré, routes au maximum les routes)
        local PATHS = { fields = "fastest", mixed = "balanced" }
        if PATHS[ns.db.options.travelPath] then ns.db.options.travelPath = PATHS[ns.db.options.travelPath] end
        -- (1.4.0 : la pierre de foyer n'est plus dans les itinéraires, son réglage s'en va)
        ns.db.options.travelHearth = nil
        -- (0.5.0 : plus de carte classique, la carte plein écran est la seule)
        ns.db.options.classicMap, ns.db.options.padView = nil, nil
        -- (après la 2.3.4 : plus de panneau de trajet ; la Boussole et le suivi disent le trajet)
        ns.db.options.travelHud, ns.db.options.hudFolded, ns.db.options.hudPos = nil, nil, nil
        -- (1.11.1 : « caché en combat » devient un des trois choix du suivi en combat)
        if ns.db.options.trackerCombatMode == nil and ns.db.options.trackerCombat == true then
            ns.db.options.trackerCombatMode = "hide"
        end
        Fill(ns.db.options, DEFAULTS)
        -- (2.7.2, demandé par le joueur : le suivi reste en combat. « Replié »
        -- était le défaut : il passe une fois à « Il reste » ; « Caché », un
        -- choix du joueur, est gardé)
        if not ns.db.trackerCombatShow then
            ns.db.trackerCombatShow = true
            if ns.db.options.trackerCombatMode == "fold" then ns.db.options.trackerCombatMode = "show" end
        end
        -- (1.8.0 : les thèmes de Rich UI ; l'ancien Gris, sombre, est le Gris
        -- foncé, et le nouveau Gris clair l'est vraiment : on garde ce qu'on voyait)
        if not ns.db.richThemes then
            if ns.db.options.theme == "grey" then ns.db.options.theme = "greydark" end
            ns.db.richThemes = true
        end
        ns.db.recent = ns.Table(ns.db.recent)
        -- (ce qui est propre au personnage : ses vols appris, son point de destination...)
        MyMapIsRichPlusCharDB = ns.Table(MyMapIsRichPlusCharDB)
        ns.char = MyMapIsRichPlusCharDB
        -- (1.4.0 : l'auberge de la pierre de foyer ne sert plus aux itinéraires)
        ns.char.hearth = nil
        ns.Map.InitDB()
        -- (2.5.0 : le calque « À ton niveau » est parti ; ses réglages aussi)
        -- (3.4.1 : les boutons de la quête à l'écran sont retirés, leurs réglages aussi)
        for _, k in ipairs({ "levelSpots", "levelTint", "levelMobs", "questButtons", "questTarget" }) do
            if ns.db.map and ns.db.map.settings then ns.db.map.settings[k] = nil end
            if ns.char.map and ns.char.map.settings then ns.char.map.settings[k] = nil end
        end
        -- (2.4.0, « Réglages simples » : les réglages retirés de /mmir partent
        -- de la sauvegarde ; ceux de la carte reprennent, une fois, leur valeur
        -- d'origine (UI/MapPage.lua : K.MAP_FIXED), sinon un joueur qui les
        -- avait changés resterait sur une valeur qu'il ne voit plus)
        for _, k in ipairs(REMOVED_OPTIONS) do ns.db.options[k] = nil end
        if not ns.db.settings240 then
            local kit = ns.SettingsKit
            for _, k in ipairs(kit and kit.MAP_FIXED or {}) do ns.db.map.settings[k] = nil end
            ns.db.settings240 = true
        end
        if not ns.char.settings240 then
            -- (les zones inexplorées propres à un personnage : le même choix pour tous)
            ns.char.map.settings.unexploredOwn, ns.char.map.settings.unexploredChar = nil, nil
            ns.char.settings240 = true
        end
        if ns.UI and ns.UI.SetTheme then ns.UI.SetTheme(ns.db.options.theme, true) end
        if ns.UI and ns.UI.ApplyFont then ns.UI.ApplyFont() end
        ns.Map.Attach()
    elseif event == "PLAYER_LOGIN" then
        -- (OpenMap ou OpenMap On Gamepad chargé aussi : en veille, on le dit)
        local rival = ns.Conflict()
        if rival then
            ns.Print(L.DORMANT, rival)
            -- (le tutoriel, lui, s'ouvre quand même : c'est lui qui propose
            -- de couper l'autre ; il n'accroche rien du jeu)
            C_Timer.After(6, function() if ns.Tutorial then ns.Tutorial.MaybeShow() end end)
            return
        end
        -- (l'écran de chargement passé : Bienvenue dans la 3 pour qui venait
        -- d'avant la 2.0, UI/Tour.lua, puis le tutoriel à sa fermeture ; sinon
        -- le tutoriel au premier lancement, UI/Tutorial.lua ; sinon, après une
        -- mise à jour, les nouveautés, UI/WhatsNew.lua. Le tutoriel fermé,
        -- les nouveautés suivent.)
        C_Timer.After(6, function()
            if ns.Tour and ns.Tour.MaybeShowChanges() then
                return
            elseif ns.Tutorial and ns.Tutorial.Pending() then
                ns.Tutorial.MaybeShow()
            elseif ns.WhatsNew then
                ns.WhatsNew.MaybeShow()
            end
        end)
        local ok, why = ns.Map.Attach()
        if not ok then
            ns.Print(L.DISABLED_WHY, why or "?")
            return
        end
        -- (après le lancement de la carte, à la connexion)
        C_Timer.After(0, function()
            StartPadView()
            ns.Fire("READY")
        end)
    end
end)

---------------------------------------------------------------------------
-- /mmir (et /mymapisrich) ; /mmir carte : les réglages de la carte ;
-- /mmir carte <…> : les commandes de la carte (MAP_COMMANDS)
---------------------------------------------------------------------------
-- (status : ce que fait la vue ; pins : tes épingles montrées ou cachées ;
-- draw : la plume ; forgetflights : les maîtres de vol appris par ce
-- personnage, oubliés. padview : l'ancien nom de status ; replacer : la
-- carte réduite rendue à la place que le jeu lui donne, Map/View.lua)
local function PlaceAgain()
    ns.Map.ResetPlace()
    ns.Print(L.MAP_PLACE_RESET)
end
local MAP_COMMANDS = {
    status = function() ns.Map.View.Diag() end,
    padview = function() ns.Map.View.Diag() end,
    -- (qui prend combien à l'ouverture de la carte : la dernière et la pire)
    temps = function() ns.Map.View.Times() end,
    times = function() ns.Map.View.Times() end,
    -- (la prochaine ouverture : la carte du jeu seule, mesurée, pour la comparer à la nôtre)
    ["temps nu"] = function() ns.Map.View.TimesBare() end,
    ["times bare"] = function() ns.Map.View.TimesBare() end,
    -- (la prochaine ouverture : la vue montrée couche par couche, chacune mesurée ; Diag.lua)
    ["temps etapes"] = function() ns.Diag.OpenStages() end,
    ["temps étapes"] = function() ns.Diag.OpenStages() end,
    ["times stages"] = function() ns.Diag.OpenStages() end,
    pins = function() ns.Map.MyPins.Toggle() end,
    draw = function() ns.Map.Sketch.Toggle() end,
    replacer = PlaceAgain,
    reset = PlaceAgain,
}
SLASH_MYMAPISRICH1 = "/mmir"
SLASH_MYMAPISRICH2 = "/mymapisrich"
SlashCmdList.MYMAPISRICH = function(msg)
    local raw = strtrim(msg or "")
    local cmd = raw:lower()
    -- (le tutoriel : UI/Tutorial.lua ; aussi en veille)
    if cmd == "tuto" or cmd == "tutoriel" or cmd == "tutorial" then
        if ns.Tutorial then ns.Tutorial.Open(1) end
        return
    end
    local rival = ns.Conflict()
    if rival then
        ns.Print(L.DORMANT, rival)
        return
    end
    local first, rest = raw:match("^(%S+)%s*(.*)$")
    first = first and first:lower()
    if first == "carte" or first == "map" then
        -- (seul, ou une commande inconnue : les réglages de la carte, Réglages › Carte)
        local sub = rest and rest:lower() or ""
        local run = MAP_COMMANDS[sub]
        if sub == "forgetflights" then
            -- (les maîtres de vol appris par ce personnage : seulement ses sauvegardes, la carte n'a pas à être prête)
            ns.Map.Flights.Forget()
        elseif run and ns.Ready() then
            local ok, err = pcall(run)
            if not ok and geterrorhandler then geterrorhandler()(err) end
        else
            ns.Map.Menu.Open()
        end
    elseif cmd == "etat" or cmd == "état" or cmd == "status" then
        if ns.Diag then ns.Diag.Status() end
    elseif cmd == "sonde carte" or cmd == "probe map" then
        if ns.Diag then ns.Diag.ProbeCoords() end
    elseif cmd == "sonde processeur" or cmd == "probe cpu" then
        -- (une minute de mesure : ce qui prend du temps en jouant)
        if ns.Diag then ns.Diag.ProbeCpu() end
    elseif cmd == "sonde memoire" or cmd == "sonde mémoire" or cmd == "probe memory" then
        -- (la mémoire de l'addon après un nettoyage, et ce que gardent ses caches)
        if ns.Diag then ns.Diag.ProbeMemory() end
    elseif cmd == "sonde terrain" or cmd == "probe ground" then
        -- (le terrain de la grille de marche là où tu es : Travel/Nav.lua)
        if ns.Diag then ns.Diag.ProbeTerrain() end
    elseif cmd == "sonde quetes" or cmd == "sonde quêtes" or cmd == "probe quests" then
        -- (tes quêtes du journal dans la base des quêtes : Layers/QuestMarks.lua)
        if ns.Quests and ns.Quests.Marks then ns.Quests.Marks.Probe() end
    elseif cmd == "sonde equipement" or cmd == "sonde équipement" or cmd == "probe gear" then
        -- (ce que le jeu dit de ton équipement, ta spécialisation : le module Équipement)
        if ns.GearGoal then ns.GearGoal.Probe() else ns.Modules.Say("gear") end
    elseif cmd == "sonde boss" or cmd == "probe boss" then
        -- (les boss tués, leur butin, et ce que le jeu en a dit : le module Donjons)
        if ns.DungeonKills then ns.DungeonKills.Probe() else ns.Modules.Say("dungeon") end
    elseif cmd == "sonde metiers" or cmd == "sonde métiers" or cmd == "probe crafts" then
        -- (ce que le jeu donne de tes métiers et de leurs recettes : le module Métiers)
        if ns.CraftGoal then ns.CraftGoal.Probe() else ns.Modules.Say("craft") end
    elseif cmd == "objectifs" or cmd == "goals" then
        -- (la fenêtre sur l'écran de ton objectif : UI/MainFrame.lua)
        if ns.UI and ns.UI.OpenGoals then ns.UI.OpenGoals() end
    elseif cmd == "reglages" or cmd == "réglages" or cmd == "settings" or cmd == "options" then
        if ns.UI and ns.UI.Show then ns.UI.Show("settings") end
    elseif cmd == "niveau" or cmd == "level" then
        -- (l'écran Niveau du module Guide ; sans lui, l'écran de ton objectif)
        local G = ns.Modules and ns.Modules.Get("guide")
        if G and G.OpenLevel then G.OpenLevel()
        elseif ns.UI and ns.UI.OpenGoals then ns.UI.OpenGoals() end
    elseif cmd == "donjon" or cmd == "dungeon" then
        -- (l'écran Donjon : le module MyMapIsRich_Dungeons ; 3.0.0 : décoché, on le dit)
        if ns.DungeonScreen then ns.DungeonScreen.Open() else ns.Modules.Say("dungeon") end
    elseif cmd == "raid" then
        -- (l'écran Raid : le module MyMapIsRich_Raids)
        if ns.RaidScreen then ns.RaidScreen.Open() else ns.Modules.Say("raid") end
    elseif cmd == "metiers" or cmd == "métiers" or cmd == "crafts" or cmd == "professions" then
        -- (l'écran Métiers : le module MyMapIsRich_Crafts)
        if ns.CraftScreen then ns.CraftScreen.Open() else ns.Modules.Say("craft") end
    elseif cmd == "equipement" or cmd == "équipement" or cmd == "gear" then
        -- (l'écran Équipement : le module MyMapIsRich_Gear)
        if ns.GearScreen then ns.GearScreen.Open() else ns.Modules.Say("gear") end
    elseif cmd == "quetes export" or cmd == "quêtes export" or cmd == "quests export" then
        -- (ce que la base ne savait pas, appris en jouant : Quests/Learn.lua)
        if ns.Quests and ns.Quests.Learn then ns.Quests.Learn.ShowExport() end
    elseif first == "pourquoi" or first == "why" then
        -- (pourquoi une quête n'a pas de « ! » sur la carte : Quests/Offers.lua)
        if ns.Quests and ns.Quests.Offers then ns.Quests.Offers.Explain(rest) end
    elseif first == "guide" then
        -- (le guide de montée de niveau : le module MyMapIsRich_Guide, s'il est là ;
        -- « /mmir guide pourquoi » : ses choix et leurs raisons, « /mmir guide sonde » : ses calculs)
        local G = ns.Modules.Get("guide")
        if not G then
            ns.Modules.Say("guide")
        elseif G.Command then
            G.Command(rest and rest:lower() or "")
        end
    elseif cmd == "sonde" or cmd == "probe" then
        if ns.Diag then ns.Diag.Probe() end
    elseif cmd == "signaler" or cmd == "report" then
        -- (Signaler un problème : l'endroit que regarde la carte, un code à copier ; UI/Report.lua)
        if ns.Report then ns.Report.Open() end
    elseif cmd == "test" then
        if ns.Diag then ns.Diag.Test() end
    elseif cmd == "focus ouverture" or cmd == "focus open" then
        if ns.Diag then ns.Diag.ArmOpenFocus() end
    elseif cmd == "focus" or cmd == "focus api" then
        if ns.Diag then ns.Diag.Focus(cmd == "focus api") end
    elseif cmd == "off" or cmd == "on" then
        -- (couper / remettre à chaud : les boutons rendus au jeu, ou repris)
        ns.db.options.enabled = cmd == "on"
        ns.Fire("OPTIONS")
        ns.Print(cmd == "on" and L.TURNED_ON or L.TURNED_OFF)
    elseif cmd == "reset" then
        -- (la même question et la même remise à zéro que « Réglages par défaut » :
        -- UI/SettingsPages.lua, 3.5.0)
        if ns.SettingsKit then ns.SettingsKit.AskResetAll() end
    elseif cmd == "minimap" then
        if ns.MinimapButton then ns.MinimapButton.Toggle() end
    elseif cmd == "lieux" or cmd == "places" then
        if ns.Places then ns.Places.Toggle() end
    elseif cmd == "chemin" or cmd == "path" or cmd == "file" or cmd == "queue" then
        -- (ton chemin : dans le panneau de la carte, depuis la 1.16.1 ; la carte
        -- fermée, la discussion dit de l'ouvrir, et le chemin s'y montre :
        -- UI/MapOpener.lua, jamais ToggleWorldMap ; « file » : son nom d'avant la 1.9.0)
        local QP = ns.QuestPanel
        if QP and ns.MapOpener then
            ns.MapOpener.After(function() QP.ShowPath(false) end)
        end
    elseif cmd == "chemin vider" or cmd == "path clear" or cmd == "file vider" or cmd == "queue clear" then
        -- (2.7.2 : tout ton chemin, tes étapes et celles de ton objectif, après
        -- la même question que le bouton Vider : Path.AskClear)
        if ns.Path and ns.Path.AskClear then ns.Path.AskClear() end
    elseif cmd == "suivi replacer" or cmd == "tracker reset" then
        -- (le suivi des quêtes remis à sa place : UI/Tracker.lua)
        if ns.Tracker then
            ns.Tracker.ResetPosition()
            ns.Print(L.TRACKER_RESET)
        end
    elseif cmd == "boussole" or cmd == "compass" or cmd == "boussole replacer" or cmd == "compass reset" then
        -- (3.4.2 : la Boussole seule, glissée à la souris, rendue en haut au
        -- centre ; logée dans le suivi, elle suit le suivi)
        if ns.Compass then
            ns.Compass.ResetPosition()
            ns.Print(L.ESSENTIAL_COMPASS_RESET_DONE)
        end
    elseif cmd == "suivi replier" or cmd == "tracker fold" then
        if ns.Tracker then
            ns.Print(ns.Tracker.ToggleFold() and L.TRACKER_FOLDED or L.TRACKER_UNFOLDED)
        end
    elseif cmd == "suivi" or cmd == "tracker" then
        -- (le suivi des quêtes montré ou coupé ; coupé, celui du jeu revient)
        -- (avec l'objectif Aucun, c'est déjà le suivi du jeu : on le dit, sans
        -- changer le réglage)
        if ns.Goals and ns.Goals.Active() == "none" then
            ns.Print(L.TRACKER_GOAL_NONE)
        elseif ns.Tracker then
            ns.Print(ns.Tracker.Toggle() and L.TRACKER_ON or L.TRACKER_OFF)
        end
    elseif cmd == "camera" or cmd == "caméra" or cmd == "camera inverse" or cmd == "caméra inverse" or cmd == "camera invert"
        or cmd == "camera sonde" or cmd == "caméra sonde" or cmd == "camera probe"
        or cmd == "camera trace" or cmd == "caméra trace" then
        -- (la caméra au stick droit, carte réduite : Pad/Camera.lua)
        if ns.MapCamera then ns.MapCamera.Toggle(cmd:match("(%a+)$")) end
    elseif cmd == "news" or cmd == "nouveautes" or cmd == "nouveautés" then
        -- (les nouveautés des dernières versions : UI/WhatsNew.lua)
        if ns.WhatsNew then ns.WhatsNew.Open() end
    elseif cmd == "visite" or cmd == "tour" then
        -- (la visite de tout l'addon : UI/Tour.lua)
        if ns.Tour then ns.Tour.Open("TOUR", 1) end
    elseif cmd == "changements" or cmd == "changes" or cmd == "v2" then
        -- (Bienvenue dans la 2 : ce qui a changé depuis la 1.7, UI/Tour.lua)
        if ns.Tour then ns.Tour.Open("CHANGES", 1) end
    elseif cmd == "trajet" or cmd == "route" then
        if ns.Travel then ns.Travel.Report() end
    elseif cmd == "trajet passer" or cmd == "route skip" then
        -- (passer l'étape en cours : le vol, le bateau, la téléportation ; Travel/Guide.lua)
        if ns.Travel then
            if ns.Travel.Active() then ns.Travel.SkipLeg() else ns.Print(L.TRAVEL_NONE) end
        end
    elseif cmd == "trajet stop" or cmd == "route stop" then
        if ns.Travel then
            if ns.Travel.Active() then ns.Travel.Cancel(true) else ns.Print(L.TRAVEL_NONE) end
        end
    elseif cmd == "aide" or cmd == "help" or cmd == "?" then
        ns.Print(L.HELP)
    else
        if ns.Options and ns.Options.Open then ns.Options.Open() else ns.Print(L.HELP) end
    end
end
