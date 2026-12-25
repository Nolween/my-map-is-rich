-- Le Donjon dans le panneau de droite de la carte (1.15.1 ; refait en 3.6.0,
-- maquette « Donjon refait pour la manette »), logé par UI/QuestPanel.lua sous
-- son en-tête. Tout le donjon est ici, toujours à la même place :
--   en haut    son nom, ses niveaux, l'entrée ; « Changer » (Menu)
--   Quêtes     ce qu'il faut faire avant d'entrer, dans l'ordre du chemin, puis
--              l'entrée, puis ce qui se fait dedans. A ouvre une quête : ses
--              étapes, à qui parler, où ; B revient à la liste
--   Carte      le plan du donjon à gauche (Layers/DungeonView.lua) ; ici ses boss
--              dans l'ordre : tués (l'heure, ce qu'ils ont lâché, qui l'a eu) ou
--              debout. La croix choisit un boss, le plan montre le chemin jusqu'à
--              lui depuis le dernier tué ; gauche et droite changent d'étage ; A,
--              son butin
--   Butin      ce qui vaut mieux que ce que tu portes, puis le reste ; à gauche,
--              l'objet à côté du tien ; A, le boss qui le lâche ; View, ta liste ★
--   Changer    les donjons à ta portée, le plus proche de ton niveau d'abord
-- LB / RB passent d'un onglet à l'autre ; Y, y aller, partout ; B, un pas en
-- arrière (le butin, la carte ou une quête, puis les quêtes, puis la carte du monde).
-- Sans l'objectif Donjon, la carte d'un donjon ouverte (son entrée, ou dedans)
-- montre ce panneau pour lui, le temps qu'on la regarde (QP.Peek).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local F = ns.Focus
local P = ns.Pad
local DL = ns.DungeonLists
local LO = ns.DungeonLoot

local DP = {}
ns.DungeonPanel = DP

local ROW_H = 32
local TOP = 88                   -- px : le nom, puis les onglets
local GOLD, GOOD = DL.GOLD, DL.GOOD

local TABS = { { "quests", "DUNGEON_TAB_QUESTS" }, { "map", "DUNGEON_TAB_MAP" }, { "loot", "DUNGEON_TAB_LOOT" } }

