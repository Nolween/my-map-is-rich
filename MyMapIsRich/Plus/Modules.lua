-- Les modules de My Map Is Rich : des sous-addons rangés sous lui dans la
-- liste des AddOns (comme ceux de My Guild Is Rich), qu'on décoche si on n'en
-- veut pas. Un module décoché n'est pas chargé : rien de lui à l'écran, ni ses
-- données en mémoire. Le cœur ne l'appelle que par ce registre, ou par ce que
-- le module a inscrit lui-même (son objectif : ns.Goals.Register ; son écran :
-- ns.ObjectiveScreens.Register), toujours sous garde.
--   MyMapIsRich_Guide      la montée guidée, de 1 à 60 (« guide », 1.5.0)
--   MyMapIsRich_Dungeons   l'objectif Donjon (« dungeon », 3.0.0)
--   MyMapIsRich_Raids      l'objectif Raid (« raid », 3.0.0)
--   MyMapIsRich_Crafts     l'objectif Métiers et l'Atelier (« craft », 3.0.0)
--   MyMapIsRich_Gear       l'objectif Équipement (« gear », 3.0.0)
--   MyMapIsRich_Gathering  le calque Récolte, carte et minimap (« gather », 3.0.0)
-- Un module atteint le cœur par le global MyMapIsRich (son .Plus, l'espace de
-- noms de l'addon : Plus/Init.lua) et s'inscrit en se chargeant (son
-- Module.lua) avec ce qu'il offre au cœur :
--   ns.Modules.Register("guide", { Toggle = ..., Body = { ... }, ... })
--   MO.ORDER             les modules, dans l'ordre où on les montre : { key,
--                        folder, goal (la clé de son objectif, ou nil), icon,
--                        label, desc (clés L) }
--   MO.Enabled(key)      chargé et inscrit
--   MO.Get(key)          ce qu'il offre au cœur (nil s'il n'est pas là)
--   MO.State(key)        "on" (chargé), "next" (coché, au prochain
--                        rechargement), "off" (décoché), "missing" (absent)
--   MO.SetEnabled(key, on) le coche ou le décoche pour ce personnage ; vrai
--                        s'il faut recharger l'interface pour que ce soit fait
--   MO.Pending()         vrai si un module coché ou décoché attend un rechargement
--   MO.Off()             les modules présents mais pas chargés (leurs entrées)
--   MO.Name(key)         son nom, traduit
--   MO.Say(key)          dit dans la discussion qu'il est décoché (ou absent)
-- (Un module qui arrive : l'avis « MODULES », sa clé en argument.)
local _, root = ...
local ns = root.Plus

local MO = {}
ns.Modules = MO

local I = "Interface\\Icons\\"
MO.ORDER = {
    { key = "guide", folder = "MyMapIsRich_Guide", goal = "level", icon = I .. "Spell_Holy_HolyBolt",
        label = "MODULE_GUIDE", desc = "MODULE_GUIDE_DESC" },
    { key = "dungeon", folder = "MyMapIsRich_Dungeons", goal = "dungeon", icon = I .. "INV_Misc_Bone_HumanSkull_01",
        label = "MODULE_DUNGEON", desc = "MODULE_DUNGEON_DESC" },
    { key = "raid", folder = "MyMapIsRich_Raids", goal = "raid", icon = I .. "INV_Misc_Head_Dragon_01",
        label = "MODULE_RAID", desc = "MODULE_RAID_DESC" },
    { key = "craft", folder = "MyMapIsRich_Crafts", goal = "craft", icon = I .. "Trade_BlackSmithing",
        label = "MODULE_CRAFT", desc = "MODULE_CRAFT_DESC" },
    { key = "gear", folder = "MyMapIsRich_Gear", goal = "gear", icon = I .. "INV_Chest_Plate06",
        label = "MODULE_GEAR", desc = "MODULE_GEAR_DESC" },
    { key = "gather", folder = "MyMapIsRich_Gathering", icon = I .. "Trade_Mining",
        label = "MODULE_GATHER", desc = "MODULE_GATHER_DESC" },
}

-- (la clé d'un module -> le nom de son dossier)
MO.LIST = {}
local byKey = {}
for _, m in ipairs(MO.ORDER) do
    MO.LIST[m.key] = m.folder
    byKey[m.key] = m
end

local loaded = {}
-- (ceux dont l'état a changé depuis le chargement : à recharger)
local changed = {}

function MO.Register(key, api)
    if not MO.LIST[key] then return end
    loaded[key] = api or {}
    ns.Fire("MODULES", key)
end

function MO.Enabled(key) return loaded[key] ~= nil end
function MO.Get(key) return loaded[key] end
function MO.Info(key) return byKey[key] end

-- (une fonction des addons : celle de C_AddOns, sinon l'ancienne globale)
local function AddOnFn(name)
    return (C_AddOns and C_AddOns[name]) or _G[name]
end

function MO.State(key)
    local folder = MO.LIST[key]
    if not folder then return "missing" end
    local info = AddOnFn("GetAddOnInfo")
    if info then
        local ok, _, _, _, _, reason = pcall(info, folder)
        if ok and reason == "MISSING" then return "missing" end
    end
    -- (sans nom de personnage : celui qui joue ; voir le nom complet sur Forever)
    local on
    local state = AddOnFn("GetAddOnEnableState")
    if state then
        local ok, s = pcall(state, folder)
        if ok and type(s) == "number" then on = s > 0 end
    end
    if loaded[key] then
        -- (chargé, puis décoché : il s'en va au prochain rechargement)
        if on == false then return "off" end
        return "on"
    end
    return on and "next" or "off"
end

function MO.SetEnabled(key, on)
    local folder = MO.LIST[key]
    if not folder or MO.State(key) == "missing" then return false end
    local fn = AddOnFn(on and "EnableAddOn" or "DisableAddOn")
    if fn then pcall(fn, folder) end
    -- (chargé et coupé, ou coché et pas encore chargé : à recharger)
    local reload = (loaded[key] ~= nil) ~= (on and true or false)
    changed[key] = reload or nil
    ns.Fire("MODULES", key)
    return reload
end

function MO.Pending() return next(changed) ~= nil end

-- Les modules présents mais pas chargés (décochés, ou cochés à l'instant)
function MO.Off()
    local out = {}
    for _, m in ipairs(MO.ORDER) do
        if not loaded[m.key] and MO.State(m.key) ~= "missing" then out[#out + 1] = m end
    end
    return out
end

function MO.Name(key)
    local m = byKey[key]
    return m and (ns.L[m.label] or m.label) or key
end

-- Une commande qui demande un module qui n'est pas là : on le dit
function MO.Say(key)
    local missing = MO.State(key) == "missing"
    ns.Print((missing and ns.L.MODULE_MISSING_SAY or ns.L.MODULE_OFF_SAY):format(MO.Name(key)))
end
