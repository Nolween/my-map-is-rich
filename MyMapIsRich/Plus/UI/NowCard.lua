-- La carte « Maintenant » (2.6.0, maquette « Carte-Objectifs ») : en haut du
-- panneau de droite de la carte, sous l'en-tête de l'objectif
-- (UI/QuestPanel.lua, qui la loge et lit sa hauteur). De haut en bas :
--   le bandeau « Ton chemin a été vidé · Annuler », 10 s après un nouvel
--   objectif ou « Vider » (Path/Path.lua ; pas en combat), et sa barre qui se vide ;
--   la ligne de ton chemin, « Étapes sur ton chemin : 12 · Vider » (2.7.2 :
--   Vider demande d'abord, puis tout part, tes étapes et celles de l'objectif,
--   Path.AskClear) ; vidé, « Ton chemin est vide · Reprendre le chemin » ;
--   la carte : MAINTENANT, à la couleur de l'objectif ; le rond et sa flèche vers
--   l'étape, la ligne, la sous-ligne, la distance (ce que dit la Boussole,
--   UI/Compass.lua : CO.Now) ; pourquoi (le Guide, StepInfo) ; « La fiche » et
--   « Passer l'étape » (ou « Retirer » pour une étape à toi). Un clic sur la
--   carte amène la carte du monde sur l'étape.
-- La carte paraît dans les vues d'un objectif et dans tes quêtes, pas dans
-- « Ton chemin » (sa case dit déjà l'étape choisie) ni dans la fiche d'une
-- quête. Ses boutons se prennent à la souris : à la manette, les lignes du
-- panneau ont déjà les leurs, et Vider / Annuler / Reprendre sont dans la
-- fenêtre Tes objectifs (LT, UI/GoalPicker.lua).
-- Sa hauteur changée, elle prévient par NOWCARD_LAYOUT.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI

local NC = {}
ns.NowCard = NC

local RING, ARROW = 34, 20
local GAP = 6                    -- px : entre ses parties
local EVERY = 0.05               -- s : la flèche
local STATE_EVERY = 0.5          -- s : ce qu'elle montre
local GOLD = { 1, 0.82, 0 }
-- (les vues du panneau où paraît la carte ; le bandeau et Vider : partout sauf la fiche)
local CARD_VIEWS = { list = true, guide = true, dungeon = true, gear = true, craft = true, raid = true }

local f                          -- le cadre
local host, inset, top           -- le panneau qui la loge, et sa place
local view                       -- la vue du panneau
local state                      -- ce que dit la Boussole
local lastH = 0

local function P() return ns.Path end
local function T() return ns.Travel end

---------------------------------------------------------------------------
-- L'étape en cours
---------------------------------------------------------------------------
local function First()
    local Pa = P()
    return Pa and Pa.Steps()[1]
end

local function Hand(s) return s ~= nil and (s.source == "hand" or s.source == "travel") end

-- Ce que l'objectif dit de son étape (le Guide : pourquoi, ses quêtes)
local function Info(s)
    if not s or Hand(s) or not s.index or not ns.Goals then return nil end
    local info = ns.Goals.Call("StepInfo", s.index)
    return type(info) == "table" and info or nil
end

-- La quête de l'étape, si elle est dans le journal (sa fiche)
local function QuestOf(s, info)
    local Log = ns.Quests and ns.Quests.Log
    if not (s and Log) then return nil end
    local log = Log.Quests()
    local id = s.point and s.point.questID
    if id and log[id] then return id end
    for _, qid in ipairs(info and info.quests or s.quests or {}) do
        if log[qid] then return qid end
    end
end

-- « Passer l'étape » (celle de l'objectif) ou « Retirer » (une des tiennes)
local function SkipLabel(s)
    if not s then return nil end
    if Hand(s) then return L.PATH_REMOVE end
    if s.current then return L.PATH_SKIP end
end

local function Skip()
    local s = First()
    if not s then return end
    if Hand(s) then
        local t = T()
        if not t then return end
        local i = s.index or 0
        if i == 0 then t.Cancel(true) else t.Unqueue(i) end
    elseif s.current and ns.Goals then
        ns.Goals.Call("Skip")
    end
