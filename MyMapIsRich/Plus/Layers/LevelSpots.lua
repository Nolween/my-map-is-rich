-- Les zones à ton niveau (1.4.9) : où aller chasser et prendre des quêtes.
-- Ta fourchette : ton niveau moins « Niveaux en dessous », plus « Niveaux
-- au-dessus » (onglet Réglages : 6 et 3 au départ).
--   de loin   chaque zone dont les niveaux (Data/Map/Levels.lua) croisent ta
--             fourchette est teintée sur sa terre, aux couleurs des quêtes du
--             jeu (Layers/ZoneInfo.lua : ZI.LevelRGB), avec au milieu le
--             nombre de quêtes que tu peux y prendre (comme « Où aller »,
--             Layers/QuestMarks.lua : QM.OffersByZone) ; les autres zones
--             sont assombries, pour que les tiennes ressortent ;
--   de près   la teinte s'efface et des taches douces montrent où vivent les
--             monstres de ta fourchette, chacune à la couleur de leur niveau :
--             les monstres normaux hostiles à ta faction de la base des quêtes
--             (Data/Quests.lua), ceux qu'une quête envoie chercher.
-- Le calque « À ton niveau » du rail (UI/Layers.lua) : levelSpots, et ses
-- détails levelTint (les zones) et levelMobs (les monstres). Le dessin de la
-- teinte et la couche des taches : Map/Art.lua (S.SetLevelTint, S.SetLevelFade,
-- S.LevelMobLayer). Rien n'est accroché au jeu : seulement les avis de la carte.
local _, root = ...
local ns = root.Plus
local L = ns.L

local LS = {}
ns.Map.LevelSpots = LS

local Settings = ns.Map.Settings
local Pins = ns.Map.Pins
local A = ns.Map.Art
local K = ns.Map.Coords

Settings.Own("levelSpots", true)
Settings.Own("levelTint", true)
Settings.Own("levelMobs", true)

local BELOW, ABOVE = 6, 3      -- la fourchette par défaut (ns.db.options.levelBelow, levelAbove : Core.lua)
local FADE_FROM, FADE_TO = 3, 6 -- zoom : la teinte cède la place aux taches entre ces deux-là
local TINT_ALPHA = 0.38
-- les zones hors de ta fourchette, assombries : la teinte jaune de ton niveau ne se
-- voyait pas sur le parchemin jaune de la carte ; ainsi, les tiennes ressortent
local DIM = { 0.06, 0.05, 0.04, 0.5 }
local BUCKET = 0.003            -- unités du monde (0..1) : une case des taches, à peu près un camp
local TILE = 0.04               -- les cases rangées par carreaux : seuls ceux près de la vue sont posés
local SPOT_ALPHA = 0.5
local GLOW = root.Media.path .. "Textures\\Glow.tga"
local LABEL_FONT = _G.GameFontNormalOutline and "GameFontNormalOutline" or "GameFontNormal"
local LOOK = { texture = "Interface\\GossipFrame\\AvailableQuestIcon", size = 14 }

local zoneSet                   -- les étiquettes des zones (le nombre de quêtes)
local dirty = true              -- à refaire à la prochaine ouverture de la carte
local recount                   -- (le nombre de quêtes, refait un instant après le dernier changement)
-- les taches : key, la fourchette et la faction qui les ont faites ; tiles, leurs carreaux ;
-- job, le travail en cours ; pool, les textures rendues ; box, les carreaux posés
local spots = { key = nil, tiles = nil, job = nil, pool = {}, box = nil }
local view = { zoom = 1 }       -- la dernière vue (u, v, hu, hv, zoom) ; tint, mobs : les fondus donnés

local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function Get(key) return Settings.Get(key) ~= false end
local function On() return Get("levelSpots") end
local function TintOn() return On() and Get("levelTint") end
local function MobsOn() return On() and Get("levelMobs") end

-- Ta fourchette : lo, hi
function LS.Window()
    local level = Plain(UnitLevel("player")) or 1
    local options = ns.db and ns.db.options or {}
    local below = tonumber(options.levelBelow) or BELOW
    local above = tonumber(options.levelAbove) or ABOVE
    return math.max(1, level - below), level + above
