-- Le panneau de trajet : pendant un itinéraire, un cadre à la charte qui dit
-- où on en est, sans ouvrir la carte (1.12.1, maquette « Trajet-Hud ») :
--   l'en-tête   « Itinéraire » (« En vol », « Retour au corps », « Ralliement »)
--               en or, « vers … » en gris à droite ; dans le coin, dessus ou
--               dessous quand la destination est sur une grotte
--   l'étape     en retrait : sa pastille (la couleur du tracé), « Étape 1 / 3 ·
--               à pied », ce qu'il faut faire ; à droite, ce qu'il reste d'une marche
--   le temps    en grand, « restantes » (ou « de vol »), l'heure d'arrivée à droite
--   la barre    découpée par étape, aux couleurs du tracé (Travel/Route.lua) :
--               les étapes faites pleines, celle en cours en partie
--   l'alerte    « Atterrissage dans 20 s », dans un cadre doré
--   le ralliement (Travel/Share.lua) : « Ralliement · … », le temps de chacun
--   le pied     toujours : « Ensuite : X, puis N autres étapes de ton chemin »,
--               « À l'atterrissage : … », la résurrection, qui a proposé le
--               ralliement, un bateau, un avertissement de la marche
--   la flèche   sous le panneau, en grand (la Boussole en grand) : vers
--               l'étape, à pied et en fantôme ; pas en vol. Le réglage
--               « Boussole » (onglet Trajets) la coupe avec la Boussole
-- En jeu, à la place choisie (on le glisse à la souris) : la carte plein
-- écran le cache (le tracé et la fiche y disent déjà le trajet) ; la carte
-- réduite le laisse, puisqu'on marche avec elle ouverte. Masqué en
-- combat ; réglage « Panneau de trajet » (onglet Trajets).
-- Repliable (le bouton de l'onglet Trajets, /mmir panneau replier) : l'en-tête
-- et le temps qu'il reste (ns.db.options.hudFolded) ; la maquette n'a pas de
-- bouton dans son coin.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI

local H = {}
ns.RouteHud = H

local WIDTH = 300
local PAD = 12                 -- px : les marges, à gauche et à droite
local TOP, BOTTOM = 10, 10     -- px : en haut, en bas
local GAP = 8                  -- px : entre deux pièces
local BAR_H, BAR_GAP = 8, 3
local GPS = 72                 -- px : la flèche sous le panneau
local LANDING = 20             -- s : l'alerte avant l'atterrissage
local TURN_EVERY = 0.05        -- s : la flèche tourne
local DEFAULT_POS = { "TOPLEFT", 20, -96 }   -- (maquette « Trajet-Hud »)

local frame
local segs, members = {}, {}

local function T() return ns.Travel end
local function R() return ns.TravelRoute end

---------------------------------------------------------------------------
-- Les textes
---------------------------------------------------------------------------
-- Une durée lisible : « 4 min 40 », « 1 h 05 », « 38 s »
function H.Duration(secs)
    secs = math.max(0, math.floor((secs or 0) + 0.5))
    if secs >= 3600 then return L.TIME_H_MIN:format(math.floor(secs / 3600), math.floor(secs % 3600 / 60)) end
    if secs >= 60 then return L.TIME_MIN_SEC:format(math.floor(secs / 60), secs % 60) end
    return L.TIME_SEC:format(secs)
end

-- L'heure d'arrivée (l'heure de l'ordinateur)
local function Arrival(secs)
    if not (date and time) then return "" end
    return L.HUD_ARRIVAL:format(date("%H:%M", time() + math.floor(secs or 0)))
end

-- Une distance (donnée en yards, l'unité du jeu), comme le réglage
-- « Distances » (onglet Réglages) : « 380 yd », « 1 240 yd », ou en mètres,
-- « 347 m », « 1,1 km » (le kilomètre au-delà de 1 000 m, au dixième). Toutes
-- les distances de l'addon passent par ici : le panneau de trajet, le suivi,
-- la liste des quêtes de la carte, les lieux
local METER = 0.9144            -- m par yard
function H.Yards(d)
    d = d or 0
    if ns.db and ns.db.options and ns.db.options.distances == "meters" then
        local m = math.floor(d * METER + 0.5)
        if m < 1000 then return L.HUD_METERS:format(tostring(m)) end
        local tenths = math.floor(m / 100 + 0.5)
        return L.HUD_KM:format(math.floor(tenths / 10), tenths % 10)
    end
    d = math.floor(d + 0.5)
    local s = tostring(d)
    if d >= 1000 then s = ("%d %03d"):format(math.floor(d / 1000), d % 1000) end
    return L.HUD_YARDS:format(s)
end

local KINDS = {
    walk = "KIND_WALK", flight = "KIND_FLIGHT", boat = "KIND_BOAT",
    zeppelin = "KIND_ZEPPELIN", portal = "KIND_PORTAL", tram = "KIND_TRAM", teleport = "KIND_TELEPORT",
}

local function KindColor(kind)
    local c = R().COLORS[kind] or R().COLORS.walk
    return c[1], c[2], c[3]
end

---------------------------------------------------------------------------
-- Le cadre
---------------------------------------------------------------------------
-- La carte ouverte cache-t-elle le jeu (plein écran, ou la carte classique) ?
-- La carte réduite le laisse visible : le panneau y reste, à sa place, comme
-- en jeu (on y marche carte ouverte)
local function MapCovers()
    return ns.MapShown() and not ns.MapSmall()
end

local function SavePos()
    if not (frame and ns.db) or MapCovers() then return end
    local point, _, _, x, y = frame:GetPoint(1)
    ns.db.options.hudPos = { point or "TOPLEFT", math.floor(x or 0), math.floor(y or 0) }
end

local function Place()
    if not frame then return end
    frame:ClearAllPoints()
    local pos = ns.db and ns.db.options.hudPos
    if type(pos) ~= "table" then pos = DEFAULT_POS end
    frame:SetPoint(pos[1] or "TOPLEFT", UIParent, pos[1] or "TOPLEFT", pos[2] or DEFAULT_POS[2], pos[3] or DEFAULT_POS[3])
end

function H.ResetPosition()
    if ns.db then ns.db.options.hudPos = nil end
    Place()
end

local function Build()
    if frame then return end
    local f = CreateFrame("Frame", "MyMapIsRichPlusRouteHud", UIParent)
    frame = f
    f:SetWidth(WIDTH)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetFrameLevel(6000)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not MapCovers() then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePos()
    end)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    UI.Fade(f.bg, "VERTICAL", "panelBottom", 0.95, "panelTop", 0.95)
    UI.Border(f, "panelEdge", 1)
    UI.Border(f, 0, 0, 0, 0.7, 1)

    -- (l'en-tête : « Itinéraire » en or, « vers … » en gris à droite)
    f.title = UI.Text(f, "GameFontNormalLarge")
    f.title:SetPoint("TOPLEFT", PAD, -TOP)
    f.dest = UI.DimText(f, "")
    f.dest:SetPoint("BOTTOMLEFT", f.title, "BOTTOMRIGHT", 10, 1)
    f.dest:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
    f.dest:SetJustifyH("RIGHT")
    f.dest:SetWordWrap(false)

    -- (dessus ou dessous : la destination sur une grotte, Travel/Guide.lua :
    -- T.FlipDepth ; montré seulement quand le choix est possible)
    f.flip = UI.Button(f, "", 20, 20, "grey")
    f.flip:SetPoint("TOPRIGHT", -8, -8)
    f.flip.icon = f.flip:CreateTexture(nil, "ARTWORK")
    f.flip.icon:SetSize(10, 9)
    f.flip.icon:SetPoint("CENTER")
    f.flip.icon:SetTexture("Interface\\Buttons\\UI-SortArrow")
    f.flip:SetScript("OnClick", function() T().FlipDepth() end)
    UI.Tip(f.flip, function()
        return T().Depth() == "under" and L.TRAVEL_AIM_OVER or L.TRAVEL_AIM_UNDER
    end, function()
        return T().Depth() == "under" and L.TRAVEL_AIM_OVER_TIP or L.TRAVEL_AIM_UNDER_TIP
    end)
    f.flip:Hide()

    -- (l'étape en cours, en retrait : sa pastille à la couleur du tracé,
    -- « Étape 1 / 3 · à pied », ce qu'il faut faire ; à droite, ce qu'il reste
    -- d'une marche)
    local well = UI.Well(f)
    well:SetPoint("LEFT", f, "LEFT", PAD, 0)
    well:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
    f.well = well
    f.dot = UI.Disc(well, 9, "ARTWORK")
    f.dot:ClearAllPoints()
    f.dot:SetPoint("TOPLEFT", 9, -10)
    f.dot:SetColorTexture(1, 1, 1, 1)
    f.dist = UI.Text(well, "GameFontHighlightSmall")
    f.dist:SetPoint("TOPRIGHT", -9, -8)
    f.dist:SetJustifyH("RIGHT")
    f.stepNo = UI.DimText(well, "")
    f.stepNo:SetPoint("TOPLEFT", 27, -7)
    f.stepNo:SetPoint("RIGHT", f.dist, "LEFT", -8, 0)
    f.stepNo:SetJustifyH("LEFT")
    f.stepNo:SetWordWrap(false)
    f.step = UI.Text(well, "GameFontHighlight")
    f.step:SetPoint("TOPLEFT", f.stepNo, "BOTTOMLEFT", 0, -2)
    f.step:SetPoint("RIGHT", f.dist, "LEFT", -8, 0)
    f.step:SetJustifyH("LEFT")
    f.step:SetJustifyV("TOP")
    if f.step.SetMaxLines then f.step:SetMaxLines(2) end

    -- (le temps qu'il reste, en grand, son libellé ; l'heure d'arrivée à droite)
    f.time = UI.Text(f, "GameFontNormalHuge")
    f.time:SetTextColor(1, 1, 1)
    f.timeSub = UI.DimText(f, "", "GameFontHighlight")
    f.timeSub:SetPoint("BOTTOMLEFT", f.time, "BOTTOMRIGHT", 6, 2)
    f.arrival = UI.DimText(f, "")
    f.arrival:SetPoint("BOTTOM", f.time, "BOTTOM", 0, 2)
    f.arrival:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
    f.arrival:SetJustifyH("RIGHT")

    -- (la barre découpée par étape)
    f.bar = CreateFrame("Frame", nil, f)
    f.bar:SetHeight(BAR_H)

    -- (l'alerte d'atterrissage : un cadre doré)
    local alert = CreateFrame("Frame", nil, f)
    alert:SetHeight(22)
    alert.bg = alert:CreateTexture(nil, "BACKGROUND")
    alert.bg:SetAllPoints()
    alert.bg:SetColorTexture(1, 0.82, 0, 0.12)
    UI.Border(alert, "goldDim", 1)
    alert.text = UI.Text(alert, "GameFontNormal")
    alert.text:SetPoint("LEFT", 8, 0)
    alert.text:SetPoint("RIGHT", -8, 0)
    alert.text:SetJustifyH("LEFT")
    f.alert = alert

    -- (le ralliement : un trait, « Ralliement · … » en or, une ligne par membre)
    f.rallyRule = f:CreateTexture(nil, "ARTWORK")
    f.rallyRule:SetHeight(1)
    UI.Fill(f.rallyRule, "edgeDim", 1)
    f.rallyHead = UI.Text(f, "GameFontNormalSmall")
    f.rallyHead:SetJustifyH("LEFT")

    -- (le pied, toujours : un trait, puis ce qui vient ensuite, en gris pâle)
    f.rule = f:CreateTexture(nil, "ARTWORK")
    f.rule:SetHeight(1)
    UI.Fill(f.rule, "edgeDim", 1)
    f.foot = UI.Text(f, "GameFontHighlightSmall")
    UI.OnTheme(f.foot, function() f.foot:SetTextColor(UI.RGB("textFaint")) end)
    f.foot:SetJustifyH("LEFT")
    if f.foot.SetMaxLines then f.foot:SetMaxLines(2) end

    -- (la flèche, sous le panneau : la Boussole en grand, maquette « Trajet-Hud »)
    local gps = CreateFrame("Frame", nil, f)
    gps:SetSize(GPS, GPS)
    gps:SetPoint("TOP", f, "BOTTOM", 0, -12)
    gps.ring = UI.Disc(gps, GPS, "BACKGROUND", 0)
    gps.ring:SetColorTexture(1, 1, 1, 1)
    UI.Tint(gps.ring, "goldDim", 1)
    gps.disc = UI.Disc(gps, GPS - 4, "BACKGROUND", 1)
    gps.disc:SetColorTexture(0.05, 0.04, 0.03, 0.85)
    gps.arrow = gps:CreateTexture(nil, "ARTWORK")
    gps.arrow:SetSize(46, 46)
    gps.arrow:SetPoint("CENTER")
    gps.arrow:SetTexture("Interface\\AddOns\\MyMapIsRich\\Media\\Arrow")
    gps.arrow:SetVertexColor(1, 0.82, 0, 1)
    gps:Hide()
    f.gps = gps

    f:Hide()
    Place()
end

-- Un morceau de la barre
local function Seg(i)
    local s = segs[i]
    if s then return s end
    s = CreateFrame("Frame", nil, frame.bar)
    s:SetHeight(BAR_H)
    s.bg = s:CreateTexture(nil, "BACKGROUND")
    s.bg:SetAllPoints()
    s.fill = s:CreateTexture(nil, "ARTWORK")
    s.fill:SetPoint("TOPLEFT")
    s.fill:SetPoint("BOTTOMLEFT")
    s.edge = UI.Border(s, 1, 1, 1, 0.5)
    segs[i] = s
    return s
end

-- La barre : des parts (secs, kind, done 0..1)
local function DrawBar(parts)
    local width = WIDTH - 2 * PAD
    local total = 0
    for _, p in ipairs(parts) do total = total + math.max(p.secs, 1) end
    local free = width - BAR_GAP * (#parts - 1)
    local x = 0
    for i, p in ipairs(parts) do
        local s = Seg(i)
        local w = math.max(4, free * math.max(p.secs, 1) / total)
        if i == #parts then w = math.max(4, width - x) end
        s:ClearAllPoints()
        s:SetPoint("TOPLEFT", frame.bar, "TOPLEFT", x, 0)
        s:SetWidth(w)
        local r, g, b = KindColor(p.kind)
        s.bg:SetColorTexture(r, g, b, 0.18)
        s.edge:SetColor(r, g, b, 0.6)
        local done = math.max(0, math.min(1, p.done or 0))
        s.fill:SetColorTexture(r, g, b, 0.95)
        s.fill:SetWidth(math.max(0.01, w * done))
        s.fill:SetShown(done > 0)
        s:Show()
        x = x + w + BAR_GAP
    end
    for i = #parts + 1, #segs do segs[i]:Hide() end
end

-- Une ligne du ralliement (maquette : le nom à sa couleur, une barre d'or,
-- le temps à droite ; « arrivé » en vert, « sans l'addon » pâle)
local function Member(i)
    local m = members[i]
    if m then return m end
    m = CreateFrame("Frame", nil, frame)
    m:SetHeight(16)
    m.name = UI.Text(m, "GameFontHighlightSmall")
    m.name:SetPoint("LEFT", 0, 0)
    m.name:SetWidth(78)
    m.name:SetJustifyH("LEFT")
    m.name:SetWordWrap(false)
    m.eta = UI.Text(m, "GameFontHighlightSmall")
    m.eta:SetPoint("RIGHT", 0, 0)
    m.eta:SetWidth(80)
    m.eta:SetJustifyH("RIGHT")
    m.track = m:CreateTexture(nil, "BACKGROUND")
    m.track:SetPoint("LEFT", m.name, "RIGHT", 8, 0)
    m.track:SetPoint("RIGHT", m.eta, "LEFT", -8, 0)
    m.track:SetHeight(6)
    m.track:SetColorTexture(1, 1, 1, 0.12)
    m.fill = m:CreateTexture(nil, "ARTWORK")
    m.fill:SetPoint("LEFT", m.track, "LEFT", 0, 0)
    m.fill:SetHeight(6)
    m.fill:SetColorTexture(1, 0.82, 0, 1)
    members[i] = m
    return m
end

-- Le nom d'un endroit du trajet (« Colline des Sentinelles ») : le sien, sinon sa zone
local function PlaceName(p)
    if not p then return nil end
    return p.name or T().ZoneOf(p)
end

-- « Ensuite : X, puis N autres étapes de ton chemin » : l'étape d'après du
-- trajet, sinon la prochaine étape du chemin ; puis le reste du chemin
local function NextText(st)
    local legs = st.plan.legs
    local nextLeg = legs[st.index + 1]
    local steps = ns.Path and ns.Path.Steps() or {}
    local others = math.max(0, #steps - 1)
    local place
    if nextLeg then
        place = PlaceName(nextLeg.to)
    elseif steps[2] then
        place = steps[2].label
        others = others - 1
    end
    if not place or place == "" then
        if others <= 0 then return nil end
        return others == 1 and L.HUD_PATH_ONE or L.HUD_PATH_N:format(others)
    end
    if others <= 0 then return L.HUD_THEN:format(place) end
    if others == 1 then return L.HUD_NEXT_ONE:format(place) end
    return L.HUD_NEXT_N:format(place, others)
end

---------------------------------------------------------------------------
-- Ce qu'il montre
---------------------------------------------------------------------------
local function Wanted()
    if not (ns.db and ns.db.options.travelHud ~= false and ns.Ready()) then return false end
    if InCombatLockdown() then return false end
    -- (carte plein écran ouverte : caché ; le tracé et la fiche disent le trajet)
    if MapCovers() then return false end
    local share = ns.TravelShare
    return (T() and T().Active()) or (share and share.Rally() ~= nil) or false
end

-- (la flèche sous le panneau : à pied, en fantôme, pendant un ralliement ; pas en
-- vol ; le réglage « Boussole » la coupe aussi, onglet Trajets)
local gpsOn = false

function H.Refresh()
    if not Wanted() then
        if frame then frame:Hide() end
        gpsOn = false
        return
    end
    Build()
    local f = frame
    local st = T().Status()
    local rally = ns.TravelShare and ns.TravelShare.Rally()
    local folded = ns.db.options.hudFolded and true or false
    local y = TOP + 22
    local foot
    f.flip:Hide()
    gpsOn = false
    if st then
        local leg, legs = st.leg, st.plan.legs
        local flying = st.flight ~= nil
        f.title:SetText(st.corpse and L.HUD_CORPSE or flying and L.HUD_FLIGHT or rally and L.HUD_RALLY or L.HUD_TITLE)
        f.dest:SetText(st.corpse and "" or L.HUD_TO:format(T().GoalName(st.goal)))
        -- (dessus ou dessous : dans le coin ; la flèche montre où le bouton
        -- fait viser, vers le haut si c'est visé dessous)
        local flip = st.canFlip and not st.corpse and not flying and not folded
        f.flip:SetShown(flip and true or false)
        if flip then
            if st.depth == "under" then f.flip.icon:SetTexCoord(0, 0.5625, 1, 0) else f.flip.icon:SetTexCoord(0, 0.5625, 0, 1) end
        end
        f.dest:SetPoint("RIGHT", f, "RIGHT", flip and -(PAD + 22) or -PAD, 0)
        if folded then
            -- (replié : l'en-tête seul, le temps qu'il reste à la place de la destination)
            local left = st.flight and st.flight.left or st.remaining
            f.dest:SetText(left and H.Duration(left) or "")
        else
            -- (l'étape)
            local kind = L[KINDS[leg and leg.kind or "walk"]] or ""
            if st.corpse then kind = L.HUD_GHOST end
            f.dot:SetVertexColor(KindColor(leg and leg.kind or "walk"))
            f.stepNo:SetText(L.HUD_STEP:format(st.index, #legs, kind))
            f.step:SetText(leg and T().LegText(leg) or "")
            f.dist:SetText((not flying and st.legLeft) and H.Yards(st.legLeft) or "")
            local wellH = 7 + (f.stepNo:GetStringHeight() or 12) + 2 + (f.step:GetStringHeight() or 14) + 7
            f.well:ClearAllPoints()
            f.well:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + GAP))
            f.well:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
            f.well:SetHeight(wellH)
            f.well:Show()
            y = y + GAP + wellH
            -- (le temps)
            f.time:ClearAllPoints()
            f.time:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + GAP))
            if flying then
                f.time:SetText(H.Duration(st.flight.left))
                f.timeSub:SetText(L.HUD_FLIGHT_LEFT)
            else
                f.time:SetText(H.Duration(st.remaining))
                f.timeSub:SetText(L.HUD_LEFT)
            end
            f.arrival:SetText(Arrival(st.remaining))
            f.time:Show()
            f.timeSub:Show()
            f.arrival:Show()
            y = y + GAP + (f.time:GetStringHeight() or 24)
            -- (la barre : les étapes faites pleines, celle en cours en partie)
            local parts = {}
            for i, l in ipairs(legs) do
                local done = 0
                if i < st.index then
                    done = 1
                elseif i == st.index then
                    if flying then
                        done = 1 - st.flight.left / math.max(1, st.flight.total)
                    elseif l.kind == "walk" and st.legLeft and l.points then
                        -- (la longueur gardée de l'étape : Travel/Guide.lua, 1.6.1)
                        local len = T().LegLength(l)
                        if len > 0 then done = 1 - math.min(1, st.legLeft / len) end
                    end
                end
                parts[i] = { secs = l.secs, kind = l.kind, done = done }
            end
            f.bar:ClearAllPoints()
            f.bar:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + GAP))
            f.bar:SetWidth(WIDTH - 2 * PAD)
            DrawBar(parts)
            f.bar:Show()
            y = y + GAP + BAR_H
            -- (l'alerte d'atterrissage)
            if flying and st.flight.left <= LANDING then
                f.alert.text:SetText(L.HUD_LANDING:format(math.ceil(st.flight.left)))
                f.alert:ClearAllPoints()
                f.alert:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + GAP))
                f.alert:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
                f.alert:Show()
                y = y + GAP + 22
            else
                f.alert:Hide()
            end
            gpsOn = not flying and ns.db.options.travelArrow ~= false
            -- (le pied : ce qui vient ensuite)
            if st.corpse then
                local stash = T().Stashed()
                if stash then foot = L.HUD_RESUME:format(T().GoalName(stash)) end
            elseif flying then
                if legs[st.index + 1] then foot = L.HUD_ON_LANDING:format(T().LegText(legs[st.index + 1])) end
            elseif leg and (leg.kind == "boat" or leg.kind == "zeppelin") then
                -- (un bateau : son départ, d'après son horaire appris ; sinon l'attente moyenne, Travel/Transit.lua)
                local wait = ns.Transit and ns.Transit.Wait(leg)
                if wait then
                    foot = L.HUD_DEPARTS:format(H.Duration(wait))
                elseif leg.wait then
                    foot = L.HUD_DEPARTS_ABOUT:format(H.Duration(leg.wait))
                end
            end
            if not foot and not st.corpse then foot = NextText(st) end
            -- (« plus rapide si tu avais le vol de… » : Planner.Best)
            local hint = st.plan and st.plan.hint
            if not foot and hint then foot = L.TRAVEL_HINT_FLIGHT:format(H.Duration(hint.saves), hint.name) end
            -- (la marche en cours : encore estimée, la grille la cherche ; ou elle doit passer par un camp
            -- de l'autre faction, faute d'autre chemin, en rouge)
            if leg and leg.kind == "walk" then
                local through = leg.nav and leg.nav.hostile
                if through then
                    foot = UI.Hex("bad") .. (through == "Horde" and L.TRAVEL_THROUGH_HORDE or L.TRAVEL_THROUGH_ALLIANCE) .. "|r"
                elseif leg.refined == "searching" or leg.refined == "retry" then
                    foot = foot or L.TRAVEL_COMPUTING_PATH
                elseif st.unreachable then
                    -- (la destination sur un plateau, au fond d'un trou : le tracé s'arrête au plus près)
                    foot = UI.Hex("bad") .. L.TRAVEL_UNREACHABLE .. "|r"
                elseif st.entranceLeft then
                    -- (la destination est sous terre : où descendre)
                    foot = L.TRAVEL_CAVE_AHEAD:format(H.Yards(st.entranceLeft))
                end
            end
        end
    else
        -- (un ralliement sans trajet en cours : arrivé, on attend les autres)
        f.title:SetText(L.HUD_RALLY)
        f.dest:SetText("")
        f.dest:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
    end
    if folded or not st then
        f.well:Hide()
        f.time:Hide()
        f.timeSub:Hide()
        f.arrival:Hide()
        f.bar:Hide()
        f.alert:Hide()
    end

    -- (le ralliement : le temps de chacun)
    local n = 0
    if rally and not folded then
        f.rallyRule:ClearAllPoints()
        f.rallyRule:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + GAP))
        f.rallyRule:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -(y + GAP))
        f.rallyRule:Show()
        y = y + GAP + 1
        f.rallyHead:ClearAllPoints()
        f.rallyHead:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + GAP))
        f.rallyHead:SetText(L.HUD_RALLY_AT:format(rally.name or ""))
        f.rallyHead:Show()
        y = y + GAP + (f.rallyHead:GetStringHeight() or 12)
        local trackW = WIDTH - 2 * PAD - 78 - 80 - 16
        for _, who in ipairs(rally.members) do
            n = n + 1
            local m = Member(n)
            m:ClearAllPoints()
            m:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + 4))
            m:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
            m.name:SetText(who.colored or who.name)
            if who.arrived then
                m.eta:SetText(UI.Hex("good") .. L.HUD_RALLY_HERE .. "|r")
                m.fill:SetWidth(trackW)
                m.fill:Show()
            elseif who.secs then
                m.eta:SetText(H.Duration(who.secs))
                m.fill:SetWidth(math.max(1, trackW * math.max(0, math.min(1, who.done or 0))))
                m.fill:SetShown((who.done or 0) > 0)
            else
                m.eta:SetText(UI.Hex("textFaint") .. L.HUD_RALLY_NOADDON .. "|r")
                m.fill:Hide()
            end
            m:Show()
            y = y + 4 + 16
        end
        -- (le pied d'un ralliement : qui l'a proposé)
        foot = rally.by and L.HUD_RALLY_BY:format(rally.by) or L.HUD_RALLY_BY_YOU
    else
        f.rallyRule:Hide()
        f.rallyHead:Hide()
    end
    for i = n + 1, #members do members[i]:Hide() end

    -- (le pied)
    if foot and not folded then
        f.rule:ClearAllPoints()
        f.rule:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + GAP))
        f.rule:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -(y + GAP))
        f.rule:Show()
        y = y + GAP + 1
        f.foot:ClearAllPoints()
        f.foot:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + GAP))
        f.foot:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
        f.foot:SetText(foot)
        f.foot:Show()
        y = y + GAP + (f.foot:GetStringHeight() or 12)
    else
        f.rule:Hide()
        f.foot:Hide()
    end

    f:SetHeight(y + BOTTOM)
    f.gps:SetShown(gpsOn and not folded)
    f:Show()