local root_, host
local tab = "quests"
local mode                       -- nil, "quest" (une quête), "choose" (changer de donjon)
local quest                      -- la quête ouverte : son numéro
local lootBoss                   -- le butin d'un seul boss
local rows = {}                  -- ce qu'elles montrent
local sel = {}                   -- la ligne choisie, par liste
local compare                    -- (l'objet choisi, en grand)
local Fill                       -- (plus bas)

local function DG() return ns.DungeonGoal end
local function D() return ns.DungeonPlan end
local function Plan() return ns.Map.Dungeons end

-- Le donjon montré : celui dont on regarde la carte, sinon celui de l'objectif
local function At()
    local QP = ns.QuestPanel
    local id = QP and QP.Peeked and QP.Peeked()
    return id and D().Find(id) or DG().Chosen()
end

-- Est-ce le donjon que tu suis ?
local function Followed(d)
    local chosen = DG().Chosen()
    return d ~= nil and chosen ~= nil and chosen.mapID == d.mapID and ns.Goals ~= nil and ns.Goals.Active() == "dungeon"
end

local function View() return (mode == "choose" or not At()) and "choose" or mode or tab end
local function Selected() return rows[sel[View()] or 0] end

---------------------------------------------------------------------------
-- D'un onglet à l'autre
---------------------------------------------------------------------------
-- (la manette dans le panneau : sur la ligne choisie)
local function Land()
    if DP.Focused() then F.SetCurrent(DP.First()) end
end

local function Repaint()
    -- (le plan déjà ouvert : ce panneau devient le sien, ou ne l'est plus)
    if ns.DungeonView.Place then ns.DungeonView.Place() end
    Fill()
    if root_ then root_.scroll:ToTop() end
    DP.Reveal()
    Land()
    if ns.NowCard and ns.QuestPanel.View() == "dungeon" then
        ns.NowCard.SetView(DP.Card())
    end
    P.Dirty()
end

-- (la carte « Maintenant » au-dessus, UI/NowCard.lua : avec les quêtes du donjon
-- que tu suis seulement)
function DP.Card()
    return View() == "quests" and Followed(At()) and "dungeon" or "quest"
end

local function OpenPlan(d)
    if Plan().Shown() and Plan().Inst()[1] == d.mapID then return end
    local u, v = D().Entrance(d)
    ns.DungeonView.Open(d.inst, u and { u = u, v = v } or nil, ns.Dungeons.Inside(d.inst))
end

function DP.SetTab(key, boss)
    local d = At()
    if not d then return end
    mode, tab = nil, key
    lootBoss = key == "loot" and boss or nil
    if key == "loot" then sel.loot = nil end
    if key == "quests" then
        if Plan().Shown() then ns.DungeonView.Close(true) end
    else
        OpenPlan(d)
    end
    Repaint()
end

function DP.StepTab(dir)
    if View() == "choose" then return false end
    if mode == "quest" then mode = nil end
    for i, t in ipairs(TABS) do
        if t[1] == tab then
            DP.SetTab(TABS[(i - 1 + (dir < 0 and -1 or 1)) % #TABS + 1][1])
            return true
        end
    end
end

-- Menu, « Changer » : les donjons à ta portée ; encore : retour
function DP.Change()
    if mode == "choose" then
        mode = nil
    else
        mode = "choose"
        sel.choose = nil
        if Plan().Shown() then
            tab = "quests"
            ns.DungeonView.Close(true)
        end
    end
    Repaint()
end

-- Faire les quêtes de ce donjon : il devient ton objectif
function DP.Follow(d)
    d = d or At()
    if not d then return end
    if Followed(d) then DG().SetDirect(d.mapID, false) else DG().Choose(d.mapID, true, false) end
    mode, tab = nil, "quests"
    if ns.QuestPanel.Peeked() then ns.QuestPanel.Peek(nil) end
    if Plan().Shown() then ns.DungeonView.Close(true) end
    Repaint()
end

-- B : un pas en arrière
function DP.Back()
    if mode == "choose" and At() or mode == "quest" then
        mode = nil
        Repaint()
    elseif At() and lootBoss then
        DP.SetTab("map")
    elseif At() and tab ~= "quests" then
        DP.SetTab("quests")
    else
        if ns.QuestPanel.Peeked() then ns.QuestPanel.Peek(nil) end
        ns.QuestPanel.Blur()
    end
end

local function BackLabel()
    if mode == "quest" or At() and (tab ~= "quests" and not lootBoss) then return "DG_BACK_QUESTS" end
    if mode == "choose" and At() then return "DG_BACK_DUNGEON" end
    if lootBoss and tab == "loot" then return "DG_BACK_BOSSES" end
    return "HINT_BACK_MAP"
end

---------------------------------------------------------------------------
-- Les gestes
---------------------------------------------------------------------------
-- Un boss choisi : le plan va à lui
local function Aim(b)
    if b and b.boss and Plan().Shown() then ns.DungeonView.SetBoss(b.boss) end
end

-- La quête choisie (la fiche ouverte, ou sa ligne), dans DG.Ready
local function QuestRow()
    if mode == "quest" then
        for _, r in ipairs(rows) do if r.of then return r.of end end
        return nil
    end
    local r = Selected()
    return r and r.p or nil
end

-- Y : y aller. Un donjon que tu ne suis pas : faire ses quêtes
local function GoLabel()
    local v, d = View(), At()
    if v == "choose" or not d then return nil end
    if v == "quests" or v == "quest" then
        if not Followed(d) or DG().Direct(d) then return not d.raid and "DG_DO_QUESTS" or "DG_GO_ENTRANCE" end
        local p = QuestRow()
        return p and DG().CanGo(p) and not p.skipped and "SHARE_GO" or nil
    end
    return not DG().AtEntrance(d) and "DG_GO_ENTRANCE" or nil
end

function DP.Go()
    local label, d = GoLabel(), At()
    if label == "DG_DO_QUESTS" then
        DP.Follow(d)
    elseif label == "SHARE_GO" then
        DG().Go(QuestRow())
    elseif label then
        local _, _, point = D().Entrance(d)
        if point then DG().GoPoint(point, d.name) end
    end
end

-- A : la ligne choisie
local function OpenLabel()
    local v, r = View(), Selected()
    if not r then return nil end
    if r.go then return "HINT_SELECT" end
    if v == "choose" then return "DG_PREPARE" end
    if v == "quests" then return r.p and r.p.id and (r.p.skipped and "DG_UNSKIP" or "DG_SEE_QUEST") or nil end
    if v == "map" then return r.boss and r.boss.boss and "DG_SEE_LOOT" or nil end
    if v == "loot" then return r.x and "DG_SEE_BOSS" or nil end
end

function DP.Open()
    local v, r = View(), Selected()
    if not r then return end
    if r.go then r.go() return end
    if v == "choose" then
        DP.Follow(r.d)
    elseif v == "quests" and r.p and r.p.id then
        if r.p.skipped then DG().Unskip(r.p.skipped) return end
        mode, quest = "quest", r.p.id
        Repaint()
    elseif v == "map" and r.boss and r.boss.boss then
        DP.SetTab("loot", r.boss.boss)
    elseif v == "loot" and r.x then
        local boss = r.x.e.boss
        DP.SetTab("map")
        DP.PickBoss(boss)
    end
end

-- View : passer ou reprendre l'étape ; dans le butin, ta liste ★ ; sur la
-- carte, un nouveau passage (les boss tués du passage d'avant s'effacent)
local function MoreLabel()
    local v, d = View(), At()
    if v == "loot" then
        local x = (Selected() or {}).x
        return x and x.gear and (x.wish and "DG_UNSTAR" or "DG_STAR") or nil
    elseif v == "map" then
        return d and select(2, ns.DungeonKills.Bosses(d.mapID)) > 0 and "DG_NEW_RUN" or nil
    elseif (v == "quests" or v == "quest") and Followed(d) and not DG().Direct(d) then
        local p = QuestRow()
        if p and p.skipped then return nil end
        if ns.Path and ns.Path.Held and ns.Path.Held() then return "LEVEL_GO_RESUME" end
        return p and p.step and p.step.key and "PATH_SKIP" or nil
    end
end

function DP.More()
    local label = MoreLabel()
    local p = label and QuestRow()
    if label == "DG_STAR" or label == "DG_UNSTAR" then
        LO.Star(Selected().x)
        Fill()
    elseif label == "DG_NEW_RUN" then
        ns.DungeonKills.NewRun(At().mapID)
        Repaint()
    elseif label == "LEVEL_GO_RESUME" then
        ns.Path.SetPaused(false)
        ns.Path.Drive(true)
    elseif label == "PATH_SKIP" then
        mode = nil
        DG().SkipKey(p.step.key)
    end
end

-- La croix, sur les côtés : l'étage d'avant, celui d'après (l'onglet Carte)
local function Floors() return View() == "map" and Plan().HasFloors() end
function DP.WantsSides() return Floors() end

-- Le boss visé sur le plan : sa ligne
function DP.PickBoss(name)
    if View() ~= "map" then return end
    for i, r in ipairs(rows) do
        if r.boss and r.boss.boss == name then
            sel.map = i
            if ns.DungeonView.Boss() ~= name then ns.DungeonView.SetBoss(name) end
            Fill()
            DP.Reveal()
            return
        end
    end
end

---------------------------------------------------------------------------
-- Ce que montre chaque liste
---------------------------------------------------------------------------
local function Head(text, side) rows[#rows + 1] = { head = text, state = side } end
local function Note(text) rows[#rows + 1] = { note = text } end
local function Add(r, pick)
    r.pick = pick ~= false
    rows[#rows + 1] = r
    return #rows
end

-- Garder la même ligne choisie quand la liste change ; sinon la première
local function Keep(key, same, first)
    local at
    for i, r in ipairs(rows) do if r.pick and same(r) then at = i break end end
    if not at then
        for i, r in ipairs(rows) do if r.pick and (not first or first(r)) then at = i break end end
    end
    sel[key] = at
end

local kept = {}                  -- ce qui était choisi, par liste (une quête, un boss, un objet)

local function ListQuests(d)
    local q = DL.Quests(d)
    if ns.QuestPanel.Peeked() then
        Add({ mark = "", text = "|cffffd100<|r " .. L.DG_LEAVE, go = function() DP.Leave() end })
    end
    if Followed(d) and DG().Direct(d) then Note(L.DG_DIRECT_NOTE) end
    local secs = Followed(d) and not DG().Direct(d) and ns.Goals.Call("Remaining") or nil
    if #q.before > 0 then
        Head(L.DG_BEFORE_ORDER, secs and secs > 0 and L.DG_ABOUT:format(DL.Time(secs)) or nil)
        for _, r in ipairs(q.before) do Add(r) end
    end
    if q.entrance then Add(q.entrance) end
    if #q.inside > 0 then
        Head(L.DG_DO_INSIDE)
        for _, r in ipairs(q.inside) do Add(r) end
    end
    if #q.later > 0 then
        Head(L.DG_NOT_YET)
        for _, r in ipairs(q.later) do Add(r) end
    end
    if #q.skipped > 0 then
        Head(L.DG_SKIPPED)
        for _, r in ipairs(q.skipped) do Add(r) end
    end
    if #q.before + #q.inside + #q.later + #q.skipped == 0 then Note(L.DG_NO_QUESTS) end
    Keep("quests", function(r) return r.p and kept.quests ~= nil and (r.p.id or r.p.kind) == kept.quests end,
        function(r) return r.p ~= nil end)
end

local function ListQuest(d)
    local p
    for _, x in ipairs((DG().Ready(d, true, true))) do
        for _, id in ipairs(x.ids or {}) do if id == quest then p = x end end
    end
    -- (rendue, ou passée : retour à la liste)
    if not p then
        mode = nil
        return ListQuests(d)
    end
    local s = DL.Steps(d, p)
    Add({ mark = "", text = "|cffffd100<|r " .. L.DG_ALL_ITS_QUESTS, go = DP.Back })
    rows[#rows + 1] = { title = s.title, of = p }
    if s.why then Note(s.why) end
    Head(L.DG_ITS_STEPS)
    for _, r in ipairs(s.rows) do
        if r.note then rows[#rows + 1] = r else Add(r, false) end
    end
    Keep("quest", function() return false end)
end

local function ListBosses(d)
    local list, killed = DL.Bosses(d)
    Head(L.DG_BOSSES_ORDER, #list > 0 and L.DG_KILLED_N:format(killed, #list) or nil)
    if #list == 0 then Note(L.DUNGEON_NO_BOSSES) end
    local aimed = ns.DungeonView.Boss() or kept.map
    for _, b in ipairs(list) do
        Add({ boss = b, mark = b.kill and LO.CHECK or tostring(b.index), text = b.name, sub = DL.BossSub(b),
            state = b.kill and DL.At(b.kill) or b.up and L.DG_BETTER_HERE or "", sc = (b.kill or b.up) and GOOD or nil, dim = b.kill ~= nil })
        if b.kill then
            local fell = DL.Dropped(b.kill)
            for _, it in ipairs(fell) do rows[#rows + 1] = { small = it.text, state = it.who, sc = it.wc } end
            if #fell == 0 then rows[#rows + 1] = { small = UI.Hex("textDim") .. L.DG_NO_LOOT_SEEN .. "|r" } end
        end
    end
    if ns.DungeonView.Boss() then Note(L.DG_TRACE_NOTE) end
    Keep("map", function(r) return r.boss and r.boss.boss == aimed end, function(r) return not r.boss.kill end)
end

local function ListLoot(d)
    local better, rest, loading = DL.Loot(d, lootBoss)
    if lootBoss then
        Add({ mark = "", text = "|cffffd100<|r " .. L.DG_ALL_LOOT, go = function() DP.SetTab("loot") end })
        Head(lootBoss)
    end
    if #better > 0 then
        Head(L.DG_BETTER, tostring(#better))
        for _, x in ipairs(better) do Add(DL.LootRow(x, lootBoss ~= nil)) end
    end
    if #rest > 0 then
        Head(#better > 0 and L.DG_REST or L.DUNGEON_TAB_LOOT, tostring(#rest))
        for _, x in ipairs(rest) do Add(DL.LootRow(x, lootBoss ~= nil)) end
    end
    if #better + #rest == 0 then Note(lootBoss and L.DUNGEON_LOOT_NONE_BOSS or L.DUNGEON_LOOT_NONE) end
    if #better == 0 and #rest > 0 and loading == 0 and ns.GearGoal then Note(L.DG_NOTHING_BETTER) end
    Keep("loot", function(r) return r.x and r.x.e.id == kept.loot end, function(r) return r.x ~= nil end)
end

local function ListChoose()
    local level = UnitLevel("player") or 1
    local list = D().Near(level)
    local chosen = DG().Chosen()
    Head(L.DG_IN_REACH)
    if #list == 0 then Note(L.DG_NONE_IN_REACH) end
    for _, d in ipairs(list) do
        Add({ d = d, mark = chosen and chosen.mapID == d.mapID and "›" or "", mc = DL.VIOLET, text = d.name, sub = DL.Short(d),
            state = DL.Levels(d), sc = { DL.LevelColor(d.lo) } })
    end
    local others = -#list
    for _, d in ipairs(D().List()) do if not d.raid and d.lo then others = others + 1 end end
    if others > 0 then
        Add({ mark = "", text = L.DG_SHOW_ALL:format(others), tc = GOLD, state = "›",
            go = function() if ns.DungeonScreen then ns.DungeonScreen.Open() end end })
    end
    Keep("choose", function(r) return r.d and r.d.mapID == kept.choose end)
end

---------------------------------------------------------------------------
-- Le cadre
---------------------------------------------------------------------------
local function Button(parent, style, key)
    local b = UI.Button(parent, "", 100, 32, style)
    b.glyph = UI.CreateGlyph(b, 18)
    b.glyph:SetPoint("LEFT", 6, 0)
    b.glyph:SetKey(key)
    b.noGamepad = true
    return b
end

local function TextW(fs) return fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth() or 0 end

-- (un bouton : sa pastille à la manette, son texte après)
local function Fit(b, text, pad)
    b:SetText(text)
    b.glyph:SetShown(pad)
    local fs = b:GetFontString()
    fs:SetWordWrap(false)
    fs:ClearAllPoints()
    if pad then
        fs:SetPoint("LEFT", 28, 0)
        fs:SetPoint("RIGHT", -4, 0)
    else
        fs:SetPoint("LEFT", 4, 0)
        fs:SetPoint("RIGHT", -4, 0)
    end
end

local function Choose(i)
    local r = rows[i]
    if not (r and r.pick) then return end
    sel[View()] = i
    if r.p then kept.quests = r.p.id or r.p.kind end
    if r.boss then kept.map = r.boss.boss end
    if r.x then kept.loot = r.x.e.id end
    if r.d then kept.choose = r.d.mapID end
end

local function Tip(self, r)
    if r.x then LO.Tip(self, r.x) return end
    if not (r.p and r.p.kind) then return end
    local p = r.p
    p.show = p.show or p.text
    local what, where, click = DG().Tip(p)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(r.text or "", 1, 0.82, 0, 1, true)
    if what then GameTooltip:AddLine(what, 1, 1, 1, true) end
    if where then GameTooltip:AddLine(where, 0.75, 0.75, 0.75, true) end
    if Followed(At()) then GameTooltip:AddLine(click, 0.75, 0.75, 0.75, true) end
    GameTooltip:Show()
end

-- Un clic : la ligne choisie, et ce qu'elle ouvre. Une quête : son chemin part, et
-- ses étapes s'ouvrent ; un boss : le plan va à lui
local function Click(x, i)
    Choose(i)
    if x.x and LO.Click(x.x) then return end
    if x.boss then
        Aim(x.boss)
        Fill()
    elseif x.x then
        Fill()
    elseif x.p then
        local p = x.p
        if Followed(At()) and not DG().Direct(At()) and not p.ok and not p.skipped and DG().CanGo(p) then DG().Go(p) end
        if p.id then DP.Open() else Fill() end
    else
        DP.Open()
    end
end

-- La croix : la ligne sous elle devient la ligne choisie
local function Cross(x, i)
    if sel[View()] == i then return end
    Choose(i)
    if x.boss then Aim(x.boss) end
    Fill()
    P.Dirty()
end

local function Build()
    if root_ then return end
    local f = CreateFrame("Frame", nil, UIParent)
    root_ = f
    f:Hide()
    f.change = Button(f, "grey", "PADFORWARD")
    f.change:SetHeight(26)
    f.change:SetPoint("TOPRIGHT", -4, -4)
    f.change:SetScript("OnClick", DP.Change)
    f.title = UI.Text(f, "GameFontNormalLarge")
    f.title:SetPoint("TOPLEFT", 4, -3)
    f.title:SetPoint("RIGHT", f.change, "LEFT", -8, 0)
    f.title:SetJustifyH("LEFT")
    f.title:SetWordWrap(false)
    f.sub = UI.DimText(f, "")
    f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
    f.sub:SetPoint("RIGHT", f.change, "LEFT", -8, 0)
    f.sub:SetJustifyH("LEFT")
    f.sub:SetWordWrap(false)
    -- (les onglets, entre LB et RB)
    f.tabs = {}
    f.lb, f.rb = UI.CreateGlyph(f, 18), UI.CreateGlyph(f, 18)
    f.lb:SetKey("PADLSHOULDER")
    f.rb:SetKey("PADRSHOULDER")
    for i, t in ipairs(TABS) do
        local b = UI.NavButton(f, 30)
        b:SetLevel(2)
        b.key = t[1]
        b.text:SetText(L[t[2]])
        b.noGamepad = true
        b:SetScript("OnClick", function(self) DP.SetTab(self.key) end)
        f.tabs[i] = b
    end
    -- (la liste, entre les onglets et les boutons)
    f.scroll = UI.Scroll(f, nil, ROW_H * 2)
    f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -TOP)
    f.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 48)
    f.list = DL.NewList(f.scroll, { Click = Click, Cross = Cross, Tip = Tip })
    f.body = f.scroll.child
    f.sep = f:CreateTexture(nil, "ARTWORK")
    f.sep:SetHeight(1)
    f.sep:SetPoint("BOTTOMLEFT", 0, 42)
    f.sep:SetPoint("BOTTOMRIGHT", 0, 42)
    UI.Fill(f.sep, "edgeDim", 1)
    f.go = Button(f, "red", "PAD4")
    f.go:SetScript("OnClick", DP.Go)
    f.open = Button(f, "grey", "PAD1")
    f.open:SetScript("OnClick", DP.Open)
    f.more = Button(f, "grey", "PADBACK")
    f.more:SetScript("OnClick", DP.More)
    f:SetScript("OnShow", function() if ns.DungeonView.Place then ns.DungeonView.Place() end end)
    f:SetScript("OnHide", function()
        if compare then compare:Hide() end
        if ns.DungeonView.Place then ns.DungeonView.Place() end
    end)
end

---------------------------------------------------------------------------
-- L'objet choisi à côté de ce que tu portes, à la place du plan (l'onglet Butin)
---------------------------------------------------------------------------
local function Card(parent, label)
    local c = UI.Inset(parent)
    c.label = UI.Label(c, label)
    c.label:SetPoint("TOPLEFT", 16, -14)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(44, 44)
    c.icon:SetPoint("TOPLEFT", 16, -36)
    c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    c.name = UI.Text(c, "GameFontNormalLarge")
    c.name:SetPoint("LEFT", c.icon, "RIGHT", 12, 0)
    c.name:SetJustifyH("LEFT")
    c.name:SetWordWrap(false)
    c.sub = UI.DimText(c, "")
    c.sub:SetPoint("TOPLEFT", 16, -90)
    c.sub:SetPoint("RIGHT", c, "RIGHT", -14, 0)
    c.sub:SetJustifyH("LEFT")
    c.rows = {}
    function c:Stats(list)
        for i, s in ipairs(list) do
            local r = self.rows[i]
            if not r then
                r = { UI.Text(self, "GameFontHighlight"), UI.Text(self, "GameFontHighlight") }
                r[2]:SetPoint("TOPRIGHT", -16, -(118 + (i - 1) * 22))
                r[1]:SetPoint("TOPLEFT", 16, -(118 + (i - 1) * 22))
                r[1]:SetPoint("RIGHT", r[2], "LEFT", -8, 0)
                r[1]:SetJustifyH("LEFT")
                r[1]:SetWordWrap(false)
                self.rows[i] = r
            end
            r[1]:SetText(s.text)
            r[2]:SetText(s.value)
            if s.good == nil then r[2]:SetTextColor(UI.RGB("textDim"))
            elseif s.good then r[2]:SetTextColor(0.25, 1, 0.25)
            else r[2]:SetTextColor(1, 0.44, 0.38) end
            r[1]:Show()
            r[2]:Show()
        end
        for i = #list + 1, #self.rows do
            self.rows[i][1]:Hide()
            self.rows[i][2]:Hide()
        end
    end
    return c
end

local MAX_STATS = 9
local function Compare(x)
    local plan = Plan().Frame()
    local on = x ~= nil and View() == "loot" and Plan().Shown() and plan ~= nil
    if not on then
        if compare then compare:Hide() end
        return
    end
    if not compare then
        compare = CreateFrame("Frame", nil, plan)
        compare:SetAllPoints(plan.over)
        compare:SetFrameLevel(plan:GetFrameLevel() + 9)
        compare:EnableMouse(true)
        local bg = compare:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        UI.Fade(bg, "VERTICAL", "windowBottom", 1, "windowTop", 1)
        UI.Border(compare, "panelEdge", 1)
        compare.new, compare.old = Card(compare, L.DG_FALLS_HERE), Card(compare, L.DG_YOU_WEAR)
        compare.well = UI.Well(compare)
        compare.well:SetHeight(64)
        compare.gain = UI.Text(compare.well, "GameFontNormalLarge")
        compare.gain:SetPoint("LEFT", 18, 0)
        compare.says = UI.Text(compare.well, "GameFontHighlight")
        compare.says:SetPoint("TOPLEFT", 130, -14)
        compare.says:SetPoint("RIGHT", -14, 0)
        compare.says:SetJustifyH("LEFT")
        compare.from = UI.DimText(compare.well, "")
        compare.from:SetPoint("TOPLEFT", compare.says, "BOTTOMLEFT", 0, -5)
        compare:SetScript("OnSizeChanged", function(self) self:Place() end)
        function compare:Place()
            local w = math.max(200, math.min(820, (self:GetWidth() or 0) - 40))
            local each = math.floor((w - 12) / 2)
            local h = 118 + MAX_STATS * 22 + 12
            self.new:ClearAllPoints()
            self.new:SetPoint("TOPLEFT", self, "TOP", -w / 2, -24)
            self.new:SetSize(each, h)
            self.new.name:SetWidth(each - 86)
            self.old.name:SetWidth(each - 86)
            self.old:ClearAllPoints()
            self.old:SetPoint("TOPLEFT", self.new, "TOPRIGHT", 12, 0)
            self.old:SetSize(each, h)
            self.well:ClearAllPoints()
            self.well:SetPoint("TOPLEFT", self.new, "BOTTOMLEFT", 0, -12)
            self.well:SetPoint("TOPRIGHT", self.old, "BOTTOMRIGHT", 0, -12)
        end
    end
    local diffs, old = LO.Diffs(x)
    while #diffs > MAX_STATS do table.remove(diffs) end
    compare.new.icon:SetTexture(x.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    compare.new.name:SetText(LO.Name(x))
    compare.new.sub:SetText(LO.Kind(x))
    compare.new:Stats(diffs)
    -- (ce que tu portes à cette place)
    local mine = old and old.id and LO.Line({ id = old.id })
    compare.old:SetShown(x.gear == true)
    compare.old.icon:SetShown(mine ~= nil and mine ~= false)
    if mine then compare.old.icon:SetTexture(mine.icon or "Interface\\Icons\\INV_Misc_QuestionMark") end
    compare.old.name:SetText(mine and LO.Name(mine) or L.GEAR_VS_NONE)
    compare.old.sub:SetText(mine and LO.Kind({ e = { id = old.id } }) or "")
    local worn = {}
    for k, v in pairs(mine and old.link and ns.GearGoal.Stats(old.link) or {}) do
        if type(_G[k]) == "string" and tonumber(v) and #worn < MAX_STATS then
            v = math.floor(v * 10 + 0.5) / 10
            worn[#worn + 1] = { text = _G[k], value = v == math.floor(v) and ("%d"):format(v) or (("%.1f"):format(v):gsub("%.", L.GEAR_DECIMAL)) }
        end
    end
    table.sort(worn, function(a, b) return a.text < b.text end)
    compare.old:Stats(worn)
    compare.gain:SetText(x.gain and ns.GearGoal.Pct(x.gain) or "")
    if x.up then compare.gain:SetTextColor(0.25, 1, 0.25) else compare.gain:SetTextColor(UI.RGB("textDim")) end
    compare.says:SetText(x.owned and L.DUNGEON_LOOT_OWNED or x.up and L.DG_BETTER_SPEC or x.gain and L.DG_NOT_BETTER
        or x.gear and L.DG_NOT_FOR_YOU or L.DG_NOT_GEAR)
    compare.from:SetText(L.DG_DROPPED_BY:format(x.e.boss))
    compare:Place()
    compare:Show()
end

---------------------------------------------------------------------------
-- Dessiner
---------------------------------------------------------------------------
function DP.Reveal() if root_ then root_.list:Reveal(Selected()) end end

Fill = function()
    if not (root_ and root_:IsShown()) then return end
    local f = root_
    local d = At()
    local pad = ns.PadUI() and DP.Focused()
    local fw = f:GetWidth() or 0
    if fw < 100 then fw = 384 end
    f.body:SetWidth(fw - 20)
    -- (la liste)
    wipe(rows)
    local v = View()
    if v == "choose" then ListChoose()
    elseif v == "quest" then ListQuest(d)
    elseif v == "map" then ListBosses(d)
    elseif v == "loot" then ListLoot(d)
    else ListQuests(d) end
    v = View()
    Choose(sel[v])
    f.list:Paint(rows, sel[v], fw - 20)
    -- (en haut)
    f.title:SetTextColor(1, 0.82, 0)
    f.title:SetText(v == "choose" and L.DUNGEON_PICK or d.name)
    f.sub:SetText(v == "choose" and L.DG_YOUR_LEVEL:format(UnitLevel("player") or 1)
        or DL.Join(L.DG_LEVELS:format(DL.Levels(d)), DL.Where(d)))
    f.change:SetShown(d ~= nil)
    Fit(f.change, v == "choose" and L.DUNGEON_BACK or L.DG_CHANGE, pad)
    f.change:SetWidth(math.ceil(TextW(f.change:GetFontString())) + (pad and 40 or 22))
    local y = 44
    local tabs = v ~= "choose"
    f.lb:SetShown(tabs and pad)
    f.rb:SetShown(tabs and pad)
    local left = pad and 28 or 2
    local w = math.floor((fw - 2 * left - 8) / #TABS)
    for i, b in ipairs(f.tabs) do
        b:SetShown(tabs)
        b:SetSelected(b.key == tab)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", f, "TOPLEFT", left + (i - 1) * (w + 4), -y)
        b:SetWidth(w)
    end
    f.lb:ClearAllPoints()
    f.lb:SetPoint("TOPLEFT", 4, -(y + 6))
    f.rb:ClearAllPoints()
    f.rb:SetPoint("TOPRIGHT", -4, -(y + 6))
    f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(tabs and TOP or 48))
    -- (en bas : A, Y, View, ceux qui servent)
    local open, go, more = OpenLabel(), GoLabel(), MoreLabel()
    if Selected() and Selected().go then open = nil end
    -- (dans les quêtes, « Passer » se fait dans la quête ouverte, ou par View)
    if v == "quests" and open and go and more == "PATH_SKIP" then more = nil end
    local shown = {}
    f.go:SetShown(go ~= nil)
    f.open:SetShown(open ~= nil)
    f.more:SetShown(more ~= nil)
    if go and (v == "quests" or v == "quest") then shown[#shown + 1] = { f.go, go } end
    if open then shown[#shown + 1] = { f.open, open } end
    if more then shown[#shown + 1] = { f.more, more } end
    if go and not (v == "quests" or v == "quest") then
        if #shown < 2 then shown[#shown + 1] = { f.go, go } else f.go:Hide() end
    end
    local bw = #shown > 0 and math.floor((fw - 8 - (#shown - 1) * 6) / #shown) or 0
    for i, s in ipairs(shown) do
        s[1]:ClearAllPoints()
        s[1]:SetPoint("BOTTOMLEFT", 4 + (i - 1) * (bw + 6), 5)
        s[1]:SetWidth(bw)
        Fit(s[1], L[s[2]], pad)
    end
    f.sep:SetShown(#shown > 0)
    Compare(v == "loot" and (Selected() or {}).x or nil)
end

---------------------------------------------------------------------------
-- Logé par le panneau (UI/QuestPanel.lua)
---------------------------------------------------------------------------
function DP.Attach(parent)
    if not parent then return end
    Build()
    if host == parent and root_:IsShown() then
        Fill()
        return
    end
    host = parent
    root_:SetParent(parent)
    root_:ClearAllPoints()
    root_:SetAllPoints(parent)
    root_:SetFrameStrata(parent:GetFrameStrata())
    root_:SetFrameLevel(parent:GetFrameLevel() + 2)
    root_:Show()
    Fill()
    root_.scroll:ToTop()
    DP.Reveal()
end

function DP.Detach(parent)
    if not root_ or not host or (parent and parent ~= host) then return end
    host = nil
    root_:Hide()
    root_:SetParent(UIParent)
    root_:ClearAllPoints()
    -- (tes quêtes, ta route par-dessus : le plan du donjon se referme avec)
    if tab ~= "quests" then
        tab = "quests"
        if Plan().Shown() then ns.DungeonView.Close(true) end
    end
    if compare then compare:Hide() end
end

function DP.Shown() return root_ ~= nil and root_:IsShown() end
function DP.Refresh() Fill() end

-- Le plan de ce donjon a-t-il ce panneau pour lui ? (Layers/DungeonView.lua)
function DP.Hosts(mapID)
    if not (root_ and host and root_:IsVisible()) or tab == "quests" or mode then return false end
    local d = At()
    return d ~= nil and d.mapID == mapID
end

-- Le plan d'un donjon s'ouvre : ce panneau devient le sien
function DP.Welcome(inst)
    local QP = ns.QuestPanel
    if not (QP and QP.Shown() and D() and D().Find(inst[1])) then return end
    mode = nil
    if tab == "quests" then tab, lootBoss = "map", nil end
    local d = DG().Chosen()
    local mine = d and d.mapID == inst[1] and ns.Goals and ns.Goals.Active() == "dungeon"
    QP.Peek(not mine and inst[1] or nil)
    kept.map = nil
    Repaint()
end

-- Quitter un donjon qu'on regardait : le panneau revient à ce qu'il montrait
function DP.Leave()
    tab, mode = "quests", nil
    if Plan().Shown() then ns.DungeonView.Close(true) end
    ns.QuestPanel.Peek(nil)
end

-- La ligne choisie, pour la manette (RT y entre)
function DP.First()
    return root_ and root_.list:First(sel[View()]) or nil
end

-- (la manette dans le Donjon : le panneau a la manette et le montre)
function DP.Focused()
    local QP = ns.QuestPanel
    return DP.Shown() and QP ~= nil and QP.DungeonFocused ~= nil and QP.DungeonFocused()
end

P.DefineContext("dungeonpanel", 53, function() return DP.Focused() end, "window")
P.SetAction("dungeonpanel", "PAD1", DP.Open, OpenLabel)
P.SetAction("dungeonpanel", "PAD4", DP.Go, GoLabel)
P.SetAction("dungeonpanel", "PADBACK", DP.More, MoreLabel)
P.SetAction("dungeonpanel", "PADFORWARD", DP.Change, function() return At() and "DG_CHANGE_HINT" or nil end)
P.SetAction("dungeonpanel", "PADLSHOULDER", function() DP.StepTab(-1) end)
P.SetAction("dungeonpanel", "PADRSHOULDER", function() DP.StepTab(1) end, function() return View() ~= "choose" and "HINT_TABS" or nil end)
P.SetAction("dungeonpanel", "PADDLEFT", function() if Floors() then Plan().Floor(-1) else F.Move(-1, 0) end end)
P.SetAction("dungeonpanel", "PADDRIGHT", function() if Floors() then Plan().Floor(1) else F.Move(1, 0) end end,
    function() return Floors() and "HINT_FLOORS" or "HINT_MOVE" end)
P.SetAction("dungeonpanel", "PADLTRIGGER", function() if ns.GoalPicker then ns.GoalPicker.Open() end end, "HINT_GOAL")
P.SetAction("dungeonpanel", "PADRTRIGGER", function() ns.QuestPanel.PadMenu() end, function() return View() == "map" and "DG_TO_PLAN" or "HINT_BACK_MAP" end)
P.SetAction("dungeonpanel", "PAD3", ns.PadMapSize, ns.PadMapSizeHint)
P.SetAction("dungeonpanel", "PAD2", DP.Back, BackLabel)
F.WINDOW_CONTEXTS.dungeonpanel = true

-- (ce qui change le contenu : le chemin, le journal, le donjon choisi, la zone)
local soon = false
local function Soon()
    if soon or not DP.Shown() then return end
    soon = true
    C_Timer.After(0.2, function()
        soon = false
        Fill()
    end)
end
for _, e in ipairs({ "PATH", "GOAL", "GOAL_STEPS", "DUNGEON_GOAL", "DUNGEON_KILLS", "DUNGEON_LOOT", "QUESTS_CHANGED", "TRAVEL", "OPTIONS", "THEME", "CONTEXT" }) do
    ns.On(e, Soon)
end
local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LEVEL_UP", "GROUP_ROSTER_UPDATE", "ZONE_CHANGED_NEW_AREA" }) do events:RegisterEvent(e) end
events:SetScript("OnEvent", Soon)

-- (un boss visé sur le plan : sa ligne)
ns.On("DUNGEON_BOSS", function(name) if DP.Shown() and name then DP.PickBoss(name) end end)

-- (le plan refermé, un clic droit ou son bouton : retour aux quêtes, ou à ce
-- que le panneau montrait avant)
ns.On("DUNGEON_VIEW", function(on)
    if on or tab == "quests" then return end
    tab, mode = "quests", nil
    if ns.QuestPanel.Peeked() then ns.QuestPanel.Peek(nil) end
    if DP.Shown() then Repaint() end
end)
ns.On("MAP_HIDE", function()
    tab, mode, lootBoss = "quests", nil, nil
    if ns.QuestPanel.Peeked() then ns.QuestPanel.Peek(nil) end
end)

-- (la taille du texte a changé, 2.3.6 : les lignes se remettent en page)
ns.On("TEXT_SIZE", function() Fill() end)
