-- Le terrain de la minimap (3.1.0) : dans les villes et les cavernes, la
-- minimap du jeu de Forever devient noire en marchant (le moteur, même sans
-- aucun addon : un coup de molette la ravive jusqu'au pas suivant). Là, on
-- pose sous tes pieds ce qu'elle devrait montrer : les cases de la minimap du
-- jeu (ns.MapMinimap, vues du ciel) dans les rues des capitales, et les plans
-- de l'intérieur (ns.MapCaveMinimap, ns.MapCityMinimap) dans une caverne, une
-- mine, Forgefer ou Fossoyeuse. Hurlevent et Orgrimmar sont, sur Forever,
-- chacun un seul grand bâtiment : le jeu y dessine leur plan (ns.CityMinimap,
-- Plus/Data, en couleurs franches) ; on le pose par-dessus les cases, qui
-- restent autour.
-- Dans un bâtiment dont on n'a pas le plan (une auberge), et partout
-- ailleurs : rien, la minimap du jeu reste.
--
-- EXCEPTION à « rien n'est écrit dans les cadres de Blizzard » (CLAUDE.md,
-- décidée par le joueur le 2026-12-12) : nos images sont des textures de la
-- minimap du jeu elle-même (Minimap:CreateTexture, au fond, BACKGROUND), avec
-- un masque à sa forme (Minimap:CreateMaskTexture). C'est la seule place qui
-- passe par-dessus son terrain noir et sous ce qu'elle dessine (ta flèche, le
-- groupe, les points du jeu) : essayé en jeu, une texture OVERLAY les cache.
-- Rien d'autre n'est touché en elle ; la minimap n'est pas un cadre protégé.
--
-- Le placement est celui du trajet sur la minimap (Travel/Minimap.lua :
-- TravelMinimap.Viewer : sa portée de vue, dedans ou dehors, sa rotation).
-- Les cases et les plans sont en yards du monde (x vers le nord, y vers
-- l'ouest), comme ta place. Rien n'est refait si tu n'as pas bougé, tourné ni
-- zoomé ; seules les cases en vue sont gardées.
-- Le réglage « minimapTerrain » (Réglages › Minimap) l'éteint.
local _, root = ...
local ns = root.Plus

local Settings = ns.Map.Settings

local MT = {}
ns.MinimapTerrain = MT

Settings.Own("minimapTerrain", true)

local TILE = 1600 / 3           -- yards par case de la minimap (Map/Close.lua)
local CHECK = 0.25              -- s entre deux regards « faut-il dessiner ici ? »
local STILL = 0.05              -- yards : moins que ça, rien ne bouge
local CAVE_MARGIN = 15          -- yards autour de la boîte d'une caverne
local SQRT2 = math.sqrt(2)
-- (les six capitales : leurs rues, à l'air libre, dessinées par les cases)
local CITIES = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }
-- (les masques de forme : le dernier que la minimap a reçu, sinon selon sa forme)
local MASK_SQUARE = "Interface\\BUTTONS\\WHITE8X8"
local MASK_ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local D = ns.Map.Data.All()
local mask, maskAsset, seenMask
local tiles, tilePool = {}, {}  -- clé -> texture ; textures libres
local pics, picPool = {}, {}    -- (les images d'un plan en vue)
local lastView = {}
local mode, place               -- "tiles" / "pics" / "both" / nil ; le plan (une entrée de MapCaveMinimap, MapCityMinimap ou CityMinimap)
local drawnMode, drawnPlace

local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function Indoors()
    if not IsIndoors then return false end
    local ok, v = pcall(IsIndoors)
    return ok and Plain(v) and true or false
end

---------------------------------------------------------------------------
-- Le masque : la forme de la minimap, et ses bords (rien ne dépasse)
---------------------------------------------------------------------------
local function WantedMask()
    if seenMask then return seenMask end
    local shape = GetMinimapShape and Plain(GetMinimapShape())
    return shape == "SQUARE" and MASK_SQUARE or MASK_ROUND
end

local function Mask(mm)
    if not mask then
        mask = mm:CreateMaskTexture()
        mask:SetAllPoints(mm)
    end
    local want = WantedMask()
    if maskAsset ~= want then
        maskAsset = want
        if type(want) == "string" and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(want) then
            mask:SetAtlas(want)
        else
            mask:SetTexture(want, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        end
    end
    return mask
end

-- (le masque que la minimap reçoit, de My Interface Is Rich, du jeu ou d'un
-- autre addon : le nôtre prend le même. Un crochet, rien de posé en elle)
local function WatchMask(mm)
    if MT.watching or not (hooksecurefunc and mm.SetMaskTexture) then return end
    MT.watching = true
    hooksecurefunc(mm, "SetMaskTexture", function(_, asset)
        if asset then seenMask = asset end
    end)
end

---------------------------------------------------------------------------
-- Les textures, prises au fond de la minimap et rendues à leur réserve
---------------------------------------------------------------------------
local function Take(pool, mm, sub)
    local t = tremove(pool)
    if not t then
        t = mm:CreateTexture(nil, "BACKGROUND", nil, sub)
        t:AddMaskTexture(Mask(mm))
    end
    t:SetDrawLayer("BACKGROUND", sub)
    return t
end

local function Drop(list, pool, key)
    local t = list[key]
    t:Hide()
    t:ClearAllPoints()
    t.mtSize, t.mtTc, t.mtRot, t.mtShown = nil, nil, nil, nil
    list[key] = nil
    pool[#pool + 1] = t
end

local function DropAll()
    for key in pairs(tiles) do Drop(tiles, tilePool, key) end
    for key in pairs(pics) do Drop(pics, picPool, key) end
    drawnMode, drawnPlace = nil, nil
    lastView.cont = nil
end

-- Une image carrée de `side` yards centrée sur (x, y) du monde, tournée de
-- `rot` (plus la rotation de la minimap) ; `grow` : la place agrandie autour
-- d'elle (ses coordonnées de texture au-delà de l'image, ramenées à rien par
-- CLAMPTOBLACKADDITIVE), pour qu'une image tournée ne soit pas rognée.
-- Un pas ne change que le point d'ancrage : la taille, les coordonnées et la
-- rotation ne se reposent que si elles changent (des centaines d'images à
-- Hurlevent, à chaque image où tu marches)
local function Put(t, mm, v, x, y, side, rot, u1, v0, grow)
    local sx, sy = v.View(x, y)
    t:SetPoint("CENTER", mm, "CENTER", sx * v.scale, sy * v.scale)
    local px = side * v.scale * grow + 1    -- (un pixel de plus : pas de fente entre deux cases)
    if t.mtSize ~= px then
        t.mtSize = px
        t:SetSize(px, px)
    end
    if t.mtTc ~= grow then
        t.mtTc = grow
        local k = (grow - 1) / 2
        t:SetTexCoord(-k * u1, u1 * (1 + k), v0 - k * (1 - v0), 1 + k * (1 - v0))
        t.mtRot = nil       -- (la rotation se repose après les coordonnées)
    end
    local r = rot - (v.facing or 0)
    if t.SetRotation and t.mtRot ~= r then
        t.mtRot = r
        t:SetRotation(r)
    end
    if not t.mtShown then
        t.mtShown = true
        t:Show()
    end
end

---------------------------------------------------------------------------
-- Les rues d'une capitale : les cases de la minimap du jeu autour de toi
---------------------------------------------------------------------------
local wanted = {}
local function DrawTiles(mm, v)
    wipe(wanted)
    local list = D.MapMinimap and D.MapMinimap[v.here.cont]
    if list then
        local grow = v.facing and SQRT2 or 1
        local reach = v.radius * SQRT2 + TILE * grow / 2
        local px, py = v.px, v.py
        for tx = math.floor(32 - (py + reach) / TILE), math.floor(32 - (py - reach) / TILE) do
            for ty = math.floor(32 - (px + reach) / TILE), math.floor(32 - (px - reach) / TILE) do
                local fid = list[tx * 64 + ty]
                if fid then
                    local key = tx * 64 + ty
                    wanted[key] = true
                    local t = tiles[key]
                    if not t then
                        t = Take(tilePool, mm, -8)
                        t:SetTexture(fid, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE", "LINEAR")
                        tiles[key] = t
                    end
                    Put(t, mm, v, (31.5 - ty) * TILE, (31.5 - tx) * TILE, TILE, 0, 1, 0, grow)
                end
            end
        end
    end
    for key in pairs(tiles) do
        if not wanted[key] then Drop(tiles, tilePool, key) end
    end
end

---------------------------------------------------------------------------
-- Une caverne, une ville souterraine : les images de son plan en vue
-- (chacune : fichier, centre X, Y, côté en yards, rotation, u1, v0 ; l'étage
-- le plus bas d'abord, sous ceux du dessus)
---------------------------------------------------------------------------
local function DrawPics(mm, v, c)
    wipe(wanted)
    local p = c[6]
    local n = #p / 7
    -- (en vue : le carré de la minimap ; tournée, le cercle qui tient ses coins,
    -- et l'image tournée elle aussi)
    local turn = v.facing and SQRT2 or 1
    local reach = v.radius * turn
    for i = 1, n do
        local j = (i - 1) * 7
        local x, y, side = p[j + 2], p[j + 3], p[j + 4]
        local far = reach + side * SQRT2 / 2
        if math.abs(x - v.px) < far and math.abs(y - v.py) < far then
            wanted[i] = true
            local t = pics[i]
            if not t then
                t = Take(picPool, mm, math.min(7, -7 + math.floor((i - 1) * 15 / n)))
                t:SetTexture(p[j + 1], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE", "TRILINEAR")
                pics[i] = t
            end
            Put(t, mm, v, x, y, side, p[j + 5], p[j + 6], p[j + 7], 1)
        end
    end
    for key in pairs(pics) do
        if not wanted[key] then Drop(pics, picPool, key) end
    end
end

---------------------------------------------------------------------------
-- Où es-tu : les rues d'une capitale, un plan de l'intérieur, ou rien
---------------------------------------------------------------------------
local EMPTY = {}
local function CaveAt(here)
    for _, c in ipairs(D.MapCaveMinimap or EMPTY) do
        if c[1] == here.cont and here.x >= c[2] - CAVE_MARGIN and here.x <= c[4] + CAVE_MARGIN
            and here.y >= c[3] - CAVE_MARGIN and here.y <= c[5] + CAVE_MARGIN then
            return c
        end
    end
end

-- (Forgefer et Fossoyeuse : leur plan de l'intérieur, dedans comme « dehors » :
-- leurs cases vues du ciel montrent la montagne, les ruines au-dessus.
-- Hurlevent et Orgrimmar : leur plan sur les cases, dedans comme dehors :
-- leurs rues sont « dedans » pour le jeu, leurs abords dehors)
local function Where(here)
    local city = D.MapCityMinimap and D.MapCityMinimap[here.map]
    if city then return "pics", city end
    local plan = ns.CityMinimap and ns.CityMinimap[here.map]
    if plan and plan[1] == here.cont then return "both", plan end
    if Indoors() then
        local cave = CaveAt(here)
        if cave then return "pics", cave end
        return nil
    end
    if CITIES[here.map] then return "tiles" end
end

local function On()
    return Settings.Get("minimapTerrain") ~= false and not (ns.Conflict and ns.Conflict())
end

local function Update()
    local mm = _G.Minimap
    local v = mm and ns.TravelMinimap and ns.TravelMinimap.Viewer()
    if not (v and mode) then
        DropAll()
        return
    end
    WatchMask(mm)
    Mask(mm)
    local same = drawnMode == mode and drawnPlace == place
    if not same then DropAll() end       -- (un autre lieu : tout repart ; lastView oublié)
    local moved = ns.TravelMinimap.Moved(lastView, v, STILL)
    if same and not moved then return end
    drawnMode, drawnPlace = mode, place
    if mode ~= "pics" then DrawTiles(mm, v) end
    if mode ~= "tiles" then DrawPics(mm, v, place) end
end

-- (toutes les CHECK s : faut-il dessiner ici ? Puis, tant que oui, à chaque
-- image où tu bouges)
local driver = CreateFrame("Frame")
local wait = 0
driver:SetScript("OnUpdate", function(_, elapsed)
    local ok, err = pcall(function()
        wait = wait - elapsed
        if wait <= 0 then
            wait = CHECK
            local here = On() and ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
            if here then
                mode, place = Where(here)
            else
                mode, place = nil, nil
            end
        end
        if mode or drawnMode then Update() end
    end)
    if not ok then
        MT.err = err        -- (gardée pour MT.State : le jeu cache les erreurs par défaut)
        driver:Hide()
        pcall(DropAll)
        if geterrorhandler then geterrorhandler()(err) end
    end
end)

-- Son état, pour chercher pourquoi elle ne dessine pas :
-- /run print(MyMapIsRich.Plus.MinimapTerrain.State())
function MT.State()
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    local nt, np = 0, 0
    for _ in pairs(tiles) do nt = nt + 1 end
    for _ in pairs(pics) do np = np + 1 end
    local v = ns.TravelMinimap and ns.TravelMinimap.Viewer()
    return ("on=%s map=%s cont=%s x=%s y=%s indoors=%s mode=%s drawn=%s tiles=%d pics=%d radius=%s scale=%s driver=%s err=%s"):format(
        tostring(On()), tostring(here and here.map), tostring(here and here.cont),
        here and ("%.0f"):format(here.x) or "-", here and ("%.0f"):format(here.y) or "-",
        tostring(Indoors()), tostring(mode), tostring(drawnMode), nt, np,
        tostring(v and v.radius), tostring(v and v.scale), tostring(driver:IsShown()), tostring(MT.err))
end

-- (le réglage changé : tout repart au prochain regard)
ns.On("OPTIONS", function() wait = 0 end)

-- (/mmir sonde processeur : son temps, pendant une mesure seulement ; Core.lua)
ns.MeterScript(driver, "OnUpdate", "Layers/MinimapTerrain")
