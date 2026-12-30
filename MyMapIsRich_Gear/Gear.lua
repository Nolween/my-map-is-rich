-- L'objectif Équipement (2.1.0, maquette « Equipement ») : ta meilleure
-- amélioration, et où l'avoir.
--   ce que tu portes      GetInventoryItemLink, ses caractéristiques par
--                         GetItemStats (celles du lien : un « … de l'Ours » compte)
--   ta spécialisation     l'arbre de talents le plus rempli (sinon celui qu'on
--                         suppose en montant : MyMapIsRich_Gear/GearWeights.lua)
--   ce qui va à un        les armes et armures de la base (MyMapIsRich_Gear/Data/Gear.lua,
--   emplacement           tirée de QuestieDB) que ta classe peut porter, autour
--                         de ton niveau ; leur emplacement vient du jeu
--                         (GetItemInfoInstant, sans attendre le serveur), leurs
--                         caractéristiques aussi, une fois l'objet chargé
--   le gain               (score de l'objet − score de ce qu'il remplace) / score
--                         de tout ce que tu portes, en % : ▲▲ ≥ 5, ▲ > 0,5, = , ▼
--   où l'avoir            une quête (sûre) avant un marchand, l'hôtel des
--                         ventes (2.1.2 : un prix relevé, Goals/Prices.lua), un
--                         donjon, un monstre, un objet du monde, puis le butin
--                         du monde ; le plus proche de toi dans chaque sorte
--   ta liste ★            ns.char.gearWish = { objet, ... } : ses objets que tu
--                         n'as pas encore sont les étapes de l'objectif (du plus
--                         proche au plus loin)
-- Les chances de butin ne sont pas connues (QuestieDB ne les garde pas pour
-- Forever) ; l'artisanat viendra avec les Métiers.
local _, root = ...
local ns = root.Plus
local GetItemInfo = ns.Item.Info
local GetItemCount = ns.Item.Count
local GetItemStats = ns.Item.Stats
local L = ns.L

local GG = {}
ns.GearGoal = GG

local COLOR = { 0.29, 0.64, 1 }          -- #4aa3ff, la couleur de l'objectif dans les maquettes
local MAX_STEPS = 12
GG.BIG, GG.SMALL = 5, 0.5                -- %, les seuils des flèches

local function W() return ns.GearWeights end
local function Level() return UnitLevel("player") or 1 end
local function Class() local _, c = UnitClass("player"); return c end

---------------------------------------------------------------------------
-- Les emplacements, dans l'ordre de la maquette (leurs noms viennent du jeu)
---------------------------------------------------------------------------
GG.SLOTS = {
    { key = "head", inv = { 1 }, label = "HEADSLOT", locs = { INVTYPE_HEAD = true } },
    { key = "neck", inv = { 2 }, label = "NECKSLOT", locs = { INVTYPE_NECK = true } },
    { key = "shoulder", inv = { 3 }, label = "SHOULDERSLOT", locs = { INVTYPE_SHOULDER = true } },
    { key = "back", inv = { 15 }, label = "BACKSLOT", locs = { INVTYPE_CLOAK = true } },
    { key = "chest", inv = { 5 }, label = "CHESTSLOT", locs = { INVTYPE_CHEST = true, INVTYPE_ROBE = true } },
    { key = "wrist", inv = { 9 }, label = "WRISTSLOT", locs = { INVTYPE_WRIST = true } },
    { key = "hands", inv = { 10 }, label = "HANDSSLOT", locs = { INVTYPE_HAND = true } },
    { key = "waist", inv = { 6 }, label = "WAISTSLOT", locs = { INVTYPE_WAIST = true } },
    { key = "legs", inv = { 7 }, label = "LEGSSLOT", locs = { INVTYPE_LEGS = true } },
    { key = "feet", inv = { 8 }, label = "FEETSLOT", locs = { INVTYPE_FEET = true } },
    { key = "finger", inv = { 11, 12 }, label = "FINGER0SLOT", locs = { INVTYPE_FINGER = true } },
    { key = "trinket", inv = { 13, 14 }, label = "TRINKET0SLOT", locs = { INVTYPE_TRINKET = true } },
    { key = "main", inv = { 16 }, label = "MAINHANDSLOT",
        locs = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_2HWEAPON = true } },
    { key = "off", inv = { 17 }, label = "SECONDARYHANDSLOT",
        locs = { INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true } },
    { key = "ranged", inv = { 18 }, label = "RANGEDSLOT",
        locs = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true, INVTYPE_RELIC = true } },
}
local SLOT = {}
for _, s in ipairs(GG.SLOTS) do SLOT[s.key] = s end
-- (les classes qui portent une arme à une main en main gauche)
local DUAL = { WARRIOR = true, ROGUE = true, HUNTER = true }

