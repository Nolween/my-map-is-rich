-- Le butin d'un donjon, objet par objet (3.6.0 ; sorti de Layers/DungeonView.lua,
-- où il était depuis la 2.5.0) : la carte du donjon, son panneau et l'écran
-- Donjon (MyMapIsRich_Dungeons) montrent les mêmes lignes.
--   LO.Line(e)            un objet (e : une entrée de DN.Loot) : { e, name, quality,
--                         link, icon, gear, slot, gain, up, wish, owned } ; name nil : pas
--                         encore arrivé du serveur, il est demandé
--   LO.Lines(inst, boss)  ceux d'un boss, ou de tout le donjon : par boss, puis de
--                         la meilleure qualité à la moindre
--   LO.Better(inst)       combien valent mieux que ce que tu portes ; nil tant qu'on
--                         ne sait pas (un donjon à la fois, pour ne pas figer le jeu)
--   LO.Diffs(x)           ce qui change par rapport à ce que tu portes : les lignes
--                         { text, value, good }, et l'objet porté
--   LO.Click(x), LO.Tip(cadre, x)  le clic et l'info-bulle d'un objet
-- Un objet arrivé : l'avis DUNGEON_LOOT (une fois pour plusieurs).
-- Ta spé, le gain et ta liste ★ viennent de l'objectif Équipement
-- (MyMapIsRich_Gear/Gear.lua) ; sans lui, les objets seulement.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI

local LO = {}
ns.DungeonLoot = LO
local DN = ns.Dungeons
local GetItemInfo = ns.Item.Info

local waiting = {}               -- les objets demandés au serveur

LO.STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12|t"
LO.CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t"

function LO.Line(e)
    local GG = ns.GearGoal
    local name, quality, link, icon, _
    if GG then
        name, quality, icon, link = GG.Info(e.id)
    else
        name, link, quality = GetItemInfo(e.id)
        icon = select(10, GetItemInfo(e.id))
    end
    local x = { e = e, name = name, quality = quality or 1, link = link, icon = icon }
    if not name then
        waiting[e.id] = true
        return x
    end
    local slot = GG and GG.SlotOf(e.id)
    local r = slot and GG.Record(e.id)
    if r then
        x.gear, x.slot = true, slot
        x.wish = GG.InWish(e.id)
        x.owned = GG.Owned(e.id)
        local class
        _, class = UnitClass("player")
        local level = UnitLevel("player") or 1
        local W = ns.GearWeights
        -- (une amélioration : que ta classe porte, à ta portée, plus forte que ce que tu as)
        if W and W.CanWear(class, r.cls, r.sub, math.max(level, r.req)) then
            x.gain = GG.Gain(e.id, slot)
            x.up = x.gain and x.gain > GG.SMALL and r.req <= level + 3 and not x.owned or false
        end
    end
    return x
end

