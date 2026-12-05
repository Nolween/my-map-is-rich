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
--   none    aucun objectif : après un circuit fini ou arrêté ; le panneau
--           propose quoi faire (le Guide), sinon la liste des quêtes
-- Lancer un circuit du Guide met « level » ; le finir ou l'arrêter remet
-- « none » (seulement si « level » était l'objectif).
--
-- Un fournisseur d'objectif est une table :
--   label        la clé du nom dans les Locales (GOAL_…)
--   color        { r, g, b } : sa couleur (une couleur à sens, fixe)
--   Available()  vrai s'il peut être actif maintenant
--   Steps()      ses étapes à venir, dans l'ordre (la forme : Path/Path.lua)
--   Current()    l'étape en cours, ou nil
--   Skip()       passer l'étape en cours
--   Go(index)    faire de l'étape index l'étape en cours
-- L'objectif actif est gardé par personnage (ns.char.goal). Évènements :
-- « GOAL » (clé) quand il change, « GOAL_STEPS » quand ses étapes bougent.
local _, root = ...
local ns = root.Plus

local Goals = {}
ns.Goals = Goals

local providers = {
    none = { label = "GOAL_NONE", color = { 0.6, 0.6, 0.6 } },
    free = { label = "GOAL_FREE", color = { 1, 0.82, 0 } },
}

-- Les objectifs que l'on choisit, dans l'ordre de la fenêtre « Tes objectifs »
-- (Métiers, Donjon, Raid, Équipement viendront : FEUILLE_DE_ROUTE.md)
Goals.ORDER = { "level", "free" }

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
        if ns.char.goal == nil then
            local first = FirstGoal()
            ns.char.goal = first ~= "none" and first or nil
        end
    end
    local key = ns.char.goal or "none"
    if Available(key) then return key end
    return "free"
end

-- Changer d'objectif (« none » : aucun)
function Goals.Set(key)
    if not ns.char then return end
    Goals.Active()
    if key == "none" then key = nil end
    if key and not providers[key] then return end
    if ns.char.goal == key then return end
    ns.char.goal = key
    ns.Fire("GOAL", key or "none")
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

-- Sa couleur : r, g, b
function Goals.Color(key)
    local p = providers[key or Goals.Active()]
    local c = p and p.color or providers.none.color
    return c[1], c[2], c[3]
end

-- Une fonction du fournisseur actif, sous pcall (un module ne doit pas
-- casser le cœur) ; rend son résultat ou nil
function Goals.Call(name, ...)
    local p = providers[Goals.Active()]
    local fn = p and p[name]
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn, ...)
    if not ok then
        if geterrorhandler then geterrorhandler()(result) end
        return nil
    end
    return result
end

-- (le module Guide inscrit son objectif en s'inscrivant lui-même)
ns.On("MODULES", function(key)
    if key ~= "guide" then return end
    local G = ns.Modules.Get("guide")
    if G and G.Goal then Goals.Register("level", G.Goal) end
end)
