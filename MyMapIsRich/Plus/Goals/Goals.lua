-- Les objectifs (1.9.0, le moteur de la 2.0) : ce que le joueur veut faire en
-- ce moment. Un personnage a au plus un objectif actif ; son chemin d'étapes
-- (Path/Path.lua), le panneau de droite de la carte (UI/QuestPanel.lua) et le
-- suivi des quêtes (UI/Tracker.lua) le suivent. Il se choisit dans la fenêtre
-- « Tes objectifs » (UI/GoalPicker.lua, 1.10.0). Il y en a trois :
--   free    Niveau · quêtes libres : la liste de tes quêtes, sans ordre imposé
--           (pas d'étapes)
--   level   Niveau · montée guidée : le Guide, donné par le module
--           MyMapIsRich_Guide (son champ Goal, Module.lua) ; ses étapes sont
--           celles du circuit lancé ; sans circuit, le Guide propose quoi faire.
--           Sans le module, il n'est pas là
--   none    Aucun · suivi du jeu (1.12.0, maquette « Suivi ») : notre suivi
--           s'efface et celui du jeu revient (UI/Tracker.lua) ; sur la carte,
--           le panneau propose quoi faire (le Guide), sinon la liste des quêtes
--   dungeon Donjon (1.15.0, MyMapIsRich_Dungeons/Dungeon.lua) : préparer un donjon
--   gear    Équipement (2.1.0, MyMapIsRich_Gear/Gear.lua) : ta liste ★, de source en source
--   craft   Métiers (2.2.0, MyMapIsRich_Crafts/Crafts.lua) : monter un métier, pas à pas
--   raid    Raid (2.3.0, MyMapIsRich_Raids/Raid.lua) : ta liste de courses pour un raid
--   complete Complétion des quêtes (demandé par un joueur, #6 ;
--           MyMapIsRich_Guide/Complete.lua) : toutes les quêtes d'une zone
--           choisie, étape par étape, à tous les niveaux
-- Lancer un circuit du Guide met « level » (celui de la Complétion des
-- quêtes : « complete ») ; le finir ou l'arrêter le garde
-- (le Guide propose la suite).
-- 1.12.0 : « none » voulait dire « le Guide propose quoi faire » ; ce sens est
-- passé à « level » sans circuit, et les personnages qui l'avaient y passent.
-- Il est maintenant le dernier de la fenêtre « Tes objectifs ».
--
-- Un fournisseur d'objectif est une table :
--   label        la clé du nom dans les Locales (GOAL_…)
--   color        { r, g, b } : sa couleur (une couleur à sens, fixe)
--   Available()  vrai s'il peut être actif maintenant
--   Steps()      ses étapes à venir, dans l'ordre (la forme : Path/Path.lua)
--   Current()    l'étape en cours, ou nil
--   Skip()       passer l'étape en cours
--   Go(index)    faire de l'étape index l'étape en cours
--   glyph        (1.13.0) son signe dans Tes objectifs : un texte (« ! », « · »),
--                ou « arrow » (la flèche de l'addon, vers la droite)
--   Status()     (1.13.0) son état en direct (« Marche de l'Ouest · étape 3 / 7 »)
--   settings     (1.13.0) l'onglet de /mmir qui le règle (« Régler › »), ou nil
--   Preview()    (2.6.0, facultatif) sans étape en cours, le nom de ce qu'il
--                lancerait si on le choisit, et son lieu (Goals.Preview)
--   Begin()      (2.6.0, facultatif) choisi par le joueur : le lancer tout de
--                suite (la montée guidée, sans circuit : sa première proposition)
-- L'objectif actif est gardé par personnage (ns.char.goal). Évènements :
-- « GOAL » (clé) quand il change, « GOAL_STEPS » quand ses étapes bougent.
local _, root = ...
local ns = root.Plus

local Goals = {}
ns.Goals = Goals

-- (le compte du journal : l'état des quêtes libres et de Classique. 3.2.0 :
-- sur son maximum, « 23 / 25 », Quests/Log.lua) Rend le texte, le nombre, le
-- maximum (nil si le jeu ne le dit pas)
local function LogCount()
    local Log = ns.Quests and ns.Quests.Log
    if not Log then return "0", 0, nil end
    return Log.CountText(), Log.Count(), Log.Max()
end

local providers = {
    -- (« none » : Classique depuis la 3.2.0, tes quêtes comme sans l'addon)
    none = { label = "GOAL_NONE", color = { 0.6, 0.6, 0.6 }, glyph = ns.DOT,
        Status = function() return ns.L.GOAL_ST_NONE .. ns.SEP .. (LogCount()) end },
    free = { label = "GOAL_FREE", color = { 1, 0.82, 0 }, glyph = "!", settings = "quests",
        -- (1.14.0 : l'écran Niveau du Guide, s'il est là ; sinon, depuis la 2.7.0,
        -- Tes objectifs sur les quêtes libres : leur tri)
        OpenSettings = function()
            local G = ns.Modules and ns.Modules.Get("guide")
            if G and G.OpenLevel then return G.OpenLevel("free") end
            if not (ns.GoalsHome and ns.GoalsHome.Show) then error("no level screen") end
            ns.GoalsHome.Show("free")
        end,
        Status = function()
            local text, n, max = LogCount()
            if n == 1 and not max then return ns.L.GOAL_ST_FREE_ONE end
            return ns.L.GOAL_ST_FREE:format(text)
        end },
}

-- Les objectifs que l'on choisit, dans l'ordre de la fenêtre « Tes objectifs »
-- (dans l'ordre des maquettes : Métiers depuis la 2.2.0, Raid depuis la 2.3.0,
-- Équipement depuis la 2.1.0 ; la Complétion des quêtes après Niveau, #6)
Goals.ORDER = { "level", "complete", "free", "craft", "dungeon", "raid", "gear", "none" }

function Goals.Register(key, provider)
    if type(key) ~= "string" or type(provider) ~= "table" then return end
    providers[key] = provider
    ns.Fire("GOAL_STEPS")
end

function Goals.Get(key) return providers[key] end

local function Available(key)
    local p = providers[key]
    if not p then return false end
    if not p.Available then return true end
    local ok, on = pcall(p.Available)
    return ok and on and true or false
end
Goals.Available = Available

-- (1.10.0 : la première fois pour ce personnage, l'objectif d'après ce qu'il
-- avait : un circuit en cours donne la montée guidée ; le Guide montré à la
-- place des quêtes (l'ancien réglage questsGuide), aucun objectif (le
-- panneau propose quoi faire) ; sinon, les quêtes libres, la liste d'avant)
local function FirstGoal()
    local c = ns.char.guideCircuit
    if type(c) == "table" and type(c.stops) == "table" and #c.stops > 0 then return "level" end
    if ns.db and ns.db.options and ns.db.options.questsGuide == true then return "none" end
    return "free"
end

-- L'objectif actif (sa clé). Celui qui est gardé s'il est là (le module du
-- Guide décoché : les quêtes libres)
function Goals.Active()
    if not ns.char then return "free" end
    if not ns.char.goalSet then
        ns.char.goalSet = true
        ns.char.goalSet12 = true
        if ns.char.goal == nil then
            local first = FirstGoal()
            ns.char.goal = first ~= "none" and first or "level"
        end
    end
    -- (1.12.0 : « aucun objectif » d'avant, c'était le Guide qui propose ;
    -- sans le module, Available le ramène aux quêtes libres)
    if not ns.char.goalSet12 then
        ns.char.goalSet12 = true
        if ns.char.goal == nil then ns.char.goal = "level" end
    end
    local key = ns.char.goal or "none"
    if Available(key) then return key end
    return "free"
end

-- Changer d'objectif (« none » : aucun). C'est toujours un geste du joueur :
-- l'objectif d'avant suit (« GOAL », clé, ancienne clé), et ton chemin se vide
-- (2.6.0, Path/Path.lua). keep : ne pas le vider (« Annuler » y revient)
function Goals.Set(key, keep)
    if not ns.char then return end
    local old = Goals.Active()
    if key == "none" then key = nil end
    if key and not providers[key] then return end
    if ns.char.goal == key then return end
    ns.char.goal = key
    -- (2.7.2 : un autre objectif, un chemin plein : son « vidé » est oublié)
    ns.char.pathEmptied = nil
    ns.Fire("GOAL", key or "none", (not keep) and (old or "none") or nil)
    -- (2.6.0, choisir = partir : un objectif qui n'a pas encore d'étape la
    -- prend tout de suite, la montée guidée sa première proposition ; Begin)
    local p = key and providers[key]
    if not keep and p and type(p.Begin) == "function" then
        local ok, err = pcall(p.Begin)
        if not ok and geterrorhandler then geterrorhandler()(err) end
    end
end

-- (2.6.0, choisir = partir) Où t'emmène un objectif si tu le choisis : le nom
-- de sa première étape et son lieu (ou nil, sans lieu) ; nil s'il n'en a pas.
-- Son étape en cours (Current), sinon ce qu'il lancerait (Preview)
function Goals.Preview(key)
    key = key or Goals.Active()
    local p = providers[key]
    if not p then return nil end
    -- (son chemin vidé : il ne t'emmène nulle part tant qu'il ne reprend pas)
    if key == Goals.Active() and Goals.Emptied() then return nil end
    if type(p.Current) == "function" then
        local ok, step = pcall(p.Current)
        if ok and type(step) == "table" and step.label then return step.label, step.point end
    end
    if type(p.Preview) == "function" then
        local ok, label, point = pcall(p.Preview)
        if ok and label then return label, point end
    end
    return nil
end

-- (2.3.4, demandé par le joueur) Métiers, Équipement et Raid n'ont rien à
-- voir avec les quêtes : leurs repères s'effacent de la carte, de la minimap et
-- des PNJ (les calques Quêtes le testent) ; le réglage questIcons n'est pas touché
local QUIET = { craft = true, gear = true, raid = true }
function Goals.HidesQuests()
    return QUIET[Goals.Active()] == true
end

-- Un fournisseur prévient que ses étapes ont bougé
function Goals.Changed()
    ns.Fire("GOAL_STEPS")
end

-- Le nom d'un objectif, dans la langue du jeu
function Goals.Name(key)
    local p = providers[key or Goals.Active()]
    return p and ns.L[p.label] or ""
end

-- Son signe, son état en direct, l'onglet de ses réglages (Tes objectifs)
function Goals.Glyph(key)
    local p = providers[key or Goals.Active()]
    return p and p.glyph or ns.DOT
end

-- (2.3.5, décision du 5 décembre) Un objectif fini reste choisi : il le dit,
-- « C'est fait », sans repasser à Aucun. Fini : son fournisseur le dit (Done)
function Goals.Done(key)
    local p = providers[key or Goals.Active()]
    if not (p and p.Done) then return false end
    local ok, done = pcall(p.Done)
    return ok and done == true
end

function Goals.Status(key)
    local p = providers[key or Goals.Active()]
    if not (p and p.Status) then return "" end
    local ok, text = pcall(p.Status)
    text = ok and text or ""
    if Goals.Done(key) then text = ns.L.GOAL_ST_DONE:format(text) end
    return text
end

function Goals.Settings(key)
    local p = providers[key or Goals.Active()]
    return p and p.settings or nil
end

-- (2.3.4) A-t-il de quoi se régler : un onglet de /mmir ou son propre écran
-- (Métiers, Donjon, Raid, Équipement n'ont que leur écran) ? Le bouton
-- « Régler › » de Tes objectifs et du menu du suivi se montre alors
function Goals.HasSettings(key)
    local p = providers[key or Goals.Active()]
    return p ~= nil and (p.settings ~= nil or type(p.OpenSettings) == "function")
end

-- « Régler › » : l'écran de l'objectif s'il en a un (OpenSettings : l'écran
-- Niveau du Guide, 1.14.0), sinon l'onglet de /mmir qui le règle
local function OpenSettingsNow(key)
    local p = providers[key or Goals.Active()]
    if p and p.OpenSettings then
        local ok = pcall(p.OpenSettings)
        if ok then return end
    end
    local tab = Goals.Settings(key)
    if tab and ns.UI and ns.UI.Show then ns.UI.Show(tab) end
end

-- (à la manette, carte fermée, l'écran ne se jouerait pas : la manette n'est
-- prise que carte ouverte. Le pied du suivi fait donc ouvrir la carte par le
-- jeu (UI/MapOpener.lua, Tracker.lua FootOpensMap), et l'écran se pose
-- par-dessus une fois la carte posée ; la carte fermée (un combat), l'écran
-- s'ouvre tel quel, pour la souris. Jamais ToggleWorldMap depuis l'addon.)
function Goals.OpenSettings(key)
    key = key or Goals.Active()
    if ns.PadUI and ns.PadUI() and ns.MapShown() and ns.MapOpener then
        ns.MapOpener.After(function() OpenSettingsNow(key) end)
        return
    end
    OpenSettingsNow(key)
end

-- Sa couleur : r, g, b
function Goals.Color(key)
    local p = providers[key or Goals.Active()]
    local c = p and p.color or providers.none.color
    return c[1], c[2], c[3]
end

---------------------------------------------------------------------------
-- Son chemin vidé (2.7.2, demandé par le joueur : « Vider » enlève tout) :
-- l'objectif reste choisi, mais ses étapes quittent ton chemin ; la Boussole,
-- Ta route, le calque Ton chemin et le suivi n'en ont plus, aucun trajet n'y
-- part. « Reprendre le chemin » (Path.Resume), un circuit lancé, ou un autre
-- objectif les remettent. Gardé par personnage (ns.char.pathEmptied : la clé
-- de l'objectif vidé), jusqu'à ce qu'il reprenne
---------------------------------------------------------------------------
-- (ce que l'objectif ne dit plus, son chemin vidé : ses étapes et ce qui les décrit)
local EMPTIED = { Current = true, Steps = true, Quests = true, Place = true, Progress = true, Why = true,
    Here = true, Remaining = true, LevelAt = true, NextZone = true, StepInfo = true, History = true,
    Skip = true, Go = true }

function Goals.Emptied()
    local e = ns.char and ns.char.pathEmptied
    return e ~= nil and e == Goals.Active()
end

function Goals.Empty(on)
    if not ns.char then return end
    local key = on and Goals.Active() or nil
    if ns.char.pathEmptied == key then return end
    ns.char.pathEmptied = key
    ns.Fire("GOAL_STEPS")
end

-- Une fonction du fournisseur actif, sous pcall (un module ne doit pas
-- casser le cœur) ; rend son résultat ou nil
function Goals.Call(name, ...)
    if EMPTIED[name] and Goals.Emptied() then return nil end
    local p = providers[Goals.Active()]
    local fn = p and p[name]
    if type(fn) ~= "function" then return nil end
    -- (toutes ses valeurs : Place rend l'étape et leur nombre)
    local results = { pcall(fn, ...) }
    if not results[1] then
        if geterrorhandler then geterrorhandler()(results[2]) end
        return nil
    end
    return unpack(results, 2, table.maxn(results))
end

-- (le module Guide inscrit son objectif en s'inscrivant lui-même)
ns.On("MODULES", function(key)
    if key ~= "guide" then return end
    local G = ns.Modules.Get("guide")
    if G and G.Goal then Goals.Register("level", G.Goal) end
end)

-- Au démarrage (1.16.0, Réglages › Objectifs) : « Aucun » le veut à chaque
-- connexion ; sinon, le dernier objectif revient. Une connexion seulement : un
-- /reload garde l'objectif en cours (PLAYER_ENTERING_WORLD dit lequel des deux)
local startup = CreateFrame("Frame")
startup:RegisterEvent("PLAYER_ENTERING_WORLD")
startup:SetScript("OnEvent", function(self, _, isLogin)
    self:UnregisterEvent("PLAYER_ENTERING_WORLD")
    -- (un client qui ne le dirait pas : comme avant, à chaque fois)
    if isLogin == false then return end
    if not (ns.db and ns.char) or ns.db.options.goalStart ~= "none" then return end
    Goals.Active()
    if ns.char.goal == nil then return end
    ns.char.goal = nil
    ns.Fire("GOAL", "none")
end)
