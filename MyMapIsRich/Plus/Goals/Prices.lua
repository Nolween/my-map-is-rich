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
-- Gardé par royaume et par faction : ns.db.prices["Royaume-Faction"][objet] =
-- { p = prix à l'unité en cuivre, t = time() }. Les objets de tes listes : ta
-- liste ★ de l'Équipement (MyMapIsRich_Gear/Gear.lua) ; Métiers et Raid viendront.
-- Un relevé de plus de 14 jours ne compte plus.
local _, root = ...
local ns = root.Plus

local PR = {}
ns.Prices = PR

local MAX_AGE = 14 * 24 * 3600

local function Book()
    if not ns.db then return end
    local realm = GetRealmName and GetRealmName() or "?"
    local faction = UnitFactionGroup and UnitFactionGroup("player") or "?"
    local key = realm .. "-" .. faction
    ns.db.prices = ns.db.prices or {}
    ns.db.prices[key] = ns.db.prices[key] or {}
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

local events = CreateFrame("Frame")
for _, e in ipairs({ "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
    "ITEM_SEARCH_RESULTS_UPDATED", "COMMODITY_SEARCH_RESULTS_UPDATED" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, arg)
    -- (la veille : OpenMap ou OpenMap On Gamepad activé, on ne fait rien)
    if not ns.db or ns.Conflict() then return end
    if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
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
