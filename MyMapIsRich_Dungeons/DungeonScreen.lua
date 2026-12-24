-- L'écran Donjon (1.15.0, maquette « Donjon ») : préparer un donjon. Depuis la
-- 2.7.0, une page de la fenêtre de l'addon (Objectifs › Donjon ; les écrans
-- d'objectif : ns.ObjectiveScreens, plus bas), trois colonnes et la barre
-- d'action en bas (suivre ce donjon, y aller, arrêter).
--   1 · Ce que tu vises      les donjons à ta portée (par niveau, leur zone, tes
--                            quêtes, conseillé / loin / plus tard / trop bas),
--                            qui défilent ; Tous les donjons y ajoute les autres
--                            (2.8.1) ; le donjon choisi : sa zone, ses niveaux,
--                            ses quêtes en clair
--   2 · Ce qu'il faut réunir avant d'entrer (MyMapIsRich_Dungeons/Dungeon.lua, DG.Ready : le
--                            niveau conseillé, les chaînes, les quêtes à prendre,
--                            le groupe) ; toutes les quêtes du donjon (LT / RT :
--                            à faire, toutes), qui défilent, leur état
--   3 · Où la prendre, comment y aller
--                            la quête choisie : son donneur, pourquoi, sa chaîne,
--                            le trajet ; Cette quête au chemin (View), La carte du
--                            donjon (A)
--   la barre d'action        (OS.Bar, 2.7.0) Suivre ce donjon (Menu) en fait ton
--                            objectif Donjon, dont le chemin suit les étapes (la
--                            chaîne, les quêtes à prendre, l'entrée) ; Juste
--                            l'entrée (2.8.1) le suit sans ses quêtes ; suivi :
--                            Avec ses quêtes / Juste l'entrée, Y aller (X),
--                            l'entrée sur la carte (Y), Arrêter
-- Le butin est dans la carte du donjon (onglet Butin, 2.5.0) ; l'addon ne monte pas ton groupe.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local P = ns.Pad
local F = ns.Focus
local OS = ns.ObjectiveScreens   -- (UI/ObjectiveScreens.lua, au cœur)

---------------------------------------------------------------------------
-- L'écran Donjon
---------------------------------------------------------------------------
local DS = {}
ns.DungeonScreen = DS

local W, H = OS.W, OS.H
local COL1, COL2, COL3 = 300, 440, 484
local GAP = 12
local TOP = 0
local SEC_H = OS.COL_H
local LIST_ROWS = 5           -- les donjons qu'on voit avant de faire défiler
local ROW_H = 48               -- (une ligne de donjon : 44, et 4 d'écart)
local OTHERS_H = 24            -- (l'étiquette « Les autres donjons »)
local QUEST_H = 49             -- (une ligne de quête : 46, et 3 d'écart)
local MAX_PRE = 6              -- lignes d'« Avant d'entrer », celle qui compte les autres comprise
local MAX_CHAIN = 5            -- quêtes d'une chaîne montrées
local KIND_COLORS = { walk = { 1, 0.82, 0 }, flight = { 0.18, 0.42, 0.88 }, boat = { 0.35, 0.62, 1 },
    zeppelin = { 1, 0.38, 0.32 }, portal = { 0.75, 0.45, 1 }, tram = { 0.65, 0.72, 0.8 }, teleport = { 0.45, 0.85, 1 } }
local STATUS = {
    log = { "DG_Q_LOG", { 0.25, 1, 0.25 } },
    offer = { "DG_Q_OFFER", { 1, 0.82, 0 } },
    lock = { "DG_Q_CHAIN", { 1, 0.5, 0.25 } },
    done = { "DG_Q_DONE", { 0.55, 0.52, 0.47 } },
    closed = { "DG_Q_CLOSED", { 0.55, 0.52, 0.47 } },
}
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t"

local win
local dungeons = {}          -- les donjons montrés (colonne 1)
local dSel = 1               -- le donjon choisi dans la liste
local quests = {}            -- les quêtes montrées (colonne 2)
local qSel = 1               -- la quête choisie
local showAll = false        -- LT / RT : à faire, ou toutes
local pinnedID               -- le donjon demandé à l'ouverture (la carte d'un donjon), gardé en tête : son mapID
local expanded = false       -- « Tous les donjons » : les autres, après ceux à ta portée (2.8.1)
local top = 0                -- combien de donjons avant les autres (le choisi, ceux à ta portée)
local others = 0             -- combien d'autres donjons « Tous les donjons » ajoute
local dRows, qRows, preRows, chainRows = {}, {}, {}, {}

local function D() return ns.DungeonPlan end
local function Level() return UnitLevel("player") or 1 end

local function LevelColor(lo)
    local level = Level()
    local d = (lo or level) - level
    if d <= -3 then return 0.25, 0.75, 0.25 end
    if d <= 2 then return 1, 1, 0 end
    if d <= 4 then return 1, 0.5, 0.25 end
    return 1, 0.31, 0.31
end

-- Une section : le fond des panneaux, sa barre de titre en or
local function Section(x, w, title)
    local s = CreateFrame("Frame", nil, win)
    s:SetPoint("TOPLEFT", win, "TOPLEFT", x, -TOP)
    s:SetSize(w, SEC_H)
    s.bg = s:CreateTexture(nil, "BACKGROUND")
    s.bg:SetAllPoints()
    UI.Fade(s.bg, "VERTICAL", "panelBottom", 0.97, "panelTop", 0.97)
    UI.Border(s, "panelEdge", 1)
    s.bar = s:CreateTexture(nil, "BORDER")
    s.bar:SetPoint("TOPLEFT", 3, -3)
    s.bar:SetPoint("TOPRIGHT", -3, -3)
    s.bar:SetHeight(30)
    UI.Fade(s.bar, "VERTICAL", "headerBottom", 0.95, "headerTop", 0.95)
    s.title = UI.Text(s, "GameFontNormal", title)
    s.title:SetPoint("TOPLEFT", 15, -11)
    s.side = UI.DimText(s, "")
    s.side:SetPoint("TOPRIGHT", -15, -12)
    s.title:SetPoint("RIGHT", s.side, "LEFT", -8, 0)
    s.title:SetJustifyH("LEFT")
    s.title:SetWordWrap(false)
    return s
end

-- Un bouton de liste (un donjon, une quête) : fond, liseré d'or quand choisi
local function ListButton(parent, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(h)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    UI.Fade(b.bg, "VERTICAL", "panelBottom", 1, "panelTop", 1)
    b.edge = UI.Border(b, "panelEdge", 1)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.07)
    function b:SetSelected(on)
        if on then self.edge:SetColor(1, 0.82, 0, 1) else self.edge:SetColor("panelEdge", 1) end
    end
    return b
end

---------------------------------------------------------------------------
-- Ce qu'il montre
---------------------------------------------------------------------------
-- À ta portée : de quelques niveaux sous toi à quelques niveaux au-dessus
local function InReach(d, level)
    return d.lo ~= nil and (d.hi or d.lo) >= level - 3 and d.lo <= level + 10
end

-- Les donjons montrés : le demandé en tête, puis celui que tu suis s'il n'est
-- pas à ta portée, puis tous ceux à ta portée (pas les raids) ; déplié
-- (« Tous les donjons »), les autres ensuite, par niveau
local function Collect()
    wipe(dungeons)
    top, others = 0, 0
    if not D() then return end
    local level = Level()
    -- (par leur mapID : les tables de DungeonData sont refaites à chaque quête
    -- prise ou rendue et à chaque niveau, DungeonData.Forget)
    local seen = {}
    local function Add(d)
        if d and not seen[d.mapID] then
            seen[d.mapID] = true
            dungeons[#dungeons + 1] = d
        end
    end
    Add(pinnedID and D().Find(pinnedID))
    local chosen = ns.DungeonGoal and ns.DungeonGoal.Chosen()
    if chosen and not chosen.raid and not InReach(chosen, level) then Add(chosen) end
    for _, d in ipairs(D().List()) do
        if not d.raid and InReach(d, level) then Add(d) end
    end
    top = #dungeons
    for _, d in ipairs(D().List()) do
        if not d.raid and d.lo and not seen[d.mapID] then
            others = others + 1
            if expanded then Add(d) end
        end
    end
end

local function Selected() return dungeons[dSel] end

local function Note(d)
    local level = Level()
    local parts = {}
    local _, zone = D().Away(d)
    if zone then parts[#parts + 1] = zone end
    parts[#parts + 1] = L.DG_N_QUESTS:format(D().Counts(d).mine)
    if d.lo and d.lo > level + 3 then
        parts[#parts + 1] = L.DG_LATER
    elseif (d.hi or d.lo or level) < level - 3 then
        parts[#parts + 1] = L.DG_LOW
    else
        local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
        local _, _, p = D().Entrance(d)
        if here and p and p.cont ~= here.cont then parts[#parts + 1] = L.DG_FAR end
    end
    return table.concat(parts, ns.SEP)
end

-- Les quêtes du donjon choisi (à faire, ou toutes) : { e, status, road (pas
-- encore pour toi), point et kind (au journal, à finir ou à rendre hors du
-- donjon : comme le panneau de la carte et le suivi, DG.LogState), inside (elle
-- se prend dans le donjon) }
local function CollectQuests(d)
    wipe(quests)
    if not d then return end
    for _, e in ipairs(D().Quests(d).list) do
        local DG = ns.DungeonGoal
        local q = { e = e, status = e.status }
        if e.status == "lock" then
            q.road = D().Road(e.id)
            if q.road.status == "closed" then q.status = "closed" end
        elseif e.status == "log" and DG then
            q.point, q.kind = DG.LogState(e.id, d)
        elseif e.status == "offer" and DG then
            q.inside = DG.TakenInside(e, d)
        end
        if showAll or (q.status ~= "done" and q.status ~= "closed") then quests[#quests + 1] = q end
    end
end

-- Sous le titre d'une quête : où la prendre, la finir ou la rendre
local function GiverText(q)
    local DN, e = ns.Dungeons, q.e
    if q.point then
        local parts = { q.kind == "turnin" and L.GUIDE_STEP_TURNIN or L.GUIDE_DG_STEP_FINISH }
        parts[#parts + 1] = q.point.name
        parts[#parts + 1] = ns.TravelPlanner and ns.TravelPlanner.ZoneName(q.point)
        return table.concat(parts, ns.SEP)
    end
    if q.status == "log" then return L.DG_Q_IN_LOG_WHERE end
    local name = e.giver and ns.Quests.Db.Name(e.giver) or ""
    local zone = DN and DN.GiverZone and DN.GiverZone(e)
    return zone and (name .. ns.SEP .. zone) or name
end

-- L'étiquette d'une quête, et sa couleur
local function StatusTag(q)
    local st = STATUS[q.status] or STATUS.offer
    local text = L[st[1]]
    if q.kind == "turnin" then
        text = L.GUIDE_DG_READY
    elseif q.status == "lock" and #q.road.quests == 0 then
        -- (pas de chaîne : il te manque le niveau)
        text = q.road.level and L.GUIDE_DG_LEVEL:format(q.road.level) or L.GUIDE_DG_L_LOCK
    end
    return text, st[2]
end

-- Pourquoi elle est là, et quoi en faire
local function WhyText(q)
    local road = q.road
    if q.status == "log" then
        return q.kind == "turnin" and L.DG_WHY_TURNIN or q.point and L.DG_WHY_OUTSIDE or L.DG_WHY_LOG
    elseif q.status == "offer" then
        return q.inside and L.DG_WHY_INSIDE or L.DG_WHY_OFFER
    elseif q.status == "done" then
        return L.DG_WHY_DONE
    elseif q.status == "closed" then
        return road and road.why or L.DG_WHY_CLOSED
    elseif road and #road.quests == 0 then
        return road.level and L.GUIDE_DG_WHY_LEVEL:format(road.level, Level()) or q.e.why or ""
    end
    return road and road.level and L.DG_WHY_LEVEL:format(road.level) or L.DG_WHY_CHAIN
end

---------------------------------------------------------------------------
-- Les colonnes
---------------------------------------------------------------------------
-- (la place d'une ligne dans la liste : les autres donjons après leur étiquette)
local scrollToSel = false    -- (DS.Open : la liste défile jusqu'au donjon choisi)
local function RowY(i)
    local y = (i - 1) * ROW_H
    if i > top then y = y + OTHERS_H end
    return y
end

local function FillDungeons(s)
    for _, b in ipairs(dRows) do b:Hide() end
    local list = s.list.child
    -- (rien à ta portée : la phrase en gris, la liste dessous)
    s.empty:SetShown(top == 0)
    local listTop = 62
    if top == 0 then listTop = 64 + math.ceil(s.empty:GetStringHeight()) + 10 end
    local contentH = #dungeons > 0 and (RowY(#dungeons) + ROW_H - 4) or 0
    local listH = math.min(contentH, LIST_ROWS * ROW_H - 4)
    local scrolls = contentH > listH + 0.5
    -- (la barre de défilement prend 12 px à droite, seulement quand il le faut)
    local listW = COL1 - 20 - (scrolls and 12 or 0)
    s.list:ClearAllPoints()
    s.list:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -listTop)
    s.list:SetSize(listW, math.max(1, listH))
    list:SetSize(listW, math.max(1, contentH))
    s.list:SetShown(#dungeons > 0)
    -- (sa barre est posée sur la colonne, pas sur la liste : cachée avec elle)
    if s.list.bar then s.list.bar:SetShown(#dungeons > 0 and scrolls) end
    s.others:ClearAllPoints()
    s.others:SetPoint("TOPLEFT", list, "TOPLEFT", 2, -(top * ROW_H + 6))
    s.others:SetShown(expanded and #dungeons > top)
    for i, d in ipairs(dungeons) do
        local b = dRows[i]
        if not b then
            b = ListButton(list, 44)
            b.name = UI.Text(b, "GameFontHighlight")
            b.name:SetPoint("TOPLEFT", 10, -7)
            b.lvl = UI.Text(b, "GameFontHighlightSmall")
            b.lvl:SetPoint("TOPRIGHT", -10, -8)
            b.name:SetPoint("RIGHT", b.lvl, "LEFT", -6, 0)
            b.name:SetJustifyH("LEFT")
            b.name:SetWordWrap(false)
            b.note = UI.DimText(b, "")
            b.note:SetPoint("TOPLEFT", 10, -25)
            b.note:SetPoint("RIGHT", b, "RIGHT", -10, 0)
            b.note:SetJustifyH("LEFT")
            b.note:SetWordWrap(false)
            b:SetScript("OnClick", function(self)
                dSel, qSel = self.index, 1
                DS.Refresh()
            end)
            b:SetScript("OnEnter", function(self)
                if F.PadEnter and F.PadEnter(self) and dSel ~= self.index then
                    dSel, qSel = self.index, 1
                    DS.Refresh()
                end
            end)
            dRows[i] = b
        end
        b.index = i
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -RowY(i))
        b:SetPoint("RIGHT", list, "RIGHT", 0, 0)
        b.name:SetText(d.name)
        b.lvl:SetText((d.lo or "?") .. "-" .. (d.hi or d.lo or "?"))
        b.lvl:SetTextColor(LevelColor(d.lo))
        b.note:SetText(Note(d))
        b:SetSelected(i == dSel)
        b:Show()
    end
    if s.list.ToTop and not scrolls then s.list:ToTop() end
    -- (à l'ouverture : le donjon choisi en vue, même au-delà des lignes visibles ;
    -- l'image suivante, quand la liste connaît sa nouvelle hauteur)
    if scrollToSel then
        scrollToSel = false
        if scrolls then
            local y = RowY(dSel)
            local target = (y + ROW_H > listH) and math.max(0, math.min(y, contentH - listH)) or 0
            local scroll = s.list
            C_Timer.After(0, function()
                if scroll:IsVisible() then scroll:SetVerticalScroll(target) end
            end)
        end
    end
    -- (sous la liste : Tous les donjons, ou Seulement ceux à ta portée)
    local y = listTop + (#dungeons > 0 and listH + 6 or 0)
    if others > 0 then
        s.more:ClearAllPoints()
        s.more:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -y)
        s.more:SetPoint("RIGHT", s, "RIGHT", -10, 0)
        s.more:SetText(expanded and L.DG_SHOW_REACH or L.DG_SHOW_ALL:format(others))
        s.more:Show()
        y = y + 30 + 8
    else
        s.more:Hide()
        y = y + 2
    end
    -- (le donjon choisi : sa zone, ses niveaux, ses quêtes en clair)
    local d = Selected()
    s.well:ClearAllPoints()
    s.well:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -y)
    s.well:SetPoint("RIGHT", s, "RIGHT", -10, 0)
    if d then
        s.well.name:SetText(d.name)
        local secs, zone = D().Away(d)
        s.well.desc:SetText(L.DG_DESC:format(zone or "?", d.lo or 0, d.hi or d.lo or 0,
            ns.RouteHud and secs and ns.RouteHud.Duration(secs) or "?"))
        local c = D().Counts(d)
        s.well.count:SetText(L.DG_COUNTS:format(c.mine, c.log, c.offer, c.lock))
        s.well:SetHeight(12 + 16 + 4 + math.ceil(s.well.desc:GetStringHeight()) + 8 + math.ceil(s.well.count:GetStringHeight()) + 12)
        s.well:Show()
    else
        s.well:Hide()
    end
end

local function FillNeeds(s)
    local d = Selected()
    for _, r in ipairs(preRows) do r:Hide() end
    for _, b in ipairs(qRows) do b:Hide() end
    if not d then
        s.side:SetText("")
        s.preWell:Hide()
        return
    end
    -- (avant d'entrer)
    local list = ns.DungeonGoal and ns.DungeonGoal.Ready(d) or {}
    -- (tout compte, même ce que la place ne montre pas ; pas ce qui se prend une fois dedans)
    local todo = 0
    for _, p in ipairs(list) do
        if not p.ok and not p.inside then todo = todo + 1 end
    end
    local n = math.min(MAX_PRE, #list)
    local more = #list > MAX_PRE and #list - MAX_PRE + 1 or 0
    for i = 1, n do
        local p = list[i]
        if more > 0 and i == n then p = { more = true, text = L.CRAFT_MORE:format(more) } end
        local r = preRows[i]
        if not r then
            r = CreateFrame("Frame", nil, s.preWell)
            r:SetHeight(28)
            r:SetPoint("TOPLEFT", s.preWell, "TOPLEFT", 10, -(4 + (i - 1) * 28))
            r:SetPoint("RIGHT", s.preWell, "RIGHT", -10, 0)
            r.mark = UI.Text(r, "GameFontHighlight")
            r.mark:SetPoint("LEFT", 0, 0)
            r.mark:SetWidth(14)
            r.state = UI.Text(r, "GameFontHighlightSmall")
            r.state:SetPoint("RIGHT", 0, 0)
            r.text = UI.Text(r, "GameFontHighlightSmall")
            r.text:SetPoint("LEFT", 22, 0)
            r.text:SetPoint("RIGHT", r.state, "LEFT", -8, 0)
            r.text:SetJustifyH("LEFT")
            r.text:SetWordWrap(false)
            preRows[i] = r
        end
        local cr, cg, cb = 1, 0.82, 0
        if p.ok then cr, cg, cb = 0.25, 1, 0.25 elseif i == 1 then cr, cg, cb = 1, 0.5, 0.25 end
        if p.more then cr, cg, cb = 0.6, 0.6, 0.6 end
        r.mark:SetText(p.more and "" or p.ok and CHECK or (i == 1 and "!" or ns.DOT))
        r.mark:SetTextColor(cr, cg, cb)
        r.text:SetText(p.text)
        r.state:SetText(p.state or "")
        r.state:SetTextColor(cr, cg, cb)
        r:Show()
    end
    -- (juste l'entrée : les quêtes restent listées, mais ne comptent pas)
    local direct = ns.DungeonGoal and ns.DungeonGoal.Direct(d)
    s.side:SetText(direct and L.DG_DIRECT_SIDE or L.DG_TODO:format(todo))
    s.preWell:SetHeight(8 + n * 28)
    s.preWell:Show()
    -- (toutes les quêtes du donjon)
    local y = 70 + 8 + n * 28 + 14
    s.qLabel:ClearAllPoints()
    s.qLabel:SetPoint("TOPLEFT", s, "TOPLEFT", 14, -y)
    s.qFilter:ClearAllPoints()
    s.qFilter:SetPoint("TOPRIGHT", s, "TOPRIGHT", -14, -y)
    s.qFilter:SetText(showAll and L.DG_FILTER_ALL or L.DG_FILTER_TODO)
    y = y + 18
    -- (toutes, dans la place qui reste au-dessus du pied : au-delà, la liste défile)
    local child = s.list.child
    local contentH = math.max(0, #quests * QUEST_H - 3)
    local listH = math.max(1, math.min(contentH, SEC_H - 36 - y))
    local scrolls = contentH > listH + 0.5
    local listW = COL2 - 20 - (scrolls and 12 or 0)
    s.list:ClearAllPoints()
    s.list:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -y)
    s.list:SetSize(listW, listH)
    child:SetSize(listW, math.max(1, contentH))
    s.list:SetShown(#quests > 0)
    -- (sa barre est posée sur la colonne : cachée avec elle)
    if s.list.bar then s.list.bar:SetShown(scrolls) end
    -- (un autre donjon, un autre filtre : du début)
    local listKey = d.mapID .. (showAll and "+" or "")
    if s.listKey ~= listKey or not scrolls then s.list:ToTop() end
    s.listKey = listKey
    for i, q in ipairs(quests) do
        local b = qRows[i]
        if not b then
            b = ListButton(child, 46)
            b.lvl = UI.Text(b, "GameFontHighlightSmall")
            b.lvl:SetPoint("LEFT", 10, 0)
            b.lvl:SetWidth(32)
            b.lvl:SetJustifyH("LEFT")
            b.tag = UI.Tag(b, "")
            b.tag:SetPoint("RIGHT", -10, 0)
            b.title = UI.Text(b, "GameFontHighlight")
            b.title:SetPoint("TOPLEFT", 46, -8)
            b.title:SetPoint("RIGHT", b.tag, "LEFT", -8, 0)
            b.title:SetJustifyH("LEFT")
            b.title:SetWordWrap(false)
            b.giver = UI.DimText(b, "")
            b.giver:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -3)
            b.giver:SetPoint("RIGHT", b.tag, "LEFT", -8, 0)
            b.giver:SetJustifyH("LEFT")
            b.giver:SetWordWrap(false)
            b:SetScript("OnClick", function(self)
                qSel = self.index
                DS.Refresh()
            end)
            b:SetScript("OnEnter", function(self)
                if F.PadEnter and F.PadEnter(self) and qSel ~= self.index then
                    qSel = self.index
                    DS.Refresh()
                end
            end)
            qRows[i] = b
        end
        b.index = i
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -(i - 1) * QUEST_H)
        b:SetPoint("RIGHT", child, "RIGHT", 0, 0)
        local e = q.e
        b.lvl:SetText("[" .. (e.level or "?") .. "]")
        b.lvl:SetTextColor(LevelColor(e.level))
        b.title:SetText(e.name)
        b.giver:SetText(GiverText(q))
        local tag, tc = StatusTag(q)
        b.tag:SetText(tag)
        b.tag.text:SetTextColor(tc[1], tc[2], tc[3])
        b:SetSelected(i == qSel)
        b:Show()
    end
    s.qEmpty:ClearAllPoints()
    s.qEmpty:SetPoint("TOPLEFT", s, "TOPLEFT", 16, -y)
    s.qEmpty:SetShown(#quests == 0)
end

local function SelectedQuest() return quests[qSel] end

-- Où mène la quête choisie : là où la finir ou la rendre, son donneur, sinon l'entrée
local function TargetPoint(q, d)
    local DN = ns.Dungeons
    if q and q.point then return q.point end
    if q and q.status ~= "log" and q.status ~= "done" then
        local p = DN and DN.GiverPoint and DN.GiverPoint(q.e)
        if p then return p end
    end
    -- (trois valeurs : pas de « d and Entrance(d) », qui n'en garde qu'une)
    if not d then return nil end
    local _, _, p = D().Entrance(d)
    return p
end

local function FillWhere(s)
    local d = Selected()
    local q = SelectedQuest()
    for _, r in ipairs(chainRows) do r:Hide() end
    for _, g in ipairs(s.legs) do g:Hide() end
    s.chainLabel:Hide()
    s.chainMore:Hide()
    s.legsLabel:Hide()
    if not (d and q) then
        s.qTitle:SetText(d and d.name or "")
        s.qGiver:SetText("")
        s.qWhy:SetText(d and L.DG_NO_QUEST or "")
    else
        local e = q.e
        s.qTitle:SetText(e.name)
        s.qGiver:SetText(GiverText(q))
        s.qWhy:SetText(WhyText(q))
    end
    local y = 44 + 22 + 16 + math.ceil(s.qWhy:GetStringHeight()) + 10
    -- (la chaîne avant)
    local road = q and q.road
    if road and road.status == "lock" and #road.quests > 0 then
        s.chainLabel:ClearAllPoints()
        s.chainLabel:SetPoint("TOPLEFT", s, "TOPLEFT", 14, -y)
        s.chainLabel:SetText(UI.Upper(L.DG_CHAIN:format(#road.quests)))
        s.chainLabel:Show()
        y = y + 18
        for i, x in ipairs(road.quests) do
            if i > MAX_CHAIN then break end
            local r = chainRows[i]
            if not r then
                r = CreateFrame("Frame", nil, s)
                r:SetHeight(28)
                r.ring = UI.Disc(r, 20, "ARTWORK", 0)
                r.ring:ClearAllPoints()
                r.ring:SetPoint("LEFT", 0, 0)
                r.ring:SetColorTexture(1, 1, 1, 1)
                r.hole = UI.Disc(r, 18, "ARTWORK", 1)
                r.hole:ClearAllPoints()
                r.hole:SetPoint("CENTER", r.ring, "CENTER")
                r.hole:SetColorTexture(0.06, 0.05, 0.04, 1)
                r.n = UI.Text(r, "GameFontNormalSmall")
                r.n:SetPoint("CENTER", r.ring, "CENTER")
                r.text = UI.Text(r, "GameFontHighlightSmall")
                r.text:SetPoint("LEFT", r.ring, "RIGHT", 8, 0)
                r.text:SetPoint("RIGHT", r, "RIGHT", 0, 0)
                r.text:SetJustifyH("LEFT")
                r.text:SetWordWrap(false)
                chainRows[i] = r
            end
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", s, "TOPLEFT", 12, -y)
            r:SetPoint("RIGHT", s, "RIGHT", -12, 0)
            r.ring:SetVertexColor(x.inLog and 0.25 or 1, x.inLog and 1 or 0.82, x.inLog and 0.25 or 0, 1)
            r.n:SetText(x.inLog and "" or tostring(i))
            r.n:SetTextColor(1, 0.82, 0)
            r.text:SetText((x.inLog and (CHECK .. " ") or "") .. ns.Quests.Db.Title(x.id))
            r:Show()
            y = y + 30
        end
        if #road.quests > MAX_CHAIN then
            s.chainMore:ClearAllPoints()
            s.chainMore:SetPoint("TOPLEFT", s, "TOPLEFT", 40, -(y + 2))
            s.chainMore:SetText(L.CRAFT_MORE:format(#road.quests - MAX_CHAIN))
            s.chainMore:Show()
            y = y + 20
        end
    end
    -- (comment y aller : le trajet jusqu'au donneur, ou jusqu'à l'entrée)
    local point = d and TargetPoint(q, d)
    local p = point and ns.Travel and ns.Travel.Preview and ns.Travel.Preview(point)
    if p and p.legs and #p.legs > 0 then
        s.legsLabel:ClearAllPoints()
        s.legsLabel:SetPoint("TOPLEFT", s, "TOPLEFT", 14, -(y + 8))
        s.legsLabel:SetText(UI.Upper(L.LEVEL_HOW_TO_GO:format(ns.RouteHud and ns.RouteHud.Duration(p.secs) or "")))
        s.legsLabel:Show()
        y = y + 8 + 18
        local total = 0
        for _, leg in ipairs(p.legs) do total = total + math.max(1, leg.secs or 1) end
        local width = COL3 - 28 - (#p.legs - 1) * 3
        local x = 14
        for k, leg in ipairs(p.legs) do
            if k > #s.legs then break end
            local g = s.legs[k]
            local w = math.max(30, math.floor(width * math.max(1, leg.secs or 1) / total))
            g:ClearAllPoints()
            g:SetPoint("TOPLEFT", s, "TOPLEFT", x, -y)
            g:SetWidth(w)
            local c = KIND_COLORS[leg.kind] or KIND_COLORS.walk
            g.bar:SetColorTexture(c[1], c[2], c[3], 1)
            g.how:SetText(ns.Travel.LegText(leg))
            g.time:SetText(ns.RouteHud and ns.RouteHud.Duration(leg.secs or 0) or "")
            g:Show()
            x = x + w + 3
        end
        y = y + 44
    end
    s.queue:ClearAllPoints()
    s.queue:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -(y + 10))
    s.queue:SetEnabled(point ~= nil)
    s.map:ClearAllPoints()
    s.map:SetPoint("LEFT", s.queue, "RIGHT", 6, 0)
    s.map:SetEnabled(d ~= nil)
end

---------------------------------------------------------------------------
-- Les gestes
---------------------------------------------------------------------------
-- View : la quête choisie au chemin (son donneur, là où la finir ou la rendre, ou l'entrée)
function DS.QueueQuest()
    local d = Selected()
    local q = SelectedQuest()
    local point = d and TargetPoint(q, d)
    if not (point and ns.Travel) then return end
    local g = ns.Travel.Copy(point)
    g.name = g.name or (q and q.e.name) or d.name
    ns.Travel.Enqueue(g)
    ns.Print(L.LEVEL_ADDED:format(g.name))
end

-- A : la carte du donjon (Layers/DungeonView.lua)
function DS.OpenMap()
    local d = Selected()
    if not (d and ns.DungeonView) then return end
    DS.Close()
    ns.DungeonView.Open(d.inst)
end

-- Menu : tout ajouter au chemin = ce donjon devient ton objectif ; le chemin
-- suit ses étapes (la chaîne, les quêtes à prendre, l'entrée)
function DS.AddAll()
    local d = Selected()
    if not (d and ns.DungeonGoal) then return end
    ns.DungeonGoal.Choose(d.mapID, true, false)
    ns.Print(L.DG_GOAL_SET:format(d.name))
    DS.Refresh()
end

-- Juste l'entrée (2.8.1) : pas suivi, ce donjon devient ton objectif sans ses
-- quêtes ; suivi, on passe de l'un à l'autre (avec ses quêtes, juste l'entrée)
function DS.Direct()
    local d = Selected()
    local DG = ns.DungeonGoal
    if not (d and DG) then return end
    local chosen = DG.Chosen()
    if chosen and chosen.mapID == d.mapID and ns.Goals and ns.Goals.Active() == "dungeon" then
        DG.SetDirect(d.mapID, not DG.Direct(d))
    else
        DG.Choose(d.mapID, true, true)
        ns.Print(L.DG_GOAL_SET_DIRECT:format(d.name))
    end
    DS.Refresh()
end

-- Tous les donjons, ou seulement ceux à ta portée
function DS.ToggleAll()
    expanded = not expanded
    DS.Refresh()
end

-- Y : l'entrée du donjon sur la carte
function DS.Show()
    local d = Selected()
    if not d then return end
    local u, v = D().Entrance(d)
    local view = ns.Map and ns.Map.View
    if not (u and view and ns.MapShown() and view.Glide) then return end
    -- (la carte ouverte glisse jusqu'à l'entrée ; l'écran se ferme pour la laisser voir)
    DS.Close()
    if ns.MapNav and ns.MapNav.SetFollow then ns.MapNav.SetFollow(false) end
    local _, _, zoom = view.Now()
    view.Glide(u, v, math.max(14, zoom or 1))
end

function DS.Filter()
    showAll = not showAll
    qSel = 1
    DS.Refresh()
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local function Build()
    if win then return end
    -- (une page de la fenêtre de l'addon, 2.7.0 : Objectifs › Donjon)
    win = CreateFrame("Frame", nil, OS.Host("dungeon"))
    win:SetAllPoints()
    -- 1
    local c1 = Section(0, COL1, L.LEVEL_COL1)
    c1.label = UI.Label(c1, L.DG_IN_REACH)
    c1.label:SetPoint("TOPLEFT", 12, -44)
    c1.empty = UI.DimText(c1, L.DG_NONE_IN_REACH)
    c1.empty:SetPoint("TOPLEFT", 14, -64)
    c1.empty:SetPoint("RIGHT", c1, "RIGHT", -14, 0)
    c1.empty:SetJustifyH("LEFT")
    -- (la liste défile au-delà de LIST_ROWS ; 2.8.1)
    c1.list = UI.Scroll(c1, nil, ROW_H)
    c1.others = UI.Label(c1.list.child, L.DG_OTHERS)
    -- (Tous les donjons / Seulement ceux à ta portée : un bouton rouge, qu'on voit)
    c1.more = UI.Button(c1, "", COL1 - 20, 30, "red")
    c1.more:SetScript("OnClick", function() DS.ToggleAll() end)
    c1.well = UI.Well(c1)
    c1.well.name = UI.Text(c1.well, "GameFontNormal")
    c1.well.name:SetPoint("TOPLEFT", 12, -12)
    c1.well.desc = UI.DimText(c1.well, "")
    c1.well.desc:SetPoint("TOPLEFT", 12, -32)
    c1.well.desc:SetPoint("RIGHT", c1.well, "RIGHT", -12, 0)
    c1.well.desc:SetJustifyH("LEFT")
    c1.well.count = UI.Text(c1.well, "GameFontHighlightSmall")
    c1.well.count:SetPoint("TOPLEFT", c1.well.desc, "BOTTOMLEFT", 0, -8)
    c1.well.count:SetPoint("RIGHT", c1.well, "RIGHT", -12, 0)
    c1.well.count:SetJustifyH("LEFT")
    c1.foot = UI.Text(c1, "GameFontDisableSmall", L.DG_FOOT1)
    c1.foot:SetPoint("BOTTOMLEFT", 12, 12)
    c1.foot:SetPoint("RIGHT", c1, "RIGHT", -12, 0)
    c1.foot:SetJustifyH("LEFT")
    win.c1 = c1
    -- 2
    local c2 = Section(COL1 + GAP, COL2, L.DG_COL2)
    c2.preLabel = UI.Label(c2, L.DG_BEFORE)
    c2.preLabel:SetPoint("TOPLEFT", 14, -46)
    c2.preWell = UI.Well(c2)
    c2.preWell:SetPoint("TOPLEFT", 10, -64)
    c2.preWell:SetPoint("RIGHT", c2, "RIGHT", -10, 0)
    c2.qLabel = UI.Label(c2, L.DG_ALL_QUESTS)
    c2.qFilter = UI.Text(c2, "GameFontDisableSmall")
    c2.list = UI.Scroll(c2, nil, QUEST_H)
    c2.qEmpty = UI.DimText(c2, L.DG_NO_QUESTS)
    c2.foot = UI.Text(c2, "GameFontDisableSmall", L.DG_FOOT2)
    c2.foot:SetPoint("BOTTOMLEFT", 14, 12)
    c2.foot:SetPoint("RIGHT", c2, "RIGHT", -14, 0)
    c2.foot:SetJustifyH("LEFT")
    win.c2 = c2
    -- 3
    local c3 = Section(COL1 + GAP + COL2 + GAP, COL3, L.DG_COL3)
    c3.qTitle = UI.Text(c3, "GameFontNormalLarge")
    c3.qTitle:SetPoint("TOPLEFT", 14, -44)
    c3.qTitle:SetPoint("RIGHT", c3, "RIGHT", -14, 0)
    c3.qTitle:SetJustifyH("LEFT")
    c3.qTitle:SetWordWrap(false)
    c3.qGiver = UI.DimText(c3, "")
    c3.qGiver:SetPoint("TOPLEFT", c3.qTitle, "BOTTOMLEFT", 0, -4)
    c3.qWhy = UI.DimText(c3, "", "GameFontHighlightSmall")
    c3.qWhy:SetPoint("TOPLEFT", c3.qGiver, "BOTTOMLEFT", 0, -6)
    c3.qWhy:SetPoint("RIGHT", c3, "RIGHT", -14, 0)
    c3.qWhy:SetJustifyH("LEFT")
    c3.chainLabel = UI.Text(c3, "GameFontDisableSmall")
    c3.chainMore = UI.DimText(c3, "")
    c3.legsLabel = UI.Text(c3, "GameFontDisableSmall")
    c3.legs = {}
    for k = 1, 4 do
        local g = CreateFrame("Frame", nil, c3)
        g:SetHeight(40)
        g.bar = g:CreateTexture(nil, "ARTWORK")
        g.bar:SetPoint("TOPLEFT")
        g.bar:SetPoint("TOPRIGHT")
        g.bar:SetHeight(6)
        g.how = UI.Text(g, "GameFontHighlightSmall")
        g.how:SetPoint("TOPLEFT", 0, -10)
        g.how:SetPoint("RIGHT", g, "RIGHT", 0, 0)
        g.how:SetJustifyH("LEFT")
        g.how:SetWordWrap(false)
        g.time = UI.DimText(g, "")
        g.time:SetPoint("TOPLEFT", g.how, "BOTTOMLEFT", 0, -2)
        g:Hide()
        c3.legs[k] = g
    end
    local half = math.floor((COL3 - 20 - 6) / 2)
    local function Btn(text, style, key, w, h)
        local b = UI.Button(c3, text, w, h, style)
        b.glyph = UI.CreateGlyph(b, 18)
        b.glyph:SetPoint("LEFT", 8, 0)
        b.glyph:SetKey(key)
        b.noGamepad = true
        return b
    end
    c3.queue = Btn(L.DG_QUEUE_QUEST, "grey", "PADBACK", half, 30)
    c3.queue:SetScript("OnClick", function() DS.QueueQuest() end)
    c3.map = Btn(L.DG_OPEN_MAP, "grey", "PAD1", half, 30)
    c3.map:SetScript("OnClick", function() DS.OpenMap() end)
    win.c3 = c3
    -- (en bas : la barre d'action ; suivre ce donjon en fait ton objectif)
    OS.Bar(win, {
        goal = "dungeon",
        Subject = function() local d = Selected() return d and d.name end,
        Followed = function()
            local d = Selected()
            local chosen = ns.DungeonGoal and ns.DungeonGoal.Chosen()
            return d ~= nil and chosen ~= nil and chosen.mapID == d.mapID and ns.Goals ~= nil and ns.Goals.Active() == "dungeon"
        end,
        Follow = function() DS.AddAll() end,
        -- (juste l'entrée : pas suivi, une autre façon de le suivre ; suivi, l'une ou l'autre)
        Alt = function(followed)
            local d = Selected()
            if not d then return nil end
            if followed and ns.DungeonGoal and ns.DungeonGoal.Direct(d) then return L.DG_WITH_QUESTS end
            return L.DG_DIRECT
        end,
        OnAlt = function() DS.Direct() end,
        altTip = { "DG_DIRECT", "DG_DIRECT_TIP" },
        yLabel = "LEVEL_SHOW",
        onY = function() DS.Show() end,
    })
    OS.Pad("dungeon", {
        onY = function() DS.Show() end,
        yHint = "LEVEL_SHOW",
        first = function() return qRows[qSel] or dRows[dSel] end,
    })
end

function DS.Refresh()
    if not (win and win:IsVisible()) then return end
    -- (le donjon choisi le reste, même si la liste a bougé)
    local was = Selected()
    Collect()
    local found = false
    if was then
        for i, d in ipairs(dungeons) do
            if d.mapID == was.mapID then dSel, found = i, true break end
        end
    end
    if not found and was then dSel, qSel = 1, 1 end
    if dSel > #dungeons then dSel = 1 end
    CollectQuests(Selected())
    if qSel > #quests then qSel = 1 end
    FillDungeons(win.c1)
    FillNeeds(win.c2)
    FillWhere(win.c3)
    local pad = ns.PadUI()
    for _, b in ipairs({ win.c3.queue, win.c3.map }) do
        b.glyph:SetShown(pad)
        b:GetFontString():ClearAllPoints()
        if pad then b:GetFontString():SetPoint("LEFT", 32, 0) else b:GetFontString():SetPoint("CENTER") end
    end
end

-- mapID : ce donjon choisi d'office (« Préparer ce donjon » de la carte d'un
-- donjon, 1.15.2), en tête s'il n'est pas à ta portée
function DS.Open(mapID)
    if not (ns.db and D()) then return end
    Build()
    -- (ce donjon-là, sinon celui de ton objectif, sinon le plus proche de ton niveau)
    pinnedID = type(mapID) == "number" and D().Find(mapID) and mapID or nil
    expanded = false
    Collect()
    dSel, qSel = 1, 1
    local chosen = (pinnedID and D().Find(pinnedID)) or (ns.DungeonGoal and ns.DungeonGoal.Chosen())
    local level, best = Level(), nil
    for i, d in ipairs(dungeons) do
        if chosen and d.mapID == chosen.mapID then dSel = i break end
        local gap = math.abs((d.lo or level) - level)
        if not best or gap < best then best, dSel = gap, i end
    end
    scrollToSel = true
    OS.Show("dungeon")
    DS.Refresh()
end

function DS.Close() OS.Close("dungeon") end
function DS.Shown() return win ~= nil and win:IsVisible() end
function DS.Toggle() if DS.Shown() then DS.Close() else DS.Open() end end

OS.Register({ key = "dungeon", label = "GOAL_DUNGEON", order = 2, Open = DS.Open, Close = DS.Close, Shown = DS.Shown })

-- À la manette (carte ouverte) : la croix d'un élément à l'autre, A les presse ;
-- View la quête au chemin, Menu tout ajouter, LT / RT le filtre, LB / RB
-- l'écran d'à côté, Y l'entrée sur la carte, X y aller, B ferme
-- (A : sur un donjon ou une quête, la ligne suit déjà la croix (OnEnter) ; A
-- y ouvre la carte du donjon, le bouton marqué A ; ailleurs, A presse
-- l'élément choisi)
local function OnRow()
    local cur = F.Current and F.Current()
    if not cur then return false end
    for _, b in ipairs(dRows) do if b == cur then return true end end
    for _, b in ipairs(qRows) do if b == cur then return true end end
    return false
end

P.DefineContext("dungeonscreen", 58, function() return OS.Active("dungeon") end, "window")
P.SetAction("dungeonscreen", "PAD1", function()
    if OnRow() and Selected() then DS.OpenMap() else F.Activate("LeftButton") end
end, function()
    return (OnRow() and Selected()) and "DG_OPEN_MAP" or "HINT_SELECT"
end)
P.SetAction("dungeonscreen", "PADBACK", function() DS.QueueQuest() end, "LEVEL_HINT_ADD")
P.SetAction("dungeonscreen", "PADFORWARD", function() DS.AddAll() end, "DG_HINT_ALL")
P.SetAction("dungeonscreen", "PADLTRIGGER", function() DS.Filter() end)
P.SetAction("dungeonscreen", "PADRTRIGGER", function() DS.Filter() end, "DG_HINT_FILTER")
-- (X : y aller, ton objectif suivi ; LB / RB : l'écran d'à côté, ceux de la fenêtre)
P.SetAction("dungeonscreen", "PAD3", function() OS.GoIf(win) end, function() return OS.CanGo(win) and "SHARE_GO" or nil end)
P.SetAction("dungeonscreen", "PAD2", function() DS.Close() end, "HINT_CLOSE")
F.WINDOW_CONTEXTS.dungeonscreen = true

for _, e in ipairs({ "QUESTS_CHANGED", "GOAL", "GOAL_STEPS", "DUNGEON_GOAL", "OPTIONS" }) do
    ns.On(e, function() if DS.Shown() then DS.Refresh() end end)
end
