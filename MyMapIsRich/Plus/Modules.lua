-- Les modules de My Map Is Rich : des sous-addons rangés sous lui dans la
-- liste des AddOns (comme ceux de My Guild Is Rich), qu'on décoche si on n'en
-- veut pas. Un module décoché n'est pas chargé : rien de lui à l'écran, ni ses
-- données en mémoire. Le cœur ne l'appelle que par ce registre.
--   MyMapIsRich_Guide   le guide de montée de niveau, de 1 à 60 (« guide »)
-- Un module atteint le cœur par le global MyMapIsRich (son .Plus, l'espace de
-- noms de l'addon : Plus/Init.lua) et s'inscrit en se chargeant (son
-- Module.lua) avec ce qu'il offre au cœur :
--   ns.Modules.Register("guide", { Toggle = ..., MapButton = { ... }, ... })
--   MO.Enabled(key)      chargé et inscrit
--   MO.Get(key)          ce qu'il offre au cœur (nil s'il n'est pas là)
--   MO.State(key)        "on" (chargé), "next" (coché, au prochain
--                        rechargement), "off" (décoché), "missing" (absent)
--   MO.SetEnabled(key, on) le coche ou le décoche pour ce personnage ; vrai
--                        s'il faut recharger l'interface pour que ce soit fait
-- (Un module qui arrive : l'avis « MODULES », sa clé en argument.)
local _, root = ...
local ns = root.Plus

local MO = {}
ns.Modules = MO

-- (la clé d'un module -> le nom de son dossier)
MO.LIST = { guide = "MyMapIsRich_Guide" }

local loaded = {}

function MO.Register(key, api)
    if not MO.LIST[key] then return end
    loaded[key] = api or {}
    ns.Fire("MODULES", key)
end

function MO.Enabled(key) return loaded[key] ~= nil end
function MO.Get(key) return loaded[key] end

-- (une fonction des addons : celle de C_AddOns, sinon l'ancienne globale)
local function AddOnFn(name)
    return (C_AddOns and C_AddOns[name]) or _G[name]
end

function MO.State(key)
    local folder = MO.LIST[key]
    if not folder then return "missing" end
    if loaded[key] then return "on" end
    local info = AddOnFn("GetAddOnInfo")
    if info then
        local ok, _, _, _, _, reason = pcall(info, folder)
        if ok and reason == "MISSING" then return "missing" end
    end
    -- (sans nom de personnage : celui qui joue ; voir le nom complet sur Forever)
    local state = AddOnFn("GetAddOnEnableState")
    if state then
        local ok, s = pcall(state, folder)
        if ok and type(s) == "number" then return s > 0 and "next" or "off" end
    end
    return "off"
end

function MO.SetEnabled(key, on)
    local folder = MO.LIST[key]
    if not folder or MO.State(key) == "missing" then return false end
    local fn = AddOnFn(on and "EnableAddOn" or "DisableAddOn")
    if fn then pcall(fn, folder) end
    ns.Fire("MODULES", key)
    -- (chargé et coupé, ou coché et pas encore chargé : à recharger)
    return (loaded[key] ~= nil) ~= (on and true or false)
end
