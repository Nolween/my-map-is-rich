-- L'écran Complétion des quêtes (demandé par un joueur, #6), une page de la
-- fenêtre de l'addon (Objectifs › Complétion des quêtes), fait comme l'écran
-- Donjon (MyMapIsRich_Dungeons/DungeonScreen.lua) : à gauche, quelle zone, toutes
-- celles qui ont des quêtes pour toi, faites aussi, par niveau puis par nom,
-- chacune avec « 12 sur 40 faites » ou « Tout est fait » ; à droite, ses quêtes :
-- à rendre, au journal, à prendre maintenant, pas encore (pourquoi), faites ; à
-- côté, les étapes de celle qui est choisie (une quête pas encore pour toi :
-- d'abord les quêtes d'avant de sa chaîne). En bas, la barre d'action commune
-- (UI/ObjectiveScreens.lua) : Compléter <zone> en fait ton objectif, et son
-- circuit part (Complete.lua).
-- À la manette : la croix, la ligne choisie la suit (la zone, la quête) ; A sur
-- une zone, la compléter (suivie : y aller) ; Y, la compléter, puis y aller ; X,
-- voir sur la carte ; LB / RB, l'objectif d'à côté ; B, fermer.
local _, mod = ...
local ns = MyMapIsRich and MyMapIsRich.Plus
if not (ns and ns.ObjectiveScreens) then return end
local L = ns.L
local UI = ns.UI
local P = ns.Pad
local F = ns.Focus
local OS = ns.ObjectiveScreens

local CS = {}
mod.CompleteScreen = CS

local Db, Log = ns.Quests.Db, ns.Quests.Log
local K = ns.Map.Coords
local W, H = OS.W, OS.COL_H
local LEFT_W, GAP = 300, 12
local LIST_W = 440
local TOP = 44
local ZONE_H = 54
local GOLD, GOOD = { 1, 0.82, 0 }, { 0.25, 1, 0.25 }
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t"   -- (la police du jeu n'a pas « ✓ »)

local win
local current                    -- la zone choisie (son mapID)
local followedAt                 -- la zone suivie à la dernière ouverture
local zones = {}                 -- les zones montrées à gauche
local zRows = {}
local rows, facts = {}, {}       -- la liste de droite, le détail
local sel                        -- la ligne choisie de la liste
local kept                       -- la quête choisie (son id)

local function CP() return mod.Complete end
local function S() return mod.Suggest end
local function Pl() return ns.TravelPlanner end
local function Side() return UnitFactionGroup("player") == "Horde" and 2 or 1 end

