-- Ce que montrent les deux écrans du Donjon (3.6.0) : la page de la fenêtre
-- (DungeonScreen.lua) et le panneau de la carte (DungeonPanel.lua) ont les mêmes
-- lignes, dans le même ordre, avec les mêmes mots. Elles se font ici.
--   DL.Quests(d)       ses quêtes, rangées : { before, entrance, inside, later,
--                      skipped }, des listes de lignes (Row, plus bas)
--   DL.Steps(d, p)     les étapes d'une quête : { title, why, rows }
--   DL.Bosses(d)       ses boss dans l'ordre du chemin : { { boss, name, index, kill,
--                      floor, floorName, floors, n (ses objets), up } }, combien de tués
--   DL.Loot(d, boss)   son butin : ce qui vaut mieux que le tien, puis le reste
--   DL.Facts(d)        ce qu'il faut savoir avant d'entrer (le niveau, le groupe)
--   DL.Short(d)        « 5 quêtes · 3 objets mieux »
-- Une ligne : { mark, mc (sa couleur), text, sub, state, sc, dim, p (sa ligne de
-- DG.Ready) }.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local F = ns.Focus

local DL = {}
ns.DungeonLists = DL

local LO = ns.DungeonLoot
local GOOD, GOLD, HOT = { 0.25, 1, 0.25 }, { 1, 0.82, 0 }, { 1, 0.69, 0.44 }
local VIOLET = { 0.75, 0.54, 1 }
DL.GOOD, DL.GOLD, DL.HOT, DL.VIOLET = GOOD, GOLD, HOT, VIOLET
local CHECK = LO.CHECK

local function DG() return ns.DungeonGoal end
local function D() return ns.DungeonPlan end
local function Db() return ns.Quests.Db end

