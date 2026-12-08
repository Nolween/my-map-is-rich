-- L'objectif Raid (2.3.0, maquette « Raid ») : préparer un raid, ta liste de
-- courses.
--   le raid visé      les raids de la carte (Goals/DungeonData.lua, d.raid)
--   ta liste          d'abord les préréglages de ta classe et de ta
--                     spécialisation (ci-dessous : des consommables du jeu, par
--                     soirée), plus ceux du raid (les protections contre son
--                     école de magie) ; tu ajoutes, retires, règles les
--                     quantités : gardée par raid, ns.char.raidGoal.lists[raid]
--   les soirées       la liste vaut pour une soirée ; « Soirées à couvrir » la
--                     multiplie
--   ce que tu as      sacs et banque (GetItemCount)
--   où l'avoir        toi-même, si un de tes métiers lus sait le faire
--                     (MyMapIsRich_Crafts/Crafts.lua) ; un marchand, un monstre, un coffre
--                     (MyMapIsRich_Crafts/Data/Crafts.lua) ; l'hôtel des ventes, au prix relevé
--                     (Goals/Prices.lua, qui relève aussi ta liste)
-- Les étapes de l'objectif : les sources de ce qui manque, de la plus proche à
-- la plus loin. Le choix : ns.char.raidGoal = { raid, nights, lists }.
local _, root = ...
local ns = root.Plus
local GetItemInfo = ns.Item.Info
local GetItemCount = ns.Item.Count
local L = ns.L

local RG = {}
ns.RaidGoal = RG

local COLOR = { 1, 0.6, 0.25 }           -- #ff9a40, la couleur de l'objectif dans les maquettes
local MAX_STEPS = 12

