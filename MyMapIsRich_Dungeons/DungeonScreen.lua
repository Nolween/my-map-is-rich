-- La page Donjon de la fenêtre (1.15.0 ; refaite en 3.6.0, maquette « Donjon dans
-- tes objectifs »). À gauche, quel donjon : ceux à ta portée, le plus proche de
-- ton niveau d'abord ; « Tous les donjons » ajoute les autres. À droite, ce que
-- tu veux y faire, une chose à la fois :
--   Faire ses quêtes     quoi prendre et où, dans l'ordre, jusqu'à l'entrée ; à
--                        côté, les étapes de la quête choisie
--   Aller à l'entrée     le trajet, et ce qu'il faut savoir avant d'entrer
--   Voir les boss        dans l'ordre où on les croise ; à côté, ce que lâche
--                        celui qui est choisi, et qui l'a eu s'il est tué
--   Voir le butin        ce qui vaut mieux que ce que tu portes, d'abord
-- Les deux premières font de ce donjon ton objectif (avec ses quêtes, ou juste
-- l'entrée) ; les deux autres montrent seulement. En bas, la barre d'action
-- commune aux écrans d'objectif (UI/ObjectiveScreens.lua).
-- À la manette : la croix, la ligne choisie ; LT / RT, d'une envie à l'autre ; A,
-- le boss sur le plan, ou le boss qui lâche l'objet ; Y, faire ses quêtes, aller à
-- l'entrée, y aller ; X, voir sur la carte ; View, passer la quête, ta liste ★ ;
-- LB / RB, l'objectif d'à côté ; B, fermer. Les listes : Lists.lua, les mêmes que le
-- panneau de la carte (DungeonPanel.lua).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local P = ns.Pad
local F = ns.Focus
local OS = ns.ObjectiveScreens   -- (UI/ObjectiveScreens.lua, au cœur)
local DL = ns.DungeonLists
local LO = ns.DungeonLoot

local DS = {}
ns.DungeonScreen = DS

local W, H = OS.W, OS.COL_H
local LEFT_W, GAP = 300, 12
local LIST_W = 440
local TAB_H = 50
local GOLD, GOOD = DL.GOLD, DL.GOOD
local KIND_COLORS = { walk = { 1, 0.82, 0 }, flight = { 0.18, 0.42, 0.88 }, boat = { 0.35, 0.62, 1 },
    zeppelin = { 1, 0.38, 0.32 }, portal = { 0.75, 0.45, 1 }, tram = { 0.65, 0.72, 0.8 }, teleport = { 0.45, 0.85, 1 } }
local WANTS = { { "quests", "DG_DO_QUESTS" }, { "entrance", "DG_GO_ENTRANCE" }, { "bosses", "DG_WANT_BOSSES" }, { "loot", "DG_WANT_LOOT" } }

local win
local want = "quests"            -- ce que tu veux y faire
local dungeons = {}              -- les donjons montrés à gauche
local current                    -- le donjon choisi (son mapID)
local expanded = false           -- « Tous les donjons »
local rows, facts = {}, {}       -- la liste de droite, le détail
local sel = {}                   -- la ligne choisie, par envie
local kept = {}                  -- ce qui était choisi : une quête, un boss, un objet
local dRows = {}

local function D() return ns.DungeonPlan end
local function DG() return ns.DungeonGoal end
local function Selected() return current and D().Find(current) or nil end
local function Row() return rows[sel[want] or 0] end

local function Active(d)
    local chosen = DG().Chosen()
    return d ~= nil and chosen ~= nil and chosen.mapID == d.mapID and ns.Goals ~= nil and ns.Goals.Active() == "dungeon"
end

-- Tu suis déjà ce que l'écran montre : ses quêtes, juste l'entrée ; pour les
-- boss et le butin, l'un ou l'autre
local function Followed()
    local d = Selected()
    if not Active(d) then return false end
    if want == "quests" then return not DG().Direct(d) end
    if want == "entrance" then return DG().Direct(d) end
    return true
end

---------------------------------------------------------------------------
-- Quel donjon
---------------------------------------------------------------------------
local others = 0
local guests                     -- en tête, hors de portée : fixés à l'ouverture de l'écran
local function Collect()
    wipe(dungeons)
    others = 0
    local seen = {}
    local function Add(d)
        if d and not d.raid and not seen[d.mapID] then
            seen[d.mapID] = true
            dungeons[#dungeons + 1] = d
        end
    end
    -- (celui que tu suis ou que tu as demandé reste, même loin de ton niveau ;
    -- 3.6.2 : la tête de liste ne change plus quand tu choisis un donjon, la
    -- ligne sous le cadre de la manette devenait celle d'un autre)
    local level = UnitLevel("player") or 1
    if not guests then
        guests = {}
        for _, d in ipairs({ Selected() or false, DG().Chosen() or false }) do
            if d and not D().InReach(d, level) then guests[#guests + 1] = d end
        end
    end
    for _, d in ipairs(guests) do Add(d) end
    for _, d in ipairs(D().Near(level)) do Add(d) end
    for _, d in ipairs(D().List()) do
        if not d.raid and d.lo and not seen[d.mapID] then
            others = others + 1
            if expanded or d.mapID == current then Add(d) end
        end
    end
end

local function DungeonRow(i)
    local b = dRows[i]
    if b then return b end
    b = UI.NavButton(win.left.list.child, 50)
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
    local function Pick(self)
        if current == self.mapID then return end
        current = self.mapID
        wipe(kept)
        DS.Refresh(true)
    end
    b:SetScript("OnClick", Pick)
    b:HookScript("OnEnter", function(self) if F.PadEnter(self) then Pick(self) end end)
    dRows[i] = b
    return b
end

local ROW_H = 54
local function FillDungeons()
    local s = win.left
    local chosen = Active(DG().Chosen()) and DG().Chosen()
    for i, d in ipairs(dungeons) do
        local b = DungeonRow(i)
        b.mapID = d.mapID
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", s.list.child, "TOPLEFT", 0, -(i - 1) * ROW_H)
        b:SetWidth(LEFT_W - 36)
        b.name:SetText((chosen and chosen.mapID == d.mapID and "|cffc08aff›|r " or "") .. d.name)
        b.lvl:SetText(DL.Levels(d))
        b.lvl:SetTextColor(DL.LevelColor(d.lo))
        b.note:SetText(DL.Short(d))
        b:SetSelected(d.mapID == current)
        b:Show()
    end
    for i = #dungeons + 1, #dRows do dRows[i]:Hide() end
    s.list.child:SetSize(LEFT_W - 36, math.max(1, #dungeons * ROW_H))
    s.empty:SetShown(#dungeons == 0)
    s.more:SetShown(others > 0)
    s.more:SetText(expanded and L.DG_SHOW_REACH or L.DG_SHOW_ALL:format(others))
    s.foot:SetText(L.DG_NEAREST:format(UnitLevel("player") or 1))
end

---------------------------------------------------------------------------
-- Ce que montre chaque envie : la liste, et le détail de la ligne choisie
---------------------------------------------------------------------------
local function Head(text, side) rows[#rows + 1] = { head = text, state = side } end
local function Note(text) rows[#rows + 1] = { note = text } end
local function Add(r) r.pick = true rows[#rows + 1] = r end

local function Same(r)
    if r.p then return (r.p.id or r.p.kind) == kept.quests end
    if r.boss then return r.boss.boss == kept.bosses end
    if r.x then return r.x.e.id == kept.loot end
end

-- (la ligne choisie le reste ; sinon la première, first dit laquelle)
local function Keep(first)
    local at
    for i, r in ipairs(rows) do if r.pick and Same(r) then at = i break end end
    for i, r in ipairs(rows) do if not at and r.pick and (not first or first(r)) then at = i end end
    for i, r in ipairs(rows) do if not at and r.pick then at = i end end
    sel[want] = at
end

local function Choose(i)
    local r = rows[i]
    if not (r and r.pick) then return end
    sel[want] = i
    if r.p then kept.quests = r.p.id or r.p.kind end
    if r.boss then kept.bosses = r.boss.boss end
    if r.x then kept.loot = r.x.e.id end
end

local function FHead(text) facts[#facts + 1] = { head = text } end
local function FNote(text) if text and text ~= "" then facts[#facts + 1] = { note = text } end end

local function LootFact(x)
    local r = DL.LootRow(x, true)
    r.mark = r.mark ~= "" and r.mark or ns.DOT
    r.touch = true
    return r
end

local Show = {}

function Show.quests(d)
    local q = DL.Quests(d)
    local secs = Followed() and ns.Goals.Call("Remaining") or nil
    if #q.before > 0 then
        Head(L.DG_BEFORE_ORDER, secs and secs > 0 and L.DG_ABOUT:format(DL.Time(secs)) or nil)
        for _, r in ipairs(q.before) do Add(r) end
    end
    if q.entrance then Add(q.entrance) end
    for _, g in ipairs({ { q.inside, L.DG_DO_INSIDE }, { q.later, L.DG_NOT_YET }, { q.skipped, L.DG_SKIPPED } }) do
        if #g[1] > 0 then
            Head(g[2])
            for _, r in ipairs(g[1]) do Add(r) end
        end
    end
    if #q.before + #q.inside + #q.later + #q.skipped == 0 then Note(L.DG_NO_QUESTS) end
    Keep()
    -- (à côté : ses étapes)
    local r = Row()
    if r and r.p and r.p.id then
        local s = DL.Steps(d, r.p)
        facts[#facts + 1] = { title = s.title }
        FNote(s.why)
        FHead(L.DG_ITS_STEPS)
        for _, x in ipairs(s.rows) do facts[#facts + 1] = x end
    elseif r then
        facts[#facts + 1] = { title = L.DG_ENTER }
        FNote(DL.Where(d))
        for _, x in ipairs(DL.Facts(d)) do
            if x.mark ~= ns.DOT then facts[#facts + 1] = x end
        end
    end
end

function Show.entrance(d)
    facts[#facts + 1] = { title = DL.Where(d) }
    FNote(L.DG_ENTRANCE_TEXT)
    facts[#facts + 1] = { legs = true }
    FHead(L.DG_GOOD_TO_KNOW)
    for _, x in ipairs(DL.Facts(d)) do facts[#facts + 1] = x end
    FNote(L.DG_ENTRANCE_FOOT)
end

function Show.bosses(d)
    local list, killed = DL.Bosses(d)
    Head(L.DG_BOSSES_ORDER, #list > 0 and L.DG_KILLED_N:format(killed, #list) or nil)
    if #list == 0 then Note(L.DUNGEON_NO_BOSSES) end
    for _, b in ipairs(list) do
        Add({ boss = b, mark = b.kill and LO.CHECK or tostring(b.index), text = b.name, sub = DL.BossSub(b), dim = b.kill ~= nil,
            state = b.kill and DL.At(b.kill) or b.up and L.DG_BETTER_HERE or "", sc = (b.kill or b.up) and GOOD or nil })
    end
    Keep(function(r) return not r.boss.kill end)
    local b = (Row() or {}).boss
    if not b then return end
    facts[#facts + 1] = { title = b.name }
    FNote(DL.BossSub(b))
    if b.kill then
        FHead(L.DG_KILLED_AT:format(DL.At(b.kill)))
        local fell = DL.Dropped(b.kill)
        for _, it in ipairs(fell) do facts[#facts + 1] = { mark = ns.DOT, text = it.text, state = it.who, sc = it.wc } end
        if #fell == 0 then FNote(L.DG_NO_LOOT_SEEN) end
    end
    if not b.boss then return end
    FHead(L.DG_WHAT_DROPS)
    local better, rest = DL.Loot(d, b.boss)
    for _, x in ipairs(better) do facts[#facts + 1] = LootFact(x) end
    for _, x in ipairs(rest) do facts[#facts + 1] = LootFact(x) end
    if #better + #rest == 0 then FNote(L.DUNGEON_LOOT_NONE_BOSS) end
end

function Show.loot(d)
    local better, rest, loading = DL.Loot(d)
    if #better > 0 then
        Head(L.DG_BETTER, tostring(#better))
        for _, x in ipairs(better) do Add(DL.LootRow(x)) end
    elseif #rest > 0 and loading == 0 and ns.GearGoal then
        Note(L.DG_NOTHING_BETTER)
    end
    if #rest > 0 then
        Head(#better > 0 and L.DG_REST or L.DUNGEON_TAB_LOOT, tostring(#rest))
        for _, x in ipairs(rest) do Add(DL.LootRow(x)) end
    end
    if #better + #rest == 0 then Note(L.DUNGEON_LOOT_NONE) end
    Keep()
    local x = (Row() or {}).x
    if not x then return end
    facts[#facts + 1] = { title = LO.Name(x) }
    FNote(DL.Join(LO.Kind(x), L.DG_DROPPED_BY:format(x.e.boss)))
    local diffs, old = LO.Diffs(x)
    if x.gear then
        local mine = old and old.id and LO.Line({ id = old.id })
        FHead(mine and mine.name and L.DG_AGAINST:format(mine.name) or L.GEAR_VS_NONE)
        for _, s in ipairs(diffs) do
            facts[#facts + 1] = { mark = "", text = s.text, state = s.value, sc = s.good and GOOD or { 1, 0.44, 0.38 } }
        end
        if x.gain then
            facts[#facts + 1] = { mark = "", text = L.DG_FOR_SPEC, tc = GOLD, state = ns.GearGoal.Pct(x.gain), sc = x.up and GOOD or nil }
        end
        FNote(x.owned and L.DUNGEON_LOOT_OWNED or x.up and L.DG_BETTER_SPEC or x.gain and L.DG_NOT_BETTER or L.DG_NOT_FOR_YOU)
    else
        FNote(L.DG_NOT_GEAR)
    end
end

-- Ce que dit chaque envie sous son nom : « 5 quêtes », « 6 min », « 7 boss »...
local function WantCount(d, key)
    if key == "quests" then
        local n = D().Counts(d).mine
        return n > 0 and DL.Plural(n, "DG_QUEST_ONE", "DG_N_QUESTS") or L.DG_QUEST_NONE, n > 0 and GOLD
    elseif key == "entrance" then
        if ns.Dungeons.Inside(d.inst) then return L.DG_YOU_ARE_IN end
        return DL.Time((D().Away(d))) or ""
    elseif key == "bosses" then
        local list, killed = ns.DungeonKills.Bosses(d.mapID)
        if killed > 0 then return L.DG_KILLED_N:format(killed, #list), GOOD end
        return L.DUNGEON_BOSSES_N:format(#list)
    end
    local n = LO.Better(d.inst)
    if n and n > 0 then return DL.Plural(n, "DG_BETTER_ONE", "DG_BETTER_N"), GOOD end
    return n and L.DG_NONE_BETTER or ""
end

---------------------------------------------------------------------------
-- Le trajet jusqu'à l'entrée : une barre par moyen de transport
---------------------------------------------------------------------------
local function FillLegs(d, width)
    local _, _, point = D().Entrance(d)
    local p = point and ns.Travel and ns.Travel.Preview and ns.Travel.Preview(point)
    local legs = p and p.legs or {}
    local total = 0
    for _, leg in ipairs(legs) do total = total + math.max(1, leg.secs or 1) end
    local n = math.min(#legs, #win.legs)
    local x = 0
    for k, g in ipairs(win.legs) do
        g:SetShown(k <= n)
        if k <= n then
            local leg = legs[k]
            local w = math.max(34, math.floor((width - (n - 1) * 4) * math.max(1, leg.secs or 1) / total))
            local c = KIND_COLORS[leg.kind] or KIND_COLORS.walk
            g:ClearAllPoints()
            g:SetPoint("TOPLEFT", win.trip, "TOPLEFT", x, 0)
            g:SetWidth(w)
            g.bar:SetColorTexture(c[1], c[2], c[3], 1)
            g.how:SetText(ns.Travel.LegText(leg))
            g.time:SetText(DL.Time(leg.secs or 0) or "")
            x = x + w + 4
        end
    end
    return n > 0
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local function Click(r, i)
    Choose(i)
    if r.x and LO.Click(r.x) then return end
    DS.Refresh()
end
local function Cross(_, i)
    if sel[want] == i then return end
    Choose(i)
    DS.Refresh()
end
local function Tip(frame, r) if r.x then LO.Tip(frame, r.x) end end

-- Le donjon choisi, dans la liste de gauche
local function DungeonAt()
    for _, b in ipairs(dRows) do if b:IsShown() and b.mapID == current then return b end end
    return dRows[1]
end

-- Où se pose la manette en changeant d'envie : la ligne choisie ; sans liste
-- (l'entrée), le donjon
local function First() return win.list:First(sel[want]) or DungeonAt() end

local function Build()
    if win then return end
    win = CreateFrame("Frame", nil, OS.Host("dungeon"))
    win:SetAllPoints()
    -- (à gauche : quel donjon)
    local s = UI.Inset(win)
    s:SetPoint("TOPLEFT", 0, 0)
    s:SetSize(LEFT_W, H)
    win.left = s
    s.label = UI.Label(s, L.DUNGEON_PICK)
    s.label:SetPoint("TOPLEFT", 12, -14)
    s.empty = UI.DimText(s, L.DG_NONE_IN_REACH)
    s.empty:SetPoint("TOPLEFT", 14, -40)
    s.empty:SetPoint("RIGHT", s, "RIGHT", -14, 0)
    s.empty:SetJustifyH("LEFT")
    s.foot = UI.DimText(s, "")
    s.foot:SetPoint("BOTTOMLEFT", 12, 10)
    s.foot:SetPoint("RIGHT", s, "RIGHT", -12, 0)
    s.foot:SetJustifyH("LEFT")
    s.more = UI.Button(s, "", LEFT_W - 20, 30, "grey")
    s.more:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", 10, 46)
    s.more:SetScript("OnClick", function()
        expanded = not expanded
        guests = nil
        DS.Refresh()
    end)
    s.list = UI.Scroll(s, nil, ROW_H)
    s.list:SetPoint("TOPLEFT", 10, -36)
    s.list:SetPoint("BOTTOMRIGHT", -20, 84)
    -- (à droite : le donjon, les quatre envies, la liste et le détail)
    local r = UI.Inset(win)
    r:SetPoint("TOPLEFT", LEFT_W + GAP, 0)
    r:SetSize(W - LEFT_W - GAP, H)
    win.right = r
    r.name = UI.Text(r, "GameFontNormalLarge")
    r.name:SetPoint("TOPLEFT", 16, -14)
    r.lvl = UI.Text(r, "GameFontHighlight")
    r.lvl:SetPoint("LEFT", r.name, "RIGHT", 12, 0)
    r.where = UI.DimText(r, "")
    r.where:SetPoint("LEFT", r.lvl, "RIGHT", 12, 0)
    r.state = UI.Text(r, "GameFontNormal")
    r.state:SetPoint("TOPRIGHT", -16, -16)
    r.tabs = {}
    r.lt, r.rt = UI.CreateGlyph(r, 20), UI.CreateGlyph(r, 20)
    r.lt:SetKey("PADLTRIGGER")
    r.rt:SetKey("PADRTRIGGER")
    for i, t in ipairs(WANTS) do
        local b = UI.NavButton(r, TAB_H)
        b.key = t[1]
        b.noGamepad = true
        b.name = UI.Text(b, "GameFontHighlight", L[t[2]])
        b.name:SetPoint("BOTTOMLEFT", b, "LEFT", 14, 1)
        b.name:SetPoint("RIGHT", -8, 0)
        b.name:SetJustifyH("LEFT")
        b.name:SetWordWrap(false)
        b.count = UI.DimText(b, "")
        b.count:SetPoint("TOPLEFT", b, "LEFT", 14, -3)
        b.count:SetPoint("RIGHT", -8, 0)
        b.count:SetJustifyH("LEFT")
        b.count:SetWordWrap(false)
        b:SetScript("OnClick", function(self) DS.Want(self.key) end)
        r.tabs[i] = b
    end
    local top = 44 + TAB_H + 12
    r.scroll = UI.Scroll(r, nil, 64)
    r.scroll:SetPoint("TOPLEFT", 14, -top)
    r.scroll:SetPoint("BOTTOMLEFT", 14, 12)
    r.scroll:SetWidth(LIST_W)
    win.list = DL.NewList(r.scroll, { Click = Click, Cross = Cross, Tip = Tip })
    r.well = UI.Well(r)
    r.well.top = top
    r.detail = UI.Scroll(r.well, nil, 64)
    r.detail:SetPoint("TOPLEFT", 14, -10)
    win.detail = DL.NewList(r.detail, { Click = function() end, Cross = function() end, Tip = Tip })
    -- (les boutons de la ligne choisie, au pied du détail)
    local function Btn(key)
        local b = UI.Button(r.well, "", 100, 30, "grey")
        b.glyph = UI.CreateGlyph(b, 18)
        b.glyph:SetPoint("LEFT", 8, 0)
        b.glyph:SetKey(key)
        b.noGamepad = true
        return b
    end
    r.open, r.more = Btn("PAD1"), Btn("PADBACK")
    r.open:SetScript("OnClick", function() DS.OpenRow() end)
    r.more:SetScript("OnClick", function() DS.More() end)
    -- (« Le voir sur le plan » : la carte fermée, un clic du joueur l'ouvre)
    if ns.MapOpener and ns.MapOpener.Attach then
        ns.MapOpener.Attach(r.open, function() return want == "bosses" end)
    end
    -- (le trajet, dans « Aller à l'entrée »)
    win.trip = CreateFrame("Frame", nil, r.detail.child)
    win.trip:SetHeight(46)
    win.legs = {}
    for k = 1, 6 do
        local g = CreateFrame("Frame", nil, win.trip)
        g:SetHeight(44)
        g.bar = g:CreateTexture(nil, "ARTWORK")
        g.bar:SetPoint("TOPLEFT")
        g.bar:SetPoint("TOPRIGHT")
        g.bar:SetHeight(8)
        g.how = UI.Text(g, "GameFontHighlightSmall")
        g.how:SetPoint("TOPLEFT", 0, -13)
        g.how:SetPoint("RIGHT", g, "RIGHT", 0, 0)
        g.how:SetJustifyH("LEFT")
        g.how:SetWordWrap(false)
        g.time = UI.DimText(g, "")
        g.time:SetPoint("TOPLEFT", g.how, "BOTTOMLEFT", 0, -3)
        win.legs[k] = g
    end
    -- (en bas : la barre d'action)
    OS.Bar(win, {
        goal = "dungeon",
        Subject = function() local d = Selected() return d and d.name end,
        Followed = Followed,
        Follow = function() DS.Follow() end,
        FollowLabel = function() return L[want == "quests" and "DG_DO_QUESTS" or "DG_GO_ENTRANCE"] end,
        yLabel = "LEVEL_SHOW",
        onY = function() DS.Show() end,
    })
    if ns.MapOpener and ns.MapOpener.Attach then ns.MapOpener.Attach(win.bar.y) end
    OS.Pad("dungeon", {
        onY = function() DS.Show() end,
        yHint = "LEVEL_SHOW",
        -- (3.6.2 : l'écran s'ouvre sur le donjon choisi ; droite mène à sa liste)
        first = DungeonAt,
        panes = function()
            return {
                { frame = win.left, at = DungeonAt },
                { frame = win.right, at = function() return win.list:First(sel[want]) end },
            }
        end,
    })
end

local function TextW(fs) return fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth() or 0 end

local function OpenLabel()
    local r = Row()
    if not r then return nil end
    if want == "bosses" then return r.boss.floor and "DG_SEE_PLAN" or nil end
    return want == "loot" and "DG_SEE_BOSS" or nil
end

local function MoreLabel()
    local r = Row()
    if not r then return nil end
    if want == "loot" then return r.x.gear and (r.x.wish and "DG_UNSTAR" or "DG_STAR") or nil end
    if want ~= "quests" or not Followed() then return nil end
    if r.p.skipped then return "DG_UNSKIP" end
    return r.p.step and r.p.step.key and "PATH_SKIP" or nil
end

local function FillRight(top)
    local r = win.right
    local d = Selected()
    r:SetShown(d ~= nil)
    if not d then return end
    local pad = ns.PadUI()
    r.name:SetText(d.name)
    r.lvl:SetText(L.DG_LEVELS:format(DL.Levels(d)))
    r.lvl:SetTextColor(DL.LevelColor(d.lo))
    r.where:SetText(DL.Where(d))
    r.state:SetText(Active(d) and (DG().Direct(d) and L.DG_NOW_ENTRANCE or L.DG_NOW_QUESTS) or "")
    -- (les quatre envies)
    local left = pad and 44 or 14
    local full = r:GetWidth() - 2 * left
    local w = math.floor((full - (#WANTS - 1) * 6) / #WANTS)
    r.lt:SetShown(pad)
    r.rt:SetShown(pad)
    r.lt:ClearAllPoints()
    r.lt:SetPoint("TOPLEFT", 14, -(44 + (TAB_H - 20) / 2))
    r.rt:ClearAllPoints()
    r.rt:SetPoint("TOPRIGHT", -14, -(44 + (TAB_H - 20) / 2))
    for i, b in ipairs(r.tabs) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", left + (i - 1) * (w + 6), -44)
        b:SetWidth(w)
        b:SetSelected(b.key == want)
        local text, c = WantCount(d, b.key)
        b.count:SetText(text or "")
        if c then b.count:SetTextColor(c[1], c[2], c[3]) else b.count:SetTextColor(UI.RGB("textDim")) end
    end
    -- (la liste, le détail)
    wipe(rows)
    wipe(facts)
    Show[want](d)
    local hasList = want ~= "entrance"
    r.scroll:SetShown(hasList)
    if r.scroll.bar and not hasList then r.scroll.bar:Hide() end
    r.well:ClearAllPoints()
    r.well:SetPoint("TOPLEFT", hasList and (14 + LIST_W + 22) or 14, -r.well.top)
    r.well:SetPoint("BOTTOMRIGHT", -14, 12)
    local wellW = r:GetWidth() - 28 - (hasList and LIST_W + 22 or 0)
    if hasList then
        Choose(sel[want])
        win.list:Paint(rows, sel[want], LIST_W - 4)
        r.scroll.child:SetWidth(LIST_W - 4)
        if top then r.scroll:ToTop() end
        win.list:Reveal(Row())
    end
    local open, more = OpenLabel(), MoreLabel()
    local x = 14
    for _, b in ipairs({ { r.open, open }, { r.more, more } }) do
        b[1]:SetShown(b[2] ~= nil)
        if b[2] then
            b[1]:SetText(L[b[2]])
            b[1].glyph:SetShown(pad)
            local fs = b[1]:GetFontString()
            fs:ClearAllPoints()
            if pad then fs:SetPoint("LEFT", 32, 0) else fs:SetPoint("CENTER") end
            b[1]:SetWidth(math.ceil(TextW(fs)) + (pad and 46 or 30))
            b[1]:ClearAllPoints()
            b[1]:SetPoint("BOTTOMLEFT", x, 10)
            x = x + b[1]:GetWidth() + 8
        end
    end
    r.detail:SetPoint("BOTTOMRIGHT", -20, (open or more) and 50 or 10)
    r.detail.child:SetWidth(wellW - 40)
    -- (le trajet prend la place d'une ligne)
    local legsAt
    for i, x2 in ipairs(facts) do
        if x2.legs then
            legsAt = i
            if FillLegs(d, wellW - 44) then x2.h = 58 else x2.h = 4 end
        end
    end
    win.trip:SetShown(legsAt ~= nil)
    win.detail:Paint(facts, nil, wellW - 40)
    if legsAt then
        win.trip:ClearAllPoints()
        win.trip:SetPoint("TOPLEFT", r.detail.child, "TOPLEFT", 4, -(facts[legsAt].y + 6))
        win.trip:SetWidth(wellW - 44)
    end
    local key = want .. tostring(sel[want]) .. d.mapID
    if r.detailKey ~= key then
        r.detailKey = key
        r.detail:ToTop()
    end
end

function DS.Refresh(top)
    if not (win and win:IsVisible() and D()) then return end
    if not Selected() then
        local first = D().Near(UnitLevel("player") or 1)[1]
        current = first and first.mapID or nil
    end
    Collect()
    FillDungeons()
    FillRight(top)
    if win.bar then win.bar:Refresh() end
    P.Dirty()
end

---------------------------------------------------------------------------
-- Les gestes
---------------------------------------------------------------------------
function DS.Want(key)
    want = key
    DS.Refresh(true)
    if ns.PadUI() and OS.Active("dungeon") then
        F.SetCurrent(First())
    end
end

function DS.StepWant(dir)
    for i, t in ipairs(WANTS) do
        if t[1] == want then
            DS.Want(WANTS[(i - 1 + dir) % #WANTS + 1][1])
            return
        end
    end
end

-- Faire ses quêtes, ou aller à l'entrée : ce donjon devient ton objectif
function DS.Follow()
    local d = Selected()
    if not d then return end
    local direct = want ~= "quests"
    if Active(d) then DG().SetDirect(d.mapID, direct) else DG().Choose(d.mapID, true, direct) end
    ns.Print((direct and L.DG_GOAL_SET_DIRECT or L.DG_GOAL_SET):format(d.name))
    if want ~= "quests" then want = "entrance" end
    DS.Refresh()
end

-- A : le boss sur le plan ; dans le butin, le boss qui lâche l'objet
function DS.OpenRow()
    local label, r = OpenLabel(), Row()
    if label == "DG_SEE_PLAN" then
        DS.ShowPlan(r.boss.boss)
    elseif label == "DG_SEE_BOSS" then
        kept.bosses = r.x.e.boss
        DS.Want("bosses")
    end
end

-- View : passer la quête choisie, ou la reprendre ; l'objet dans ta liste ★
function DS.More()
    local label, r = MoreLabel(), Row()
    if label == "DG_UNSKIP" then DG().Unskip(r.p.skipped)
    elseif label == "PATH_SKIP" then DG().SkipKey(r.p.step.key)
    elseif label then
        LO.Star(r.x)
        DS.Refresh()
    end
end

-- Le plan du donjon, sur la carte (sur un boss)
function DS.ShowPlan(boss)
    local d = Selected()
    if not (d and ns.DungeonView) then return end
    DS.Close()
    ns.MapOpener.After(function()
        local u, v = D().Entrance(d)
        ns.DungeonView.Open(d.inst, u and { u = u, v = v } or nil, ns.Dungeons.Inside(d.inst))
        if boss then ns.DungeonView.SetBoss(boss) end
        if ns.PadUI() and ns.QuestPanel then ns.QuestPanel.Focus() end
    end)
end

-- X : ce qui est choisi, sur la carte : une quête, l'entrée, un boss
function DS.Show()
    local d, r = Selected(), Row()
    if not d then return end
    if want == "bosses" or want == "loot" then
        local boss = r and (r.boss and r.boss.boss or r.x and r.x.e.boss)
        DS.ShowPlan(boss)
        return
    end
    local point = want == "quests" and r and r.p and r.p.id and DG().PointOf(r.p, d) or nil
    local u, v
    if point and ns.TravelPlanner then u, v = ns.TravelPlanner.UV(point) end
    if not u then u, v = D().Entrance(d) end
    local view = ns.Map and ns.Map.View
    if not (u and view and view.Glide) then return end
    DS.Close()
    ns.MapOpener.After(function()
        if ns.MapNav and ns.MapNav.SetFollow then ns.MapNav.SetFollow(false) end
        local _, _, zoom = view.Now()
        view.Glide(u, v, math.max(14, zoom or 1))
    end)
end

-- mapID : ce donjon-là ; sinon celui de ton objectif, sinon le plus proche de
-- ton niveau. key : ce qu'on veut y voir (« bosses », « loot »...)
function DS.Open(mapID, key)
    if not (ns.db and D()) then return end
    Build()
    local asked = type(mapID) == "number" and D().Find(mapID)
    local chosen = DG().Chosen()
    if asked and not asked.raid then current = mapID
    elseif chosen and ns.Goals and ns.Goals.Active() == "dungeon" then current = chosen.mapID
    elseif not Selected() then current = nil end
    expanded = false
    guests = nil
    want = key or (Active(Selected()) and DG().Direct(Selected()) and "entrance") or "quests"
    OS.Show("dungeon")
    DS.Refresh(true)
    -- (le donjon choisi, en vue dans la liste)
    for i, d in ipairs(dungeons) do
        if d.mapID == current then
            win.left.list:SetVerticalScroll(math.max(0, math.min((i - 1) * ROW_H, #dungeons * ROW_H - (win.left.list:GetHeight() or 0))))
        end
    end
end

function DS.Close() OS.Close("dungeon") end
function DS.Shown() return win ~= nil and win:IsVisible() end
function DS.Toggle() if DS.Shown() then DS.Close() else DS.Open() end end

OS.Register({ key = "dungeon", label = "GOAL_DUNGEON", order = 2, Open = DS.Open, Close = DS.Close, Shown = DS.Shown })

local function OnList()
    local cur = F.Current and F.Current()
    return cur ~= nil and win ~= nil and win.list:Has(cur)
end

-- (le détail : la croix y passe pour le lire en entier, rien ne s'y choisit)
local function OnDetail()
    local cur = F.Current and F.Current()
    return cur ~= nil and win ~= nil and win.detail:Has(cur)
end

P.DefineContext("dungeonscreen", 58, function() return OS.Active("dungeon") end, "window")
P.SetAction("dungeonscreen", "PAD1", function()
    if OnList() then DS.OpenRow() else F.Activate("LeftButton") end
end, function()
    if OnList() then return OpenLabel() end
    return not OnDetail() and "HINT_SELECT" or nil
end)
P.SetAction("dungeonscreen", "PADBACK", DS.More, MoreLabel)
P.SetAction("dungeonscreen", "PADLTRIGGER", function() DS.StepWant(-1) end)
P.SetAction("dungeonscreen", "PADRTRIGGER", function() DS.StepWant(1) end, "DG_WANTS_HINT")
OS.PadKeys("dungeonscreen", "dungeon", function() return win end)
-- (Y : y aller ; un donjon que tu ne suis pas : ce que propose le bouton rouge)
P.SetAction("dungeonscreen", "PAD4", function()
    if OS.CanGo(win) then OS.Go() elseif Selected() then DS.Follow() end
end, function()
    if OS.CanGo(win) then return OS.Held() and "LEVEL_GO_RESUME" or "SHARE_GO" end
    return Selected() and (want == "quests" and "DG_DO_QUESTS" or "DG_GO_ENTRANCE") or nil
end)
P.SetAction("dungeonscreen", "PAD2", function() DS.Close() end, "HINT_CLOSE")
F.WINDOW_CONTEXTS.dungeonscreen = true

for _, e in ipairs({ "QUESTS_CHANGED", "GOAL", "GOAL_STEPS", "DUNGEON_GOAL", "DUNGEON_KILLS", "DUNGEON_LOOT", "OPTIONS" }) do
    ns.On(e, function() if DS.Shown() then DS.Refresh() end end)
end
