-- La Boussole (1.11.0 ; aux maquettes « Boussole », « Suivi » en 1.12.0) :
-- la bande « maintenant » en haut du suivi des quêtes (UI/Tracker.lua, qui la
-- loge sous son en-tête), sous la minimap ; seule (le suivi coupé, l'objectif
-- Classique, un autre suivi), elle se pose en haut de l'écran, ou là où on l'a
-- glissée. Elle dit où aller maintenant, en une ligne :
--   un rond de 34 px et sa flèche, vers ce que tu suis, par rapport à là où
--   regarde ton personnage (le jeu ne donne pas l'orientation de la caméra) ;
--   la ligne (« Tuer · Voleurs défias »), la sous-ligne (le lieu et la
--   direction, ou l'étape du trajet), la distance à droite ;
--   dessous, les traits de ton chemin (faits, en cours, à venir), et selon
--   l'état une barre (sur place) ou les boutons d'une destination du groupe.
-- Ses états (maquette « Boussole ») et leur couleur (à sens, fixe) :
--   en route (or, celle de l'objectif), sur place (le compte et sa barre),
--   étape finie (vert, « Fait · … », « Ensuite : … »), nouvel objectif (sa
--   couleur), en combat (la bande à 55 %, sans sous-ligne), hors du chemin
--   (orange : tu t'éloignes d'une étape ; au bout de 2 min, le chemin se met en
--   pause, Path/Path.lua), tes quêtes suivies (quêtes libres), un itinéraire
--   hors du chemin (blanc : l'étape du trajet et l'arrivée), une destination du
--   groupe (bleu ; carte ouverte, sa fenêtre répond).
-- Le réglage travelArrow (Réglages › La Boussole) la coupe ; la carte
-- plein écran la cache. Seule (3.4.2, demandé par un joueur sur Steam Deck),
-- elle se glisse à la souris et garde sa place (compassPos : son haut, par
-- rapport au haut et au milieu de l'écran) ; « Remettre la Boussole en place »
-- (Réglages › La Boussole, à la manette aussi) ou /mmir boussole la rendent en
-- haut au centre. Logée dans le suivi, elle suit le suivi. En combat, sa hauteur ne change pas : les objets de
-- quête du suivi (protégés) restent en face de leurs quêtes.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI

local CO = {}
ns.Compass = CO

local BAND_H = 48
local RING = 34
local ARROW = 20
local DOTS = 8
local DOT_W, DOT_H, DOT_GAP = 14, 4, 3
local HERE = 25                  -- yd : l'étape est « sur place »
local AWAY_FAR = 300             -- yd : au-delà, une étape qui s'éloigne...
local AWAY_GAIN = 60             -- ... de tant en AWAY_SPAN secondes : « hors du chemin »
local AWAY_SPAN = 15
local PAUSE_AFTER = 120          -- s hors du chemin : le chemin se met en pause
local EVERY = 0.05               -- s : la flèche
local STATE_EVERY = 0.5          -- s : ce qu'elle montre
local DEFAULT_POS = { "TOP", 0, -110 }   -- (seule, le suivi coupé ou « Aucun » : en haut de l'écran)

local GOLD = { 1, 0.82, 0 }
local GOOD = { 0.36, 0.83, 0.36 }        -- #5bd35b
local WARN = { 1, 0.62, 0.23 }           -- #ff9d3a
local WHITE = { 0.95, 0.95, 0.95 }       -- #f2f2f2 : un itinéraire hors du chemin
local BLUE = { 0.56, 0.72, 1 }           -- #8fb8ff : une destination du groupe
local ICONS = {
    here = "Interface\\Minimap\\Tracking\\None",
    done = "Interface\\RaidFrame\\ReadyCheck-Ready",
    goal = "Interface\\Buttons\\UI-RefreshButton",
    watched = "Interface\\GossipFrame\\AvailableQuestIcon",
    group = "Interface\\Icons\\INV_Letter_15",
}

local band                       -- la bande
local ANSWER_FOR = 12            -- s : A / X / B répondent au groupe, carte fermée
local ACTS = {
    { key = "PAD1", label = "SHARE_GO", fn = "Accept" },
    { key = "PAD3", label = "COMPASS_ACT_PATH", fn = "Later" },
    { key = "PAD2", label = "COMPASS_ACT_NO", fn = "Decline" },
}

-- Répondre à une destination du groupe (Travel/Share.lua)
local function Answer(fn)
    local SH = ns.TravelShare
    if SH and SH[fn] then SH[fn]() end
end

-- A / X / B carte fermée : des raccourcis prioritaires vers des boutons
-- invisibles, quelques secondes après l'arrivée d'une destination, hors
-- combat et à la manette seulement ; rendus dès qu'on répond, que le temps
-- passe, que la carte s'ouvre (sa fenêtre répond) ou qu'un combat commence.
local keyOwner = CreateFrame("Frame")
local keyButtons, keysOn = {}, false
for _, a in ipairs(ACTS) do
    local b = CreateFrame("Button", "MyMapIsRichCompass" .. a.fn, UIParent)
    b:Hide()
    b:SetScript("OnClick", function() Answer(a.fn) end)
    keyButtons[a.key] = b
end
local function SetKeys(on)
    on = on and true or false
    if on == keysOn or InCombatLockdown() then return end
    keysOn = on
    ClearOverrideBindings(keyOwner)
    if on then
        for key, b in pairs(keyButtons) do SetOverrideBindingClick(keyOwner, true, key, b:GetName(), "LeftButton") end
    end
end
local function KeysWanted()
    local SH = ns.TravelShare
    local inv = SH and SH.Pending and SH.Pending()
    return inv and GetTime() - inv.t <= ANSWER_FOR and not ns.MapShown() and not InCombatLockdown()
        and ns.PadUI() and not (ns.db and ns.db.options.travelArrow == false) and true or false
end
local state, flash
local hosted = false             -- logée dans le suivi
local lastH = 0
local aimed = {}
local away = { dist = nil, t = 0, since = nil, said = false }
local lastCurrent                -- (l'étape en cours de l'objectif : changée, « Fait »)

local function Opt() return ns.db and ns.db.options or {} end

local function Facing()
    if not GetPlayerFacing then return end
    local ok, f = pcall(GetPlayerFacing)
    if not ok or type(f) ~= "number" or (issecretvalue and issecretvalue(f)) then return end
    return f
end

local function Dist(a, b)
    if not (a and b and a.cont == b.cont and a.x and b.x) then return end
    return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

local function Yards(d) return ns.RouteHud and ns.RouteHud.Yards(d) or tostring(math.floor(d)) end

-- La direction d'un point depuis toi, en mots (« au nord-ouest »)
local DIRS = { "DIR_N", "DIR_NW", "DIR_W", "DIR_SW", "DIR_S", "DIR_SE", "DIR_E", "DIR_NE" }
local function Direction(here, p)
    if not (here and p and here.cont == p.cont) then return end
    local a = math.atan2(p.y - here.y, p.x - here.x)       -- (x vers le nord, y vers l'ouest)
    local i = math.floor((a / (2 * math.pi)) * 8 + 0.5) % 8 + 1
    return L[DIRS[i]]
end

local function Where(here, p)
    local zone = ns.TravelPlanner and ns.TravelPlanner.ZoneName(p)
    local dir = Direction(here, p)
    if zone and dir then return L.COMPASS_WHERE:format(zone, dir) end
    return zone or dir or ""
end

local function GoalColor(key)
    if ns.Goals and ns.Goals.Get(key) then return { ns.Goals.Color(key) } end
    return GOLD
end

-- L'heure d'arrivée (« 21:44 »)
local function Clock(secs)
    if not (secs and date and time) then return "" end
    return date("%H:%M", time() + secs)
end

-- Un compte dans un texte d'objectif (« Voleurs défias tués : 7/15 ») : have, need
local function Count(text)
    local a, b = tostring(text or ""):match("(%d+)%s*/%s*(%d+)")
    return tonumber(a), tonumber(b)
end

---------------------------------------------------------------------------
-- La bande
---------------------------------------------------------------------------
local function Build()
    if band then return end
    local f = CreateFrame("Frame", "MyMapIsRichCompass", UIParent)
    f:SetFrameStrata("MEDIUM")
    f:SetFrameLevel(30)
    f:SetSize(262, BAND_H)
    -- (seule, elle se glisse à la souris : CO.Host la rend sensible ou non)
    -- (moving : pendant le glisser, le suivi qui se redessine, CO.Host(nil), ne
    -- la replace pas sous la souris)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self)
        if hosted then return end
        self.moving = true
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        if not self.moving then return end
        self.moving = nil
        self:StopMovingOrSizing()
        if not hosted then CO.SavePosition() end
    end)
    UI.Tip(f, L.ESSENTIAL_COMPASS, function()
        return L.ESSENTIAL_COMPASS_TIP:format(L.TAB_SETTINGS, L.ESSENTIAL_COMPASS)
    end)
    f:EnableMouse(false)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetPoint("TOPLEFT")
    f.bg:SetPoint("TOPRIGHT")
    f.bg:SetHeight(BAND_H)
    f.bg:SetColorTexture(0, 0, 0, 0.72)
    f.edge = UI.Border(f, 0.23, 0.18, 0.13, 1)
    f.shine = f:CreateTexture(nil, "BORDER")
    f.shine:SetPoint("TOPLEFT", 1, -1)
    f.shine:SetPoint("TOPRIGHT", -1, -1)
    f.shine:SetHeight(1)
    f.shine:SetColorTexture(1, 0.82, 0, 0.25)
    -- (le rond : un disque clair à 6 %, un liseré à la couleur de l'état)
    local r = CreateFrame("Frame", nil, f)
    r:SetSize(RING, RING)
    r:SetPoint("TOPLEFT", 8, -(BAND_H - RING) / 2)
    r.edge = UI.Disc(r, RING, "BACKGROUND", 0)
    r.edge:SetColorTexture(1, 1, 1, 1)
    r.fill = UI.Disc(r, RING - 2, "BACKGROUND", 1)
    r.fill:SetColorTexture(0.07, 0.07, 0.07, 1)
    r.arrow = r:CreateTexture(nil, "ARTWORK")
    r.arrow:SetSize(ARROW, ARROW)
    r.arrow:SetPoint("CENTER")
    r.arrow:SetTexture("Interface\\AddOns\\MyMapIsRich\\Media\\Arrow")
    r.icon = r:CreateTexture(nil, "ARTWORK", nil, 1)
    r.icon:SetSize(18, 18)
    r.icon:SetPoint("CENTER")
    r.icon:Hide()
    f.ring = r
    -- (ses textes et leur police : celle de là où elle est, CO.Host, Refont)
    f.fonts = {}
    local function Text(parent, font, text)
        local fs = UI.Text(parent, font, text)
        f.fonts[#f.fonts + 1] = { fs, font }
        return fs
    end
    f.dist = Text(f, "GameFontNormal")
    f.dist:SetPoint("RIGHT", f, "TOPRIGHT", -10, -BAND_H / 2)
    f.dist:SetJustifyH("RIGHT")      -- (dans sa largeur gardée, Paint)
    f.line = Text(f, "GameFontHighlight")
    f.line:SetPoint("TOPLEFT", r, "TOPRIGHT", 10, -2)
    f.line:SetPoint("RIGHT", f.dist, "LEFT", -6, 0)
    f.line:SetJustifyH("LEFT")
    f.line:SetWordWrap(false)
    f.sub = Text(f, "GameFontHighlightSmall")
    f.sub:SetPoint("TOPLEFT", f.line, "BOTTOMLEFT", 0, -3)
    f.sub:SetPoint("RIGHT", f.dist, "LEFT", -6, 0)
    f.sub:SetJustifyH("LEFT")
    f.sub:SetWordWrap(false)
    -- (sous la bande : la barre de « sur place », la ligne des boutons du groupe)
    f.bar = CreateFrame("Frame", nil, f)
    f.bar:SetHeight(4)
    f.bar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -BAND_H)
    f.bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -BAND_H)
    f.bar.bg = f.bar:CreateTexture(nil, "BACKGROUND")
    f.bar.bg:SetAllPoints()
    f.bar.bg:SetColorTexture(0, 0, 0, 0.72)
    f.bar.fill = f.bar:CreateTexture(nil, "ARTWORK")
    f.bar.fill:SetPoint("TOPLEFT")
    f.bar.fill:SetPoint("BOTTOMLEFT")
    f.bar.fill:SetColorTexture(1, 0.82, 0, 1)
    -- (les réponses à une destination du groupe : A, X, B ; à la souris aussi)
    f.acts = CreateFrame("Frame", nil, f)
    f.acts:SetHeight(18)
    f.acts.buttons = {}
    for _, a in ipairs(ACTS) do
        local b = CreateFrame("Button", nil, f.acts)
        b:SetHeight(18)
        b.glyph = UI.CreateGlyph(b, 14)
        b.glyph:SetPoint("LEFT")
        b.glyph:SetKey(a.key)
        b.text = Text(b, "GameFontHighlightSmall", L[a.label])
        b.text:SetPoint("LEFT", b.glyph, "RIGHT", 4, 0)
        b:SetScript("OnClick", function() Answer(a.fn) end)
        f.acts.buttons[#f.acts.buttons + 1] = b
    end
    -- (leurs largeurs suivent leurs textes : à la taille du texte réglée, Paint)
    function f.acts:Layout()
        local x, h = 0, UI.LineH(18, self)
        self:SetHeight(h)
        for _, b in ipairs(self.buttons) do
            b:SetHeight(h)
            b:SetWidth(18 + b.text:GetStringWidth() + 4)
            b:ClearAllPoints()
            b:SetPoint("LEFT", self, "LEFT", x, 0)
            x = x + b:GetWidth() + 10
        end
    end
    f.acts:Layout()
    -- (les traits du chemin, alignés à droite)
    f.dots = {}
    for i = 1, DOTS do
        local d = f:CreateTexture(nil, "ARTWORK")
        d:SetSize(DOT_W, DOT_H)
        f.dots[i] = d
    end
    f:Hide()
    band = f
end

---------------------------------------------------------------------------
-- Ce qu'elle montre : { kind, line, sub, dist, target, accent, edge, icon,
-- bar (0..1), acts, dots = { at, total } }
---------------------------------------------------------------------------
local function GoalStep()
    local G = ns.Goals
    local step = G and G.Call("Current")
    if type(step) == "table" and step.point then return step end
end

-- Le chemin en traits : l'étape en cours de l'objectif et leur nombre
local function PathDots()
    local G = ns.Goals
    if not G then return end
    local at, total = G.Call("Place")
    if at and total then return { at = at, total = total } end
end

-- Le compte de l'étape en cours de l'objectif (« 4 / 15 · »), devant le lieu
local function GoalCount()
    local lines = ns.Goals and ns.Goals.Call("Progress")
    if type(lines) ~= "table" then return "" end
    for _, l in ipairs(lines) do
        if not (l.done or l.ready) then
            local have, need = Count(l.text)
            if have and need then return have .. " / " .. need .. ns.SEP end
            return ""
        end
    end
    return ""
end

-- (2.6.1 : qui l'on va voir, quand la ligne ne le dit pas, « Archimage Tervosh · »,
-- devant le lieu : la ligne dit la quête à prendre, pas à qui)
local function Who(step)
    local who = type(step) == "table" and step.who
    if type(who) == "string" and who ~= "" then return who .. ns.SEP end
    return ""
end

-- (hors du chemin : la distance à l'étape qui grandit depuis un moment)
local function Away(d, p)
    local now = GetTime()
    -- (une autre étape : on repart de sa distance à elle)
    if p ~= away.p then
        away.p, away.dist, away.t, away.since = p, d, now, nil
        return false
    end
    if not d or d < AWAY_FAR then
        away.dist, away.t, away.since, away.said = d, now, nil, false
        if ns.Path and ns.Path.Paused and ns.Path.Paused() and d and d < AWAY_FAR then ns.Path.SetPaused(false) end
        return false
    end
    if not away.dist or d < away.dist then
        away.dist, away.t = d, now
        -- (tu reviens vers l'étape : plus hors du chemin, la pause levée)
        if away.since and d < (away.from or d) - AWAY_GAIN then
            away.since = nil
            if ns.Path and ns.Path.Paused and ns.Path.Paused() then ns.Path.SetPaused(false) end
        end
        return away.since ~= nil
    end
    if not away.since and d - away.dist >= AWAY_GAIN and now - away.t <= AWAY_SPAN * 4 then
        away.since, away.from = now, d
        -- (dit une fois : le son de « hors de l'itinéraire »)
        if not away.said and ns.Travel and ns.Travel.Feedback then ns.Travel.Feedback("off") end
        away.said = true
    end
    if away.since and now - away.since >= PAUSE_AFTER and ns.Path and ns.Path.SetPaused and not ns.Path.Paused() then
        ns.Path.SetPaused(true)
    end
    return away.since ~= nil
end

local function Compute()
    if flash and GetTime() < flash.untilT then return flash end
    flash = nil
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    -- (une destination du groupe, en attente de réponse)
    local share = ns.TravelShare and ns.TravelShare.Pending and ns.TravelShare.Pending()
    if share then
        return { kind = "group", line = L.COMPASS_GROUP_LINE:format(share.colored or share.from or "?", share.name or ""),
            sub = (ns.TravelPlanner and ns.TravelPlanner.ZoneName(share.goal)) or "", icon = ICONS.group,
            accent = BLUE, edge = BLUE, acts = true, target = share.goal, dots = PathDots() }
    end
    local T = ns.Travel
    local st = T and T.Status()
    local step = GoalStep()
    -- (2.3.4 : ce que l'objectif fait faire sur place, sans aller nulle part :
    -- fabriquer, maquette « Suivi », mode Métiers ; pas pendant un itinéraire à toi)
    if not (st and st.goal and st.goal.path ~= "goal") then
        local h = ns.Goals and ns.Goals.Call("Here")
        if type(h) == "table" then
            return { kind = "make", line = h.line or "", sub = h.sub or "", icon = h.icon or ICONS.here,
                accent = h.done and GOOD or GoalColor(ns.Goals.Active()), dots = PathDots() }
        end
    end
    if st then
        local g = st.goal
        -- (un itinéraire lancé hors du chemin : en blanc, l'étape du trajet et l'arrivée)
        if g.path ~= "hand" and g.path ~= "goal" and not g.corpse then
            local legs = st.plan and st.plan.legs or {}
            return { kind = "off", line = st.leg and T.LegText(st.leg) or T.GoalName(g),
                sub = L.COMPASS_LEG:format(st.index or 1, #legs, T.GoalName(g), Clock(st.remaining)),
                dist = st.legLeft and Yards(st.legLeft) or "", target = T.Target(), accent = WHITE }
        end
        local accent = g.path == "hand" and GOLD or GoalColor(ns.Goals and ns.Goals.Active())
        local target = T.Target()
        local d = Dist(here, g)
        return { kind = "route", line = (g.path == "goal" and step and step.label) or T.GoalName(g),
            sub = (g.path == "goal" and (Who(step) .. GoalCount()) or "") .. Where(here, g), dist = d and Yards(d) or "", target = target, accent = accent, dots = PathDots() }
    end
    -- (la prochaine étape du chemin, sans trajet)
    local first = ns.Path and ns.Path.Steps()[1]
    if first and first.point then
        local d = Dist(here, first.point)
        local accent = first.source == "hand" and GOLD or GoalColor(first.source)
        if d and d <= HERE then
            -- (sur place : le compte de l'objectif, ce qui se fait au même endroit)
            local lines = (first.source ~= "hand") and ns.Goals and ns.Goals.Call("Progress") or nil
            local todo = {}
            if type(lines) == "table" then
                for _, l in ipairs(lines) do if not (l.done or l.ready) then todo[#todo + 1] = l.text end end
            end
            if todo[1] then
                local have, need = Count(todo[1])
                return { kind = "here", line = todo[1], sub = todo[2] and L.COMPASS_ALSO:format(todo[2]) or "",
                    icon = ICONS.here, accent = accent, bar = have and need and need > 0 and have / need or nil,
                    dots = PathDots() }
            end
            return { kind = "here", line = first.label or "", sub = L.COMPASS_HERE, icon = ICONS.here, accent = accent,
                dots = PathDots() }
        end
        if Away(d, first.point) then
            local at = PathDots()
            return { kind = "away", line = L.COMPASS_AWAY,
                sub = L.COMPASS_STEP_N:format(at and at.at or 1, first.label or ""), dist = d and Yards(d) or "",
                target = first.point, accent = WARN, edge = WARN, dots = at }
        end
        return { kind = "path", line = first.label or "",
            sub = (first.source ~= "hand" and first.source ~= "travel" and (Who(first) .. GoalCount()) or "") .. Where(here, first.point),
            dist = d and Yards(d) or "", target = first.point, accent = accent, dots = PathDots() }
    end
    -- (2.3.5 : l'objectif fini reste choisi et le dit, « C'est fait » ; un autre
    -- se prend par Objectif)
    if ns.Goals and ns.Goals.Done() then
        return { kind = "goaldone", line = L.COMPASS_GOAL_DONE:format(ns.Goals.Name()), sub = L.COMPASS_GOAL_DONE_SUB,
            icon = ICONS.done, accent = GOOD }
    end
    -- (quêtes libres : la suivie la plus proche)
    if ns.Goals and ns.Goals.Active() == "free" then
        local Q = ns.Quests
        local best, bestD, second
        if Q and Q.Log and Q.Where and here then
            local n = 0
            for id, q in pairs(Q.Log.Quests()) do
                if n >= 8 then break end
                if Q.Log.IsWatched(id, q.index) then
                    n = n + 1
                    local p = Q.Where.Point(id)
                    local d = p and Dist(here, p)
                    if d and (not bestD or d < bestD) then
                        second = best
                        best, bestD = { title = q.title, point = p }, d
                    elseif d then
                        second = second or { title = q.title }
                    end
                end
            end
        end
        if best then
            local sub = Yards(bestD)
            if second then sub = sub .. ns.SEP .. L.COMPASS_THEN_LOW:format(second.title) end
            return { kind = "watched", line = best.title or "", sub = sub, icon = ICONS.watched, accent = GOLD,
                target = best.point }
        end
    end
end

local function Wanted()
    if not (ns.db and ns.Ready and ns.Ready()) or ns.Conflict() then return false end
    if Opt().travelArrow == false then return false end
    if ns.MapShown() and ns.FullMap() then return false end
    return true
end

-- (3.6.3) Ce que Paint lit, comparé à la dernière fois : la même chose, rien
-- à repeindre (la bande se relit deux fois par seconde). Les boutons du
-- groupe se mesurent : montrés, on repeint toujours
local NO_EDGE = {}
local painted, reading = {}, {}
local function SamePaint(f, s, combat, dim)
    local a, e, d = s.accent or GOLD, s.edge or NO_EDGE, s.dots
    local r = reading
    r[1], r[2], r[3], r[4], r[5] = s.kind or "", s.line or "", s.sub or "", s.dist or "", s.icon or ""
    r[6], r[7], r[8] = a[1], a[2], a[3]
    r[9], r[10], r[11] = e[1] or -1, e[2] or -1, e[3] or -1
    r[12], r[13], r[14] = s.target ~= nil, s.bar or -1, combat and true or false
    r[15], r[16] = d and d.at or -1, d and d.total or -1
    r[17], r[18] = dim and true or false, UI.LineH(BAND_H, f)
    r[19], r[20], r[21] = UI.RGB("textDim")
    r[22] = f:GetWidth()
    local same = s.acts == nil and painted.acts == nil
    for i = 1, 22 do
        if painted[i] ~= r[i] then
            same = false
            painted[i] = r[i]
        end
    end
    painted.acts = s.acts
    return same
end

local function Paint()
    local f = band
    local s = state
    local combat = InCombatLockdown()
    -- (2.7.2 : le suivi qui reste en combat, « Il reste », la garde entière :
    -- ni pâlie ni sans sa sous-ligne ; sa hauteur ne bouge pas, comme avant)
    local dim = combat and not (ns.db and ns.db.options.trackerCombatMode == "show")
    if SamePaint(f, s, combat, dim) then return end
    local a = s.accent or GOLD
    local e = s.edge
    if e then f.edge:SetColor(e[1], e[2], e[3], 1) else f.edge:SetColor(0.23, 0.18, 0.13, 1) end
    f.ring.edge:SetVertexColor(a[1], a[2], a[3], 1)
    f.line:SetText(s.line or "")
    f.sub:SetText(s.sub or "")
    f.sub:SetShown(not dim)
    -- (la sous-ligne : grise ; la ligne d'une destination du groupe, bleue)
    f.sub:SetTextColor(UI.RGB("textDim"))
    if s.kind == "group" then f.line:SetTextColor(a[1], a[2], a[3]) else f.line:SetTextColor(1, 1, 1) end
    f.dist:SetText(s.dist or "")
    f.dist:SetTextColor(a[1], a[2], a[3])
    f.ring.arrow:SetShown(s.target ~= nil and not s.icon)
    f.ring.arrow:SetVertexColor(a[1], a[2], a[3], 1)
    f.ring.icon:SetShown(s.icon ~= nil)
    if s.icon then f.ring.icon:SetTexture(s.icon) end
    aimed.target = nil
    -- (la bande à la taille du texte réglée, 2.3.6 ; en combat, elle garde sa
    -- hauteur d'avant)
    local base = UI.LineH(BAND_H, f)
    local bandH = base
    -- (le joueur, 29 décembre 2026) Logée dans le suivi, qui garde sa largeur,
    -- le texte grossi : la ligne et la sous-ligne trop longues passent à la
    -- ligne, et la bande grandit d'autant vers le bas ; le rond et la distance
    -- restent en haut. Une distance garde la largeur de la plus large : la
    -- ligne ne change pas de largeur en marchant. En combat, la bande garde sa
    -- hauteur : le texte passe à la ligne s'il y tient, sinon il est coupé
    local wrap = hosted and UI.TextScale() > 1
    f.dist:SetWidth(0)
    f.line:SetWordWrap(false)
    f.sub:SetWordWrap(false)
    if wrap then
        local col = (s.dist or "") ~= "" and ns.RouteHud and ns.RouteHud.YardsColumn(f.dist) or 0
        f.dist:SetWidth(math.max(col, math.ceil(f.dist:GetStringWidth())))
        local one = f.line:GetStringHeight() + f.sub:GetStringHeight()
        f.line:SetWordWrap(true)
        f.sub:SetWordWrap(true)
        local h = math.floor(base + f.line:GetStringHeight() + f.sub:GetStringHeight() - one + 0.5)
        if combat and h > (f.bg:GetHeight() or BAND_H) + 0.5 then
            f.line:SetWordWrap(false)
            f.sub:SetWordWrap(false)
        else
            bandH = h
        end
    end
    if not combat then
        f.bg:SetHeight(bandH)
        f.ring:SetPoint("TOPLEFT", 8, -(base - RING) / 2)
        f.dist:SetPoint("RIGHT", f, "TOPRIGHT", -10, -base / 2)
        f.bar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -bandH)
        f.bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -bandH)
    else
        bandH = f.bg:GetHeight() or BAND_H
    end
    -- (dessous : la barre, les boutons du groupe, puis les traits ; en combat, rien
    -- ne change de hauteur)
    local y = bandH
    local showBar = s.bar ~= nil and not combat
    f.bar:SetShown(showBar)
    if showBar then
        f.bar.fill:SetWidth(math.max(1, (f:GetWidth() - 2) * math.min(1, s.bar)))
        y = y + 4
    end
    local showActs = s.acts ~= nil and not combat
    f.acts:SetShown(showActs)
    if showActs then
        f.acts:Layout()
        f.acts:ClearAllPoints()
        f.acts:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -(y + 4))
        f.acts:SetPoint("RIGHT", f, "RIGHT", -8, 0)
        y = y + f.acts:GetHeight() + 6
    end
    local dots = s.dots
    for i = 1, DOTS do f.dots[i]:Hide() end
    if dots and dots.total and dots.total > 0 then
        local start = math.max(1, math.min(dots.at - 3, dots.total - DOTS + 1))
        local x = -2
        for i = DOTS, 1, -1 do
            local k = start + i - 1
            if k <= dots.total then
                local d = f.dots[i]
                d:ClearAllPoints()
                d:SetPoint("TOPRIGHT", f, "TOPRIGHT", x - (DOTS - i) * (DOT_W + DOT_GAP), -(y + 5))
                if k < dots.at then d:SetColorTexture(1, 0.82, 0, 0.45)
                elseif k == dots.at then d:SetColorTexture(1, 0.82, 0, 1)
                else d:SetColorTexture(1, 1, 1, 0.18) end
                d:Show()
            end
        end
        y = y + 5 + DOT_H
    end
    f:SetAlpha(dim and 0.55 or 1)
    -- (en combat, la hauteur d'avant : rien ne bouge sous elle)
    if not combat then f:SetHeight(y) end
end

-- La hauteur qu'elle prend (0 cachée)
function CO.Height()
    if not (band and band:IsShown()) then return 0 end
    return band:GetHeight()
end

-- Le suivi la loge sous son en-tête (host, y, width) ; sans hôte, elle se pose seule
local function Update(quiet)
    SetKeys(KeysWanted())
    Build()
    -- (logée dans le suivi, en combat : elle ne paraît ni ne disparaît, sa
    -- hauteur ne change pas ; les objets de quête du suivi restent en face
    -- de leurs quêtes)
    if hosted and InCombatLockdown() then
        if band:IsShown() then
            state = (Wanted() and Compute()) or state
            if state then Paint() end
        end
        return
    end
    state = Wanted() and Compute() or nil
    -- (dans le suivi, en quêtes libres : pas la quête suivie la plus proche,
    -- la liste la montre ; maquette « Suivi »)
    if state and hosted and state.kind == "watched" then state = nil end
    if not state then
        band:Hide()
    else
        if not hosted and not band:GetPoint(1) then CO.Host(nil) end
        Paint()
        band:Show()
    end
    local h = CO.Height()
    if h ~= lastH then
        lastH = h
        if not quiet then ns.Fire("COMPASS_LAYOUT") end
    end
end

-- Le suivi la loge sous son titre (host, x, y, width), et lit aussitôt sa
-- hauteur (CO.Height) ; sans hôte, elle se pose seule en haut de l'écran
-- (ses textes à la police de là où elle est : UI.Font d'après son hôte ;
-- 2.7.1. Le suivi ne grossit plus d'un bloc : la taille réglée, logée ou seule)
local function Refont()
    for _, t in ipairs(band.fonts) do t[1]:SetFontObject(UI.Font(t[2], band)) end
    band.acts:Layout()
end

-- Seule : à sa place gardée (compassPos = { x, y } : son haut, depuis le
-- milieu et le haut de l'écran), sinon en haut au centre
local function Place()
    local pos = Opt().compassPos
    band:ClearAllPoints()
    if type(pos) == "table" and tonumber(pos[1]) and tonumber(pos[2]) then
        band:SetPoint("TOP", UIParent, "TOP", pos[1], pos[2])
    else
        band:SetPoint(DEFAULT_POS[1], UIParent, DEFAULT_POS[1], DEFAULT_POS[2], DEFAULT_POS[3])
    end
end

-- (après un glisser : sa place gardée, et l'ancre refaite depuis elle)
function CO.SavePosition()
    if not (band and ns.db) then return end
    local cx = band:GetCenter()
    local top, w, h = band:GetTop(), UIParent:GetWidth(), UIParent:GetTop()
    if not (cx and top and w and h) then return end
    local k = band:GetEffectiveScale() / UIParent:GetEffectiveScale()
    Opt().compassPos = { math.floor(cx * k - w / 2 + 0.5), math.floor(top * k - h + 0.5) }
    -- (le jeu ne la garde pas dans sa propre liste des cadres déplacés : c'est nous)
    if band.SetUserPlaced then pcall(band.SetUserPlaced, band, false) end
    Place()
end

-- Rendue en haut au centre (Réglages › La Boussole, /mmir boussole)
function CO.ResetPosition()
    if ns.db then Opt().compassPos = nil end
    if band and not hosted then Place() end
end

function CO.Host(host, x, y, width)
    Build()
    local was = hosted
    hosted = host ~= nil
    if host then
        if band.moving then
            band.moving = nil
            band:StopMovingOrSizing()
        end
        band:ClearAllPoints()
        if band:GetParent() ~= host then
            band:SetParent(host)
            band:SetFrameLevel(host:GetFrameLevel() + 10)
            Refont()
        end
        -- (dans le suivi, elle laisse passer la souris : le suivi se glisse par
        -- son titre ; et elle le suit, même s'il dépasse de l'écran)
        band:EnableMouse(false)
        band:SetClampedToScreen(false)
        band:SetPoint("TOPLEFT", host, "TOPLEFT", x or 0, -(y or 0))
        band:SetWidth(width or 272)
        Update(true)
    else
        if band:GetParent() ~= UIParent then
            band:SetParent(UIParent)
            band:SetFrameLevel(30)
            Refont()
        end
        band:EnableMouse(true)
        band:SetClampedToScreen(true)
        if not band.moving then Place() end
        band:SetWidth(UI.LineH(262, band))
        if was then Update(true) end
    end
end

function CO.Refresh() Update(false) end

-- (2.6.0) Ce que la Boussole dirait maintenant, pour la carte « Maintenant »
-- du panneau de la carte (UI/NowCard.lua) : la même table que Compute
-- ({ kind, line, sub, dist, target, accent, icon… }), ou nil. Même coupée
-- (le réglage travelArrow ne coupe que la bande)
function CO.Now()
    if not (ns.db and ns.Ready and ns.Ready()) or ns.Conflict() then return nil end
    -- (la bande calcule déjà toutes les demi-secondes : son état, sans refaire
    -- le calcul, qui suit aussi « hors du chemin » ; la bande coupée ou cachée
    -- par la carte plein écran, le calcul)
    if Wanted() then return state end
    local ok, s = pcall(Compute)
    return ok and s or nil
end

-- L'angle de la flèche vers target, par rapport à là où regarde le
-- personnage (comme Turn) ; nil si on ne le sait pas
function CO.Angle(target)
    local here = target and ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    local facing = here and Facing()
    if not (facing and here.cont == target.cont) then return nil end
    local north, west = target.x - here.x, target.y - here.y
    if north * north + west * west < 1 then return nil end
    return math.atan2(west, north) - facing
end

-- (la taille du texte a changé, 2.3.6 : seule, elle prend sa largeur ; logée,
-- le suivi la remet en page)
ns.On("TEXT_SIZE", function()
    if band and not hosted then band:SetWidth(UI.LineH(262, band)) end
    Update(false)
end)


-- La flèche : la direction de la cible, par rapport à là où regarde le
-- personnage (x vers le nord, y vers l'ouest ; l'angle depuis le nord, dans le
-- sens inverse des aiguilles d'une montre, comme GetPlayerFacing)
local function Turn()
    local a = band and band.ring.arrow
    local target = state and state.target
    if not (a and target and a:IsShown()) then return end
    local here = ns.TravelPlanner.PlayerPoint()
    local facing = here and Facing()
    if not (facing and here.cont == target.cont) then
        a:SetAlpha(0.25)
        return
    end
    local north, west = target.x - here.x, target.y - here.y
    if north * north + west * west < 1 then return end
    if aimed.target == target and aimed.facing == facing and aimed.cont == here.cont
        and (aimed.x - here.x) ^ 2 + (aimed.y - here.y) ^ 2 < 0.25 and a:GetAlpha() > 0.99 then
        return
    end
    aimed.target, aimed.facing, aimed.cont, aimed.x, aimed.y = target, facing, here.cont, here.x, here.y
    a:SetRotation(math.atan2(west, north) - facing)
    a:SetAlpha(1)
end

local ticker = CreateFrame("Frame")
local turnWait, stateWait = 0, 0
ticker:SetScript("OnUpdate", function(_, elapsed)
    stateWait = stateWait - elapsed
    if stateWait <= 0 then
        stateWait = STATE_EVERY
        CO.Refresh()
    end
    if not (band and band:IsShown()) then return end
    turnWait = turnWait - elapsed
    if turnWait > 0 then return end
    turnWait = EVERY
    if state and (state.kind == "route" or state.kind == "off") and ns.Travel and ns.Travel.Target() then
        state.target = ns.Travel.Target()
    end
    Turn()
end)

-- (quelques secondes : une étape faite, un nouvel objectif)
local function Flash(s, secs)
    s.untilT = GetTime() + secs
    flash = s
    CO.Refresh()
end

local function Done(label)
    local nxt = ns.Path and ns.Path.Steps()[1]
    Flash({ kind = "done", line = L.COMPASS_DONE_X:format(label or ""),
        sub = nxt and nxt.label and L.COMPASS_THEN:format(nxt.label) or "", icon = ICONS.done,
        accent = GOOD, edge = GOOD, dots = PathDots() }, 2)
end

ns.On("TRAVEL_ARRIVED", function(goal)
    if goal and not goal.corpse and goal.path ~= "goal" then Done(ns.Travel.GoalName(goal)) end
end)
-- (une étape de l'objectif faite : son étape en cours a changé)
ns.On("GOAL_STEPS", function()
    local step = GoalStep()
    local id = step and step.index
    if lastCurrent and id and id > lastCurrent.index then
        Done(lastCurrent.label)
        -- (le son et la vibration d'une arrivée : l'étape s'est faite sans trajet)
        -- (3.5.1 : pas si cette arrivée a déjà été signalée)
        local told = ns.Path and ns.Path.Told and ns.Path.Told(lastCurrent)
        if not told and ns.Travel and ns.Travel.Feedback then ns.Travel.Feedback("arrive") end
    end
    lastCurrent = step and { index = step.index, label = step.label, kind = step.kind, point = step.point } or nil
end)
ns.On("GOAL", function(key)
    if not ns.Goals then return end
    lastCurrent = nil
    local step = GoalStep()
    local c = GoalColor(key)
    Flash({ kind = "goal", line = ns.Goals.Name(key),
        sub = step and L.COMPASS_FIRST:format(step.label or "") or "", icon = ICONS.goal,
        accent = c, edge = c, target = step and step.point, dots = PathDots() }, 3)
end)
for _, e in ipairs({ "TRAVEL", "PATH", "OPTIONS", "MAP_SHOW", "MAP_HIDE", "MAP_SIZE" }) do
    ns.On(e, function() stateWait = 0 end)
end
ns.On("SHARE_INVITE", function() stateWait = 0 end)
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    -- (le combat commence : les boutons rendus au jeu, juste avant le verrouillage)
    if event == "PLAYER_REGEN_DISABLED" then SetKeys(false) end
    stateWait = 0
end)

-- (/mmir sonde processeur : son temps, pendant une mesure seulement ; Core.lua)
ns.MeterScript(ticker, "OnUpdate", "UI/Compass")