local function Join(...)
    local out = {}
    for i = 1, select("#", ...) do
        local s = select(i, ...)
        if s and s ~= "" then out[#out + 1] = s end
    end
    return table.concat(out, ns.SEP)
end

-- (la couleur d'un niveau, d'après le tien : celle du jeu, à peu près)
local function LevelColor(lo)
    local d = (lo or 1) - (UnitLevel("player") or 1)
    if d <= -6 then return 0.62, 0.62, 0.62 end
    if d <= -3 then return 0.25, 0.75, 0.25 end
    if d <= 2 then return 1, 1, 0 end
    if d <= 4 then return 1, 0.5, 0.25 end
    return 1, 0.31, 0.31
end

local function Levels(z)
    if not z.lo then return "" end
    local hi = z.hi or z.lo
    return z.lo == hi and tostring(z.lo) or (z.lo .. "-" .. hi)
end

local function Progress(z)
    if z.done >= z.total then return L.GUIDE_COMPLETE_ALL_DONE, GOOD end
    return L.GUIDE_COMPLETE_PROGRESS:format(z.done, z.total), nil
end

-- (la zone d'un point du monde : son nom)
local function ZoneOfSpot(spot)
    local mapID = spot and K.ZoneAt(spot[1], spot[2])
    return mapID and S().ZoneName(mapID) or nil
end

-- Tu suis déjà la zone montrée : son circuit court, ou il n'y a plus rien à y
-- faire maintenant (la barre propose alors d'y aller, vers la zone d'après)
local function Followed()
    local G = ns.Goals
    if not (G and G.Active() == "complete" and current and CP().Zone() == current) then return false end
    if CP().Mine() then return true end
    local z = CP().Count(current)
    return z == nil or z.now == 0
end

-- Le bouton rouge et l'aide de A / Y : « Suivre : Complétion des quêtes »,
-- comme sur les autres écrans (le joueur, 28 décembre 2026)
local function FollowText() return L.WIN_FOLLOW:format(UI.GoalName("complete")) end

---------------------------------------------------------------------------
-- Une liste de lignes (la même que celles de l'écran Donjon, Lists.lua :
-- ce module peut être décoché) : { head, state } un titre ; { note } ou
-- { title } un texte ; sinon { mark, mc, text, sub, state, sc, dim, pick, e }
---------------------------------------------------------------------------
local HEAD_H, ONE_H, TALL_H = 26, 32, 44
local List = {}
List.__index = List

local function Line(self, i)
    local r = self.lines[i]
    if r then return r end
    local list = self
    r = CreateFrame("Button", nil, self.body)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bg:SetColorTexture(1, 0.82, 0, 0.1)
    r.edge = UI.Border(r, 1, 0.82, 0, 0.8)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    r.hl:SetColorTexture(1, 0.82, 0, 0.06)
    r.line = r:CreateTexture(nil, "BACKGROUND")
    r.line:SetHeight(1)
    r.line:SetPoint("BOTTOMLEFT", 0, 0)
    r.line:SetPoint("BOTTOMRIGHT", 0, 0)
    r.line:SetColorTexture(1, 1, 1, 0.05)
    r.mark = UI.Text(r, "GameFontNormalSmall")
    r.mark:SetPoint("LEFT", 2, 0)
    r.mark:SetWidth(20)
    r.mark:SetJustifyH("CENTER")
    r.state = UI.Text(r, "GameFontHighlightSmall")
    r.state:SetPoint("RIGHT", -6, 0)
    r.state:SetWordWrap(false)
    r.text = UI.Text(r, "GameFontHighlight")
    r.text:SetJustifyH("LEFT")
    r.sub = UI.DimText(r, "")
    r.sub:SetJustifyH("LEFT")
    r.sub:SetWordWrap(false)
    r:SetScript("OnClick", function(b)
        local x = b.at and list.rows[b.at]
        if x and x.pick then list.on.Click(x, b.at) end
    end)
    -- (la croix choisit la ligne ; la souris attend le clic)
    r:SetScript("OnEnter", function(b)
        local x = b.at and list.rows[b.at]
        if x and x.pick and F.PadEnter and F.PadEnter(b) then list.on.Cross(x, b.at) end
    end)
    self.lines[i] = r
    return r
end

function List:Paint(list, chosen, fw)
    self.rows = list
    local head, tall, one = UI.LineH(HEAD_H), UI.LineH(TALL_H), UI.LineH(ONE_H)
    local cur = F.Current and F.Current()
    local y = 0
    for i, r in ipairs(list) do
        local b = Line(self, i)
        b.at = i
        b:EnableMouse(r.pick and true or false)
        b.noGamepad = not r.pick
        -- (3.6.x : une ligne que la manette a quittée sans le savoir ne garde pas son surlignage)
        if b ~= cur then b:UnlockHighlight() end
        local on = r.pick and i == chosen
        b.edge:SetShown(on)
        b.bg:SetShown(on)
        b.line:SetShown(r.text ~= nil)
        b.mark:SetText(r.mark or "")
        local mc = r.mc or GOLD
        b.mark:SetTextColor(mc[1], mc[2], mc[3])
        b.state:SetText(r.state or "")
        if r.sc then b.state:SetTextColor(r.sc[1], r.sc[2], r.sc[3]) else b.state:SetTextColor(UI.RGB("textDim")) end
        b.sub:SetText(r.sub or "")
        b.sub:SetShown(r.sub ~= nil and r.sub ~= "")
        b.text:ClearAllPoints()
        b.text:SetWidth(0)
        b.sub:ClearAllPoints()
        local left = 28
        local h
        if r.head then
            h = head
            b.text:SetFontObject(UI.Font("GameFontNormalSmall", b.text))
            b.text:SetText(UI.Upper(r.head))
            b.text:SetTextColor(1, 0.82, 0)
            b.text:SetWordWrap(false)
            b.text:SetPoint("BOTTOMLEFT", 4, 5)
            b.text:SetPoint("RIGHT", b.state, "LEFT", -8, 0)
        elseif r.note or r.title then
            b.text:SetFontObject(UI.Font(r.title and "GameFontNormalLarge" or "GameFontHighlightSmall", b.text))
            b.text:SetText(r.title or r.note)
            if r.title then b.text:SetTextColor(1, 0.82, 0) else b.text:SetTextColor(UI.RGB("textDim")) end
            b.text:SetWordWrap(true)
            b.text:SetWidth(fw - 12)
            b.text:SetPoint("TOPLEFT", 4, -3)
            h = math.ceil(b.text:GetStringHeight()) + 8
        else
            local two = b.sub:IsShown()
            h = two and tall or one
            b.text:SetFontObject(UI.Font("GameFontHighlight", b.text))
            b.text:SetText(r.text or "")
            if r.dim then b.text:SetTextColor(UI.RGB("textDim")) else b.text:SetTextColor(1, 1, 1) end
            b.text:SetWordWrap(false)
            if two then
                b.text:SetPoint("BOTTOMLEFT", b, "LEFT", left, 1)
                b.sub:SetPoint("TOPLEFT", b, "LEFT", left, -2)
                b.sub:SetPoint("RIGHT", b.state, "LEFT", -8, 0)
            else
                b.text:SetPoint("LEFT", left, 0)
            end
            b.text:SetPoint("RIGHT", b.state, "LEFT", -8, 0)
        end
        b:SetHeight(h)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", self.body, "TOPLEFT", 0, -y)
        b:SetPoint("RIGHT", self.body, "RIGHT", 0, 0)
        r.y, r.h = y, h
        b:Show()
        y = y + h + (r.text and 1 or 0)
    end
    for i = #list + 1, #self.lines do
        self.lines[i].at = nil
        self.lines[i]:Hide()
    end
    self.body:SetHeight(math.max(1, y))
end

-- Une ligne amenée dans la partie visible
function List:Reveal(r)
    if not (r and r.y) then return end
    local s = self.scroll
    local h, at = s:GetHeight() or 0, s:GetVerticalScroll() or 0
    local max = math.max(0, (self.body:GetHeight() or 0) - h)
    if r.y < at then s:SetVerticalScroll(math.max(0, r.y - 30))
    elseif r.y + r.h > at + h then s:SetVerticalScroll(math.min(max, r.y + r.h - h + 30)) end
end

-- La ligne choisie (son cadre), sinon la première qui se choisit
function List:First(chosen)
    local first
    for _, b in ipairs(self.lines) do
        local r = b.at and self.rows[b.at]
        if r and r.pick and b:IsVisible() then
            if b.at == chosen then return b end
            first = first or b
        end
    end
    return first
end

function List:Has(frame)
    for _, b in ipairs(self.lines) do if b == frame then return true end end
    return false
end

local function NewList(scroll, on)
    return setmetatable({ scroll = scroll, body = scroll.child, lines = {}, rows = {}, on = on }, List)
end

---------------------------------------------------------------------------
-- Quelle zone
---------------------------------------------------------------------------
local function Pick(zone)
    if current == zone then return end
    current = zone
    kept, sel = nil, nil
    CS.Refresh(true)
end

local function ZoneRow(i)
    local b = zRows[i]
    if b then return b end
    b = UI.NavButton(win.left.list.child, ZONE_H - 4)
    b.name = UI.Text(b, "GameFontHighlight")
    b.lvl = UI.Text(b, "GameFontHighlightSmall")
    b.lvl:SetPoint("TOPRIGHT", -10, -10)
    b.name:SetPoint("TOPLEFT", 12, -9)
    b.name:SetPoint("RIGHT", b.lvl, "LEFT", -6, 0)
    b.name:SetJustifyH("LEFT")
    b.name:SetWordWrap(false)
    b.note = UI.DimText(b, "")
    b.note:SetPoint("TOPLEFT", 12, -28)
    b.note:SetPoint("RIGHT", b, "RIGHT", -10, 0)
    b.note:SetJustifyH("LEFT")
    b.note:SetWordWrap(false)
    b:SetScript("OnClick", function(self) if self.zone then Pick(self.zone) end end)
    -- (la croix choisit la zone sous son cadre)
    b:HookScript("OnEnter", function(self) if self.zone and F.PadEnter(self) then Pick(self.zone) end end)
    zRows[i] = b
    return b
end

local function ZoneAt()
    for _, b in ipairs(zRows) do if b:IsShown() and b.zone == current then return b end end
    return zRows[1]
end

local function FillZones()
    local s = win.left
    zones = CP().Zones()
    local followed = ns.Goals and ns.Goals.Active() == "complete" and CP().Zone()
    local cur = F.Current and F.Current()
    local hex = ("|cff%02x%02x%02x"):format(CP().COLOR[1] * 255, CP().COLOR[2] * 255, CP().COLOR[3] * 255)
    for i, z in ipairs(zones) do
        local b = ZoneRow(i)
        b.zone = z.zone
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", s.list.child, "TOPLEFT", 0, -(i - 1) * ZONE_H)
        b:SetWidth(LEFT_W - 36)
        b.name:SetText((followed == z.zone and (hex .. "›|r ") or "") .. z.name)
        b.lvl:SetText(Levels(z))
        b.lvl:SetTextColor(LevelColor(z.lo))
        local text, c = Progress(z)
        b.note:SetText(text)
        if c then b.note:SetTextColor(c[1], c[2], c[3]) else b.note:SetTextColor(UI.RGB("textDim")) end
        b:SetSelected(z.zone == current)
        if b ~= cur then b:UnlockHighlight() end
        b:Show()
    end
    for i = #zones + 1, #zRows do
        zRows[i].zone = nil
        zRows[i]:Hide()
    end
    s.list.child:SetSize(LEFT_W - 36, math.max(1, #zones * ZONE_H))
    s.empty:SetShown(#zones == 0)
end

---------------------------------------------------------------------------
-- Ses quêtes, et les étapes de la quête choisie
---------------------------------------------------------------------------
local WORD = { turnin = "TRACKER_TURNIN_HEAD", log = "DG_Q_LOG", now = "GUIDE_DG_TAG_OFFER", later = "DG_NOT_YET",
    done = "GUIDE_COMPLETE_DONE_HEAD" }

local function Chosen() return sel and rows[sel] and rows[sel].e or nil end

-- (son donneur, et où il est : le plus proche de toi)
local function GiverOf(id)
    local hu, hv = CP().Here()
    local ref, spot = CP().Giver(id, Side(), hu, hv)
    return ref, spot
end

local function TakerOf(id)
    local q = Db.Quest(id)
    local ref = q and q.ends and q.ends[1]
    if not ref then return nil end
    local hu, hv = CP().Here()
    return ref, (CP().Nearest(Db.Places(ref), hu, hv))
end

local function Who(ref, spot)
    if not ref then return nil end
    return Join(Db.Name(ref), ZoneOfSpot(spot))
end

local function QuestRow(e)
    local r = { e = e, pick = true, text = e.title, state = L.QUESTS_LEVEL:format(e.level or 0) }
    r.sc = { LevelColor(e.level) }
    -- (la note, quand il y en a une : à rendre sur l'autre continent, Far de
    -- Complete.lua ; la fiche dit toujours chez qui et où)
    if e.state == "turnin" then
        r.mark, r.sub = "?", e.why or Who(TakerOf(e.id))
    elseif e.state == "log" then
        r.mark, r.sub = ns.DOT, e.why or L.DG_Q_LOG
    elseif e.state == "now" then
        r.mark, r.sub = "!", e.why or Who(GiverOf(e.id))
    elseif e.state == "later" then
        r.mark, r.dim, r.sub = "", true, e.why
    else
        r.mark, r.mc, r.dim, r.sc = CHECK, GOOD, true, nil
    end
    return r
end

local function FillList()
    wipe(rows)
    local q = CP().Quests(current)
    if #q.turnin + #q.log + #q.now == 0 then rows[#rows + 1] = { note = L.GUIDE_COMPLETE_NONE_NOW } end
    for _, g in ipairs({ { "turnin", L.TRACKER_TURNIN_HEAD }, { "log", L.GUIDE_COMPLETE_IN_LOG },
        { "now", L.GUIDE_DG_TAG_OFFER }, { "later", L.DG_NOT_YET }, { "done", L.GUIDE_COMPLETE_DONE_HEAD } }) do
        local list = q[g[1]]
        if #list > 0 then
            rows[#rows + 1] = { head = g[2], state = tostring(#list) }
            for _, e in ipairs(list) do rows[#rows + 1] = QuestRow(e) end
        end
    end
    -- (la quête choisie le reste ; sinon la première)
    sel = nil
    for i, r in ipairs(rows) do if r.pick and r.e.id == kept then sel = i break end end
    if not sel then
        for i, r in ipairs(rows) do if r.pick then sel = i break end end
    end
    kept = sel and rows[sel].e.id or nil
end

local function FillDetail()
    wipe(facts)
    local e = Chosen()
    if not e then return end
    local function Add(x) facts[#facts + 1] = x end
    Add({ title = e.title })
    Add({ note = Join(L.QUESTS_LEVEL:format(e.level or 0), L[WORD[e.state]]) })
    if e.why then Add({ note = e.why }) end
    Add({ head = L.DG_ITS_STEPS })
    local done = e.state == "done"
    local taken = done or e.state == "log" or e.state == "turnin"
    -- (le joueur, 28 décembre 2026) Pas encore pour toi, ou à débloquer :
    -- d'abord les quêtes d'avant de sa chaîne, dans l'ordre, chez qui et où, ou
    -- « Commence par un objet à trouver » ; comme l'écran Donjon (le cœur : D.Road)
    local n = 0
    local road = not taken and ns.DungeonPlan and ns.DungeonPlan.Road(e.id)
    for _, x in ipairs(road and road.status == "lock" and road.quests or {}) do
        n = n + 1
        Add({ mark = tostring(n), text = Db.Title(x.id),
            sub = x.inLog and L.DG_Q_LOG or x.item and L.DG_ITEM_START or Who(GiverOf(x.id)) })
    end
    n = n + 1
    Add({ mark = taken and CHECK or tostring(n), mc = taken and GOOD or nil, text = L.DG_STEP_TAKE,
        sub = Who(GiverOf(e.id)), dim = taken })
    local goals = (e.state == "log" or e.state == "turnin") and Log.Goals(e.id) or {}
    for _, o in ipairs(goals) do
        n = n + 1
        Add({ mark = o.finished and CHECK or tostring(n), mc = o.finished and GOOD or nil, text = o.text, dim = o.finished })
    end
    if #goals == 0 then
        n = n + 1
        local ok = done or e.state == "turnin"
        Add({ mark = ok and CHECK or tostring(n), mc = ok and GOOD or nil, text = L.DG_STEP_DO, dim = ok })
    end
    n = n + 1
    Add({ mark = done and CHECK or tostring(n), mc = done and GOOD or nil, text = L.DG_STEP_BACK,
        sub = Who(TakerOf(e.id)), dim = done })
end

local function FillRight(top)
    local r = win.right
    local z
    for _, x in ipairs(zones) do if x.zone == current then z = x end end
    r:SetShown(z ~= nil)
    if not z then return end
    r.name:SetText(z.name)
    r.lvl:SetText(z.lo and L.DG_LEVELS:format(Levels(z)) or "")
    r.lvl:SetTextColor(LevelColor(z.lo))
    local text, c = Progress(z)
    r.prog:SetText(text)
    if c then r.prog:SetTextColor(c[1], c[2], c[3]) else r.prog:SetTextColor(1, 1, 1) end
    local following = ns.Goals and ns.Goals.Active() == "complete" and CP().Zone() == current
    r.state:SetText(following and L.GUIDE_COMPLETE_NOW or "")
    r.state:SetTextColor(CP().COLOR[1], CP().COLOR[2], CP().COLOR[3])
    FillList()
    win.list:Paint(rows, sel, LIST_W - 4)
    r.scroll.child:SetWidth(LIST_W - 4)
    if top then r.scroll:ToTop() end
    win.list:Reveal(rows[sel])
    FillDetail()
    local wellW = r:GetWidth() - 28 - LIST_W - 22
    r.detail.child:SetWidth(wellW - 40)
    win.detail:Paint(facts, nil, wellW - 40)
    local key = tostring(kept) .. ":" .. tostring(current)
    if r.detailKey ~= key then
        r.detailKey = key
        r.detail:ToTop()
    end
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local function Choose(i)
    local x = rows[i]
    if not (x and x.pick) then return end
    sel, kept = i, x.e.id
end

local function Build()
    if win then return end
    win = CreateFrame("Frame", nil, OS.Host("complete"))
    win:SetAllPoints()
    -- (à gauche : quelle zone)
    local s = UI.Inset(win)
    s:SetPoint("TOPLEFT", 0, 0)
    s:SetSize(LEFT_W, H)
    win.left = s
    s.label = UI.Label(s, L.GUIDE_COMPLETE_PICK)
    s.label:SetPoint("TOPLEFT", 12, -14)
    s.empty = UI.DimText(s, L.GUIDE_COMPLETE_NONE)
    s.empty:SetPoint("TOPLEFT", 14, -40)
    s.empty:SetPoint("RIGHT", s, "RIGHT", -14, 0)
    s.empty:SetJustifyH("LEFT")
    s.foot = UI.DimText(s, L.GUIDE_COMPLETE_ORDER)
    s.foot:SetPoint("BOTTOMLEFT", 12, 10)
    s.foot:SetPoint("RIGHT", s, "RIGHT", -12, 0)
    s.foot:SetJustifyH("LEFT")
    s.list = UI.Scroll(s, nil, ZONE_H)
    s.list:SetPoint("TOPLEFT", 10, -36)
    s.list:SetPoint("BOTTOMRIGHT", -20, 34)
    -- (à droite : la zone, ses quêtes et le détail)
    local r = UI.Inset(win)
    r:SetPoint("TOPLEFT", LEFT_W + GAP, 0)
    r:SetSize(W - LEFT_W - GAP, H)
    win.right = r
    r.name = UI.Text(r, "GameFontNormalLarge")
    r.name:SetPoint("TOPLEFT", 16, -14)
    r.lvl = UI.Text(r, "GameFontHighlight")
    r.lvl:SetPoint("LEFT", r.name, "RIGHT", 12, 0)
    r.prog = UI.Text(r, "GameFontHighlight")
    r.prog:SetPoint("LEFT", r.lvl, "RIGHT", 12, 0)
    r.state = UI.Text(r, "GameFontNormal")
    r.state:SetPoint("TOPRIGHT", -16, -16)
    r.scroll = UI.Scroll(r, nil, 64)
    r.scroll:SetPoint("TOPLEFT", 14, -TOP)
    r.scroll:SetPoint("BOTTOMLEFT", 14, 12)
    r.scroll:SetWidth(LIST_W)
    win.list = NewList(r.scroll, {
        Click = function(_, i)
            Choose(i)
            CS.Refresh()
        end,
        Cross = function(_, i)
            if sel == i then return end
            Choose(i)
            CS.Refresh()
        end,
    })
    r.well = UI.Well(r)
    r.well:SetPoint("TOPLEFT", 14 + LIST_W + 22, -TOP)
    r.well:SetPoint("BOTTOMRIGHT", -14, 12)
    r.detail = UI.Scroll(r.well, nil, 64)
    r.detail:SetPoint("TOPLEFT", 14, -10)
    r.detail:SetPoint("BOTTOMRIGHT", -20, 10)
    win.detail = NewList(r.detail, { Click = function() end, Cross = function() end })
    -- (en bas : la barre d'action ; « Suivre : Complétion des quêtes » fait de
    -- la zone choisie ton objectif)
    OS.Bar(win, {
        goal = "complete",
        Subject = function() return current and S().ZoneName(current) or nil end,
        Followed = Followed,
        Follow = function() CS.Follow() end,
        FollowLabel = function() return current and FollowText() or nil end,
        yLabel = "LEVEL_SHOW",
        onY = function() CS.Show() end,
    })
    if ns.MapOpener and ns.MapOpener.Attach then ns.MapOpener.Attach(win.bar.y) end
    OS.Pad("complete", {
        onY = function() CS.Show() end,
        yHint = "LEVEL_SHOW",
        -- (l'écran s'ouvre sur la zone choisie ; droite mène à ses quêtes)
        first = ZoneAt,
        panes = function()
            return {
                { frame = win.left, at = ZoneAt },
                { frame = win.right, at = function() return win.list:First(sel) end },
            }
        end,
    })
end

function CS.Refresh(top)
    if not (win and win:IsVisible() and CP()) then return end
    if not (current and CP().Count(current)) then
        local first = CP().Zones()[1]
        current = first and first.zone or nil
    end
    FillZones()
    FillRight(top)
    if win.bar then win.bar:Refresh() end
    P.Dirty()
end

---------------------------------------------------------------------------
-- Les gestes
---------------------------------------------------------------------------
-- Compléter la zone choisie : elle devient ton objectif, son circuit part
function CS.Follow()
    if not current then return end
    CP().Start(current)
    CS.Refresh()
end

-- A ou Y : la compléter ; suivie, y aller
function CS.Go()
    if not current then return end
    if Followed() then
        OS.Go()
        return
    end
    CS.Follow()
    local G = ns.Goals
    if UI.Flash and G and G.Active() == "complete" then UI.Flash(L.WIN_FOLLOWED:format(UI.GoalName("complete"))) end
end

-- X : la quête choisie sur la carte (son donneur, ce qu'elle demande, qui la
-- rend), sinon la zone
function CS.Show()
    if not current then return end
    local what = { zone = current }
    local e = Chosen()
    local spot
    if e and e.state == "turnin" then
        local _, sp = TakerOf(e.id)
        spot = sp
    elseif e and e.state == "log" then
        local w = ns.Quests.Where and ns.Quests.Where.Of(e.id)
        if w and w.u then spot = { w.u, w.v } end
    elseif e then
        local _, sp = GiverOf(e.id)
        spot = sp
    end
    if spot then what = { spot = { spot[1], spot[2] } } end
    CS.Close()
    if not (ns.MapOpener and ns.MapOpener.After) then return end
    ns.MapOpener.After(function()
        if mod.Panel and mod.Panel.ShowThere then mod.Panel.ShowThere(what) end
    end)
end

-- zone : celle-là ; sinon la zone suivie (faite : celle d'après), sinon celle
-- que tu avais choisie, sinon la tienne
function CS.Open(zone)
    if not (ns.db and CP()) then return end
    Build()
    local followed = ns.Goals and ns.Goals.Active() == "complete" and CP().Zone() or nil
    if type(zone) == "number" and CP().Count(zone) then
        current = zone
    elseif followed and (followed ~= followedAt or not current) then
        current = followed
    elseif not (current and CP().Count(current)) then
        local here = mod.Plan and mod.Plan.HereZone()
        current = (here and CP().Count(here)) and here or nil
    end
    -- (la zone suivie est faite : la suivante qui a des quêtes à faire)
    if followed and current == followed and not CP().Mine() then
        local z = CP().Count(followed)
        local n = (not z or z.now == 0) and CP().Next(followed)
        if n then current = n.zone end
    end
    followedAt = followed
    kept, sel = nil, nil
    OS.Show("complete")
    CS.Refresh(true)
    -- (la zone choisie, en vue dans la liste)
    for i, z in ipairs(zones) do
        if z.zone == current then
            local list = win.left.list
            list:SetVerticalScroll(math.max(0, math.min((i - 1) * ZONE_H, #zones * ZONE_H - (list:GetHeight() or 0))))
        end
    end
end

function CS.Close() OS.Close("complete") end
function CS.Shown() return win ~= nil and win:IsVisible() end
function CS.Toggle() if CS.Shown() then CS.Close() else CS.Open() end end

-- (après Niveau, comme dans Tes objectifs : Goals.ORDER)
OS.Register({ key = "complete", label = "GOAL_COMPLETE", order = 1.1, Open = CS.Open, Close = CS.Close, Shown = CS.Shown })

-- La manette sur une zone de la liste de gauche ?
local function OnZone()
    local cur = F.Current and F.Current()
    if not (cur and win) then return nil end
    for _, b in ipairs(zRows) do if b == cur and b:IsShown() and b.zone then return b end end
end

P.DefineContext("completescreen", 58, function() return OS.Active("complete") end, "window")
P.SetAction("completescreen", "PAD1", function()
    local b = OnZone()
    if not b then
        F.Activate("LeftButton")
        return
    end
    if current ~= b.zone then Pick(b.zone) end
    CS.Go()
end, function()
    local b = OnZone()
    if b then return (b.zone == current and Followed()) and "SHARE_GO" or FollowText() end
    return "HINT_SELECT"
end)
OS.PadKeys("completescreen", "complete", function() return win end)
-- (Y : y aller ; une zone que tu ne suis pas : la compléter)
P.SetAction("completescreen", "PAD4", function()
    if OS.CanGo(win) then OS.Go() else CS.Go() end
end, function()
    if OS.CanGo(win) then return OS.Held() and "LEVEL_GO_RESUME" or "SHARE_GO" end
    return current and FollowText() or nil
end)
P.SetAction("completescreen", "PAD2", function() CS.Close() end, "HINT_CLOSE")
F.WINDOW_CONTEXTS.completescreen = true

for _, e in ipairs({ "QUESTS_CHANGED", "GOAL", "GOAL_STEPS", "GUIDE_CIRCUIT", "OPTIONS" }) do
    ns.On(e, function() if CS.Shown() then CS.Refresh() end end)
end