end

local function Faction()
    local ok, f = pcall(UnitFactionGroup, "player")
    return ok and f or nil
end

-- Un monstre hostile à ta faction (réaction : 1 amical envers l'Alliance
-- seulement, 2 envers la Horde, 3 les deux, 0 aucune)
local function Hostile(react, faction)
    if react == 0 then return true end
    if react == 1 then return faction == "Horde" end
    if react == 2 then return faction == "Alliance" end
    return false
end

-- La couleur d'un niveau de monstre pour toi (celle des quêtes du jeu)
local colours = {}
local function Colour(level)
    level = math.floor(level + 0.5)
    local c = colours[level]
    if not c then
        local q = GetQuestDifficultyColor and GetQuestDifficultyColor(level)
        c = q and { q.r, q.g, q.b } or { 1, 0.82, 0 }
        colours[level] = c
    end
    return c[1], c[2], c[3]
end

local function Smooth(zoom)
    local t = math.max(0, math.min(1, (zoom - FADE_FROM) / (FADE_TO - FADE_FROM)))
    return t * t * (3 - 2 * t)
end

---------------------------------------------------------------------------
-- Les zones : la teinte et le nombre de quêtes
---------------------------------------------------------------------------
local function ZoneName(mapID)
    local info = C_Map.GetMapInfo(mapID)
    return info and info.name or ("#" .. mapID)
end

