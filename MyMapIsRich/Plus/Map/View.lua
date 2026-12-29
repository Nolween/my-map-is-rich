-- La vue de la carte : la carte plein écran (ou réduite en fenêtre), à la
-- souris et à la manette. En code de My Map Is Rich depuis la 0.12.0 (elle
-- venait de Map/PadView.lua et Map/WorldMap.lua d'OpenMap).
--
-- La carte du jeu s'ouvre et se ferme comme toujours (M, Échap, B) ; elle
-- reste ouverte dessous, invisible. Rien n'y est écrit ni remplacé : seul
-- l'enfant de son cadre de défilement est rendu transparent tant que la vue
-- le couvre, et ses fonctions de manette sont seulement accrochées
-- (hooksecurefunc). Le code de l'interface manette du jeu (son curseur, B, la
-- croix, le focus) reste ainsi le sien.
--
-- Une seconde exception, depuis la 1.4.3 : la carte réduite qu'on tire par
-- la liste des quêtes déplace la fenêtre de la carte du jeu, qu'elle couvre.
-- Seulement sa place (ClearAllPoints / SetPoint), carte réduite et hors
-- combat ; ni SetMovable, ni script posé sur elle, aucun de ses scripts ne
-- tourne. La place que le jeu lui donnait lui est rendue par « /mmir carte
-- replacer » (V.ResetPlace).
-- Depuis la 2.3.6, sa taille aussi : la carte réduite réglée de 70 à 200 %
-- (Réglages › Carte) change l'échelle de cette fenêtre (SetScale), carte
-- réduite et hors combat ; nos cadres posés sur elle prennent l'échelle
-- inverse, leurs textes gardent leur taille. En plein écran, hors de nos
-- continents ou par « /mmir carte replacer », elle retrouve la sienne
-- (ApplyScale).
--
-- Hors de nos continents (depuis la 1.7.1) : sur une terre que la carte d'un
-- seul tenant n'a pas (l'île de Zephras, ajoutée par Forever), la vue ne
-- s'ouvre pas et V.On() est faux ; la carte du jeu reste telle quelle, la
-- manette à elle (Away, plus bas).
--
-- Sur la vue : le dessin de la carte (Map/Art.lua, et son zoom rapproché,
-- Map/Close.lua), ses icônes (Map/PinSets.lua) et celles des calques de Plus, celles des autres addons
-- (Map/Hbd.lua), ta flèche, la zone d'une quête.
--   la souris   la molette zoome autour du curseur, tirer déplace, un clic
--               gauche entre dans la zone (ou presse l'icône), un clic droit
--               en sort ; avec Maj, Ctrl ou Alt, ce que Plus en fait d'abord
--               (UI/MapChrome.lua), le bouton du milieu te localise ;
--   la manette  le curseur est celui du jeu, reporté à la même place sur la
--               vue (Project) ; le stick droit zoome autour de lui (ou fait
--               tourner la molette d'une fenêtre sous lui) ; le curseur au
--               bord fait glisser la carte ; A presse le bouton ou l'icône
--               dessous, sinon entre dans la zone ; X ferme ce qui est ouvert
--               (la carte d'un donjon, la plume), sinon Plus en décide ; le
--               stick gauche enfoncé pose le point de destination là.
local _, root = ...
local ns = root.Plus
local L = ns.L

local V = ns.Map.View
local C = ns.Map.Cursor
local K = ns.Map.Coords
local A = ns.Map.Art
local P = ns.Map.Pins
local LK = ns.Map.Look
local HB = ns.Map.Hbd        -- (pas « H » : c'est la hauteur du dessin, dans plusieurs fonctions)
local S = ns.Map.Settings

local ART_RANGE = 80            -- les niveaux de cadre que prend le dessin
local GLIDE_TIME = 0.4          -- la glissade de A et X, comme celle d'un clic
local PAD_ZOOM_RATE = 1.8       -- le stick droit à fond, par seconde (en zoom logarithmique)
local CITY_ZOOM = 1.5           -- plus près au-dessus d'une ville
local CAVE_FILL = 0.9           -- ... et sur une grotte, jusqu'à ce que sa carte remplisse tant de la vue
local CAVE_DEEPER = 6           -- ... mais pas plus de tant de fois le zoom le plus profond réglé
local PLAYER_EVERY = 0.1        -- secondes entre deux places de ta flèche
local REACH = 12                -- px du curseur où une icône compte comme dessous
local HOVER_EVERY = 0.05        -- secondes entre deux regards sous le curseur
local EDGE_NEAR = 2             -- le curseur aussi près du bord de ses bornes y est
local EDGE_PUSH = 0.3           -- le stick gauche poussé vers ce bord : la carte glisse
local EDGE_PAN = 700            -- px de vue par seconde à fond, tant que la vitesse du jeu n'est pas vue
local WHEEL_EVERY = 0.12        -- secondes entre deux crans de molette du stick droit à fond
local ARROW_ABOVE = 8500        -- ta flèche : tant de niveaux au-dessus de la vue (au-dessus des icônes de Questie)
local POINTER_LEVEL = 9990      -- le curseur de la manette, au-dessus de tout
local SMALL_W, SMALL_H = 0.66, 0.72   -- la carte réduite, la carte du jeu en plein écran quand même
local PREPARE_AFTER = 3         -- secondes après la connexion : le dessin se bâtit en arrière-plan (l'écran de chargement passé)
local Clock = debugprofilestop  -- (ms ; peut manquer : rien n'est alors mesuré)

local map, sc, view, canvas
local pointer                   -- le curseur de la manette, redessiné sur l'art (celui du jeu est dessous)
local built, failed = false, false
local prepared, finished = false, false   -- les niveaux posés et le dessin lancé (Prepare) ; la vue finie (Finish)
local artBase                   -- le niveau de la vue, que le dessin prend au-dessus (Prepare)
local rushIcons                 -- MAP_BUILT en cours, un calque par image : « tout le reste maintenant »
local covered = false           -- les niveaux revus à la première ouverture (Recover)
local warmed = false            -- la vue posée carte fermée (Warm) : pas celle où ouvrir
local open = {}                 -- l'ouverture en cours de mesure : { at (Clock), t (secondes depuis), first (sa première vue pas encore posée) }
local OPEN_WATCH = 2            -- secondes d'une ouverture mesurées, son image la plus longue (/mmir carte temps)
local u, v, zoom                -- la vue : son centre (le monde, 0..1) et son zoom (1 : le monde entier)
local glide                     -- la glissade de A ou X en cours
local lastX, lastY              -- le curseur de la manette à l'image d'avant (px de l'écran)
local dirty = false
local drag                      -- la souris qui tire la vue : { x, y, u, v, moved }
local playerWait, hoverWait = 0, 0
local hbdWait = 0
local hovered                   -- l'icône sous le curseur de la manette, survolée comme à la souris
local overWindow, wheelFrame    -- le curseur sur une fenêtre de l'addon, et ce qui y défile
local edgePan = EDGE_PAN
local wheelWait = 0
local stickZoomAt = -10         -- quand le stick droit a zoomé pour la dernière fois (GetTime)
local small = false
local scaleNow = 1              -- la taille de la carte réduite posée maintenant (1 : aucune ; ApplyScale)
local scaleBase, scaleSet       -- l'échelle que le jeu donnait à sa fenêtre, et celle que nous lui avons posée
local scaleWait = false         -- un changement de taille attend la fin du combat
local grip                      -- le panneau qui reste à l'écran avec la carte réduite (la liste des quêtes)
local placedAs                  -- où la vue est posée : « full », ou { l'écart du bas } ou { largeur, hauteur } (PlaceView)
local ApplyScale
local area = {}                 -- la zone d'une quête : { frame, quest, map, hoverQ/M, focusQ/M, failed }
local place = {}                -- le lieu sous le curseur (ou au centre) : { key, fishKey, zone, continent }
local onClick, onOut, onPress   -- ce que Plus fait d'un clic, du X de la manette, d'une icône choisie
local ownPress = false          -- (V.PinAction : l'action de l'icône elle-même, sans la fiche de Plus)
local diag = { started = 0, setup = "VIEW_SETUP_NOT_YET", shows = 0, why = "VIEW_WHY_NOT_YET" }
local Press, DrawArea

local function Clamp(x, lo, hi) return math.max(lo, math.min(hi, x)) end

local function Plain(val)
    if issecretvalue and issecretvalue(val) then return nil end
    return val
end

---------------------------------------------------------------------------
-- La géométrie
---------------------------------------------------------------------------
-- (open.size : la taille de la vue supposée, carte fermée, Warm)
local function FitPx()
    local W, H = A.Size()
    local w, h = view:GetWidth(), view:GetHeight()
    if open.size then w, h = open.size[1], open.size[2] end
    return math.min(w / W, h / H)
end

-- (le détail de l'art suit la surface de la vue, pas seulement sa largeur)
local function DetailK()
    local W, H = A.Size()
    local w, h = view:GetWidth(), view:GetHeight()
    if open.size then w, h = open.size[1], open.size[2] end
    local k = ns.Map.Data.ClientZoom()
    if not W or w <= 0 or h <= 0 then return 1 / k end
    return math.min(w / W, h / H) / math.sqrt(w * h / (W * H)) / k
end

local function Stitchable(mapID)
    if not mapID or mapID == K.World() then return mapID == K.World() end
    local info = C_Map.GetMapInfo(mapID)
    if not info or (info.mapType ~= Enum.UIMapType.Continent and info.mapType ~= Enum.UIMapType.Zone) then return false end
    return A.Rect(mapID) ~= nil and A.ArtSize(mapID) ~= nil and A.Stitched(mapID, true)
end

local function FitZoom(mapID)
    local W, H = A.Size()
    local l, r, t, b = A.Rect(mapID)
    if not l then return 1 end
    return math.min(view:GetWidth() / ((r - l) * W), view:GetHeight() / ((b - t) * H)) / FitPx()
end

-- Le zoom le plus profond en (cu, cv) : le réglage, plus loin sur une ville, dont la carte est petite. Et sur une
-- grotte ou les abords d'un donjon (Map/Close.lua, A.CaveRectAt) jusqu'à ce que sa carte remplisse la vue : au-delà
-- du réglage, qui laisse la plupart des grottes grandes comme un point (leur carte est plus fine que celle de la
-- terre), mais à son pas (un réglage bas reste plus bas) et jamais plus loin qu'une ville au réglage le plus fort.
-- (Le MaxZoomAt de la vue d'OpenMap ; perdu avec elle en 0.12.0)
local function MostAt(cu, cv)
    local base = LK.MaxZoom() or 64
    local most = base * ((cu and A.InCity and A.InCity(cu, cv)) and CITY_ZOOM or 1)
    if cu and A.CaveRectAt then
        local u0, v0, u1, v1 = A.CaveRectAt(cu, cv)
        local W, H = A.Size()
        if u0 and W and u1 > u0 and v1 > v0 then
            local fit = math.min(view:GetWidth() / ((u1 - u0) * W), view:GetHeight() / ((v1 - v0) * H)) / FitPx()
            local _, top = LK.Range("maxZoom")
            most = math.max(most, math.min((top or base) * CITY_ZOOM, base * CAVE_DEEPER, fit * CAVE_FILL))
        end
    end
    return most
end

-- Un point de l'écran (px, comme GetCursorPosition) -> son écart au centre de la vue (px de vue, y vers le bas)
local function Offset(x, y)
    local l, b, w, h = view:GetRect()
    if not l then return 0, 0 end
    local es = view:GetEffectiveScale()
    return x / es - (l + w / 2), (b + h / 2) - y / es
end

-- Le point du monde à un écart de la vue
local function WorldAt(sx, sy)
    local W, H = A.Size()
    local px = FitPx() * zoom
    return u + sx / (W * px), v + sy / (H * px)
end

-- Les bornes du curseur du jeu (ses unités) : là où il peut aller sur sa carte.
-- Pas toujours tout son cadre de défilement : le pied de l'interface manette,
-- ou une carte plus petite que le cadre, le tiennent loin d'un bord. Lues comme
-- le jeu le borne : un point très loin de chaque côté, ramené, est un coin
local function Bounds(soft)
    local bd = soft.bounds
    if not (bd and bd.ClampPointInBounds) then return end
    local ok1, l, b = pcall(bd.ClampPointInBounds, bd, -1e6, -1e6)
    local ok2, r, t = pcall(bd.ClampPointInBounds, bd, 1e6, 1e6)
    if not (ok1 and ok2) or type(l) ~= "number" or type(b) ~= "number" or type(r) ~= "number" or type(t) ~= "number" then return end
    local sl, sb, sw, sh = sc:GetRect()
    if sl then
        local k = sc:GetEffectiveScale() / soft:GetEffectiveScale()
        l, b = math.max(l, sl * k), math.max(b, sb * k)
        r, t = math.min(r, (sl + sw) * k), math.min(t, (sb + sh) * k)
    end
    if r - l < 20 or t - b < 20 then return end
    return l, b, r, t
end

-- Le curseur du jeu reste sur le cadre de défilement de sa carte, plus petit
-- que la vue : sa place dans ses bornes est reportée à la même place sur la
-- vue (px de l'écran), pour qu'il atteigne ses quatre bords
local function Project(soft, cx, cy)
    local es = soft:GetEffectiveScale()
    local vl, vb, vw, vh = view:GetRect()
    if not vl then return cx * es, cy * es end
    local fx, fy
    local l, b, r, t = Bounds(soft)
    if l then
        fx, fy = (cx - l) / (r - l), (cy - b) / (t - b)
    else
        local sl, sb, sw, sh = sc:GetRect()
        if not sl or sw <= 0 or sh <= 0 then return cx * es, cy * es end
        local ses = sc:GetEffectiveScale()
        fx, fy = (cx * es / ses - sl) / sw, (cy * es / ses - sb) / sh
    end
    fx, fy = Clamp(fx, 0, 1), Clamp(fy, 0, 1)
    local ves = view:GetEffectiveScale()
    return (vl + fx * vw) * ves, (vb + fy * vh) * ves
end

-- Le curseur de la manette (px de l'écran), tant que la carte a la manette
local function Cursor()
    local soft = _G.SoftCursor
    if not (soft and soft:IsShown()) then return end
    if map.IsCanvasGamepadFocus and not map:IsCanvasGamepadFocus() then return end
    local cx, cy = soft:GetCenter()
    if not cx then return end
    return Project(soft, cx, cy)
end

-- Le stick gauche qui pousse le curseur contre le bord de ses bornes : la
-- carte glisse de ce côté, là où le jeu ne la fait pas glisser lui-même
local function EdgePush()
    local soft = _G.SoftCursor
    if not soft then return 0, 0 end
    local cx, cy = soft:GetCenter()
    local l, b, r, t = Bounds(soft)
    if not (cx and l) then return 0, 0 end
    local sx, sy = C.Stick()
    if not sx then return 0, 0 end
    local px, py = 0, 0
    if (sx <= -EDGE_PUSH and cx <= l + EDGE_NEAR) or (sx >= EDGE_PUSH and cx >= r - EDGE_NEAR) then px = Clamp(sx, -1, 1) end
    if (sy <= -EDGE_PUSH and cy <= b + EDGE_NEAR) or (sy >= EDGE_PUSH and cy >= t - EDGE_NEAR) then py = Clamp(sy, -1, 1) end
    return px, py
end

-- La souris (px de l'écran), sur la vue
local function MouseXY()
    if not (view and view:IsVisible() and view:IsMouseOver()) then return end
    return GetCursorPosition()
end

---------------------------------------------------------------------------
-- La vue posée
---------------------------------------------------------------------------
local function Apply()
    dirty = false
    local W, H = A.Size()
    local px = FitPx() * zoom
    if not W or px <= 0 then return end
    zoom = math.max(1, zoom)        -- (pas de plafond ici : MostAt borne les gestes, la vue posée reste où elle est)
    u, v = Clamp(u, 0, 1), Clamp(v, 0, 1)
    -- (déjà là, une carte rouverte sans avoir bougé : le reposer remettrait en page tout ce qu'il porte,
    -- des milliers de textures)
    if canvas.atPx ~= px or canvas.atU ~= u or canvas.atV ~= v then
        canvas.atPx, canvas.atU, canvas.atV = px, u, v
        canvas:SetScale(px)
        canvas:ClearAllPoints()
        canvas:SetPoint("TOPLEFT", view, "CENTER", -u * W, v * H)     -- (en unités du canevas)
    end
    local dk = DetailK()
    A.SetZoom(zoom * dk, px)
    local hw, hh = view:GetWidth() / 2, view:GetHeight() / 2
    if open.size then hw, hh = open.size[1] / 2, open.size[2] / 2 end
    A.SetView(u, v, hw / (W * px), hh / (H * px), zoom * dk, zoom / ns.Map.Data.ClientZoom())
    P.PlacePlayer()
    HB.Place(u, v, zoom, W, H, px, hw, hh)
    -- (la zone de la quête redessinée à la nouvelle échelle)
    if area.quest and area.frame then DrawArea(area.frame, area.quest) end
end

-- Zoomer jusqu'à `to`, le point du monde sous l'écart (sx, sy) gardé là
local function ZoomAbout(sx, sy, to)
    local W, H = A.Size()
    local cu, cv = WorldAt(sx, sy)
    local most = MostAt(cu, cv)
    if to > zoom then most = math.max(most, zoom) end
    to = Clamp(to, 1, most)
    local px = FitPx() * to
    u, v, zoom = cu - sx / (W * px), cv - sy / (H * px), to
    dirty = true
end

local function GlideTo(tu, tv, tz)
    glide = { u0 = u, v0 = v, z0 = zoom, u1 = tu, v1 = tv, z1 = Clamp(tz, 1, MostAt(tu, tv)), t = 0 }
end

local function Glide(elapsed)
    local a = glide
    a.t = math.min(1, a.t + elapsed / GLIDE_TIME)
    local e = a.t * a.t * (3 - 2 * a.t)
    zoom = math.exp(math.log(a.z0) + (math.log(a.z1) - math.log(a.z0)) * e)
    -- (le centre suit 1/zoom : un seul zoom autour d'un point fixe)
    local w = math.abs(a.z1 - a.z0) < 1e-6 and e or (1 / a.z0 - 1 / zoom) / (1 / a.z0 - 1 / a.z1)
    u, v = a.u0 + (a.u1 - a.u0) * w, a.v0 + (a.v1 - a.v0) * w
    if a.t >= 1 then glide = nil end
    dirty = true
end

-- A : dans la zone (ou le continent) sous le curseur, ou l'icône dessous
-- pressée ; X : un niveau plus loin (comme un clic, un clic droit)
local function Step(inward, pad)
    -- (les fenêtres de l'addon sur la carte d'abord, les boutons de la carte d'un donjon)
    if inward and lastX and C.Press(lastX, lastY) then return end
    -- (le X de la manette : la taille de la carte, partout, Plus d'abord ; le
    -- clic droit de la souris garde son sens, plus bas)
    if not inward and pad and onOut then
        local ok, taken = pcall(onOut)
        if ok and taken then return end
    end
    if ns.Map.Dungeons.Shown() then
        if not inward then ns.Map.Dungeons.Close() end      -- (le clic droit : en sortir)
        return
    end
    -- la plume sortie : A pose la plume ou la lève, le clic droit la range
    if ns.Map.Sketch.Drawing() and ns.Sketch then
        if inward then ns.Sketch.PadPress() else ns.Sketch.Toggle(false) end
        return
    end
    -- le mode épingle : A en pose une là où est le curseur
    local E = ns.Map.MyPins
    if inward and E.Mode and E.Mode() and lastX and E.DropAt then
        local cu, cv = WorldAt(Offset(lastX, lastY))
        E.SetMode(false)
        E.DropAt(cu, cv)
        return
    end
    -- (l'icône sous le curseur pressée ; une qui n'a rien à presser laisse passer A)
    if inward and hovered and hovered:IsVisible() and not (hovered.openmapNoPress and not hovered.OnClick) then return Press(hovered) end
    local cu, cv
    if lastX then cu, cv = WorldAt(Offset(lastX, lastY)) else cu, cv = u, v end
    local chain = K.ChainAt(cu, cv)
    local world = K.World()
    if inward then
        for _, id in ipairs(chain) do
            if id ~= world and Stitchable(id) and FitZoom(id) > zoom * 1.05 then
                local l, r, t, b = A.Rect(id)
                GlideTo((l + r) / 2, (t + b) / 2, FitZoom(id))
                return
            end
        end
    else
        local target = world
        for _, id in ipairs(chain) do
            if id ~= world and Stitchable(id) and FitZoom(id) < zoom * 0.95 then target = id end
        end
        local l, r, t, b = A.Rect(target)
        if l then GlideTo((l + r) / 2, (t + b) / 2, FitZoom(target)) end
    end
end

local function UpdatePlayer()
    if not K.UnitWorld then return end                -- (Layers/Locate.lua)
    local pu, pv = K.UnitWorld("player")
    if not pu then P.SetPlayer(nil) return end
    P.SetPlayer(pu, pv, Plain(GetPlayerFacing and GetPlayerFacing()))
end

---------------------------------------------------------------------------
-- Le curseur de la manette, redessiné sur l'art comme le jeu le dessine (son
-- losange, et des traits jusqu'aux bords de la vue) : celui du jeu est sous la vue
---------------------------------------------------------------------------
local function Pointer(x, y)
    if not pointer then return end
    if not x then pointer:Hide() return end
    local sx, sy = Offset(x, y)
    local w, h = view:GetWidth(), view:GetHeight()
    local d, gap = pointer.diamond, 16
    d:ClearAllPoints()
    d:SetPoint("CENTER", view, "CENTER", sx, -sy)
    local lines = pointer.lines
    local lens = { w / 2 + sx - gap, w / 2 - sx - gap, h / 2 + sy - gap, h / 2 - sy - gap }
    lines[1]:ClearAllPoints() lines[1]:SetPoint("RIGHT", view, "CENTER", sx - gap, -sy)
    lines[2]:ClearAllPoints() lines[2]:SetPoint("LEFT", view, "CENTER", sx + gap, -sy)
    lines[3]:ClearAllPoints() lines[3]:SetPoint("BOTTOM", view, "CENTER", sx, -sy + gap)
    lines[4]:ClearAllPoints() lines[4]:SetPoint("TOP", view, "CENTER", sx, -sy - gap)
    for i = 1, 4 do
        local len = lens[i]
        if len >= 1 then
            if i <= 2 then lines[i]:SetSize(len, 2) else lines[i]:SetSize(2, len) end
            lines[i]:Show()
        else
            lines[i]:Hide()
        end
    end
    pointer:Show()
end

local function MakePointer(strata)
    -- (sur la carte du jeu, pas dans la vue : la vue découpe ses enfants, et
    -- le curseur se dessine d'un bloc, à son propre niveau)
    pointer = CreateFrame("Frame", nil, map)
    pointer:SetScale(1 / scaleNow)   -- (l'échelle de la vue : ApplyScale)
    if strata then pointer:SetFrameStrata(strata) end
    pointer:SetAllPoints(view)
    pointer:SetFrameLevel(POINTER_LEVEL)
    pointer:Hide()
    local shade = pointer:CreateTexture(nil, "OVERLAY", nil, 6)
    local d = pointer:CreateTexture(nil, "OVERLAY", nil, 7)
    for i, t in ipairs({ shade, d }) do
        if not pcall(t.SetAtlas, t, "gamepad-mapquestlog-cursor-diamond-gold") then
            t:SetTexture("Interface\\Minimap\\Ping\\ping5")
        end
        t:SetSize(i == 1 and 38 or 35, i == 1 and 38 or 35)
    end
    shade:SetVertexColor(0, 0, 0)
    shade:SetPoint("CENTER", d, "CENTER")
    pointer.diamond = d
    pointer.lines = {}
    for i = 1, 4 do
        local line = pointer:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(1, 0.82, 0, 0.6)
        pointer.lines[i] = line
    end
end

---------------------------------------------------------------------------
-- Le lieu sous le curseur (sinon au centre de la vue) : son nom avec les
-- niveaux de la zone, la pêche, sa carte et son continent, pour l'habillage
-- de la carte (UI/MapChrome.lua, par V.Place)
---------------------------------------------------------------------------
local function ContinentOf(chain)
    for _, id in ipairs(chain) do
        local info = id ~= K.World() and C_Map.GetMapInfo(id)
        if info and info.mapType == Enum.UIMapType.Continent then return info.name end
    end
end

-- (l'étiquette de zone de la carte du jeu, par-dessus la vue : cachée tant qu'elle est là)
local function GameLabel(alpha)
    for provider in pairs(map.dataProviders or {}) do
        if type(provider) == "table" and provider.Label and provider.Label.SetLabel then provider.Label:SetAlpha(alpha) end
    end
end

local function PlaceAt(x, y)
    local text, fishText, zone, continent
    local cu, cv
    if x then cu, cv = WorldAt(Offset(x, y)) else cu, cv = u, v end
    local chain = K.ChainAt(cu, cv)
    local id = chain[#chain]
    if id and id ~= K.World() and ns.ZoneInfo then
        local l, r, t, b = A.Rect(id)
        if l and r > l and b > t then
            -- (vue de plus loin que la zone : son nom et ses niveaux ; dessus : le lieu là)
            local whole = Stitchable(id) and FitZoom(id) > zoom * 1.05
            local ok, a, c = pcall(ns.ZoneInfo.PlaceLabel, id, (cu - l) / (r - l), (cv - t) / (b - t), whole)
            if ok then text, fishText, zone = a, c, id end
        end
    end
    if text then
        local ok, name = pcall(ContinentOf, chain)
        continent = ok and name or nil
    end
    place.key, place.fishKey, place.zone, place.continent = text, text and (fishText or "") or nil, zone, continent
end

---------------------------------------------------------------------------
-- La zone d'une quête, ombrée comme la carte du jeu ombre les siennes (son
-- QuestPOIFrame), sur le canevas de la vue au-dessus de l'art, sous les
-- icônes : celle de la quête survolée, sinon celle de la quête suivie
---------------------------------------------------------------------------
-- (dessinée pour la place du cadre à l'écran maintenant : le jeu ne la
-- calcule qu'à la mise en page suivante)
function DrawArea(f, questID)
    canvas:GetRect()
    f:GetRect()
    pcall(f.DrawNone, f)
    return pcall(f.DrawBlob, f, questID, true)
end

local function ShowArea()
    local f = area.frame
    local questID, mapID = area.hoverQ, area.hoverM
    if not questID then questID, mapID = area.focusQ, area.focusM end
    if not (questID and mapID and built and view:IsShown() and A.Rect(mapID)) then
        if f then
            pcall(f.DrawNone, f)
            f:Hide()
        end
        area.quest, area.map = nil, nil
        return
    end
    if not f then
        if area.failed then return end
        local ok, made = pcall(CreateFrame, "QuestPOIFrame", nil, canvas)
        if not ok or not made or not made.DrawBlob then area.failed = true return end
        f = made
        pcall(f.SetFillTexture, f, "Interface\\WorldMap\\UI-QuestBlob-Inside")
        pcall(f.SetBorderTexture, f, "Interface\\WorldMap\\UI-QuestBlob-Outside")
        pcall(f.SetFillAlpha, f, 128)
        pcall(f.SetBorderAlpha, f, 192)
        pcall(f.SetBorderScalar, f, 1.0)
        f:SetFrameLevel((A.artTop or canvas:GetFrameLevel() + ART_RANGE) + 1)
        area.frame = f
    end
    if area.quest == questID and area.map == mapID and f:IsShown() then return end
    local W, H = A.Size()
    local l, r, t, b = A.Rect(mapID)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", canvas, "TOPLEFT", l * W, -t * H)   -- (en unités du canevas, comme l'art)
    f:SetSize((r - l) * W, (b - t) * H)
    if f.SetMapID then pcall(f.SetMapID, f, mapID) end
    f:Show()
    if not DrawArea(f, questID) then f:Hide() return end
    area.quest, area.map = questID, mapID
end

---------------------------------------------------------------------------
-- L'icône sous le curseur : survolée comme à la souris (son info-bulle, sa
-- surbrillance), pressée par A ou un clic
---------------------------------------------------------------------------
local function Enter(pin)
    if pin == hovered then return end
    local was = hovered
    hovered = pin
    if was then
        if was.UnlockHighlight then was:UnlockHighlight() end
        local leave = was:GetScript("OnLeave")
        if leave then pcall(leave, was, false) end
        local own = _G.QuestieGamepadMapTooltip
        if HB.Shown(was) and own and own ~= GameTooltip then own:Hide() end
    end
    if pin then
        if pin.LockHighlight then pin:LockHighlight() end
        if HB.IsQuestie(pin) then                -- (celle de Questie : son info-bulle, d'ici)
            HB.Tip(pin, _G.QuestieGamepadMapTooltip or GameTooltip)
        else
            local enter = pin:GetScript("OnEnter")
            if enter then pcall(enter, pin, false) end
        end
    end
end

function Press(pin)
    -- (la fiche de Plus d'abord, ou ce que Maj, Ctrl, Alt demandent ; une
    -- icône sans place dans le monde, celle d'un autre addon, suit son cours)
    if not ownPress and onPress and pin.u and pin.v and not pin.away then
        local ok, taken = pcall(onPress, pin)
        if ok and taken then return end
    end
    -- ton épingle : sa fiche
    local p = pin.data
    if type(p) == "table" and p.id and p.map and p.x and pin.OnClick then
        pcall(pin.OnClick, pin)
        return
    end
    -- une entrée de donjon : sa carte (ou, les cartes éteintes, la vue s'en approche)
    if pin.instances then
        if pin.OnClick and ns.Map.Dungeons.MapsOn() then
            pcall(pin.OnClick, pin)
        elseif pin.u then
            GlideTo(pin.u, pin.v, math.max(zoom, 12))
        end
        return
    end
    -- un quai vers une île hors du monde dessiné : l'autre bout
    if pin.away then
        if pin.to then GlideTo(pin.to[1], pin.to[2], math.max(zoom, 6)) end
        return
    end
    if pin.OnClick then pcall(pin.OnClick, pin) end
    -- (son info-bulle de nouveau : le clic change ce qu'elle dit, le trajet d'un maître de vol)
    if hovered == pin then
        local enter = pin:GetScript("OnEnter")
        if enter then pcall(enter, pin, false) end
    end
end

---------------------------------------------------------------------------
-- La carte réduite déplacée, tirée par la liste des quêtes (UI/QuestPanel.lua :
-- V.StartMove). Elle couvre la fenêtre de la carte du jeu : c'est cette
-- fenêtre qui change de place (voir en tête du fichier), hors combat. Sa place
-- est gardée (le réglage « smallAt » : son centre, en unités de l'écran) ;
-- ce qui doit rester à l'écran, la carte et la liste, est mesuré à chaque
-- image (sa taille change : 2.3.6). Le jeu qui la replace (à l'ouverture, une
-- autre fenêtre ouverte) est repris à l'image d'après. « MAP_MOVED » prévient
-- l'habillage (sa croix sécurisée la suit)
---------------------------------------------------------------------------
S.Own("smallAt", false)
S.Own("smallScale", 1)          -- la taille de la carte réduite (2.3.6 : ApplyScale)

local moving             -- la carte tirée : { x, y (le curseur au départ), cx, cy (le centre au départ), at }
local home               -- la place que le jeu donnait à sa fenêtre : { point, cadre, point, x, y }
local placedX, placedY   -- le centre que nous lui avons donné en dernier

local function Movable()
    return small and map ~= nil and map:IsShown() and not InCombatLockdown()
        and not (map.IsMaximized and map:IsMaximized())
end

-- Le rectangle d'un cadre, en unités de l'écran (UIParent)
local function Rect(f)
    local l, r, b, t = f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop()
    if not (l and r and b and t) then return end
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return l * k, r * k, b * k, t * k
end

local function WindowCenter()
    local l, r, b, t = Rect(map)
    if not l then return end
    return (l + r) / 2, (b + t) / 2
end

-- Les bords de ce qui doit rester à l'écran, depuis le centre cx, cy de la
-- fenêtre : la vue, et la liste des quêtes quand elle est là
local function Extents(cx, cy)
    local l, r, b, t = Rect(view)
    if not l then return 0, 0, 0, 0 end
    -- (2.6.0 : la fenêtre de la carte réduite, sa barre de titre et son pied
    -- compris : UI/MapWindow.lua)
    local win = ns.MapWindow and ns.MapWindow.Shown() and ns.MapWindow.Frame()
    for _, f in ipairs({ grip or false, win or false }) do
        if f and f:IsVisible() then
            local gl, gr, gb, gt = Rect(f)
            if gl then l, r, b, t = math.min(l, gl), math.max(r, gr), math.min(b, gb), math.max(t, gt) end
        end
    end
    return cx - l, r - cx, cy - b, t - cy
end

-- Le centre voulu, gardé dans l'écran : la carte et la liste n'en sortent pas
-- (plus grandes que lui : son bord gauche et son haut, le titre, restent dedans)
local function OnScreen(x, y, l, r, b, t)
    local W, H = UIParent:GetWidth(), UIParent:GetHeight()
    return math.max(l, math.min(x, W - r)), math.min(H - t, math.max(y, b))
end

local function Near(a, b) return a and b and math.abs(a - b) < 0.5 end

local function KeepWindow()
    if not Movable() then return end
    local at = S.Get("smallAt")
    local cx, cy = WindowCenter()
    if not cx then return end
    if type(at) ~= "table" or type(at.x) ~= "number" or type(at.y) ~= "number" then
        -- (jamais tirée, mais plus grande ou plus petite : gardée là où elle
        -- est, et à l'écran)
        if scaleNow == 1 then return end
        at = { x = cx, y = cy }
        S.Set("smallAt", at)
    end
    local x, y = OnScreen(at.x, at.y, Extents(cx, cy))
    if Near(cx, x) and Near(cy, y) then return end
    if not (Near(cx, placedX) and Near(cy, placedY)) then
        -- (le jeu l'a posée là : sa place, pour la lui rendre)
        local p, rel, rp, ox, oy = map:GetPoint(1)
        home = p and { p, rel, rp, ox, oy } or nil
    end
    local k = UIParent:GetEffectiveScale() / map:GetEffectiveScale()
    map:ClearAllPoints()
    map:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * k, y * k)
    placedX, placedY = x, y
    ns.Fire("MAP_MOVED")
end

-- La carte réduite prise à la souris par grabbed (la liste des quêtes) : rend
-- false si elle ne peut pas bouger (plein écran, en combat)
function V.StartMove(grabbed)
    moving = nil
    if not (view and Movable()) then return false end
    if grabbed then grip = grabbed end
    local cx, cy = WindowCenter()
    if not cx then return false end
    local mx, my = GetCursorPosition()
    moving = { x = mx, y = my, cx = cx, cy = cy, at = { x = cx, y = cy } }
    return true
end

function V.StopMove() moving = nil end

-- Chaque image : la carte qui suit la souris, et sa place reprise au jeu
local function Move()
    local m = moving
    if m then
        if not (IsMouseButtonDown("LeftButton") and Movable()) then
            moving = nil
        else
            local mx, my = GetCursorPosition()
            local es = UIParent:GetEffectiveScale()
            m.at.x, m.at.y = m.cx + (mx - m.x) / es, m.cy + (my - m.y) / es
            S.Set("smallAt", m.at)
        end
    end
    if small then KeepWindow() end
end

-- Sa place et sa taille rendues au jeu (/mmir carte replacer) ; plus rien
-- n'est repris. (Sa taille d'abord : la place du jeu est écrite à son échelle)
function V.ResetPlace()
    moving = nil
    S.Set("smallAt", nil)
    S.Set("smallScale", nil)
    if ApplyScale then ApplyScale() end
    if home and map and not InCombatLockdown() then
        map:ClearAllPoints()
        map:SetPoint(home[1], home[2], home[3], home[4], home[5])
        ns.Fire("MAP_MOVED")
    end
    home, placedX, placedY = nil, nil, nil
end

---------------------------------------------------------------------------
-- Chaque image
---------------------------------------------------------------------------
local function OnUpdate(_, elapsed)
    -- (la taille de la fenêtre du jeu vient de changer, ApplyScale : l'image la plus longue des six suivantes,
    -- rangée avec l'heure dans openTimes.scales, pour /mmir carte temps)
    if open.sc then
        local s = open.sc
        s[3] = s[3] + 1
        if elapsed * 1000 > s[2] then s[2] = elapsed * 1000 end
        if s[3] >= 6 then
            open.sc = nil
            if ns.db then
                local saved = type(ns.db.openTimes) == "table" and ns.db.openTimes or {}
                ns.db.openTimes = saved
                saved.scales = type(saved.scales) == "table" and saved.scales or {}
                if #saved.scales >= 40 then table.remove(saved.scales, 1) end
                saved.scales[#saved.scales + 1] = ("%s | %s | %.0f"):format(date and date("%H:%M:%S") or "-", s[1], s[2])
            end
        end
    end
    -- (l'ouverture mesurée : sa seconde, son image la plus longue, ce que fait le jeu compris)
    if open.t then
        ns.OpenFrame(elapsed * 1000)
        open.t = open.t + elapsed
        if open.t >= OPEN_WATCH then
            open.t = nil
            ns.OpenEnd()
        end
    end
    Move()
    -- (la souris qui tire la vue : elle suit le curseur, passé quelques px)
    if drag then
        local mx, my = GetCursorPosition()
        local es = view:GetEffectiveScale()
        local dx, dy = (mx - drag.x) / es, (my - drag.y) / es
        if drag.moved or dx * dx + dy * dy > 16 then
            drag.moved = true
            local W, H = A.Size()
            local px = FitPx() * zoom
            u, v, dirty = drag.u - dx / (W * px), drag.v + dy / (H * px), true
        end
    end
    local x, y = Cursor()
    local dungeon = ns.Map.Dungeons.Shown()
    local stick = x and C.ZoomTilt() or 0
    -- (sur une fenêtre de l'addon : le stick droit est sa molette)
    if overWindow and x then
        wheelWait = wheelWait - elapsed
        if stick ~= 0 and wheelFrame and wheelWait <= 0 then
            wheelWait = WHEEL_EVERY / math.max(0.3, math.abs(stick))
            local fn = wheelFrame:GetScript("OnMouseWheel")
            if fn then pcall(fn, wheelFrame, stick > 0 and 1 or -1) end
        elseif stick == 0 then
            wheelWait = 0
        end
    end
    local tilt = (dungeon or overWindow) and 0 or (stick or 0)
    if tilt ~= 0 then
        stickZoomAt = GetTime()
        glide = nil
        local sx, sy = Offset(x, y)
        ZoomAbout(sx, sy, zoom * math.exp(tilt * PAD_ZOOM_RATE * elapsed))
    end
    -- le curseur au bord de la vue : la vitesse du jeu pour sa carte (px de vue par seconde), la nôtre aussi
    local speed = x and not dungeon and not overWindow and sc.gamepadScrollSpeed
    local sxs, sys = speed and tonumber(speed.X) or 0, speed and tonumber(speed.Y) or 0
    edgePan = math.max(edgePan, math.abs(sxs), math.abs(sys))
    if x and not dungeon and not overWindow and (sxs == 0 or sys == 0) then
        local px, py = EdgePush()
        if sxs == 0 then sxs = px * edgePan end
        if sys == 0 then sys = py * edgePan end
    end
    if sxs ~= 0 or sys ~= 0 then
        glide = nil
        local W, H = A.Size()
        local px = FitPx() * zoom
        u, v = u + sxs * elapsed / (W * px), v - sys * elapsed / (H * px)
        dirty = true
    end
    if glide then Glide(elapsed) end
    if x then lastX, lastY = x, y end
    playerWait = playerWait - elapsed
    if playerWait <= 0 then
        playerWait = PLAYER_EVERY
        UpdatePlayer()
    end
    if dirty then
        -- (la première vue d'une ouverture : son tri complet, ses images demandées)
        if open.first then
            open.first = false
            -- (la vue de l'ouverture, à côté de celle préparée carte fermée : Warm)
            ns.OpenNote("vue %.0fx%.0f, px %.3f, zoom %.2f ; préparée fermée : %s", view:GetWidth() or 0,
                view:GetHeight() or 0, FitPx() * zoom, zoom, diag.warm or "non")
            ns.Timed("View.Apply 1", Apply)
            -- (sa taille gardée : la vue préparée carte fermée la prend, Warm)
            local M = ns.db and ns.db.map
            local w, h = view:GetWidth() or 0, view:GetHeight() or 0
            if M and w > 0 and h > 0 then M.lastView = { math.floor(w + 0.5), math.floor(h + 0.5) } end
            -- (/mmir carte temps etapes : la vue posée, avant sa première image ; Diag.lua)
            if V.FirstApplied then pcall(V.FirstApplied) end
        elseif open.t then
            ns.Timed("View.Apply", Apply)       -- (les suivantes de sa seconde mesurée : un recentrage, la fenêtre replacée)
        else
            Apply()
        end
    end
    -- (une ouverture : de son début à sa première image posée ; la première
    -- pour /mmir carte status, chacune pour /mmir carte temps)
    if open.at then
        local ms = Clock() - open.at
        open.at = nil
        diag.lastOpenMs = ms
        if not diag.openMs then diag.openMs = ms end
    end
    Pointer(x, y)
    hbdWait = hbdWait - elapsed
    if hbdWait <= 0 then
        hbdWait = 0.5
        -- (nommés dans la seconde mesurée d'une ouverture, à l'intérieur de « Tick Map/View » : /mmir carte temps)
        local t0 = open.t and Clock and Clock()
        HB.Scan()
        -- (les icônes des autres addons posées sur la vue, sans redessiner toute la carte)
        local W, Ht = A.Size()
        local px = FitPx() * zoom
        if W and px > 0 then HB.Place(u, v, zoom, W, Ht, px, view:GetWidth() / 2, view:GetHeight() / 2) end
        if t0 then ns.Span("View.Hb", Clock() - t0) end
    end
    hoverWait = hoverWait - elapsed
    if hoverWait <= 0 then
        hoverWait = HOVER_EVERY
        local t0 = open.t and Clock and Clock()
        local ctl, blocked
        if x then ctl, blocked = C.ControlAt(x, y) end
        overWindow = (ctl or blocked) and true or false
        wheelFrame = overWindow and C.WheelAt(x, y) or nil
        if ctl or blocked or dungeon then Enter(ctl)
        else Enter(x and (P.At(x, y, REACH) or HB.At(x, y)) or nil) end
        -- (le lieu : pas sur une fenêtre ni la carte d'un donjon ; la souris sinon)
        local px, py = x, y
        if not px then px, py = MouseXY() end
        if ctl or blocked or dungeon then px, py = nil, nil end
        PlaceAt(px, py)
        if t0 then ns.Span("View.Hover", Clock() - t0) end
    end
end

---------------------------------------------------------------------------
-- Bâtir la vue, la montrer
---------------------------------------------------------------------------
-- La vue au-dessus de toute la carte du jeu : sa barre, ses boutons, son
-- journal de quêtes (que le jeu met en strate HIGH), le pied de l'interface
-- manette. Elle va dans la plus haute strate parmi eux, jusqu'à HIGH, à un
-- niveau au-dessus des leurs ; les fenêtres de l'addon (MyMapIsRich…, celles
-- du curseur) n'en sont pas et restent au-dessus
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local STRATA_NAME = {}
for name, rank in pairs(STRATA) do STRATA_NAME[rank] = name end
local strataUsed
-- (3.6.5) Les boutons que d'autres addons posent dans le dessin de la carte du
-- jeu, invisible sous la vue, prendraient la souris à sa place s'ils passaient
-- par-dessus : ceux de Questie 12.22 sont à un niveau fixe (2016 à 2024), ceux
-- de RareScanner 110 au-dessus de ce dessin. La vue est toujours plus haut
local PINS_FIXED, PINS_OVER = 2040, 130

local function Cover()
    local own = {}
    for _, f in ipairs(C.Roots()) do own[f] = true end
    local limit = sc:GetFrameLevel() + 8000
    local topRank, topLevel = STRATA[map:GetFrameStrata()] or 3, sc.Child:GetFrameLevel()
    local seen = {}
    local function Walk(f, depth)
        if not f or seen[f] or f == view or f == sc or own[f] or not f.GetFrameLevel then return end
        seen[f] = true
        local name = f.GetName and f:GetName()
        if type(name) == "string" and name:find("^MyMapIsRich") then return end
        local rank = STRATA[f:GetFrameStrata()] or 3
        local level = f:GetFrameLevel()
        if rank <= STRATA.HIGH and level < limit then
            if rank > topRank then topRank, topLevel = rank, level
            elseif rank == topRank and level > topLevel then topLevel = level end
        end
        if depth > 0 then
            for _, child in ipairs({ f:GetChildren() }) do Walk(child, depth - 1) end
        end
    end
    for _, child in ipairs({ map:GetChildren() }) do Walk(child, 4) end
    Walk(map.worldMapFooter, 4)
    Walk(_G.QuestMapFrame, 4)
    topLevel = math.max(topLevel, PINS_FIXED, sc.Child:GetFrameLevel() + PINS_OVER)
    return STRATA_NAME[topRank] or map:GetFrameStrata(), topLevel
end

local function Fail(why, detail)
    failed, diag.why, diag.detail = true, why, detail and tostring(detail) or nil
    return false
end

-- Le dessin se bâtit en arrière-plan, quelques ms par image, peu après la
-- connexion (Prepare, puis Finish), pour que la première ouverture de la
-- carte n'ait plus à le porter : il fait des milliers de textures, et le
-- jeu se figeait. La carte ouverte avant la fin : Build finit le reste d'un coup.
local Finish, Warm

-- (Finish une fois le dessin bâti en arrière-plan : à l'image suivante, après un combat)
local function FinishLater()
    if finished or failed then return end
    if InCombatLockdown() then
        C_Timer.After(1, FinishLater)
        return
    end
    local ok, err = pcall(Finish)
    if not ok then Fail("VIEW_WHY_ART", err) end
end

-- Les niveaux de la vue, au-dessus de toute la carte du jeu (Cover), puis le
-- dessin lancé par tranches (Map/Art.lua : S.BuildSoon), une fois
local function Prepare()
    if prepared or failed then return end
    prepared = true
    if A.IsBuilt() then return Fail("VIEW_WHY_TWICE") end
    local base = sc.Child:GetFrameLevel() + 2
    local ok, strata, top = pcall(Cover)
    if ok and strata then
        view:SetFrameStrata(strata)
        strataUsed = strata
        base = (strata == map:GetFrameStrata()) and math.max(base, top + 2) or (top + 2)
        diag.cover = strata .. " " .. tostring(top)
    end
    view:SetFrameLevel(base)
    canvas:SetFrameLevel(base)
    artBase = base
    diag.why = "VIEW_WHY_BUILDING"
    local okS, err = pcall(A.BuildSoon, canvas, base + 1, ART_RANGE, base + ART_RANGE + 4, function()
        C_Timer.After(0, FinishLater)
    end)
    if not okS then return Fail("VIEW_WHY_ART", err) end
end

-- Le dessin bâti : sa mise en place, les icônes, puis les calques de Plus
-- (MAP_BUILT), un par image ; la carte fermée, sa première vue préparée (Warm)
function Finish()
    if finished or failed then return built end
    if not A.IsBuilt() then return Fail("VIEW_WHY_ART", (A.Size())) end
    finished = true
    local W, H = A.Size()
    local okL, laid = pcall(A.Layout, K.World())
    if not okL or not laid then return Fail("VIEW_WHY_LAYOUT", laid) end
    canvas:SetSize(W, H)
    -- (les icônes de la carte et ta flèche, au-dessus du dessin : Map/PinSets.lua)
    P.Setup(view, artBase + ART_RANGE + 4)
    P.RaiseArrow(math.min(9900, artBase + ARROW_ABOVE))
    MakePointer(strataUsed)
    HB.Setup(view, artBase + ART_RANGE + 10)
    A.SetShown(true)
    built = true
    diag.why = "VIEW_WHY_BUILT"
    -- (les calques de Plus posent leurs jeux d'icônes, puis l'aspect les allume ou les éteint)
    rushIcons = ns.FireSpread("MAP_BUILT", function()
        rushIcons = nil
        LK.Apply()
        if not map:IsShown() then Warm() end
    end)
    return true
end

-- À l'ouverture : ce qui reste du dessin et des calques, maintenant
local function Build()
    if failed then return false end
    if not built then
        Prepare()
        if failed then return false end
        local okB, err = pcall(A.Build, canvas, artBase + 1, ART_RANGE, artBase + ART_RANGE + 4)
        if not okB then return Fail("VIEW_WHY_ART", err) end
        local okF, errF = pcall(Finish)
        if not okF then return Fail("VIEW_WHY_ART", errF) end
        if not built then return false end
    end
    if rushIcons then rushIcons() end
    return true
end

-- À la première ouverture, les niveaux revus : un cadre de la carte du jeu
-- monté depuis Prepare (la carte elle-même, remontée en s'ouvrant) passerait
-- par-dessus la vue. Elle est remontée au-dessus, et ses enfants avec elle
local function Recover()
    local ok, strata, top = pcall(Cover)
    if not (ok and strata) then return end
    local rank, was = STRATA[strata] or 3, STRATA[strataUsed or ""] or 0
    local level = view:GetFrameLevel()
    -- (/mmir carte temps : ce que le jeu avait au-dessus à la première ouverture, le niveau de la vue, et si elle a dû monter)
    diag.coverOpen = ("%s %s / %s %s"):format(strata, tostring(top), tostring(strataUsed), tostring(level))
    if rank < was or (rank == was and top + 2 <= level) then return end
    diag.coverOpen = diag.coverOpen .. " monte"
    if rank > was then
        view:SetFrameStrata(strata)
        if pointer then pointer:SetFrameStrata(strata) end
        strataUsed = strata
    end
    view:SetFrameLevel(math.max(level, top + 2))
    diag.cover = (diag.cover or "-") .. " > " .. strata .. " " .. tostring(top)
end

-- La vue où ouvrir, rien d'autre ne le disant : autour de toi, ta zone pleine vue
local function FirstView()
    local pu, pv, best
    if K.UnitWorld then pu, pv, best = K.UnitWorld("player") end
    if pu then
        u, v = pu, pv
        local zone = best
        while zone and not Stitchable(zone) do
            local info = C_Map.GetMapInfo(zone)
            zone = info and info.parentMapID and info.parentMapID > 0 and info.parentMapID or nil
        end
        zoom = zone and FitZoom(zone) or 4
    else
        u, v, zoom = 0.5, 0.5, 1
    end
end

-- (la vue où rouvrir : Layers/Locate.lua ; rien à suivre (dans une
-- instance, rien de gardé) : là où elle était, sinon autour de toi. Celle
-- posée carte fermée (Warm) ne compte pas : tu as pu bouger depuis)
local function Target()
    local su, sv, sz
    if V.SavedView then
        local ok, a, b, c = pcall(V.SavedView)
        if ok then su, sv, sz = a, b, c end
    end
    if su and sv and sz and sz > 0 and K.Finite(su, sv, sz) then
        u, v, zoom = su, sv, Clamp(sz, 1, MostAt(su, sv))
    elseif not u or warmed then
        FirstView()
    end
    warmed = false
end

-- La carte encore fermée, sa première vue posée : les zones autour de toi
-- placées, l'ombre de l'inexploré bâtie pour elles, leurs images demandées au
-- chargeur (Map/Art.lua). L'ouverture n'a plus qu'à les montrer. (2.7.1 :
-- avant la première ouverture, la vue n'a pas encore de taille, et rien
-- n'était préparé : la première ouverture changeait le détail du dessin et
-- chargeait ses images, 48 ms et 307 fichiers, mesuré le 2026-12-07. Elle
-- prend la taille de la dernière ouverture, gardée dans lastView)
function Warm()
    if not built or map:IsShown() or view:IsShown() then return end
    local M = ns.db and ns.db.map
    local last = M and M.lastView
    if (view:GetWidth() or 0) <= 0 and type(last) == "table" and tonumber(last[1]) and tonumber(last[2]) then
        open.size = { tonumber(last[1]), tonumber(last[2]) }
    end
    pcall(function()
        Target()
        Apply()
        -- (pour /mmir carte temps : la vue préparée, comparée à celle de l'ouverture)
        local w, h = view:GetWidth() or 0, view:GetHeight() or 0
        if open.size then w, h = open.size[1], open.size[2] end
        diag.warm = ("%.0fx%.0f, px %.3f, zoom %.2f"):format(w, h, FitPx() * zoom, zoom)
    end)
    open.size = nil
    warmed = true
end

-- Hors de nos continents : ni dans une instance, ni dans le monde 0 (les
-- Royaumes de l'Est) ou 1 (Kalimdor). L'île de Zephras (monde 2991) n'est pas
-- sur la carte d'un seul tenant : la carte du jeu s'y ouvre à la place. Relu à
-- chaque entrée dans le monde, avant toute ouverture, et à chaque ouverture
local away = false
local awayTold = false          -- (le message dit une fois par session)
local function Away()
    if not GetInstanceInfo then return false end
    if IsInInstance and Plain((IsInInstance())) then return false end
    local id = Plain((select(8, GetInstanceInfo())))
    return type(id) == "number" and id ~= 0 and id ~= 1
end

-- (le nom de là où tu es, pour le dire)
local function HereName()
    local mapID = C_Map.GetBestMapForUnit and Plain(C_Map.GetBestMapForUnit("player"))
    local info = mapID and C_Map.GetMapInfo(mapID)
    local name = info and Plain(info.name)
    if not name or name == "" then name = GetRealZoneText and Plain(GetRealZoneText()) end
    return (name and name ~= "") and name or "?"
end

do
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("PLAYER_LOGOUT")
    events:SetScript("OnEvent", function(_, event)
        -- (la déconnexion, un /reload : ce qui va avec les relevés d'ouverture, V.TimesKeep)
        if event == "PLAYER_LOGOUT" then
            if V.TimesKeep then pcall(V.TimesKeep) end
            return
        end
        local ok, is = pcall(Away)
        away = ok and is or false
    end)
end

local function Show()
    do
        local ok, is = pcall(Away)
        away = ok and is or false
    end
    -- (/mmir carte temps nu, une ouverture : la carte du jeu telle quelle, comme hors
    -- de nos continents, mais mesurée image par image pour la comparer à la nôtre)
    open.bare = false
    if not away and ns.db and ns.db.openBare then
        ns.db.openBare = nil
        away, open.bare = true, true
    end
    if away then
        -- (la carte du jeu, telle quelle : rien de caché ; mesurée seulement si on l'a demandé)
        local t = open.hookAt
        open.hookAt, open.placeMs = nil, nil
        if view then view:Hide() end
        if built and sc and sc.Child then sc.Child:SetAlpha(1) end
        HB.Release()            -- (les icônes de Questie, TomTom... y reviennent)
        ApplyScale()            -- (sa taille à elle)
        if open.bare then
            ns.Print(L.VIEW_BARE_NOW)
            ns.OpenBegin(t)
            ns.OpenTag("bare", true)
            open.t = 0
            if not open.probe then
                -- (la vue cachée ne tourne pas : un cadre à part compte les images de cette seconde)
                open.probe = CreateFrame("Frame")
                open.probe:SetScript("OnUpdate", function(self, elapsed)
                    if not (open.bare and open.t) then
                        self:Hide()
                        return
                    end
                    ns.OpenFrame(elapsed * 1000)
                    open.t = open.t + elapsed
                    if open.t >= OPEN_WATCH then
                        open.t = nil
                        ns.OpenEnd()
                        self:Hide()
                    end
                end)
            end
            open.probe:Show()
            ns.OpenHooked()
        elseif not awayTold then
            awayTold = true
            ns.Print(L.VIEW_AWAY, HereName())
        end
        return
    end
    diag.shows = diag.shows + 1
    -- (chaque ouverture mesurée, ses étapes une par une : /mmir carte temps ;
    -- elle commence à notre premier crochet, la mise en place comptée)
    ns.OpenBegin(open.hookAt)
    if open.placeMs then ns.Span("View.Place", open.placeMs, true) end
    open.hookAt, open.placeMs = nil, nil
    open.at, open.t, open.first = Clock and Clock() or nil, 0, true
    if not ns.Timed("View.Build", Build) then
        view:Hide()
        if built then sc.Child:SetAlpha(1) end
        open.at, open.t = nil, nil
        ns.OpenEnd()
        return
    end
    if not covered then
        covered = true
        ns.Timed("View.Recover", Recover)
        ns.OpenTag("cover", diag.coverOpen)
    end
    ns.Timed("View.Target", Target)
    -- (la prochaine vue trie tout de nouveau et remontre les villes, leurs cadres, textures et fondus : une
    -- ville restée cachée montrait la peinture de sa zone jusqu'à un /reload, #30 d'OpenMap)
    if A.Recull then ns.Timed("View.Recull", pcall, A.Recull) end
    ns.Timed("View.HbShow", HB.Show)
    hbdWait = 0.5             -- (les icônes des autres addons viennent d'être lues : pas de nouveau à la première image)
    glide = nil
    sc.Child:SetAlpha(0)      -- (la carte du jeu dessous : là, invisible ; rien d'elle n'est écrit)
    pcall(GameLabel, 0)
    ns.Timed("View.Show", view.Show, view)   -- (les OnShow de tous nos cadres posés sur la vue)
    dirty = true
    ns.OpenHooked()
end

local function Hide()
    -- (la vue à la fermeture, pour la réouverture : Layers/Locate.lua)
    if built and view:IsShown() and V.Remember then pcall(V.Remember) end
    Enter(nil)
    HB.Hide()
    if ns.Map.Dungeons.Shown() then pcall(ns.Map.Dungeons.Close, true) end
    view:Hide()
    -- (fermée avant la fin de sa seconde : son relevé gardé tel quel)
    open.at, open.t = nil, nil
    ns.OpenEnd()
    -- (la carte du jeu seule, c'était pour une ouverture : la nôtre revient)
    if open.bare then
        open.bare = false
        local ok, is = pcall(Away)
        away = ok and is or false
    end
    if pointer then pointer:Hide() end
    place.key, place.fishKey, place.zone, place.continent = nil, nil, nil, nil
    area.hoverQ, area.hoverM = nil, nil
    ShowArea()
    if built then pcall(GameLabel, 1) end
    glide, lastX, lastY, drag, moving = nil, nil, nil, nil, nil
    if sc and sc.Child then sc.Child:SetAlpha(1) end
end

---------------------------------------------------------------------------
-- La taille de la carte réduite (2.3.6, Réglages › Carte) : la fenêtre de la
-- carte du jeu, sous la vue, prend l'échelle voulue (sa propre échelle fois
-- la nôtre) ; la vue et le curseur de la manette, posés sur elle, l'échelle
-- inverse : la carte grandit, ses textes et ses boutons non. La croix
-- sécurisée de l'habillage suit (« MAP_SCALED », UI/MapChrome.lua). Hors
-- combat seulement : en combat, le changement attend la fin du combat. Le
-- jeu qui change l'échelle de sa fenêtre : la sienne devient la base
---------------------------------------------------------------------------
local SCALE_MIN, SCALE_MAX = 0.7, 2   -- (2.5.0 : jusqu'à 200 %, 130 % avant)
local SCALE_SLACK = 0.03              -- la carte limitée par l'écran garde sa taille à si peu près (Wanted)
local extraW, extraH = 0, 0           -- (2.6.0 : ce que la fenêtre ajoute autour de la carte, UI/MapWindow.lua)

local function SmallScale()
    return Clamp(tonumber(S.Get("smallScale")) or 1, SCALE_MIN, SCALE_MAX)
end

-- (la plus grande taille qui tient dans l'écran, la liste des quêtes à côté :
-- au-delà de 100 %, la carte grandit jusque-là et pas plus ; scaleBase posée.
-- La place de la liste compte même quand elle n'est pas là : elle paraît un
-- dixième de seconde après la carte, et la taille changeait à chaque ouverture)
local function Fit()
    local w, h = map:GetWidth(), map:GetHeight()
    local mk = map:GetScale()
    if not (w and h and w > 0 and h > 0 and mk and mk > 0 and scaleBase) then return SCALE_MAX end
    local ue = UIParent:GetEffectiveScale()
    local unit = map:GetEffectiveScale() / mk * scaleBase / ue
    local W, H = UIParent:GetWidth() * 0.98 - extraW, UIParent:GetHeight() * 0.98 - extraH
    if grip then
        local gw = (grip:GetWidth() or 0) * grip:GetEffectiveScale() / ue
        W = W - gw
    end
    local k = math.min(W / (w * unit), H / (h * unit))
    return math.max(1, math.floor(k * 100) / 100)
end

-- (la taille voulue maintenant : 1 en plein écran, hors de nos continents,
-- la carte du jeu agrandie ; jamais plus grande que l'écran)
local function Wanted()
    if not (view and small) or away then return 1 end
    if map.IsMaximized and map:IsMaximized() then return 1 end
    local k = SmallScale()
    if k <= 1 then return k end
    local fit = Fit()
    if k <= fit then return k end
    -- (l'écran la limite : la taille déjà posée reste si elle tient, à SCALE_SLACK près. Un pour cent de
    -- plus ne se voit pas, et changer de taille remet en page toute la carte, à chaque ouverture)
    if scaleNow > 1 and scaleNow <= fit and fit - scaleNow < SCALE_SLACK then return scaleNow end
    return fit
end

ApplyScale = function()
    if not (map and view) then return end
    if InCombatLockdown() then
        scaleWait = true
        return
    end
    scaleWait = false
    local cur = map:GetScale()
    if not (scaleSet and math.abs(cur - scaleSet) < 0.001) then scaleBase, scaleSet = cur, nil end
    local k = Wanted()       -- (après scaleBase : Fit la mesure)
    if k == 1 then
        if scaleNow == 1 then return end
        if scaleSet then map:SetScale(scaleBase) end
        scaleSet = nil
    else
        if scaleSet and k == scaleNow then return end
        scaleSet = scaleBase * k
        map:SetScale(scaleSet)
    end
    -- (/mmir carte temps : chaque changement de taille de la fenêtre du jeu, dans le relevé de l'ouverture
    -- (notes), et l'image la plus longue des six suivantes (openTimes.scales : OnUpdate))
    ns.OpenNote("taille %.2f > %.2f (le jeu %.3f, base %.3f)", scaleNow or 0, k, cur or 0, scaleBase or 0)
    open.sc = { (open.sc and (open.sc[1] .. " > ") or "") .. ("%.2f"):format(k), 0, 0 }
    scaleNow = k
    view:SetScale(1 / k)
    if pointer then pointer:SetScale(1 / k) end
    dirty = true
    ns.Fire("MAP_SCALED", k)
end

do
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", function() if scaleWait then ApplyScale() end end)
end

-- La carte réduite (une fenêtre, le jeu visible autour) : la vue sur la
-- fenêtre de la carte du jeu, qu'elle couvre comme elle couvrait l'écran (Plus
-- garde cette carte en fenêtre : son réglage miniWorldMap, posé quand elle est
-- fermée). La carte du jeu en plein écran quand même : une fenêtre au milieu
local function PlaceView()
    if not view then return end
    -- (posée une fois : à chaque ouverture, la reposer au même endroit remettait en page toute la carte)
    local was = placedAs
    if not small then
        placedAs = "full"
        if was ~= "full" then
            view:ClearAllPoints()
            view:SetAllPoints(UIParent)
        end
    elseif not (map.IsMaximized and map:IsMaximized()) then
        -- (la fenêtre du jeu, sans son journal de quêtes : la vue s'en tient à la
        -- carte, du coin haut gauche de la fenêtre au bord droit du canevas,
        -- jusqu'en bas de la fenêtre)
        local mb, sb = map:GetBottom(), sc:GetBottom()
        local gap = (mb and sb) and math.max(0, sb - mb) or 0
        if not (type(was) == "table" and was.gap and math.abs(was.gap - gap) < 0.05) then
            placedAs = { gap = gap }
            view:ClearAllPoints()
            view:SetPoint("TOPLEFT", map, "TOPLEFT", 0, 0)
            view:SetPoint("BOTTOMRIGHT", sc, "BOTTOMRIGHT", 0, -gap)
        end
    else
        local w, h = math.floor(UIParent:GetWidth() * SMALL_W), math.floor(UIParent:GetHeight() * SMALL_H)
        if not (type(was) == "table" and was.w == w and was.h == h) then
            placedAs = { w = w, h = h }
            view:ClearAllPoints()
            view:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
            view:SetSize(w, h)
        end
    end
    ApplyScale()
    dirty = true
end

---------------------------------------------------------------------------
-- Le point de destination du stick gauche enfoncé : celui du jeu se pose là
-- où est son curseur sur sa carte dessous, pas sur cette vue ; il est reposé
-- là où est le curseur ici, sur la zone qui y est. Seul celui que le stick
-- vient de poser (lu à la fin de l'appel du jeu) ; celui d'un autre addon
-- reste où cet addon l'a mis
---------------------------------------------------------------------------
local STICK_NEAR = 0.005        -- un point si près du curseur du jeu sur sa carte (0..1) est celui qu'il vient de poser

local function WaypointAt(mapID, x, y)
    if not (C_Map.HasUserWaypoint and C_Map.GetUserWaypoint and C_Map.HasUserWaypoint()) then return false end
    local point = C_Map.GetUserWaypoint()
    local pos = point and point.uiMapID == mapID and point.position
    if not pos then return false end
    local wx, wy
    if pos.GetXY then wx, wy = pos:GetXY() else wx, wy = pos.x, pos.y end
    wx, wy = Plain(wx), Plain(wy)
    if type(wx) ~= "number" or type(wy) ~= "number" then return false end
    return math.abs(wx - x) <= STICK_NEAR and math.abs(wy - y) <= STICK_NEAR
end

local function PutAgain()
    if not (view:IsShown() and lastX) then return end
    local cu, cv = WorldAt(Offset(lastX, lastY))
    local zone, x, y = K.ZoneAt(cu, cv)
    if zone and (not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(zone)) then
        pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(zone, x, y))
    end
end

-- (une règle du jeu qui éteint les points de la carte : celui du jeu ne fait rien alors)
local function PinsOff()
    local rule = Enum and Enum.GameRule and Enum.GameRule.WorldMapTrackingPinDisabled
    return rule ~= nil and C_GameRules ~= nil and C_GameRules.IsGameRuleActive ~= nil and C_GameRules.IsGameRuleActive(rule) and true or false
end

local function PadPressed()
    if not (built and view:IsShown() and map.GetNormalizedGamepadCursorPosition) then return end
    local ok, mapID, x, y = pcall(function()
        if PinsOff() then return end
        return map:GetMapID(), map:GetNormalizedGamepadCursorPosition()
    end)
    if not ok or type(mapID) ~= "number" or type(Plain(x)) ~= "number" or type(Plain(y)) ~= "number" then return end
    local ok2, stick = pcall(WaypointAt, mapID, x, y)
    if ok2 and stick then
        PutAgain()
        if ns.Map.Waypoint.Refresh then pcall(ns.Map.Waypoint.Refresh) end
    end
end

---------------------------------------------------------------------------
-- La mise en place, une fois (à la connexion)
---------------------------------------------------------------------------
local function Setup()
    map = _G.WorldMapFrame
    sc = map and map.ScrollContainer
    if view then return end
    if not (sc and sc.Child and map.GetCanvas) then
        diag.setup = "VIEW_SETUP_ODD"
        return
    end
    diag.setup = "VIEW_SETUP_DONE"
    -- (enfant de la carte du jeu : elle s'ouvre et se ferme avec elle)
    view = CreateFrame("Frame", nil, map)
    PlaceView()
    view:SetClipsChildren(true)
    view:Hide()
    canvas = CreateFrame("Frame", nil, view)
    canvas:SetSize(1, 1)
    view:SetScript("OnUpdate", OnUpdate)
    -- (chronométré pendant /mmir sonde processeur et la seconde d'une ouverture : « Tick Map/View »)
    ns.MeterScript(view, "OnUpdate", "Map/View")
    view:SetScript("OnSizeChanged", function() dirty = true end)
    view:EnableMouse(true)
    view:EnableMouseWheel(true)
    view:SetScript("OnMouseWheel", function(_, delta)
        local sx, sy = Offset(GetCursorPosition())
        glide, stickZoomAt = nil, GetTime()
        ZoomAbout(sx, sy, zoom * (delta > 0 and 1.25 or 0.8))
    end)
    view:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        local mx, my = GetCursorPosition()
        drag, glide = { x = mx, y = my, u = u, v = v }, nil
    end)
    view:SetScript("OnMouseUp", function(_, button)
        local d = drag
        drag = nil
        if d and d.moved then return end
        lastX, lastY = GetCursorPosition()
        -- (ce que Plus fait d'un clic d'abord, avec Maj, Ctrl ou Alt : un
        -- itinéraire, une épingle, les actions ; le bouton du milieu te localise)
        if onClick then
            local ok, taken = pcall(onClick, button)
            if ok and taken then return end
        end
        if button == "MiddleButton" then
            if V.FindMe then pcall(V.FindMe, true) end
            return
        end
        if button ~= "LeftButton" and button ~= "RightButton" then return end
        local h = hovered
        hovered = nil          -- (l'icône de la manette n'est pas celle de la souris)
        Step(button == "LeftButton")
        hovered = h
    end)
    map:HookScript("OnShow", function()
        -- (hors de nos continents : la fenêtre du jeu n'est pas touchée)
        if away then return end
        -- (notre premier crochet de l'ouverture : son heure et le temps de la mise en place, pour Show)
        local t0 = Clock and Clock()
        -- (/mmir carte temps nu : la carte du jeu seule cette fois, rien de mis en place ; Show)
        if ns.db and ns.db.openBare then
            open.hookAt, open.placeMs = t0, nil
            return
        end
        PlaceView()
        if t0 then open.hookAt, open.placeMs = t0, Clock() - t0 end
        if small then C_Timer.After(0, ns.Timing("View.PlaceAgain", PlaceView)) end   -- (la fenêtre mise en page d'ici là)
        -- (la place où le joueur l'a tirée : après que le jeu a posé sa fenêtre,
        -- jamais pendant qu'il le fait)
        if small then C_Timer.After(0, ns.Timing("View.KeepWindow", KeepWindow)) end
    end)
    -- (une erreur à l'ouverture : la carte du jeu reste lisible, rien de caché
    -- sous une vue à moitié montrée, et l'erreur dite au jeu)
    map:HookScript("OnShow", function(...)
        local ok, err = pcall(Show, ...)
        if ok then return end
        if view then pcall(view.Hide, view) end
        if built and sc and sc.Child then pcall(sc.Child.SetAlpha, sc.Child, 1) end
        pcall(GameLabel, 1)
        if geterrorhandler then geterrorhandler()(err) end
    end)
    map:HookScript("OnHide", Hide)
    for _, method in ipairs({ "Maximize", "Minimize" }) do
        if type(map[method]) == "function" then hooksecurefunc(map, method, PlaceView) end
    end
    -- A et X : après ceux du jeu (GamepadMapClick, GamepadMapUp) sur sa carte dessous
    if map.NavigateToGamepadCursor then
        hooksecurefunc(map, "NavigateToGamepadCursor", function() if view:IsShown() then Step(true) end end)
    end
    if map.NavigateToParentMap then
        hooksecurefunc(map, "NavigateToParentMap", function() if view:IsShown() then Step(false, true) end end)
    end
    if map.GamepadTryPlaceWaypoint then hooksecurefunc(map, "GamepadTryPlaceWaypoint", PadPressed) end
    if map:IsShown() then
        Show()
    else
        -- (le dessin en arrière-plan, l'écran de chargement passé ; rien pendant un combat : Map/Art.lua attend)
        C_Timer.After(PREPARE_AFTER, function()
            if not map:IsShown() then Prepare() end
        end)
    end
end

---------------------------------------------------------------------------
-- Pour le reste de Plus (ns.Map.View, ns.Map.Cursor)
---------------------------------------------------------------------------
-- Mettre la vue en place (Plus/Core.lua, à la connexion)
function V.Start()
    diag.started = diag.started + 1
    if _G.WorldMapFrame then
        Setup()
    elseif EventUtil and EventUtil.ContinueOnAddOnLoaded then
        diag.setup = "VIEW_SETUP_WAITING"
        EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", Setup)
    end
end
function V.Built() return built end
-- (faux hors de nos continents : la carte du jeu y est seule, Away)
function V.On() return built and not away end
function V.Frame() if built then return view end end
-- La strate des cadres posés sur la vue
function V.Strata() return strataUsed end
-- Où elle regarde : u, v (le monde, 0..1) et le zoom (1 : le monde entier)
function V.Now() if built and u then return u, v, zoom end end
-- Glisser jusqu'à u, v (et un zoom), ou s'y poser tout de suite
function V.Glide(tu, tv, tz) if built then GlideTo(tu, tv, tz or zoom) end end
function V.Show(tu, tv, tz)
    if not built then return end
    glide = nil
    u, v, zoom = tu, tv, Clamp(tz or zoom, 1, MostAt(tu, tv))
    dirty = true
end
-- Glisser jusqu'à montrer tout un rectangle du monde (fill : la part de la vue)
function V.GlideToRect(u0, v0, u1, v1, fill)
    if not built then return end
    local W, H = A.Size()
    local z = math.min(view:GetWidth() / ((u1 - u0) * W), view:GetHeight() / ((v1 - v0) * H)) / FitPx() / (fill or 1)
    GlideTo((u0 + u1) / 2, (v0 + v1) / 2, z)
end
-- Le zoom qui montre toute une carte du jeu
function V.FitZoom(mapID) if built and mapID then return FitZoom(mapID) end end
-- La moitié de la vue, en unités du monde, à ce zoom
function V.HalfExtents(z)
    if not built then return end
    local W, H = A.Size()
    local px = FitPx() * (z or zoom)
    return view:GetWidth() / 2 / (W * px), view:GetHeight() / 2 / (H * px)
end
-- Où est un point du monde sur la vue : son écart au centre (px de vue, y vers le bas)
function V.Offset(pu, pv)
    if not (built and u and pu and pv) then return end
    local W, H = A.Size()
    local px = FitPx() * zoom
    return (pu - u) * W * px, (pv - v) * H * px
end
-- Le lieu sous le curseur, sinon au centre : son nom (et les niveaux), la pêche, sa carte, son continent
function V.Place()
    if not (built and view:IsShown()) then return end
    if not place.key then PlaceAt(nil) end
    return place.key, place.fishKey, place.zone, place.continent
end
-- Un cran de molette sur la vue, autour de la souris
function V.Wheel(delta)
    if not built then return end
    local sx, sy = Offset(GetCursorPosition())
    glide, stickZoomAt = nil, GetTime()
    ZoomAbout(sx, sy, zoom * (delta > 0 and 1.25 or 0.8))
end
function V.Animating() return glide ~= nil end
-- Un zoom du joueur en cours (la molette, une glissade, le stick)
function V.Zooming() return glide ~= nil or GetTime() - stickZoomAt < 0.2 end
-- La vue redessinée (un réglage changé : Map/Look.lua)
function V.Redraw() dirty = true end
-- La zone d'une quête mise en valeur (nil : plus aucune) ; et la quête suivie
function V.QuestArea(questID, mapID)
    area.hoverQ, area.hoverM = questID, questID and mapID or nil
    ShowArea()
end
function V.QuestFocus(questID, mapID)
    area.focusQ, area.focusM = questID, questID and mapID or nil
    ShowArea()
end
-- Ce que Plus fait d'un clic sur la carte, du X de la manette, d'une icône choisie
function V.SetClickHandler(fn) onClick = fn end
function V.SetOutHandler(fn) onOut = fn end
function V.SetPressHandler(fn) onPress = fn end
-- (l'habillage de Plus nomme la zone : la vue n'a pas d'étiquette à elle)
function V.SetChrome() end
-- La carte réduite ou en plein écran
function V.SetSmall(on)
    small = on and true or false
    PlaceView()
end
function V.Small() return small end
-- La taille de la carte réduite (0,7 à 2, par pas de 5 %) : réglée, posée
-- tout de suite (après le combat, en combat) ; celle posée maintenant (1 : aucune)
function V.SetSmallScale(k)
    k = Clamp(math.floor((tonumber(k) or 1) * 20 + 0.5) / 20, SCALE_MIN, SCALE_MAX)
    S.Set("smallScale", k)
    ApplyScale()
end
V.SmallScale = SmallScale
function V.Applied() return scaleNow end
-- Le panneau qui reste à l'écran avec la carte réduite (la liste des quêtes)
function V.SetGrip(frame) grip = frame end
-- (2.6.0) Ce que la fenêtre de la carte réduite ajoute autour de la carte, en
-- largeur et en hauteur (unités de l'écran) : la taille au-delà de 100 % en tient compte
function V.SetExtra(w, h) extraW, extraH = tonumber(w) or 0, tonumber(h) or 0 end
-- L'action d'une icône elle-même (sa carte de donjon, le trajet d'un maître de vol, la fiche d'une épingle)
-- Une icône cliquée à la souris (Map/PinSets.lua) : la fiche de Plus d'abord, puis son action
function V.Press(pin) if pin then Press(pin) end end
function V.PinAction(pin)
    if not pin then return end
    ownPress = true
    local ok, err = pcall(Press, pin)
    ownPress = false
    if not ok and geterrorhandler then geterrorhandler()(err) end
end

-- Le curseur de la manette sur l'écran (x, y), s'il est sur la carte
function C.XY() if built then return Cursor() end end
-- Le point du monde sous le curseur (la manette, sinon la souris, sinon le
-- dernier) : u, v, et les unités du monde par px de vue
function C.World()
    if not built then return end
    local x, y = Cursor()
    if not x then x, y = MouseXY() end
    if not x then x, y = lastX, lastY end
    if not x then return end
    local W, H = A.Size()
    local px = FitPx() * zoom
    local cu, cv = WorldAt(Offset(x, y))
    return cu, cv, 1 / (W * px), 1 / (H * px)
end

-- /mmir carte status : où en est la vue
function V.Diag()
    local size = view and ("%.0f x %.0f"):format(view:GetWidth(), view:GetHeight()) or "-"
    local why = L[diag.why] or diag.why
    if diag.detail then why = why .. " (" .. diag.detail .. ")" end
    ns.Print(L.VIEW_DIAG, L[diag.setup] or diag.setup, diag.shows, why,
        tostring(view and view:IsShown() or false), size, diag.cover or "-", tostring(small))
    if away then ns.Print(L.VIEW_AWAY, HereName()) end
    -- (le temps du dessin, de ses icônes et de la première ouverture)
    local function Ms(n) return n and ("%.0f"):format(n) or "-" end
    local how = A.paceMs and (A.paceRushed and L.VIEW_BUILT_ON_OPEN or L.VIEW_BUILT_EARLY) or L.VIEW_BUILT_NOT_YET
    local icons, shown = ns.fireTimes.MAP_BUILT, ns.fireTimes.MAP_SHOW
    ns.Print(L.VIEW_DIAG_BUILD, how, Ms(A.paceMs), tostring(A.paceFrames or "-"),
        Ms(icons and icons.last), tostring(icons and icons.frames or "-"),
        Ms(diag.openMs), Ms(shown and shown.worst))
end

-- /mmir carte temps : qui a pris combien à l'ouverture de la carte, la dernière
-- et la pire depuis la connexion (ns.OpenBegin, Core.lua). L'image la plus
-- longue de sa première seconde, le temps de l'addon, puis ses durées les plus
-- longues (des noms de code : le fichier et la ligne d'un écouteur, une étape).
-- Gardé aussi dans les sauvegardes (openTimes), pour le lire hors du jeu
local TIMES_MOST = 8
local function Longest(o)
    local list = {}
    for name, ms in pairs(o.spans) do list[#list + 1] = { name, ms } end
    table.sort(list, function(a, b) return a[2] > b[2] end)
    local parts = {}
    for i = 1, math.min(TIMES_MOST, #list) do parts[i] = ("%s %.1f"):format(list[i][1], list[i][2]) end
    return table.concat(parts, " ; ")
end

function V.Times()
    local kept = ns.openTimes
    if not (kept and kept.last) then
        ns.Print(L.VIEW_DIAG_OPEN_NONE)
        return
    end
    -- (les relevés sont déjà dans les sauvegardes : ns.OpenEnd, Core.lua ; ici, ce qui va avec)
    local saved = ns.db and type(ns.db.openTimes) == "table" and ns.db.openTimes or {}
    saved.build, saved.buildMs = A.paceMs and (A.paceRushed and "open" or "early") or "no", A.paceMs
    for _, which in ipairs({ "last", "worst" }) do
        local o = kept[which]
        if o then
            local text = Longest(o)
            ns.Print(which == "last" and L.VIEW_DIAG_OPEN_LAST or L.VIEW_DIAG_OPEN_WORST,
                o.n, ("%.0f"):format(o.frame), ("%.0f"):format(o.ours), text)
            -- (2.7.1 : ses premières images, « rang : ms (notre part) », puis l'image de l'ouverture en trois)
            local parts = {}
            for i, f in ipairs(o.frames or {}) do parts[i] = ("%d: %.0f (%.1f)"):format(f[1], f[2], f[3]) end
            local s = o.split
            local function Ms(n) return n and ("%.0f"):format(n) or "-" end
            ns.Print(L.VIEW_DIAG_OPEN_FRAMES, #parts > 0 and table.concat(parts, " ; ") or "-",
                Ms(s and s[1]), Ms(s and s[2]), Ms(s and s[3]))
            if o.bare then ns.Print(L.VIEW_DIAG_OPEN_BARE) end
        end
    end
    -- (1.6.1, depuis la connexion : combien de fois les avis qui refont les
    -- quêtes, puis les longs travaux (ns.Job) qui ont pris le plus : leurs
    -- tranches, leur total et la plus longue, en ms)
    local parts = {}
    for _, name in ipairs({ "QUESTS_CHANGED", "QUEST_MARKS", "GUIDE_SUGGEST", "GUIDE_ROUTE" }) do
        local t = ns.fireTimes[name]
        if t then parts[#parts + 1] = ("%s %d"):format(name, t.n) end
    end
    local work = {}
    for name, s in pairs(ns.spans) do
        if name:sub(1, 4) == "Job " then work[#work + 1] = { name, s } end
    end
    table.sort(work, function(a, b) return (a[2].total or 0) > (b[2].total or 0) end)
    for i = 1, math.min(TIMES_MOST, #work) do
        local s = work[i][2]
        parts[#parts + 1] = ("%s %dx %.0f / %.1f"):format(work[i][1], s.n, s.total or 0, s.worst)
    end
    ns.Print(L.VIEW_DIAG_SINCE, table.concat(parts, " ; "))
    saved.since = table.concat(parts, " ; ")
    if ns.db then ns.db.openTimes = saved end
end
-- (ce qui va avec les relevés, rangé aussi à la déconnexion : le lire hors du jeu ne demande plus la commande)
function V.TimesKeep()
    local saved = ns.db and ns.db.openTimes
    if type(saved) ~= "table" then return end
    saved.build, saved.buildMs = A.paceMs and (A.paceRushed and "open" or "early") or "no", A.paceMs
    local parts = {}
    for name, s in pairs(ns.spans) do
        if name:sub(1, 4) == "Job " or name == "Nav.Load" or name == "Pl.Find" then
            parts[#parts + 1] = ("%s %dx %.0f / %.1f"):format(name, s.n, s.total or 0, s.worst)
        end
    end
    table.sort(parts)
    saved.work = table.concat(parts, " ; ")
end

-- /mmir carte temps nu : la prochaine ouverture montre la carte du jeu seule
-- (Show), mesurée comme les nôtres, pour savoir ce que le jeu prend sans nous.
-- Une ouverture seulement ; gardé dans les sauvegardes, pour la première
-- ouverture après avoir relancé le jeu ; la commande retapée l'annule
function V.TimesBare()
    if not ns.db then return end
    if ns.db.openBare then
        ns.db.openBare = nil
        ns.Print(L.VIEW_BARE_OFF)
    else
        ns.db.openBare = true
        ns.Print(L.VIEW_BARE_ARMED)
    end
end