-- Des mots séparés par « · », les vides sautés
local function Join(...)
    local out = {}
    for i = 1, select("#", ...) do
        local s = select(i, ...)
        if s and s ~= "" then out[#out + 1] = s end
    end
    return table.concat(out, ns.SEP)
end
DL.Join = Join

function DL.Plural(n, one, many) return n == 1 and L[one] or L[many]:format(n) end

function DL.LevelColor(lo)
    local d = (lo or 1) - (UnitLevel("player") or 1)
    if d <= -3 then return 0.25, 0.75, 0.25 end
    if d <= 2 then return 1, 1, 0 end
    if d <= 4 then return 1, 0.5, 0.25 end
    return 1, 0.31, 0.31
end

function DL.Levels(d)
    local lo, hi = d.lo or 0, d.hi or d.lo or 0
    return lo == hi and tostring(lo) or (lo .. "-" .. hi)
end

function DL.Time(secs) return secs and ns.RouteHud and ns.RouteHud.Duration(secs) or nil end

-- « Marche de l'Ouest · l'entrée à 6 min »
function DL.Where(d)
    local secs, zone = D().Away(d)
    local here = ns.Dungeons.Inside(d.inst)
    local time = DL.Time(secs)
    return Join(zone, here and L.DG_YOU_ARE_IN or time and L.DG_ENTRANCE_AT:format(time))
end

function DL.Short(d)
    local c = D().Counts(d)
    local better = LO.Better(d.inst)
    return Join(c.mine > 0 and DL.Plural(c.mine, "DG_QUEST_ONE", "DG_N_QUESTS") or L.DG_QUEST_NONE,
        better and better > 0 and DL.Plural(better, "DG_BETTER_ONE", "DG_BETTER_N"))
end

---------------------------------------------------------------------------
-- Les quêtes
---------------------------------------------------------------------------
-- Où se passe l'étape en cours d'une ligne : « À prendre · Gryan · Marche de l'Ouest »
local function StepSub(d, p)
    local st = p.step
    if st then
        local verb = st.kind == "take" and L.GUIDE_DG_TAG_OFFER or st.kind == "turnin" and L.TRACKER_TURNIN_HEAD or L.DG_TO_FINISH
        return Join(verb, st.kind == "take" and st.giver or nil, st.zone)
    end
    if p.inside then return p.kind == "take" and L.DG_TAKE_INSIDE or p.label or L.DG_INSIDE_SUB end
    if p.kind == "wait" then return nil end
    local point = DG().PointOf(p, d)
    local zone = point and ns.TravelPlanner and ns.TravelPlanner.ZoneName(point)
    local verb = p.kind == "do" and p.state or L.GUIDE_DG_TAG_OFFER
    return Join(verb, point and point.name, zone)
end

local function Row(d, p)
    local r = { p = p }
    local st = p.step
    -- (plusieurs quêtes du donjon derrière la même étape : l'étape donne son nom)
    r.text = #(p.ids or {}) > 1 and st and st.quest or Db().Title(p.id)
    r.sub = StepSub(d, p)
    if p.also then r.sub = Join(r.sub, L.DG_OPENS:format(#p.ids)) end
    r.state = p.kind == "do" and "" or p.state
    r.mark = p.n and tostring(p.n) or ns.DOT
    r.mc = GOLD
    if p.ok then
        r.mark, r.sc, r.sub, r.dim = CHECK, GOOD, nil, true
    elseif p.kind == "wait" or p.later then
        r.mark, r.dim = "", true
    elseif p.skipped then
        r.mark, r.dim, r.sub, r.state = "", true, p.label, L.DG_STATE_SKIPPED
    elseif st and st.current then
        r.mc = VIOLET
    end
    return r
end

function DL.Quests(d)
    local out = { before = {}, inside = {}, later = {}, skipped = {} }
    local n = 0
    for _, p in ipairs((DG().Ready(d, true, true))) do
        if p.kind == "entrance" then
            out.entrance = { p = p, text = L.DG_ENTER, state = p.state, arrow = true, mark = "", mc = VIOLET, sub = p.zone }
        elseif p.id then
            local key = p.skipped and "skipped" or (p.ok or p.inside) and "inside" or p.later and "later" or "before"
            -- (un donjon que tu ne suis pas n'a pas d'étapes : l'ordre de la liste)
            if key == "before" and not p.n then
                n = n + 1
                p.n = n
            end
            table.insert(out[key], Row(d, p))
        end
    end
    return out
end

-- Le donneur d'une quête, et sa zone
local function Giver(id)
    local e = { giver = DG().GiverOf(id) }
    if not e.giver then return nil end
    return Db().Name(e.giver), ns.Dungeons.GiverZone and ns.Dungeons.GiverZone(e)
end

function DL.Steps(d, p)
    local out = { rows = {} }
    local Log = ns.Quests.Log
    local id = p.id
    local function Add(mark, mc, text, sub, state, sc, dim)
        out.rows[#out.rows + 1] = { mark = mark, mc = mc or GOLD, text = text, sub = sub, state = state, sc = sc, dim = dim, touch = true }
    end
    local q = Db().Quest(id)
    out.title = Db().Title(id)
    -- (les quêtes de la chaîne, puis elle)
    local road = D().Road(id)
    local n = 0
    local function Now(first) return first and VIOLET or GOLD end
    if road.status == "lock" then
        out.why = #road.quests > 0 and DL.Plural(#road.quests, "DG_CHAIN_ONE", "DG_CHAIN_N")
            or road.level and L.GUIDE_DG_WHY_LEVEL:format(road.level, UnitLevel("player") or 1) or L.DG_WHY_CHAIN
        for i, x in ipairs(road.quests) do
            n = i
            local name, zone = Giver(x.id)
            local sub = x.inLog and L.DG_Q_LOG or x.item and L.DG_ITEM_START or Join(name, zone)
            Add(tostring(i), Now(i == 1), Db().Title(x.id), sub, x.inLog and L.DG_STATE_TAKEN or nil, GOOD)
            if i == 1 then
                for _, text in ipairs(DG().Hints({ kind = "chain", id = id, step = p.step }, true)) do
                    out.rows[#out.rows + 1] = { note = text, under = true }
                end
            end
        end
    elseif road.status == "log" then
        out.why = p.ok and L.DG_WHY_LOG or p.step and p.step.kind == "turnin" and L.DG_WHY_TURNIN or L.DG_WHY_OUTSIDE
    elseif road.status == "offer" then
        out.why = p.inside and L.DG_WHY_INSIDE or L.DG_WHY_OFFER
    end
    local taken = road.status == "log"
    local name, zone = Giver(id)
    n = n + 1
    Add(taken and CHECK or tostring(n), Now(n == 1), L.DG_STEP_TAKE, not taken and Join(name, zone) or nil,
        taken and L.DG_STATE_TAKEN or p.kind == "wait" and p.state or nil, taken and GOOD or nil, taken)
    -- (ce qu'elle demande : ce que dit ton journal, sinon le résumé de la base)
    local goals = taken and Log.Goals(id) or {}
    for _, o in ipairs(goals) do
        n = n + 1
        Add(o.finished and CHECK or tostring(n), Now(not o.finished and n == 2), o.text, nil, nil, nil, o.finished)
    end
    if #goals == 0 then
        n = n + 1
        local QP = ns.QuestPanel
        local mine = Log.Quests()[id]
        local summary = mine and QP and QP.Summary and QP.Summary(id, mine.index) or nil
        Add(tostring(n), GOLD, L.DG_STEP_DO, summary)
    elseif taken and p.step then
        for _, text in ipairs(DG().Hints(p, true)) do out.rows[#out.rows + 1] = { note = text, under = true } end
    end
    local to = q and q.ends[1] and Db().Name(q.ends[1])
    if to then
        n = n + 1
        Add(tostring(n), GOLD, L.DG_STEP_BACK, to)
    end
    -- (les autres quêtes que la même étape ouvre)
    if p.also then
        local names = {}
        for i = 2, #p.ids do names[#names + 1] = Db().Title(p.ids[i]) end
        out.rows[#out.rows + 1] = { note = L.DG_OPENS_ALSO:format(table.concat(names, ", ")) }
    end
    return out
end

---------------------------------------------------------------------------
-- Les boss
---------------------------------------------------------------------------
-- « [Cape du dresseur] » d'un lien, sans ses crochets, dans sa couleur
local function LinkName(link)
    return link and (link:gsub("|H.-|h%[?(.-)%]?|h", "%1")) or nil
end

-- Qui a eu un objet : le texte, sa couleur
function DL.Who(it)
    if it.me then return L.DG_YOU, GOLD end
    if it.who then
        local c = it.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[it.class]
        return ns.ShortName(it.who), c and { c.r, c.g, c.b } or nil
    end
    if it.passed then return L.DG_NOBODY, nil end
    return "", nil
end

-- Ce qu'un boss tué a lâché : { { text, who, wc } }
function DL.Dropped(kill)
    local out = {}
    for _, it in ipairs(kill and kill.loot or {}) do
        local who, wc = DL.Who(it)
        local name = LinkName(it.link)
        if not name then
            local x = LO.Line({ id = it.item })
            name = LO.Name(x)
        end
        out[#out + 1] = { text = name .. ((it.n or 1) > 1 and (" x" .. it.n) or ""), who = who, wc = wc }
    end
    return out
end

function DL.At(kill) return date("%H:%M", kill.at) end

function DL.Bosses(d)
    local KL, DV = ns.DungeonKills, ns.DungeonView
    local list, killed = KL.Bosses(d.mapID)
    for i, b in ipairs(list) do
        b.index = i
        if b.boss then
            b.floor, b.floorName, b.floors = DV.FloorOf(d.inst, b.boss)
            local seen = {}
            b.n, b.up = 0, false
            for _, e in ipairs(ns.Dungeons.Loot(d.inst, b.boss)) do
                if not seen[e.id] then
                    seen[e.id] = true
                    b.n = b.n + 1
                    b.up = b.up or LO.Line(e).up == true
                end
            end
        end
    end
    return list, killed
end

-- Le premier encore debout, sinon le premier
function DL.NextBoss(list)
    for i, b in ipairs(list) do if not b.kill and b.floor then return i end end
    for i, b in ipairs(list) do if not b.kill then return i end end
    return 1
end

-- « Étage 2 · 4 objets », ou pourquoi il n'est pas sur le plan
function DL.BossSub(b)
    local floor = b.floor and (b.floors or 1) > 1 and b.floorName or nil
    if not b.floor then floor = L.DG_NO_PLACE end
    return Join(floor, (b.n or 0) > 0 and DL.Plural(b.n, "DG_ITEM_ONE", "DG_ITEM_N") or nil)
end

---------------------------------------------------------------------------
-- Le butin
---------------------------------------------------------------------------
function DL.Loot(d, boss)
    local better, rest, loading = {}, {}, 0
    -- (ce qui est tombé dans ce passage)
    local fell = {}
    for _, b in ipairs((ns.DungeonKills.Bosses(d.mapID))) do
        for _, it in ipairs(b.kill and b.kill.loot or {}) do fell[it.item] = it end
    end
    for _, x in ipairs(LO.Lines(d.inst, boss)) do
        x.fell = fell[x.e.id]
        if not x.name then loading = loading + 1 end
        local list = x.up and better or rest
        list[#list + 1] = x
    end
    table.sort(better, function(a, b)
        if a.gain ~= b.gain then return a.gain > b.gain end
        return a.e.id < b.e.id
    end)
    return better, rest, loading
end

-- Une ligne de butin : { mark, text, sub (le boss), state, sc }
function DL.LootRow(x, one)
    local r = { x = x, text = LO.Name(x), sub = one and LO.Kind(x) or x.e.boss, mark = "" }
    if x.wish then r.mark = LO.STAR elseif x.fell or x.owned then r.mark = CHECK end
    if x.fell then
        local who, wc = DL.Who(x.fell)
        r.state, r.sc = who ~= "" and who or L.DG_FELL, wc
    elseif x.owned then
        r.state = L.DG_OWNED
    elseif x.up then
        r.state, r.sc = ns.GearGoal.Pct(x.gain), GOOD
    end
    return r
end

---------------------------------------------------------------------------
-- Avant d'entrer : le niveau, le groupe, les quêtes qu'on laisse
---------------------------------------------------------------------------
function DL.Facts(d)
    local out = {}
    for _, p in ipairs((DG().Ready(d, false, true))) do
        if p.kind == "level" or p.kind == "group" then
            out[#out + 1] = { mark = p.ok and CHECK or "!", mc = HOT, text = p.text, state = p.state, sc = p.ok and GOOD or HOT }
        end
    end
    local offer = D().Counts(d).offer
    if offer > 0 then
        out[#out + 1] = { mark = ns.DOT, mc = GOLD, text = DL.Plural(offer, "DG_PASS_ONE", "DG_PASS_N"), state = L.DG_DO_QUESTS }
    end
    return out
end

---------------------------------------------------------------------------
-- Une liste qui défile (le panneau de la carte, l'écran Donjon). Ses lignes :
--   { head, state }        une rubrique, en or
--   { title }, { note }    un titre, une phrase (sur plusieurs lignes) ; under : un
--                          indice, sous le texte de la ligne d'avant
--   { small, state, sc }   une petite ligne (un objet lâché)
--   { mark, mc, text, tc, sub, state, sc, arrow, dim, pick }  une ligne ; pick :
--                          elle se choisit ; touch : la croix y va seulement, pour
--                          faire défiler un détail plus long que sa place
-- on = { Click(ligne, i), Cross(ligne, i) (la croix y arrive), Tip(cadre, ligne) }
---------------------------------------------------------------------------
local HEAD_H, ROW_H, TALL_H, SMALL_H = 26, 32, 44, 20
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
    r.arrow = r:CreateTexture(nil, "ARTWORK")
    r.arrow:SetSize(9, 8)
    r.arrow:SetPoint("CENTER", r.mark, "CENTER", 0, 0)
    r.arrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
    r.arrow:SetTexCoord(0, 0.5625, 0, 1)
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
        if not x then return end
        if x.pick and F.PadEnter and F.PadEnter(b) then list.on.Cross(x, b.at) end
        if list.on.Tip then list.on.Tip(b, x) end
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.lines[i] = r
    return r
end

function List:Paint(rows, chosen, fw)
    self.rows = rows
    local head, tall, one, small = UI.LineH(HEAD_H), UI.LineH(TALL_H), UI.LineH(ROW_H), UI.LineH(SMALL_H)
    local y = 0
    for i, r in ipairs(rows) do
        local b = Line(self, i)
        b.at = i
        local reach = r.pick or r.touch
        b:EnableMouse(reach and true or false)
        b.noGamepad = not reach
        local on = r.pick and i == chosen
        b.edge:SetShown(on)
        b.bg:SetShown(on)
        b.line:SetShown(r.text ~= nil)
        b.arrow:SetShown(r.arrow and true or false)
        b.arrow:SetVertexColor(DL.VIOLET[1], DL.VIOLET[2], DL.VIOLET[3], 1)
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
            -- (un indice est sous le texte de sa ligne)
            local x = r.under and 28 or 4
            b.text:SetWidth(fw - x - 8)
            b.text:SetPoint("TOPLEFT", x, -3)
            h = math.ceil(b.text:GetStringHeight()) + 8
        elseif r.legs then
            -- (la place du trajet : l'écran Donjon le dessine)
            h = r.h
            b.text:SetText("")
        elseif r.small then
            h = small
            b.text:SetFontObject(UI.Font("GameFontHighlightSmall", b.text))
            b.text:SetText(r.small)
            b.text:SetTextColor(1, 1, 1)
            b.text:SetWordWrap(false)
            b.text:SetPoint("LEFT", left, 0)
            b.text:SetPoint("RIGHT", b.state, "LEFT", -8, 0)
        else
            local two = b.sub:IsShown()
            h = two and tall or one
            b.text:SetFontObject(UI.Font("GameFontHighlight", b.text))
            b.text:SetText(r.text or "")
            local tc = r.tc
            if tc then b.text:SetTextColor(tc[1], tc[2], tc[3])
            elseif r.dim then b.text:SetTextColor(UI.RGB("textDim"))
            else b.text:SetTextColor(1, 1, 1) end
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
    for i = #rows + 1, #self.lines do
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

function DL.NewList(scroll, on)
    return setmetatable({ scroll = scroll, body = scroll.child, lines = {}, rows = {}, on = on }, List)
end