local function Enter(pin)
    local z = pin.lsZone
    if not z then return end
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    local code, range = ns.ZoneInfo.LevelColor(z.lo, z.hi)
    GameTooltip:AddDoubleLine(ZoneName(z.mapID), code .. range .. "|r", 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddLine(L.PLACES_NEXT_N:format(z.n), 1, 1, 1)
    local lo, hi = LS.Window()
    GameTooltip:AddLine(L.LAYER_LEVEL_TIP:format(lo, hi), 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
end

-- Le milieu de la zone, s'il est sur elle (pas dans la mer ni chez une voisine),
-- sinon le donneur qui a le plus de quêtes
local function Middle(mapID, best)
    local u, v = K.ToWorld(mapID, 0.5, 0.5)
    if u and K.ZoneAt(u, v) == mapID then return u, v end
    if best then return best[1], best[2] end
    return u, v
end

-- Les teintes, et les étiquettes des quêtes à prendre. Les marqueurs de quêtes
-- pas encore prêts (Layers/QuestMarks.lua) ne sont pas pressés : les teintes
-- seules, les étiquettes d'avant restent, et les comptes arrivent avec
-- « QUEST_MARKS » (plus bas), demandés ici par tranches
local function DrawZonesNow()
    A.ClearLevelTints()
    local levels = TintOn() and ns.Map.Data.Levels()
    if not levels then
        if zoneSet then
            Pins.Clear(zoneSet)
            Pins.SetOn(zoneSet, false)
        end
        return
    end
    local lo, hi = LS.Window()
    local QM = ns.Quests and ns.Quests.Marks
    local counts
    if not (QM and QM.OffersByZone) then
        counts = {}
    elseif not QM.Ready or QM.Ready() then
        counts = QM.OffersByZone()
    elseif QM.EntriesSoon then
        QM.EntriesSoon(ns.MapShown())
    end
    if zoneSet and counts then Pins.Clear(zoneSet) end
    for mapID, lv in pairs(levels) do
        local zlo, zhi = lv[1], lv[2]
        if zlo and zhi and zhi >= lo and zlo <= hi then
            local r, g, b = ns.ZoneInfo.LevelRGB(zlo, zhi)
            A.SetLevelTint(mapID, r, g, b, TINT_ALPHA)
            local c = counts and counts[mapID]
            local u, v
            if zoneSet and c and c.n > 0 then u, v = Middle(mapID, c.best) end
            local pin = u and Pins.Add(zoneSet, u, v, LOOK)
            if pin then
                if not pin.lsText then
                    pin.lsText = pin:CreateFontString(nil, "OVERLAY", LABEL_FONT)
                    pin.lsText:SetPoint("LEFT", pin, "RIGHT", 2, 0)
                    pin.lsText:SetShadowColor(0, 0, 0, 1)
                    pin.lsText:SetShadowOffset(1, -1)
                end
                pin.lsText:SetText(L.PLACES_NEXT_N:format(c.n))
                pin.lsText:SetTextColor(r, g, b)
                pin.lsZone = { mapID = mapID, lo = zlo, hi = zhi, n = c.n }
                pin:SetScript("OnEnter", Enter)
                pin:SetScript("OnLeave", GameTooltip_Hide)
            end
        elseif zlo and zhi then
            A.SetLevelTint(mapID, DIM[1], DIM[2], DIM[3], DIM[4])
        end
    end
    if zoneSet then Pins.SetOn(zoneSet, true) end
end

local function DrawZones() return ns.Timed("LS.DrawZones", DrawZonesNow) end

---------------------------------------------------------------------------
-- Les taches des monstres
---------------------------------------------------------------------------

-- Les cases des monstres de la fourchette, rangées par carreaux :
-- { [carreau] = { list = { { u, v, points, niveau moyen } } } } (dans un ns.Job)
local function Gather(lo, hi, faction)
    local Db = ns.Quests.Db
    local cells = {}
    local seen = 0
    Db.EachNpc(function(id, minLevel, maxLevel, rank, react)
        seen = seen + 1
        if seen % 100 == 0 then ns.Slice() end
        if rank ~= 0 or type(minLevel) ~= "number" or not Hostile(react, faction) then return end
        local mid = (minLevel + (type(maxLevel) == "number" and maxLevel or minLevel)) / 2
        if mid < lo or mid > hi then return end
        -- (décodés en passant, pas gardés : des milliers de monstres, Quests/Db.lua)
        for _, p in ipairs(Db.Places(id, true)) do
            if not p.inside then
                local key = math.floor(p[1] / BUCKET) * 65536 + math.floor(p[2] / BUCKET)
                local c = cells[key]
                if not c then
                    c = { 0, 0, 0, 0 }
                    cells[key] = c
                end
                c[1], c[2], c[3], c[4] = c[1] + p[1], c[2] + p[2], c[3] + 1, c[4] + mid
            end
        end
    end)
    local tiles = {}
    for _, c in pairs(cells) do
        local u, v = c[1] / c[3], c[2] / c[3]
        local i, j = math.floor(u / TILE), math.floor(v / TILE)
        local key = i * 4096 + j
        local t = tiles[key]
        if not t then
            t = { i = i, j = j, list = {}, texs = {} }
            tiles[key] = t
        end
        t.list[#t.list + 1] = { u, v, c[3], c[4] / c[3] }
    end
    return tiles
end

local function HideTile(t)
    for _, tex in ipairs(t.texs) do
        A.UnplaceWorld(tex)
        tex:ClearAllPoints()
        tex:Hide()
        spots.pool[#spots.pool + 1] = tex
    end
    wipe(t.texs)
    t.shown = false
end

local function ShowTile(t)
    local layer = A.LevelMobLayer()
    local W, H = K.Size()
    if not (layer and W and H) then return end
    t.shown = true
    for _, s in ipairs(t.list) do
        local tex = table.remove(spots.pool)
        if not tex then
            tex = layer:CreateTexture(nil, "ARTWORK")
            tex:SetTexture(GLOW)
        end
        -- (plus large là où les monstres ont beaucoup de points)
        local ru = BUCKET * (0.8 + 0.3 * math.min(4, math.sqrt(s[3])))
        local rv = ru * W / H
        local r, g, b = Colour(s[4])
        tex:SetVertexColor(r, g, b, SPOT_ALPHA)
        A.PlaceWorld(tex, s[1] - ru, s[2] - rv, s[1] + ru, s[2] + rv)
        tex:Show()
        t.texs[#t.texs + 1] = tex
    end
end

local function HideTiles()
    for _, t in pairs(spots.tiles or {}) do
        if t.shown then HideTile(t) end
    end
    spots.box = nil
end

-- Seuls les carreaux près de la vue (la vue et sa moitié autour) sont posés
local function CullTiles()
    if not (spots.tiles and view.u) then return end
    local mu, mv = view.hu * 1.5, view.hv * 1.5
    local i0, i1 = math.floor((view.u - mu) / TILE), math.floor((view.u + mu) / TILE)
    local j0, j1 = math.floor((view.v - mv) / TILE), math.floor((view.v + mv) / TILE)
    local box = spots.box
    if box and box[1] == i0 and box[2] == i1 and box[3] == j0 and box[4] == j1 then return end
    spots.box = { i0, i1, j0, j1 }
    for _, t in pairs(spots.tiles) do
        local here = t.i >= i0 and t.i <= i1 and t.j >= j0 and t.j <= j1
        if here and not t.shown then ShowTile(t) elseif t.shown and not here then HideTile(t) end
    end
end

-- Les fondus selon le zoom, et les carreaux posés tant que les taches se voient
local function Apply()
    local k = Smooth(view.zoom or 1)
    local tint = TintOn() and (1 - k) or 0
    local mobs = (MobsOn() and spots.tiles) and k or 0
    if tint ~= view.tint or mobs ~= view.mobs then
        view.tint, view.mobs = tint, mobs
        A.SetLevelFade(tint, mobs)
    end
    if mobs > 0.003 then CullTiles() elseif spots.box then HideTiles() end
end

local function DrawSpots()
    if not MobsOn() or not (ns.Quests.Db and ns.Quests.Db.Has()) then
        HideTiles()
        return
    end
    local lo, hi = LS.Window()
    local faction = Faction()
    local key = lo .. ":" .. hi .. ":" .. tostring(faction)
    if key == spots.key then return end
    spots.key = key
    if spots.job then spots.job.Cancel() end
    spots.job = ns.Job(function() return Gather(lo, hi, faction) end, function(tiles)
        spots.job = nil
        if spots.key ~= key then return end
        HideTiles()
        spots.tiles = tiles
        Apply()
    end)
end

---------------------------------------------------------------------------
-- Les avis
---------------------------------------------------------------------------

-- Tout refait : la teinte, les étiquettes, les taches (la carte ouverte ;
-- fermée, à sa prochaine ouverture)
function LS.Refresh()
    if ns.Conflict() or not ns.Map.IsBuilt() then return end
    if not ns.MapShown() then
        dirty = true
        return
    end
    dirty = false
    wipe(colours)                   -- (les couleurs des niveaux suivent le tien)
    DrawZones()
    DrawSpots()
    Apply()
end

local hooked = false
ns.On("MAP_BUILT", function()
    if not zoneSet and Pins.Ready() then
        zoneSet = Pins.Set("ls_zone", 1, 3)
        if zoneSet then zoneSet.maxZoom = FADE_TO end    -- (de plus près, les « ! » de la zone)
    end
    if not hooked then
        hooked = true
        Pins.OnView(function(u, v, hu, hv, zoom)
            view.u, view.v, view.hu, view.hv, view.zoom = u, v, hu, hv, zoom or view.zoom
            Apply()
        end)
    end
    dirty = true
    -- (la carte fermée : les teintes posées dès maintenant, le cadre et le masque
    -- de chaque zone se font là et pas à la première ouverture, qui n'aura qu'à
    -- les recolorer ; les taches et les fondus à l'ouverture, LS.Refresh)
    if ns.MapShown() then
        LS.Refresh()
    elseif not ns.Conflict() then
        DrawZones()
    end
end)
ns.On("MAP_SHOW", function() if dirty then LS.Refresh() end end)
ns.On("MAP_REFRESH", LS.Refresh)

-- Les quêtes à prendre ont changé : leur nombre refait un instant après le
-- dernier changement (la manette qui passe de quête en quête en fait beaucoup)
ns.On("QUEST_MARKS", function(alphaOnly)
    if alphaOnly then return end
    local token = (recount or 0) + 1
    recount = token
    C_Timer.After(0.5, function()
        if recount ~= token then return end
        if ns.Map.IsBuilt() and ns.MapShown() then DrawZones() else dirty = true end
    end)
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:SetScript("OnEvent", function()
    if ns.Conflict() then return end
    dirty = true
    -- (UnitLevel suit l'évènement un instant après)
    C_Timer.After(0, LS.Refresh)
end)