function GG.SlotName(key)
    local s = SLOT[key]
    local n = s and _G[s.label]
    return type(n) == "string" and n or key
end

---------------------------------------------------------------------------
-- Les objets : leur fiche de la base, leur emplacement, leurs caractéristiques
---------------------------------------------------------------------------
local slotOf                             -- [objet] = clé d'emplacement (une fois)
local bySlot                             -- [clé] = { objet, ... }
local rec = {}                           -- [objet] = { req, ilvl, cls, sub } (lu à la demande)
local stats = {}                         -- [lien] = caractéristiques (GetItemStats)
local pending = {}                       -- [objet] = vrai : demandé au serveur

local function Record(id)
    local r = rec[id]
    if r then return r end
    local s = ns.GearData and ns.GearData[id]
    if not s then return end
    local req, ilvl, cls, sub, drops, objs, vendors, quests = s:match("^(%d+),(%d+),(%d+),(%d+);([^;]*);([^;]*);([^;]*);([^;]*)$")
    if not req then return end
    r = { req = tonumber(req), ilvl = tonumber(ilvl), cls = tonumber(cls), sub = tonumber(sub),
        drops = drops, objs = objs, vendors = vendors, quests = quests }
    rec[id] = r
    return r
end
GG.Record = Record

local function Index()
    if slotOf then return end
    slotOf, bySlot = {}, {}
    for _, s in ipairs(GG.SLOTS) do bySlot[s.key] = {} end
    local info = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not (info and ns.GearData) then return end
    for id in pairs(ns.GearData) do
        local ok, _, _, _, loc = pcall(info, id)
        if ok and loc then
            for _, s in ipairs(GG.SLOTS) do
                if s.locs[loc] then
                    slotOf[id] = s.key
                    local list = bySlot[s.key]
                    list[#list + 1] = id
                    break
                end
            end
        end
    end
end

-- Demander un objet au serveur (son nom, sa qualité, ses caractéristiques)
local function Request(id)
    if pending[id] then return end
    pending[id] = true
    if C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, id)
    else
        GetItemInfo(id)
    end
end
GG.Request = Request

-- Le nom, la qualité, l'icône et le lien d'un objet ; nil s'il n'est pas encore chargé
function GG.Info(id)
    local name, link, quality, _, _, _, _, _, _, icon = GetItemInfo(id)
    if not name then
        Request(id)
        return
    end
    return name, quality or 1, icon, link
end

-- Les caractéristiques d'un lien (GetItemStats), gardées
local function Stats(link)
    if not link then return end
    local t = stats[link]
    if t then return t end
    if not GetItemStats then return end
    local ok, got = pcall(GetItemStats, link)
    -- (rien : l'objet n'est pas encore là ; on redemandera)
    if not (ok and type(got) == "table") then return end
    stats[link] = got
    return got
end
GG.Stats = Stats

-- L'emplacement d'un objet (INVTYPE_…), sans attendre le serveur
local function EquipLoc(id)
    local info = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not info then return end
    local ok, _, _, _, loc = pcall(info, id)
    return ok and loc or nil
end

---------------------------------------------------------------------------
-- Ta spécialisation et ses poids
---------------------------------------------------------------------------
local spec                               -- { tree, name, weights } (gardée)

function GG.Spec()
    if spec then return spec end
    local class = Class()
    local best, tree, name = 0, nil, nil
    local n = GetNumTalentTabs and GetNumTalentTabs() or 0
    for i = 1, n do
        local r = { pcall(GetTalentTabInfo, i) }
        if r[1] then
            -- (1.12 : nom, icône, points ; les clients récents : id, nom, description, icône, points)
            local tName, points
            if type(r[2]) == "string" then tName, points = r[2], r[4] else tName, points = r[3], r[6] end
            if type(points) == "number" and points > best then best, tree, name = points, i, tName end
        end
    end
    if not tree then
        tree = W() and W().DEFAULT_TREE[class] or 1
        local r = { pcall(GetTalentTabInfo, tree) }
        if r[1] then name = type(r[2]) == "string" and r[2] or r[3] end
    end
    local specs = W() and W().SPECS[class]
    spec = { tree = tree, name = type(name) == "string" and name or "", weights = specs and specs[tree] or {} }
    return spec
