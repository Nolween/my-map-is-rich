-- Les prix de l'hôtel des ventes (2.1.2) : relevés par l'addon quand le
-- joueur regarde un objet de ses listes à l'hôtel des ventes (décision du
-- 5 décembre 2026 : pas d'autre addon, rien à installer). Rien n'est demandé
-- au serveur : on lit ce que le jeu montre déjà.
--   une recherche        AUCTION_HOUSE_BROWSE_RESULTS_UPDATED / _ADDED :
--                        C_AuctionHouse.GetBrowseResults (le prix le plus bas
--                        de chaque objet trouvé)
--   un objet ouvert      ITEM_SEARCH_RESULTS_UPDATED (GetItemSearchResultInfo,
--                        le plus bas de ses enchères) ; un objet qui s'empile :
--                        COMMODITY_SEARCH_RESULTS_UPDATED (le prix à l'unité)
-- Gardé par royaume et par faction (par faction seule si le jeu ne dit plus de
-- royaume, annoncé sur Forever : Merged) : ns.db.prices["Royaume-Faction"][objet] =
-- { p = prix à l'unité en cuivre, t = time() }. Les objets de tes listes : ta
-- liste ★ de l'Équipement (MyMapIsRich_Gear/Gear.lua) ; Métiers et Raid viendront.
-- Un relevé de plus de 14 jours ne compte plus.
-- Le relevé complet (3.1.0, décision du joueur du 12 décembre 2026, qui revient
-- sur « rien n'est demandé au serveur ») : sur un geste du joueur, le panneau
-- Tes courses (MyMapIsRich_Crafts/Shopping.lua) demande au serveur toutes les
-- enchères d'un coup, comme My Auction House Is Rich et Auctionator sur
-- Forever : C_AuctionHouse.ReplicateItems, puis REPLICATE_ITEM_LIST_UPDATE, puis
-- GetReplicateItemInfo ligne par ligne (400 par image). Le serveur ne l'accepte
-- qu'une fois toutes les 15 minutes (ns.db.ahScanAt). On garde le prix unitaire
-- le plus bas des objets demandés (PR.Scan(wanted)), puis un seul avis PRICES.
local _, root = ...
local ns = root.Plus
local L = ns.L

local PR = {}
ns.Prices = PR

local MAX_AGE = 14 * 24 * 3600
local SCAN_COOLDOWN = 15 * 60            -- (la limite du serveur entre deux relevés complets)
local SCAN_TIMEOUT = 60                  -- (sans réponse : abandon)
local SCAN_BATCH = 400                   -- (lignes lues par image)

-- (3.6.5) Le jeu ne dit plus de royaume : les prix gardés de cette faction,
-- tous royaumes confondus, le plus récent de chaque objet
local function Merged(faction)
    local out, tail = {}, "-" .. faction
    for key, book in pairs(ns.db.prices) do
        if type(key) == "string" and type(book) == "table" and key:sub(-#tail) == tail then
            for id, r in pairs(book) do
                if type(r) == "table" and (not out[id] or (r.t or 0) > (out[id].t or 0)) then out[id] = r end
            end
        end
    end
    return out
end

local function Book()
    if not ns.db then return end
    local realm = GetRealmName and GetRealmName() or ""
    local faction = UnitFactionGroup and UnitFactionGroup("player") or "?"
    local key = realm .. "-" .. faction
    ns.db.prices = ns.db.prices or {}
    ns.db.prices[key] = ns.db.prices[key] or (realm == "" and Merged(faction)) or {}
    return ns.db.prices[key]
end

-- Un objet de tes listes ? Ta liste ★ (Équipement), les composants du plan
-- de ton métier (Métiers, 2.2.0)
function PR.Watched(id)
    local GG, CG, RG = ns.GearGoal, ns.CraftGoal, ns.RaidGoal
    return (GG ~= nil and GG.InWish(id)) or (CG ~= nil and CG.Watched(id)) or (RG ~= nil and RG.Watched(id)) or false
end

local function Record(id, price)
    if not (id and price and price > 0 and PR.Watched(id)) then return end
    local b = Book()
    if not b then return end
    b[id] = { p = price, t = time() }
    ns.Fire("PRICES", id)
end
PR.Record = Record

-- Le prix le plus bas vu (cuivre, à l'unité) et depuis combien de secondes ;
-- nil s'il n'y en a pas, ou s'il est trop vieux
function PR.Get(id)
    local b = Book()
    local r = b and b[id]
    if not r then return end
    local age = time() - (r.t or 0)
    if age > MAX_AGE then return end
    return r.p, age
end

-- Un prix en clair, avec ses pièces (le jeu les dessine)
function PR.Money(copper)
    if GetCoinTextureString then return GetCoinTextureString(copper) end
    if GetMoneyString then return GetMoneyString(copper) end
    return tostring(copper)
end

-- Le commissaire-priseur le plus proche de ta faction : un point (Travel/Planner.lua)
function PR.Auctioneer()
    local Db = ns.Quests and ns.Quests.Db
    local DN, D = ns.Dungeons, ns.DungeonPlan
    if not (Db and Db.Services and DN and DN.GiverPoint) then return end
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local side = faction == "Alliance" and 1 or faction == "Horde" and 2 or 0
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    local best, bestSecs
    for _, id in ipairs(Db.Services(Db.AUCTION)) do
        local react = Db.React(id)
        if react == side or react == 3 then
            local p = DN.GiverPoint({ giver = id })
            local secs = p and D and D.Secs and D.Secs(here, p) or math.huge
            if p and (not bestSecs or secs < bestSecs) then best, bestSecs = p, secs end
        end
    end
    return best, bestSecs
end

---------------------------------------------------------------------------
-- Ce que l'hôtel des ventes montre
---------------------------------------------------------------------------
local function ReadBrowse(list)
    if type(list) ~= "table" then return end
    for _, r in ipairs(list) do
        local key = type(r) == "table" and r.itemKey
        if key and key.itemID and (r.minPrice or 0) > 0 then Record(key.itemID, r.minPrice) end
    end
end

local function ReadItem(itemKey)
    local AH = C_AuctionHouse
    if not (AH and AH.GetNumItemSearchResults and AH.GetItemSearchResultInfo and type(itemKey) == "table") then return end
    local id = itemKey.itemID
    if not (id and PR.Watched(id)) then return end
    local ok, n = pcall(AH.GetNumItemSearchResults, itemKey)
    local low
    for i = 1, (ok and n or 0) do
        local okInfo, r = pcall(AH.GetItemSearchResultInfo, itemKey, i)
        if okInfo and type(r) == "table" and (r.buyoutAmount or 0) > 0 then
            local each = math.floor(r.buyoutAmount / math.max(1, r.quantity or 1) + 0.5)
            if not low or each < low then low = each end
        end
    end
    if low then Record(id, low) end
end

local function ReadCommodity(id)
    local AH = C_AuctionHouse
    if not (AH and AH.GetCommoditySearchResultInfo and id and PR.Watched(id)) then return end
    local ok, r = pcall(AH.GetCommoditySearchResultInfo, id, 1)
    if ok and type(r) == "table" and (r.unitPrice or 0) > 0 then Record(id, r.unitPrice) end
end

---------------------------------------------------------------------------
-- Le relevé complet (3.1.0)
---------------------------------------------------------------------------
local ahOpen = false
local job                                -- { wanted, low, progress, phase ("wait", "read") }

function PR.AhOpen() return ahOpen end

function PR.ScanAvailable()
    local AH = C_AuctionHouse
    return AH ~= nil and AH.ReplicateItems ~= nil and AH.GetNumReplicateItems ~= nil and AH.GetReplicateItemInfo ~= nil
end

-- Les secondes avant le prochain relevé permis par le serveur
function PR.ScanLeft()
    local t = ns.db and ns.db.ahScanAt or 0
    return math.max(0, t + SCAN_COOLDOWN - time())
end

-- Le relevé en cours : sa progression, de 0 à 1 ; nil sinon
function PR.Scanning() return job and (job.progress or 0) or nil end

function PR.CanScan() return ahOpen and job == nil and PR.ScanAvailable() and PR.ScanLeft() == 0 end

local function ScanEnd(message, ...)
    job = nil
    if message then ns.Print(message, ...) end
    ns.Fire("PRICES_SCAN")
end

-- Lancer le relevé (sur un geste du joueur) ; wanted : { [objet] = true }, les
-- objets dont on garde le prix. Vrai si c'est parti
function PR.Scan(wanted)
    if not PR.CanScan() or not ns.db or ns.Conflict() then return false end
    job = { wanted = wanted or {}, low = {}, progress = 0, phase = "wait" }
    ns.db.ahScanAt = time()
    local ok = pcall(C_AuctionHouse.ReplicateItems)
    if not ok then
        -- (rien n'est parti : le prochain essai n'attend pas)
        ns.db.ahScanAt = nil
        ScanEnd(L.SHOP_SCAN_FAILED)
        return false
    end
    ns.Fire("PRICES_SCAN")
    local mine = job
    C_Timer.After(SCAN_TIMEOUT, function()
        if job == mine and job.phase == "wait" then ScanEnd(L.SHOP_SCAN_FAILED) end
    end)
    return true
end

local function Row(i)
    local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = C_AuctionHouse.GetReplicateItemInfo(i)
    return count, buyout, itemID
end

local function ScanRead()
    local ok, n = pcall(C_AuctionHouse.GetNumReplicateItems)
    n = ok and n or 0
    if n <= 0 then
        ScanEnd(L.SHOP_SCAN_EMPTY)
        return
    end
    local mine = job
    mine.phase, mine.i = "read", 0
    local function Step()
        if job ~= mine then return end
        local last = math.min(n - 1, mine.i + SCAN_BATCH - 1)
        for i = mine.i, last do
            local okRow, count, buyout, itemID = pcall(Row, i)
            if okRow and itemID and mine.wanted[itemID] and buyout and buyout > 0 and count and count > 0 then
                local unit = math.floor(buyout / count + 0.5)
                if not mine.low[itemID] or unit < mine.low[itemID] then mine.low[itemID] = unit end
            end
        end
        mine.i = last + 1
        mine.progress = mine.i / n
        ns.Fire("PRICES_SCAN")
        if mine.i < n then
            C_Timer.After(0, Step)
            return
        end
        -- (tout est lu : les prix d'un coup, un seul avis ; un objet absent
        -- de l'hôtel des ventes garde son relevé d'avant)
        local b = Book()
        local now, k = time(), 0
        if b then
            for id, p in pairs(mine.low) do
                b[id] = { p = p, t = now }
                k = k + 1
            end
        end
        ScanEnd(L.SHOP_SCAN_DONE, k)
        ns.Fire("PRICES")
    end
    Step()
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
    "ITEM_SEARCH_RESULTS_UPDATED", "COMMODITY_SEARCH_RESULTS_UPDATED",
    "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "REPLICATE_ITEM_LIST_UPDATE" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, arg)
    -- (la veille : OpenMap ou OpenMap On Gamepad activé, on ne fait rien)
    if not ns.db or ns.Conflict() then return end
    if event == "AUCTION_HOUSE_SHOW" then
        ahOpen = true
        ns.Fire("AH_OPEN", true)
    elseif event == "AUCTION_HOUSE_CLOSED" then
        ahOpen = false
        if job then ScanEnd(L.SHOP_SCAN_CLOSED) end
        ns.Fire("AH_OPEN", false)
    elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
        -- (seulement notre relevé : celui d'un autre addon ne nous regarde pas)
        if job and job.phase == "wait" then ScanRead() end
    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
        local AH = C_AuctionHouse
        if AH and AH.GetBrowseResults then
            local ok, list = pcall(AH.GetBrowseResults)
            if ok then ReadBrowse(list) end
        end
    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
        ReadBrowse(arg)
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        ReadItem(arg)
    elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        ReadCommodity(arg)
    end
end)