-- Les consommables, par usage : { objet, par soirée }
local SETS = {
    caster = { { 13512, 1 }, { 13454, 1 }, { 13444, 5 }, { 20749, 1 }, { 18254, 5 } },
    fire = { { 21546, 1 } }, frost = { { 17708, 1 } }, shadow = { { 9264, 1 } },
    healer = { { 13511, 1 }, { 20007, 1 }, { 13444, 6 }, { 20748, 1 }, { 13931, 5 }, { 20520, 3 } },
    strength = { { 9206, 1 }, { 12451, 1 }, { 12820, 1 }, { 18262, 1 }, { 20452, 5 }, { 13446, 3 } },
    agility = { { 13452, 1 }, { 18262, 1 }, { 13928, 5 }, { 13446, 3 } },
    hunter = { { 13452, 1 }, { 13928, 5 }, { 13446, 3 }, { 13444, 3 } },
    tank = { { 13510, 1 }, { 13445, 1 }, { 13455, 1 }, { 20004, 1 }, { 21023, 5 }, { 13446, 5 } },
    rage = { { 13442, 3 } },
}
-- [classe] = { arbre 1, arbre 2, arbre 3 } : les jeux qui s'additionnent
local PRESETS = {
    WARRIOR = { { "strength", "rage" }, { "strength", "rage" }, { "tank" } },
    PALADIN = { { "healer" }, { "tank" }, { "strength" } },
    HUNTER = { { "hunter" }, { "hunter" }, { "hunter" } },
    ROGUE = { { "agility" }, { "agility" }, { "agility" } },
    PRIEST = { { "healer" }, { "healer" }, { "caster", "shadow" } },
    SHAMAN = { { "caster" }, { "strength" }, { "healer" } },
    MAGE = { { "caster" }, { "caster", "fire" }, { "caster", "frost" } },
    WARLOCK = { { "caster", "shadow" }, { "caster", "shadow" }, { "caster", "shadow" } },
    DRUID = { { "caster" }, { "agility" }, { "healer" } },
}
-- [raid, son mapID d'instance] = les protections qu'il demande
local RAID_EXTRA = {
    [409] = { { 13457, 2 } }, [249] = { { 13457, 2 } }, [469] = { { 13457, 1 } },
    [531] = { { 13458, 2 } }, [509] = { { 13458, 1 } }, [533] = { { 13459, 1 }, { 13456, 1 } },
}
-- Tous les objets qu'on peut ajouter (la recherche de l'écran)
RG.CATALOG = {}
do
    local seen = {}
    local function Add(list) for _, x in ipairs(list) do if not seen[x[1]] then seen[x[1]] = true; RG.CATALOG[#RG.CATALOG + 1] = x[1] end end end
    for _, s in pairs(SETS) do Add(s) end
    for _, s in pairs(RAID_EXTRA) do Add(s) end
    for _, id in ipairs({ 13456, 13458, 13459, 13461, 13462, 5634, 3387, 9030, 18253, 9187, 13453, 20079, 21151, 15993, 18641,
        8412, 8410, 8411, 8423, 8424, 9179, 13443, 3928, 9155, 6049, 6048, 14530, 12662, 12404, 12643, 12460 }) do
        if not seen[id] then seen[id] = true; RG.CATALOG[#RG.CATALOG + 1] = id end
    end
end

local function Choice()
    if not ns.char then return { lists = {} } end
    ns.char.raidGoal = ns.char.raidGoal or {}
    local c = ns.char.raidGoal
    c.lists = c.lists or {}
    return c
end

-- Les raids de la carte : { d }, par niveau
function RG.Raids()
    local out = {}
    local D = ns.DungeonPlan
    for _, d in ipairs(D and D.List() or {}) do
        if d.raid then out[#out + 1] = d end
    end
    table.sort(out, function(a, b)
        if (a.lo or 60) ~= (b.lo or 60) then return (a.lo or 60) < (b.lo or 60) end
        return (a.name or "") < (b.name or "")
    end)
    return out
end

function RG.Chosen()
    local c = Choice()
    if not c.raid then
        local first = RG.Raids()[1]
        c.raid = first and first.mapID
    end
    return c.raid and ns.DungeonPlan and ns.DungeonPlan.Find(c.raid) or nil
end

function RG.Choose(mapID) Choice().raid = mapID; RG.Changed() end
function RG.Nights() return math.max(1, Choice().nights or 1) end
function RG.SetNights(n) Choice().nights = math.max(1, math.min(5, n)); RG.Changed() end

-- Ta spécialisation (l'arbre le plus rempli : MyMapIsRich_Gear/Gear.lua) et son nom
local function Tree()
    local GG = ns.GearGoal
    local sp = GG and GG.Spec()
    return sp and sp.tree or 1, sp and sp.name or ""
end
function RG.Role() local _, name = Tree(); return name end

-- Les préréglages de ta classe et de ta spécialisation, plus ceux du raid
local function Preset(mapID)
    local _, class = UnitClass("player")
    local tree = Tree()
    local out, at = {}, {}
    local function Add(list)
        for _, x in ipairs(list or {}) do
            if at[x[1]] then out[at[x[1]]][2] = out[at[x[1]]][2] + x[2]
            else out[#out + 1] = { x[1], x[2] }; at[x[1]] = #out end
        end
    end
    for _, name in ipairs((PRESETS[class] or {})[tree] or {}) do Add(SETS[name]) end
    Add(RAID_EXTRA[mapID])
    return out
end

-- Ta liste pour ce raid (les préréglages la première fois) : { { objet, par soirée } }
function RG.List()
    local d = RG.Chosen()
    if not d then return {} end
    local c = Choice()
    if not c.lists[d.mapID] then c.lists[d.mapID] = Preset(d.mapID) end
    return c.lists[d.mapID]
end

function RG.Add(item)
    local list = RG.List()
    for _, x in ipairs(list) do if x[1] == item then return false end end
    list[#list + 1] = { item, 1 }
    RG.Changed()
    return true
end

function RG.Remove(item)
    local list = RG.List()
    for i, x in ipairs(list) do
        if x[1] == item then
            table.remove(list, i)
            RG.Changed()
            return
        end
    end
end

function RG.SetCount(item, n)
    for _, x in ipairs(RG.List()) do
        if x[1] == item then x[2] = math.max(1, math.min(40, n)) end
    end
    RG.Changed()
end

-- Les préréglages remis (la liste de ce raid repart de zéro)
function RG.Reset()
    local d = RG.Chosen()
    if d then Choice().lists[d.mapID] = Preset(d.mapID) end
    RG.Changed()
end

local function Have(item) return GetItemCount and GetItemCount(item, true) or 0 end

-- Ce qu'il faut pour les soirées choisies : { { item, need, have } }
function RG.Needs()
    local out = {}
    local nights = RG.Nights()
    for _, x in ipairs(RG.List()) do
        out[#out + 1] = { item = x[1], per = x[2], need = x[2] * nights, have = Have(x[1]) }
    end
    return out
end

-- Combien d'objets de ta liste sont prêts (tu en as assez), sur combien
function RG.Ready()
    local ready, needs = 0, RG.Needs()
    for _, x in ipairs(needs) do if x.have >= x.need then ready = ready + 1 end end
    return ready, #needs
end

function RG.Missing()
    local n = 0
    for _, x in ipairs(RG.Needs()) do if x.have < x.need then n = n + 1 end end
    return n
end

function RG.Watched(item)
    local c = ns.char and ns.char.raidGoal
    local d = c and c.raid
    local list = d and c.lists and c.lists[d]
    for _, x in ipairs(list or {}) do if x[1] == item then return true end end
    return false
end

-- Le coût de ce qui manque, au prix relevé : cuivre, et combien sans prix
function RG.Shopping()
    local copper, unknown = 0, 0
    local P = ns.Prices
    for _, n in ipairs(RG.Needs()) do
        local missing = n.need - n.have
        if missing > 0 then
            local u = P and P.Get(n.item)
            if u then copper = copper + u * missing else unknown = unknown + 1 end
        end
    end
    return copper, unknown
end

-- Un de tes métiers lus sait-il le faire ? Son nom
local function MadeBy(item)
    for _, p in pairs(ns.char and ns.char.crafts or {}) do
        for _, rec in pairs(p.recipes or {}) do
            if rec.o == item and rec.l then return p.name end
        end
    end
end

-- Où l'avoir : toi-même, puis les sources des composants (MyMapIsRich_Crafts/Crafts.lua : marchand, monstre, coffre, hôtel des ventes)
function RG.Sources(item)
    local out = {}
    local prof = MadeBy(item)
    if prof then out[1] = { kind = "self", name = prof, where = L.RAID_SELF:format(prof), secs = 0 } end
    local CG = ns.CraftGoal
    for _, s in ipairs(CG and CG.Sources(item) or {}) do out[#out + 1] = s end
    return out
end

---------------------------------------------------------------------------
-- Les étapes et le fournisseur
---------------------------------------------------------------------------
local cache
local function Forget() cache = nil end

function RG.Changed()
    Forget()
    ns.Fire("RAID")
    if ns.Goals and ns.Goals.Active() == "raid" then ns.Goals.Changed() end
end

local function Skipped(item) return ns.char and ns.char.raidSkip and ns.char.raidSkip[item] end
function RG.SkipKey(item)
    if not ns.char then return end
    ns.char.raidSkip = ns.char.raidSkip or {}
    ns.char.raidSkip[item] = true
    RG.Changed()
end

function RG.Steps()
    if cache then return cache end
    local out = {}
    for _, n in ipairs(RG.Needs()) do
        local missing = n.need - n.have
        if missing > 0 and not Skipped(n.item) then
            for _, s in ipairs(RG.Sources(n.item)) do
                if s.point then
                    local name = GetItemInfo(n.item) or ("#" .. n.item)
                    out[#out + 1] = { kind = "go", label = L.RAID_STEP:format(name, missing), point = s.point, key = n.item,
                        item = n.item, where = s.where, secs = s.secs, source = s }
                    break
                end
            end
        end
    end
    table.sort(out, function(a, b) return (a.secs or math.huge) < (b.secs or math.huge) end)
    for i, st in ipairs(out) do
        if i > MAX_STEPS then out[i] = nil else st.index, st.current = i, i == 1 end
    end
    cache = out
    return out
end

function RG.MakeGoal()
    if ns.char and ns.char.raidSkip then wipe(ns.char.raidSkip) end
    Forget()
    if ns.Goals then ns.Goals.Set("raid") end
end

local Provider = {
    label = "GOAL_RAID",
    color = COLOR,
    glyph = "diamond",
    Available = function() return ns.DungeonPlan ~= nil end,
    Steps = function() return RG.Steps() end,
    Current = function() return RG.Steps()[1] end,
    Skip = function()
        local st = RG.Steps()[1]
        if st then RG.SkipKey(st.key) end
    end,
    Place = function()
        local n = #RG.Steps()
        if n > 0 then return 1, n end
    end,
    Title = function()
        local d = RG.Chosen()
        return d and L.RAID_TITLE:format(d.name) or L.GOAL_RAID
    end,
    -- (2.3.5 : fini quand rien ne manque à ta liste)
    Done = function()
        if not RG.Chosen() then return false end
        local ready, n = RG.Ready()
        return n > 0 and ready >= n
    end,
    Status = function()
        local d = RG.Chosen()
        if not d then return L.RAID_ST_NONE end
        return L.RAID_ST:format(d.name, RG.Missing())
    end,
    OpenSettings = function()
        if ns.RaidScreen then ns.RaidScreen.Open() else error("no screen") end
    end,
}
ns.Goals.Register("raid", Provider)

local soon = false
local function Soon()
    if soon then return end
    soon = true
    C_Timer.After(0.5, function()
        soon = false
        RG.Changed()
    end)
end
local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "BAG_UPDATE_DELAYED")
events:SetScript("OnEvent", function()
    if ns.Goals and ns.Goals.Active() == "raid" then Soon() end
end)
ns.On("PRICES", function(id) if RG.Watched(id) then Soon() end end)
ns.On("CRAFTS", Forget)