end

-- Le score d'un lien pour ta spécialisation (role : main, off, ranged)
local function Score(link, role)
    local t = Stats(link)
    if not t then return end
    local w = GG.Spec().weights
    local s = 0
    for k, v in pairs(t) do
        if type(v) == "number" then
            if k == W().DPS_KEY then
                s = s + v * ((role == "ranged" and w.RDPS) or (role == "off" and w.ODPS) or w.DPS or 0)
            else
                s = s + v * (w[k] or 0)
            end
        end
    end
    return s
end
GG.Score = Score

---------------------------------------------------------------------------
-- Ce que tu portes
---------------------------------------------------------------------------
local worn                               -- { [inv] = { id, link, score } }, gardé
local total                              -- le score de tout ce que tu portes

local function Worn()
    if worn then return worn, total end
    worn, total = {}, 0
    for _, s in ipairs(GG.SLOTS) do
        for _, inv in ipairs(s.inv) do
            local link = GetInventoryItemLink("player", inv)
            if link then
                local id = tonumber(link:match("item:(%d+)"))
                local sc = Score(link, s.key == "ranged" and "ranged" or (s.key == "off" and "off" or "main")) or 0
                worn[inv] = { id = id, link = link, score = sc }
                total = total + sc
            end
        end
    end
    return worn, total
end

-- Ce qu'un objet de cet emplacement remplacerait : { id, link, score } (le
-- moins bon des deux anneaux, des deux bijoux), ou nil (vide)
function GG.Replaced(key, twoHand)
    local w = Worn()
    local s = SLOT[key]
    if not s then return end
    local pick
    for _, inv in ipairs(s.inv) do
        local x = w[inv]
        if not x then return nil end             -- (une place vide : rien à remplacer)
        if not pick or x.score < pick.score then pick = x end
    end
    -- (une arme à deux mains remplace aussi la main gauche)
    if pick and twoHand and key == "main" and w[17] then
        return { id = pick.id, link = pick.link, score = pick.score + w[17].score, both = true }
    end
    return pick
end

