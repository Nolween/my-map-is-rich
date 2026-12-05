-- Les objectifs (1.9.0, le moteur de la 2.0) : ce que le joueur veut faire en
-- ce moment. Un personnage a au plus un objectif actif ; son chemin d'étapes
-- (Path/Path.lua) le suit. La 1.9.0 en a deux :
--   none    aucun objectif (pas d'étapes)
--   level   Niveau · montée guidée : le circuit du Guide, donné par le module
--           MyMapIsRich_Guide (son champ Goal, Module.lua) ; sans le module,
--           ou sans circuit lancé, il n'est pas là
-- La fenêtre pour en choisir un vient en 1.10.0 ; pour l'instant, lancer un
-- circuit du Guide met « level », l'arrêter ou le finir remet « none ».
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
}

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

-- L'objectif actif (sa clé). Celui qui est gardé s'il est là ; sinon, un
-- circuit du Guide en cours (une sauvegarde d'avant la 1.9.0) donne « level »
function Goals.Active()
    local key = ns.char and ns.char.goal
    if key and Available(key) then return key end
    if Available("level") then return "level" end
    return "none"
end

-- Changer d'objectif (« none » : aucun)
function Goals.Set(key)
    if not ns.char then return end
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