end

-- Replier ou déplier le panneau (l'onglet Trajets, /mmir panneau replier)
function H.ToggleFold()
    if not ns.db then return end
    ns.db.options.hudFolded = not ns.db.options.hudFolded
    if frame and frame:IsShown() then H.Refresh() end
    return ns.db.options.hudFolded
end

-- La flèche sous le panneau : la direction de l'étape, par rapport à là où
-- regarde le personnage (comme la Boussole, UI/Compass.lua)
local function Facing()
    if not GetPlayerFacing then return end
    local ok, v = pcall(GetPlayerFacing)
    if not ok or type(v) ~= "number" or (issecretvalue and issecretvalue(v)) then return end
    return v
end

local function Turn()
    local a = frame.gps.arrow
    local target = T().Target()
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    local facing = here and Facing()
    if not (target and facing and here.cont == target.cont) then
        a:SetAlpha(0.25)
        return
    end
    local north, west = target.x - here.x, target.y - here.y
    if north * north + west * west < 1 then return end
    a:SetRotation(math.atan2(west, north) - facing)
    a:SetAlpha(1)
end

local ticker = CreateFrame("Frame")
local wait, turnWait = 0, 0
ticker:SetScript("OnUpdate", function(_, elapsed)
    wait = wait - elapsed
    if wait <= 0 then
        wait = 0.5
        if Wanted() or (frame and frame:IsShown()) then H.Refresh() end
    end
    if not (frame and frame.gps:IsVisible()) then return end
    turnWait = turnWait - elapsed
    if turnWait > 0 then return end
    turnWait = TURN_EVERY
    Turn()
end)

ns.On("TRAVEL", H.Refresh)
ns.On("PATH", H.Refresh)
ns.On("OPTIONS", H.Refresh)
ns.On("MAP_SHOW", function() Place() H.Refresh() end)
ns.On("MAP_HIDE", function() Place() H.Refresh() end)
ns.On("MAP_SIZE", function() Place() H.Refresh() end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        if frame then frame:Hide() end
    else
        H.Refresh()
    end
end)

-- (/mmir sonde processeur : son temps, pendant une mesure seulement ; Core.lua)
ns.MeterScript(ticker, "OnUpdate", "UI/RouteHud")