function GG.WornIn(key)
    local w = Worn()
    local s = SLOT[key]
    local out = {}
    for _, inv in ipairs(s and s.inv or {}) do
        if w[inv] then out[#out + 1] = w[inv] end
    end
    return out
end

-- Le gain d'un objet à cet emplacement, en % de tout ce que tu portes ; nil
-- tant qu'il n'est pas chargé
function GG.Gain(id, key)
    local _, _, _, link = GG.Info(id)
    if not link then return end
    local loc = EquipLoc(id)
    local sc = Score(link, key == "ranged" and "ranged" or (key == "off" and "off" or "main"))
    if not sc then return end
    local _, tot = Worn()
    local old = GG.Replaced(key, loc == "INVTYPE_2HWEAPON")
    local base = old and old.score or 0
    return (sc - base) / math.max(tot, 1) * 100, sc
end

-- « + 8,1 % » (la virgule de la langue : L.GEAR_DECIMAL)
function GG.Pct(gain)
    if not gain then return "" end
    local s = ("%.1f"):format(math.abs(gain))
    if L.GEAR_DECIMAL ~= "." then s = s:gsub("%.", L.GEAR_DECIMAL) end
    if math.abs(gain) < 0.05 then return "= " .. s .. " %" end
    return (gain > 0 and "+ " or "− ") .. s .. " %"
end

function GG.Arrow(gain)
    if not gain then return "" end
    if gain >= GG.BIG then return "up2" end
    if gain > GG.SMALL then return "up" end
    if gain >= -GG.SMALL then return "same" end
    return "down"
end

-- Le niveau d'un objet est-il à ta portée ? (allLevels : tous)
function GG.InReach(r, allLevels)
    local level = Level()
    if allLevels then return r.req <= 60 end
    return r.req <= level + 3 and r.req >= math.max(0, level - 8)
end
function GG.Window()
    local level = Level()
    return math.max(1, level - 8), math.min(60, level + 3)
end

-- Ce qui va à cet emplacement, que ta classe porte : { objet, ... } (pas encore classé)
function GG.Candidates(key, allLevels)
    Index()
    local class, level = Class(), Level()
    local out = {}
    local list = bySlot[key] or {}
    -- (une arme à une main en main gauche : pour les classes qui en portent deux)
    if key == "off" and DUAL[class] then
        local more = {}
        for _, id in ipairs(bySlot.main or {}) do
            if EquipLoc(id) == "INVTYPE_WEAPON" then more[#more + 1] = id end
        end
        for _, id in ipairs(list) do more[#more + 1] = id end
        list = more
    end
    for _, id in ipairs(list) do
        local r = Record(id)
        if r and GG.InReach(r, allLevels) and W().CanWear(class, r.cls, r.sub, math.max(level, r.req)) then
            out[#out + 1] = id
        end
    end
    return out
end

-- Toutes celles qu'on peut chercher par leur nom (la recherche : seulement les
-- objets déjà chargés ; les autres le seront en passant)
function GG.SlotOf(id)
    Index()
    return slotOf[id]
end

---------------------------------------------------------------------------
-- Où l'avoir
---------------------------------------------------------------------------
local ORDER = { quest = 1, vendor = 2, ah = 3, dungeon = 4, raid = 4, drop = 5, object = 6, world = 7 }

local function Nums(s)
    local t = {}
    for n in (s or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
    return t
end

local function QuestDone(q)
    local f = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted
    if not f then return false end
    local ok, done = pcall(f, q)
    return ok and done == true
end

local function Point(ref)
    local DN = ns.Dungeons
    return DN and DN.GiverPoint and DN.GiverPoint({ giver = ref }) or nil
end

-- L'instance d'un PNJ (son premier donjon), et ce donjon de la carte
local function Instance(npc)
    local n = ns.Quests.Db.Npc(npc)
    local inst = n and n.inst and n.inst[1]
    local d = inst and ns.DungeonPlan and ns.DungeonPlan.Find(inst)
    return inst, d
end

-- Les sources d'un objet, de la meilleure à la moins bonne :
-- { { kind, ref, name (qui), where (où), point, quest } }
function GG.Sources(id)
    local r = Record(id)
    local out = {}
    if not r then return out end
    local Db = ns.Quests.Db
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local side = faction == "Alliance" and 1 or faction == "Horde" and 2 or 0
    for _, q in ipairs(Nums(r.quests)) do
        local quest = Db.Quest(q)
        if quest and not QuestDone(q) then
            local giver = quest.starts and quest.starts[1]
            out[#out + 1] = { kind = "quest", ref = giver, quest = q, name = Db.Title(q),
                where = giver and Db.Name(giver) or Db.Title(q), point = giver and Point(giver) }
        end
    end
    for _, v in ipairs(Nums(r.vendors)) do
        local react = Db.React(v)
        if react == 0 or react == 3 or react == side then
            out[#out + 1] = { kind = "vendor", ref = v, name = Db.Name(v), where = Db.Name(v), point = Point(v) }
        end
    end
    -- (l'hôtel des ventes : un prix relevé, au commissaire-priseur le plus proche)
    local P = ns.Prices
    local price, age
    if P then price, age = P.Get(id) end
    if price then
        out[#out + 1] = { kind = "ah", name = L.GEAR_KIND_AH, where = L.GEAR_KIND_AH, price = price, age = age,
            point = P.Auctioneer() }
    end
    if r.drops == "*" then
        out[#out + 1] = { kind = "world" }
    else
        for _, n in ipairs(Nums(r.drops)) do
            local inst, d = Instance(n)
            if d then
                out[#out + 1] = { kind = d.raid and "raid" or "dungeon", ref = n, name = Db.Name(n), where = d.name,
                    dungeon = d, point = Point(n) }
            elseif Db.Npc(n) then
                out[#out + 1] = { kind = "drop", ref = n, name = Db.Name(n), where = Db.Name(n), point = Point(n), inst = inst }
            end
        end
    end
    for _, o in ipairs(Nums(r.objs)) do
        if Db.Object(o) then
            out[#out + 1] = { kind = "object", ref = -o, name = Db.Name(-o), where = Db.Name(-o), point = Point(-o) }
        end
    end
    -- (de la plus sûre à la moins sûre ; la plus proche dans chaque sorte)
    local Pl = ns.TravelPlanner
    local here = Pl and Pl.PlayerPoint()
    local D = ns.DungeonPlan
    for _, s in ipairs(out) do
        s.secs = s.point and D and D.Secs and D.Secs(here, s.point) or math.huge
    end
    table.sort(out, function(a, b)
        if ORDER[a.kind] ~= ORDER[b.kind] then return ORDER[a.kind] < ORDER[b.kind] end
        return (a.secs or math.huge) < (b.secs or math.huge)
    end)
    return out
end

function GG.Best(id) return GG.Sources(id)[1] end

---------------------------------------------------------------------------
-- Ta liste ★
---------------------------------------------------------------------------
local function Wish()
    if not ns.char then return {} end
    ns.char.gearWish = ns.char.gearWish or {}
    return ns.char.gearWish
end
function GG.Wish() return Wish() end

function GG.InWish(id)
    for _, x in ipairs(Wish()) do if x == id then return true end end
    return false
end

local cache
local upgrades                           -- « Aussi pour toi » (GG.Upgrades), gardé
local function Forget() cache, upgrades = nil, nil end

local function Changed()
    Forget()
    ns.Fire("GEAR")
    if ns.Goals and ns.Goals.Active() == "gear" then ns.Goals.Changed() end
end

function GG.ToggleWish(id)
    local list = Wish()
    for i, x in ipairs(list) do
        if x == id then
            table.remove(list, i)
            Changed()
            return false
        end
    end
    list[#list + 1] = id
    Changed()
    return true
end

-- L'as-tu déjà (porté, dans tes sacs ou ta banque) ?
function GG.Owned(id)
    for _, x in pairs((Worn())) do if x.id == id then return true end end
    return (GetItemCount and GetItemCount(id, true) or 0) > 0
end

local function Skipped(id) return ns.char and ns.char.gearSkip and ns.char.gearSkip[id] end
function GG.SkipKey(id)
    if not ns.char then return end
    ns.char.gearSkip = ns.char.gearSkip or {}
    ns.char.gearSkip[id] = true
    Changed()
end

-- Les étapes : les objets de ta liste que tu n'as pas, du plus proche au plus loin
function GG.Steps()
    if cache then return cache end
    local out = {}
    for _, id in ipairs(Wish()) do
        if not GG.Owned(id) and not Skipped(id) then
            local s = GG.Best(id)
            if s and s.point then
                local name = GG.Info(id) or ("#" .. id)
                out[#out + 1] = { kind = "go", label = L.GEAR_STEP:format(name), point = s.point, key = id, item = id,
                    where = s.where, secs = s.secs, from = s }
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

-- « Aussi pour toi » (le suivi, 2.1.1) : les meilleures améliorations qui ne
-- sont pas dans ta liste, parmi les objets déjà chargés, de tous les
-- emplacements : { { id, slot, gain, source } }, la plus forte d'abord
function GG.Upgrades(max)
    if not upgrades then
        upgrades = {}
        for _, s in ipairs(GG.SLOTS) do
            for _, id in ipairs(GG.Candidates(s.key)) do
                if GetItemInfo(id) and not GG.InWish(id) then
                    local gain = GG.Gain(id, s.key)
                    if gain and gain > GG.SMALL then
                        upgrades[#upgrades + 1] = { id = id, slot = s.key, gain = gain }
                    end
                end
            end
        end
        table.sort(upgrades, function(a, b) return a.gain > b.gain end)
    end
    local out = {}
    for i = 1, math.min(max or 3, #upgrades) do
        local u = upgrades[i]
        u.source = u.source or GG.Best(u.id)
        out[i] = u
    end
    return out, #upgrades
end

-- Toute ta liste au chemin : l'Équipement devient ton objectif
function GG.MakeGoal()
    if ns.char and ns.char.gearSkip then wipe(ns.char.gearSkip) end
    Forget()
    if ns.Goals then ns.Goals.Set("gear") end
end

---------------------------------------------------------------------------
-- Le fournisseur (Goals/Goals.lua)
---------------------------------------------------------------------------
local Provider = {
    label = "GOAL_GEAR",
    color = COLOR,
    glyph = "up",
    Available = function() return ns.GearData ~= nil and ns.GearWeights ~= nil end,
    Steps = function() return GG.Steps() end,
    Current = function() return GG.Steps()[1] end,
    Skip = function()
        local st = GG.Steps()[1]
        if st then GG.SkipKey(st.key) end
    end,
    Place = function()
        local n = #GG.Steps()
        if n > 0 then return 1, n end
    end,
    Title = function() return L.GOAL_GEAR end,
    -- (la carte « maintenant » du suivi : la source et le gain, UI/Tracker.lua)
    Progress = function()
        local st = GG.Steps()[1]
        if not st then return nil end
        local slot = GG.SlotOf(st.item)
        local gain = slot and GG.Gain(st.item, slot)
        local text = st.where or ""
        if gain then text = text .. (text ~= "" and ns.SEP or "") .. GG.Pct(gain) end
        return { { text = text } }
    end,
    -- (2.3.5 : fini quand tout ce qui est dans ta liste ★ est à toi)
    Done = function()
        local w = Wish()
        if #w == 0 then return false end
        for _, id in ipairs(w) do if not GG.Owned(id) then return false end end
        return true
    end,
    Status = function()
        local n = #Wish()
        if n == 0 then return L.GOAL_ST_GEAR_NONE end
        return n == 1 and L.GOAL_ST_GEAR_ONE or L.GOAL_ST_GEAR:format(n)
    end,
    OpenSettings = function()
        if ns.GearScreen then ns.GearScreen.Open() else error("no screen") end
    end,
}
ns.Goals.Register("gear", Provider)

---------------------------------------------------------------------------
-- Ce qui change : ton équipement, ton niveau, tes talents, tes sacs, les
-- objets que le serveur envoie
---------------------------------------------------------------------------
-- (regroupé : le serveur envoie les objets un par un ; full : les étapes aussi,
-- sinon seulement l'écran, GEAR_ITEMS)
local refreshAt, refreshFull
local function Soon(full)
    refreshFull = refreshFull or full
    if refreshAt then return end
    refreshAt = true
    C_Timer.After(0.4, function()
        refreshAt = nil
        local all = refreshFull
        refreshFull = nil
        if all then
            Changed()
        else
            upgrades = nil
            ns.Fire("GEAR_ITEMS")
        end
    end)
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "CHARACTER_POINTS_CHANGED", "BAG_UPDATE_DELAYED",
    "GET_ITEM_INFO_RECEIVED", "PLAYER_ENTERING_WORLD" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, id)
    if event == "GET_ITEM_INFO_RECEIVED" then
        if not (id and pending[id]) then return end
        pending[id] = nil
        Soon(GG.InWish(id))
        return
    end
    if event == "BAG_UPDATE_DELAYED" then
        -- (un objet de ta liste peut être arrivé dans tes sacs)
        if #Wish() > 0 then Soon(true) end
        return
    end
    worn, total, spec = nil, nil, nil
    Soon(true)
end)
-- (un prix relevé à l'hôtel des ventes pour un objet de ta liste : Goals/Prices.lua)
ns.On("PRICES", function(id)
    if GG.InWish(id) then Soon(true) end
end)
ns.On("QUESTS_CHANGED", function(sigChanged)
    if sigChanged == false then return end
    Forget()
end)

---------------------------------------------------------------------------
-- /mmir sonde equipement : ce que le jeu dit de ton équipement
---------------------------------------------------------------------------
function GG.Probe()
    worn, total, spec = nil, nil, nil
    local sp = GG.Spec()
    local _, tot = Worn()
    ns.Print(L.GEAR_PROBE_SPEC:format(sp.name ~= "" and sp.name or "?", sp.tree or 0, math.floor(tot + 0.5)))
    for _, s in ipairs(GG.SLOTS) do
        for _, x in ipairs(GG.WornIn(s.key)) do
            local parts = {}
            for k, v in pairs(Stats(x.link) or {}) do parts[#parts + 1] = k:gsub("^ITEM_MOD_", ""):gsub("_SHORT$", "") .. "=" .. tostring(v) end
            table.sort(parts)
            ns.Print("  %s : %s (%d) %s", GG.SlotName(s.key), x.link, math.floor(x.score + 0.5), table.concat(parts, " "))
        end
    end
    Index()
    local n = 0
    for _ in pairs(slotOf) do n = n + 1 end
    ns.Print(L.GEAR_PROBE_BASE:format(n))
end