end

local function Sheet()
    local id = QuestOf(First(), Info(First()))
    if id and ns.QuestPanel then ns.QuestPanel.OpenID(id) end
end

-- La cible de la flèche : celle du trajet en cours s'il y en a un
local function Target()
    local s = state
    if not s then return nil end
    if (s.kind == "route" or s.kind == "off") and ns.Travel and ns.Travel.Target() then
        return ns.Travel.Target()
    end
    return s.target
end

-- (un clic sur la carte : la carte du monde glisse sur l'étape)
local function ShowTarget()
    local p = Target()
    local Pl = ns.TravelPlanner
    local mv = ns.Map and ns.Map.View
    if not (p and Pl and Pl.UV and mv and mv.Glide) then return end
    local u, v = Pl.UV(p)
    if not u then return end
    if ns.MapNav then ns.MapNav.SetFollow(false) end
    local _, _, zoom = mv.Now()
    mv.Glide(u, v, zoom)
end

---------------------------------------------------------------------------
-- Le cadre
---------------------------------------------------------------------------
local function Fit(b, text)
    b:SetText(text or "")
    local fs = b:GetFontString()
    return fs and math.ceil(fs:GetStringWidth()) + 20 or 80
end

local function Build()
    if f then return end
    f = CreateFrame("Frame", nil, UIParent)
    f:SetHeight(1)
    f:Hide()
    -- (le bandeau : ton chemin vient d'être vidé)
    local u = CreateFrame("Frame", nil, f)
    u.bg = u:CreateTexture(nil, "BACKGROUND")
    u.bg:SetAllPoints()
    UI.Solid(u.bg, 0, 0, 0, 0.45)
    UI.Border(u, 1, 0.82, 0, 0.45)
    u.button = UI.Button(u, L.PATH_UNDO, 70, 22, "grey")
    u.button:SetPoint("TOPRIGHT", -6, -6)
    u.button:SetWidth(math.max(64, Fit(u.button, L.PATH_UNDO)))
    u.button:SetScript("OnClick", function() if P() then P().Undo() end end)
    u.button.noGamepad = true
    u.text = UI.Text(u, "GameFontHighlightSmall")
    u.text:SetPoint("TOPLEFT", 8, -9)
    u.text:SetPoint("RIGHT", u.button, "LEFT", -6, 0)
    u.text:SetJustifyH("LEFT")
    u.drain = u:CreateTexture(nil, "ARTWORK")
    u.drain:SetHeight(2)
    u.drain:SetPoint("BOTTOMLEFT", 1, 1)
    u.drain:SetColorTexture(1, 0.82, 0, 1)
    u:SetScript("OnUpdate", function(self)
        local c = P() and P().Cleared()
        if not c then return end
        self.drain:SetWidth(math.max(1, ((self:GetWidth() or 100) - 2) * c.left / c.secs))
    end)
    u:Hide()
    f.undo = u
    -- (ton chemin : son nombre d'étapes et Vider, ou vide et « Reprendre le chemin »)
    local m = CreateFrame("Frame", nil, f)
    m.button = UI.Button(m, L.PATH_CLEAR_SHORT, 60, 20, "grey")
    m.button:SetPoint("RIGHT", 0, 0)
    m.button:SetWidth(math.max(56, Fit(m.button, L.PATH_CLEAR_SHORT)))
    m.button:SetScript("OnClick", function() if P() then P().AskClear() end end)
    m.button.noGamepad = true
    UI.Tip(m.button, L.PATH_CLEAR_ALL, L.PATH_CLEAR_TIP)
    m.resume = UI.Button(m, L.LEVEL_GO_RESUME, 120, 20, "grey")
    m.resume:SetWidth(math.max(80, Fit(m.resume, L.LEVEL_GO_RESUME)))
    m.resume:SetScript("OnClick", function() if P() then P().Resume() end end)
    m.resume.noGamepad = true
    UI.Tip(m.resume, L.LEVEL_GO_RESUME, L.PATH_RESUME_TIP)
    m.text = UI.DimText(m, "")
    m.text:SetPoint("LEFT", 2, 0)
    m.text:SetJustifyH("LEFT")
    m.text:SetWordWrap(false)
    m:Hide()
    f.mine = m
    -- (la carte)
    local c = CreateFrame("Button", nil, f)
    c:RegisterForClicks("LeftButtonUp")
    c.noGamepad = true
    c.bg = c:CreateTexture(nil, "BACKGROUND")
    c.bg:SetAllPoints()
    UI.Solid(c.bg, 0, 0, 0, 0.45)
    c.edge = UI.Border(c, 1, 0.82, 0, 1)
    local shine = c:CreateTexture(nil, "BORDER")
    shine:SetPoint("TOPLEFT", 1, -1)
    shine:SetPoint("TOPRIGHT", -1, -1)
    shine:SetHeight(1)
    shine:SetColorTexture(1, 0.82, 0, 0.2)
    local hl = c:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.05)
    c:SetScript("OnClick", ShowTarget)
    c:SetScript("OnEnter", function(self)
        if not Target() then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(L.NOW_SHOW_TIP, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    c.label = UI.Text(c, "GameFontNormalSmall")
    c.label:SetPoint("TOPLEFT", 10, -8)
    -- (le rond : un disque à la couleur de l'objectif, la flèche ou un signe)
    local r = CreateFrame("Frame", nil, c)
    r:SetSize(RING, RING)
    r.edge = UI.Disc(r, RING, "BACKGROUND", 0)
    r.edge:SetColorTexture(1, 1, 1, 1)
    r.fill = UI.Disc(r, RING - 2, "BACKGROUND", 1)
    UI.Fill(r.fill, "well", 1)
    r.arrow = r:CreateTexture(nil, "ARTWORK")
    r.arrow:SetSize(ARROW, ARROW)
    r.arrow:SetPoint("CENTER")
    r.arrow:SetTexture("Interface\\AddOns\\MyMapIsRich\\Media\\Arrow")
    r.icon = r:CreateTexture(nil, "ARTWORK", nil, 1)
    r.icon:SetSize(18, 18)
    r.icon:SetPoint("CENTER")
    r.icon:Hide()
    c.ring = r
    c.dist = UI.Text(c, "GameFontNormal")
    c.line = UI.Text(c, "GameFontHighlight")
    c.line:SetJustifyH("LEFT")
    c.line:SetWordWrap(false)
    c.sub = UI.DimText(c, nil, "GameFontHighlightSmall")
    c.sub:SetJustifyH("LEFT")
    c.sub:SetWordWrap(false)
    c.why = UI.Text(c, "GameFontHighlightSmall")
    c.why:SetJustifyH("LEFT")
    c.why:SetWordWrap(true)
    c.sheet = UI.Button(c, L.PATH_SHEET, 100, 24, "grey")
    c.sheet:SetScript("OnClick", Sheet)
    c.sheet.noGamepad = true
    c.skip = UI.Button(c, "", 100, 24, "grey")
    c.skip:SetScript("OnClick", Skip)
    c.skip.noGamepad = true
    c:Hide()
    f.card = c
end

-- La flèche, vers l'étape, par rapport à là où regarde le personnage
local function Turn()
    local a = f and f.card.ring.arrow
    local target = Target()
    if not (a and target and a:IsShown() and ns.Compass and ns.Compass.Angle) then return end
    local angle = ns.Compass.Angle(target)
    if angle then
        a:SetRotation(angle)
        a:SetAlpha(1)
    else
        a:SetAlpha(0.25)
    end
end

-- La carte remplie et posée à y ; rend sa hauteur
local function FillCard(y, w)
    local c = f.card
    local s = state
    local a = s.accent or GOLD
    c.edge:SetColor(a[1], a[2], a[3], 1)
    c.label:SetText(UI.Upper(L.NOW_LABEL))
    c.label:SetTextColor(a[1], a[2], a[3])
    local r = c.ring
    r.edge:SetVertexColor(a[1], a[2], a[3], 1)
    r.arrow:SetShown(s.target ~= nil and not s.icon)
    r.arrow:SetVertexColor(a[1], a[2], a[3], 1)
    r.icon:SetShown(s.icon ~= nil)
    if s.icon then r.icon:SetTexture(s.icon) end
    c.line:SetText(s.line or "")
    if s.kind == "group" then c.line:SetTextColor(a[1], a[2], a[3]) else c.line:SetTextColor(1, 1, 1) end
    c.sub:SetText(s.sub or "")
    c.dist:SetText(s.dist or "")
    c.dist:SetTextColor(a[1], a[2], a[3])
    -- (en place : le nom, puis le rond et ses lignes, la distance à droite)
    local cy = 8 + math.ceil(c.label:GetStringHeight()) + 6
    local lineH = math.ceil(c.line:GetStringHeight()) + 3 + math.ceil(c.sub:GetStringHeight())
    local rowH = math.max(RING, lineH)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", c, "TOPLEFT", 10, -(cy + (rowH - RING) / 2))
    c.dist:ClearAllPoints()
    c.dist:SetPoint("RIGHT", c, "TOPRIGHT", -10, -(cy + rowH / 2))
    c.line:ClearAllPoints()
    c.line:SetPoint("TOPLEFT", c, "TOPLEFT", 10 + RING + 10, -(cy + (rowH - lineH) / 2))
    c.line:SetPoint("RIGHT", c.dist, "LEFT", -6, 0)
    c.sub:ClearAllPoints()
    c.sub:SetPoint("TOPLEFT", c.line, "BOTTOMLEFT", 0, -3)
    c.sub:SetPoint("RIGHT", c.dist, "LEFT", -6, 0)
    cy = cy + rowH + 6
    -- (pourquoi : ce que dit le Guide de son étape)
    local group = s.kind == "group"
    local step = not group and First() or nil
    local info = Info(step)
    local why = info and info.why
    if why and why ~= "" then
        c.why:ClearAllPoints()
        c.why:SetPoint("TOPLEFT", c, "TOPLEFT", 10, -cy)
        c.why:SetWidth(w - 20)
        c.why:SetText(why)
        c.why:Show()
        cy = cy + math.ceil(c.why:GetStringHeight()) + 6
    else
        c.why:Hide()
    end
    -- (La fiche, Passer l'étape ; une destination du groupe a ses boutons dans
    -- la Boussole et sa fenêtre)
    local skip = step and SkipLabel(step)
    local qid = step and QuestOf(step, info)
    if skip or qid then
        local bh = UI.LineH(24)
        local half = math.floor((w - 20 - 6) / 2)
        c.sheet:SetHeight(bh)
        c.sheet:SetWidth(skip and half or (w - 20))
        c.sheet:ClearAllPoints()
        c.sheet:SetPoint("TOPLEFT", c, "TOPLEFT", 10, -cy)
        c.sheet:SetEnabled(qid ~= nil)
        c.sheet:Show()
        c.skip:SetShown(skip ~= nil)
        if skip then
            c.skip:SetText(skip)
            c.skip:SetHeight(bh)
            c.skip:SetWidth(half)
            c.skip:ClearAllPoints()
            c.skip:SetPoint("LEFT", c.sheet, "RIGHT", 6, 0)
        end
        cy = cy + bh + 2
    else
        c.sheet:Hide()
        c.skip:Hide()
    end
    local h = cy + 8
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
    c:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -y)
    c:SetHeight(h)
    c:Show()
    return h
end

-- Tout rempli ; rend la hauteur (0 : rien à montrer)
local function Fill()
    local w = (host:GetWidth() or 0) - 2 * inset
    if w < 100 then w = 300 end
    local y, bottom = 0, 0
    local Pa = P()
    -- (le bandeau : 10 s pour annuler ; pas en combat)
    local cleared = not InCombatLockdown() and Pa and Pa.Cleared and Pa.Cleared()
    local u = f.undo
    if cleared and cleared.n > 0 then
        u.text:SetText(cleared.from and L.PATH_CLEARED_GOAL:format(cleared.n) or L.PATH_CLEARED:format(cleared.n))
        u.button:SetHeight(UI.LineH(22))
        local uh = math.max(UI.LineH(34), math.ceil(u.text:GetStringHeight()) + 18)
        u:ClearAllPoints()
        u:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
        u:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -y)
        u:SetHeight(uh)
        u:Show()
        bottom = y + uh
        y = bottom + GAP
    else
        u:Hide()
    end
    -- (ton chemin : ses étapes et Vider ; vidé, « Reprendre le chemin »)
    local mine, goalN = 0, 0
    if Pa and Pa.ClearCounts then mine, goalN = Pa.ClearCounts() end
    local emptied = Pa and Pa.Emptied and Pa.Emptied() or false
    local m = f.mine
    if mine + goalN > 0 or emptied then
        m.text:SetText(emptied and L.PATH_EMPTY_LINE or L.PATH_STEPS_N:format(mine + goalN))
        local mh = UI.LineH(20)
        m.button:SetHeight(mh)
        m.resume:SetHeight(mh)
        m.button:SetShown(mine + goalN > 0)
        m.resume:SetShown(emptied)
        m.resume:ClearAllPoints()
        if m.button:IsShown() then
            m.resume:SetPoint("RIGHT", m.button, "LEFT", -6, 0)
        else
            m.resume:SetPoint("RIGHT", 0, 0)
        end
        m.text:SetPoint("RIGHT", emptied and m.resume or m.button, "LEFT", -6, 0)
        m:ClearAllPoints()
        m:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
        m:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -y)
        m:SetHeight(mh)
        m:Show()
        bottom = y + mh
        y = bottom + GAP
    else
        m:Hide()
    end
    -- (la carte : ce que dit la Boussole ; tes quêtes suivies, la liste les montre)
    state = CARD_VIEWS[view] and ns.Compass and ns.Compass.Now and ns.Compass.Now() or nil
    if state and state.kind == "watched" then state = nil end
    if state then
        bottom = y + FillCard(y, w)
    else
        f.card:Hide()
    end
    return bottom
end

local function Wanted()
    return f ~= nil and host ~= nil and view ~= nil and view ~= "quest" and host:IsShown()
end

-- Refait, et prévient si sa hauteur a changé
function NC.Refresh()
    if not f then return end
    local h = Wanted() and Fill() or 0
    f:SetHeight(math.max(1, h))
    f:SetShown(h > 0)
    if h ~= lastH then
        lastH = h
        ns.Fire("NOWCARD_LAYOUT")
    end
end

-- Le panneau la loge : parent, à x des bords, à y du haut
function NC.Place(parent, x, y)
    Build()
    host, inset, top = parent, x or 8, y or 0
    if f:GetParent() ~= parent then
        f:SetParent(parent)
        f:SetFrameLevel(parent:GetFrameLevel() + 5)
    end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -top)
    f:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -inset, -top)
end

-- La vue du panneau a changé
function NC.SetView(v)
    view = v
    NC.Refresh()
end

-- La hauteur qu'elle prend (0 : rien)
function NC.Height()
    return (f and f:IsShown()) and lastH or 0
end

-- (refaite quand le chemin, le trajet ou l'objectif changent ; et toutes les
-- demi-secondes, panneau ouvert : la distance)
for _, e in ipairs({ "PATH", "TRAVEL", "GOAL", "GOAL_STEPS", "PATH_CLEARED", "THEME" }) do
    ns.On(e, function() NC.Refresh() end)
end

local ticker = CreateFrame("Frame")
local turnWait, stateWait = 0, 0
ticker:SetScript("OnUpdate", function(_, elapsed)
    if not (f and host and host:IsVisible()) then return end
    stateWait = stateWait - elapsed
    if stateWait <= 0 then
        stateWait = STATE_EVERY
        NC.Refresh()
    end
    if not (f:IsShown() and f.card:IsShown()) then return end
    turnWait = turnWait - elapsed
    if turnWait > 0 then return end
    turnWait = EVERY
    Turn()
end)
ns.MeterScript(ticker, "OnUpdate", "UI/NowCard")