function LO.Lines(inst, boss)
    local out = {}
    for _, e in ipairs(DN.Loot(inst, boss)) do out[#out + 1] = LO.Line(e) end
    table.sort(out, function(a, b)
        if a.e.index ~= b.e.index then return a.e.index < b.e.index end
        if a.quality ~= b.quality then return a.quality > b.quality end
        if (a.name ~= nil) ~= (b.name ~= nil) then return a.name ~= nil end
        if a.name and b.name and a.name ~= b.name then return a.name < b.name end
        return a.e.id < b.e.id
    end)
    return out
end

-- Le nom d'un objet dans sa couleur (« … » tant qu'il n'est pas arrivé)
function LO.Name(x)
    if not x.name then return UI.Hex("textDim") .. "…|r" end
    local r, g, b = UI.QualityColor(x.quality)
    return ("|cff%02x%02x%02x%s|r"):format(r * 255, g * 255, b * 255, x.name)
end

---------------------------------------------------------------------------
-- Combien d'objets valent mieux que les tiens, donjon par donjon
---------------------------------------------------------------------------
local better, queue, working = {}, {}, false

local function Count()
    working = false
    local inst = table.remove(queue, 1)
    if not inst then return end
    local n, ids, whole = 0, {}, true
    for _, e in ipairs(DN.Loot(inst)) do
        if not ids[e.id] then
            ids[e.id] = true
            local x = LO.Line(e)
            if x.up then n = n + 1 end
            whole = whole and x.name ~= nil
        end
    end
    better[inst[1]] = { n = n, whole = whole }
    if #queue > 0 then
        working = true
        C_Timer.After(0.05, ns.Timing and ns.Timing("DungeonLoot.Count", Count) or Count)
    else
        ns.Fire("DUNGEON_LOOT")
    end
end

function LO.Better(inst)
    if not (ns.GearGoal and inst and inst[1]) then return nil end
    local b = better[inst[1]]
    if b then return b.n end
    for _, q in ipairs(queue) do if q[1] == inst[1] then return nil end end
    queue[#queue + 1] = inst
    if not working then
        working = true
        C_Timer.After(0.05, ns.Timing and ns.Timing("DungeonLoot.Count", Count) or Count)
    end
    return nil
end

-- (ce que tu portes ou ton niveau a changé : à recompter)
local function Recount() wipe(better) end

---------------------------------------------------------------------------
-- La comparaison avec ce que tu portes
---------------------------------------------------------------------------
local function EquipLoc(id)
    local info = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not info then return end
    local ok, _, _, _, loc = pcall(info, id)
    return ok and loc or nil
end

-- « Épée à une main », « Tête · mailles » : ce que c'est
function LO.Kind(x)
    local info = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not info then return "" end
    local ok, _, _, sub, loc = pcall(info, x.e.id)
    if not ok then return "" end
    local where = type(loc) == "string" and loc ~= "" and _G[loc] or nil
    if type(where) ~= "string" then return type(sub) == "string" and sub or "" end
    return type(sub) == "string" and sub ~= "" and (where .. ns.SEP .. sub) or where
end

local function Number(v)
    v = math.floor(math.abs(v) * 10 + 0.5) / 10
    if v == math.floor(v) then return ("%d"):format(v) end
    local s = ("%.1f"):format(v)
    if L.GEAR_DECIMAL ~= "." then s = s:gsub("%.", L.GEAR_DECIMAL) end
    return s
end

-- old : { id, link } ce que tu portes à cette place, ou nil
function LO.Diffs(x)
    local GG = ns.GearGoal
    local out = {}
    if not (GG and x and x.gear and x.link) then return out end
    local new = GG.Stats(x.link) or {}
    local old = GG.Replaced(x.slot, EquipLoc(x.e.id) == "INVTYPE_2HWEAPON")
    local mine = old and old.link and GG.Stats(old.link) or {}
    local w = GG.Spec().weights
    local keys = {}
    for k in pairs(new) do keys[k] = true end
    for k in pairs(mine) do keys[k] = true end
    for k in pairs(keys) do
        local d = (tonumber(new[k]) or 0) - (tonumber(mine[k]) or 0)
        local name = _G[k]
        if math.abs(d) >= 0.05 and type(name) == "string" then
            local weight = math.abs(w[k] or (k == ns.GearWeights.DPS_KEY and w.DPS) or 0)
            out[#out + 1] = { text = name, value = (d > 0 and "+ " or "− ") .. Number(d), good = d > 0,
                rank = math.abs(d) * (weight > 0 and weight or 0.001) }
        end
    end
    table.sort(out, function(a, b)
        if a.rank ~= b.rank then return a.rank > b.rank end
        return a.text < b.text
    end)
    return out, old
end

---------------------------------------------------------------------------
-- Le clic et l'info-bulle
---------------------------------------------------------------------------
-- Mettre dans ta liste ★ (l'objectif Équipement), ou l'en retirer
function LO.Star(x)
    if not (x and x.gear and ns.GearGoal) then return false end
    ns.GearGoal.ToggleWish(x.e.id)
    if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end
    return true
end

-- Maj : son lien dans la discussion ; Ctrl : l'essayer. Vrai : le clic est pris
function LO.Click(x)
    if not x then return false end
    local _, link = GetItemInfo(x.e.id)
    if IsShiftKeyDown() then
        local insert = (ChatFrameUtil and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
        if link and type(insert) == "function" then pcall(insert, link) end
        return true
    end
    if IsControlKeyDown() then
        if link and type(_G.DressUpItemLink) == "function" then pcall(_G.DressUpItemLink, link) end
        return true
    end
    return false
end

-- star : un clic l'ajoute à ta liste ou l'en retire (la carte du donjon)
function LO.Tip(owner, x, star)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    local ok = GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, x.e.id)
    if not ok then GameTooltip:SetText(x.name or ("item " .. x.e.id), UI.QualityColor(x.quality)) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.DUNGEON_LOOT_FROM:format(x.e.index, x.e.boss), 1, 0.82, 0)
    if x.gain then
        local r, g, b = 0.6, 0.6, 0.6
        if x.up then r, g, b = 0.25, 1, 0.25 end
        GameTooltip:AddLine(L.DUNGEON_LOOT_GAIN:format(ns.GearGoal.Pct(x.gain)), r, g, b)
    end
    if x.owned then GameTooltip:AddLine(L.DUNGEON_LOOT_OWNED, 0.25, 1, 0.25) end
    if x.gear and star then
        GameTooltip:AddLine(x.wish and L.DUNGEON_LOOT_UNWISH or L.DUNGEON_LOOT_WISH, 0.6, 0.6, 0.6, true)
    end
    GameTooltip:AddLine(L.DUNGEON_LOOT_SHIFT, 0.6, 0.6, 0.6)
    GameTooltip:AddLine(L.DUNGEON_LOOT_CTRL, 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Ce qui arrive du serveur, ce que tu portes
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
local soon = false
for _, e in ipairs({ "GET_ITEM_INFO_RECEIVED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, id)
    if event ~= "GET_ITEM_INFO_RECEIVED" then
        Recount()
    elseif waiting[id] then
        waiting[id] = nil
        -- (le compte des donjons où il en manquait)
        for key, b in pairs(better) do if not b.whole then better[key] = nil end end
    else
        return
    end
    if soon then return end
    soon = true
    C_Timer.After(0.3, function()
        soon = false
        ns.Fire("DUNGEON_LOOT")
    end)
end)
