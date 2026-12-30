-- Le Guide de My Map Is Rich (module MyMapIsRich_Guide) : son contenu (la
-- maquette « Que faire maintenant ? »), à la place des quêtes. Il n'a pas de
-- fenêtre à lui : le cœur le loge (GP.Attach) dans la liste des quêtes de la
-- carte, à droite (UI/QuestPanel.lua), ou carte fermée dans le suivi des
-- quêtes (UI/Tracker.lua), par le bouton du Guide de l'une ou de l'autre.
-- Depuis la 2.6.7, l'Accueil coule à la taille du texte réglée (FillNow,
-- LayoutTop, LayoutLinks, Rows) : rien n'y est plus posé au pixel. Le
-- choix « Guide ou quêtes » est le même pour les deux et reste d'une session à
-- l'autre (ns.db.options.questsGuide) : quand la carte s'ouvre, le Guide passe
-- dans sa liste ; quand elle se ferme, il revient dans le suivi.
-- Depuis la 1.13.2 (maquette « Accueil »), plus d'onglets : l'Accueil, et
-- des pages qu'il ouvre, sous un lien « ‹ Que faire maintenant ? » (B y revient) :
--   l'Accueil     ton nom, ton niveau et l'XP qui reste, la barre ; le rythme
--                 en trois boutons (LB / RB) ; jusqu'à quatre propositions
--                 numérotées (Suggest.lua) : la croix ou un clic choisit, A
--                 Commencer (son circuit), Y Ajouter au chemin, Pourquoi ? ses
--                 raisons, un clic droit la montre ; les rappels (les vols pas
--                 encore appris près de toi) ; « Ta route de 1 à 60 › » (View) ;
--                 « Menu : à prendre, donjons » (le bouton Menu)
--   (Circuit)     le circuit lancé est dans « Ta route » (UI/PathView.lua) ;
--                 l'ancien onglet n'est plus montré
--   À prendre     les donneurs des quêtes que tu peux prendre, dans ta
--                 difficulté, du plus proche au plus loin : A y va, Y le montre.
--   Ta route      tes zones jusqu'au niveau 60 (Plan.lua), l'autre choix de
--                 chaque étape, les donjons de la route : A montre la zone.
--   Donjons       (1.6.0, Dungeons.lua) pour se préparer : tous les donjons
--                 et raids par niveau, le compte de tes quêtes ; A ouvre un
--                 donjon (ses quêtes, rangées par ce qu'il te reste à faire ;
--                 View : qui a quoi dans le groupe), puis une quête (sa
--                 feuille de route, et « Lancer le circuit »). B remonte d'un
--                 cran ; tout en haut, il revient aux quêtes.
-- Il s'affiche aussi par la roue des actions (View), par « Où aller » des
-- lieux, par /mmir guide. Sur la carte, la manette y entre comme dans la
-- liste des quêtes (RT, puis RB) ; LB ou B revient aux quêtes. Dans le suivi,
-- carte fermée, il se joue à la souris : la manette reste au jeu. « Voir sur la
-- carte » carte fermée : la discussion dit de l'ouvrir, et la vue y glisse à
-- l'ouverture. Rien n'est pris ni rendu à ta place.
local _, mod = ...
local ns = MyMapIsRich and MyMapIsRich.Plus
if not ns then return end
local L = ns.L
local UI = ns.UI
local P = ns.Pad
local F = ns.Focus

local GP = {}
mod.Panel = GP

local S, Plan = mod.Suggest, mod.Plan

local CARD_H, CARD_GAP = 88, 6
local ROW_H = 26
local TABS_H = 30                -- px : la ligne des onglets, en haut
local REFRESH_DELAY = 0.6        -- s : ce qui change (une quête, la zone) refait le contenu une fois
local TABS = { "now", "circuit", "take", "route", "dungeons" }
local PACES = { "fast", "balanced", "all" }
local GOLD = "|cffffd100"
local ORANGE = "|cffff8020"      -- (les quêtes de donjon et de raid : la couleur à sens de la charte)
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t"   -- (la coche : la police du jeu n'a pas « ✓ »)
-- (les quatre parts d'une barre de quêtes : faites, dans ton journal, à prendre, pas encore ; couleurs à sens)
local SEG_COLORS = { { 0.25, 1, 0.25 }, { 1, 0.82, 0 }, { 0.91, 0.89, 0.86 }, { 0.29, 0.26, 0.22 } }
local BOX = 16                   -- px : la case d'un membre du groupe
local BOXES = 5                  -- cases au plus sur une ligne (toi et quatre autres)

local root, bar, lb, rb, tabs, bodies
local host, hostTitle, hostPad   -- l'hôte du moment (GP.Attach), sa ligne de titre, ses pastilles de manette
local tab = "now"
local cards = {}                 -- les boutons des propositions
local takeList, routeList        -- les listes
local circuitList, circuitHead, circuitInfo, circuitEmpty, skipButton, stopButton
local xpBar, xpLeft, xpRight, diffLine, paceButton, nowEmpty, routeDungeons, routeNote, takeIntro
local ShowThere                  -- (voir sur la carte, en l'ouvrant s'il le faut : plus bas)
-- (l'onglet Donjons : sa page, le donjon et la quête ouverts, la vue du groupe ; ses trois pages)
local dgPage, dgSel, dgEntry, dgGroup = "list", nil, nil, false
local dgRoad, dgCircuit           -- la feuille de route ouverte, et son circuit (pas lancé)
-- (ses cadres, dans une table : Lua 5.1 ne permet que 60 variables extérieures par fonction)
local dgw = { Pages = {} }
-- (l'Accueil, 1.13.2 : ses cadres, et la proposition choisie)
local acc = { sel = 1 }
local DgOpenDungeon, DgOpenQuest, DgUp, DgMain, DgToggleGroup   -- (les gestes : plus bas)

---------------------------------------------------------------------------
-- Les textes
---------------------------------------------------------------------------
local function LevelText(lo, hi)
    local ZI = ns.ZoneInfo
    if not lo then return "" end
    if ZI and ZI.LevelColor then
        local code, range = ZI.LevelColor(lo, hi)
        return code .. "(" .. range .. ")|r"
    end
    return "(" .. lo .. "-" .. (hi or lo) .. ")"
end

local function PaceName(pace) return L["GUIDE_PACE_" .. (pace or "balanced"):upper()] or pace end

local function KindName(kind) return L["GUIDE_KIND_" .. kind:upper()] end

-- Un carré de couleur dans un texte (la légende des barres) : i, l'une des quatre parts
local function Square(i)
    local c = SEG_COLORS[i]
    return ("|TInterface\\Buttons\\WHITE8X8:8:8:0:0:8:8:0:8:0:8:%d:%d:%d|t"):format(c[1] * 255, c[2] * 255, c[3] * 255)
end

-- La barre en quatre parts : f:Set({ faites, journal, à prendre, pas encore })
local function Segments(parent, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(h)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    UI.Fill(bg, "well", 1)
    UI.Border(f, "edgeDim", 1)
    f.parts = {}
    for i = 1, 4 do
        local t = f:CreateTexture(nil, "ARTWORK")
        t:SetColorTexture(SEG_COLORS[i][1], SEG_COLORS[i][2], SEG_COLORS[i][3], 1)
        t:Hide()
        f.parts[i] = t
    end
    function f:Set(c)
        self.c = c
        local total = c[1] + c[2] + c[3] + c[4]
        local w = math.floor((self:GetWidth() or 0) - 2)
        local x, last = 1, 0
        for i = 1, 4 do if c[i] > 0 then last = i end end
        for i = 1, 4 do
            local t = self.parts[i]
            local pw = total > 0 and math.floor(w * c[i] / total + 0.5) or 0
            if i == last then pw = w + 1 - x end
            if c[i] > 0 and pw > 0 then
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", x, -1)
                t:SetPoint("BOTTOMLEFT", x, 1)
                t:SetWidth(pw)
                t:Show()
                x = x + pw
            else
                t:Hide()
            end
        end
    end
    f:SetScript("OnSizeChanged", function(self) if self.c then self:Set(self.c) end end)
    return f
end

-- La case d'un membre du groupe : son initiale dans la couleur de sa classe,
-- pleine (la quête dans son journal), cochée (faite), ou vide
local function Box(parent)
    local b = CreateFrame("Frame", nil, parent)
    b:SetSize(BOX, BOX)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.edge = UI.Border(b, "edgeDim", 1)
    b.text = UI.Text(b, "GameFontHighlightSmall")
    b.text:SetPoint("CENTER", 0, 0)
    b.check = b:CreateTexture(nil, "ARTWORK")
    b.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    b.check:SetSize(BOX - 4, BOX - 4)
    b.check:SetPoint("CENTER")
    function b:Set(m)
        local r, g, bb = m.r or 0.6, m.g or 0.6, m.b or 0.6
        self.check:SetShown(m.state == "done")
        if m.state == "log" then
            self.bg:SetColorTexture(r, g, bb, 1)
            self.edge:SetColor(r, g, bb, 1)
            self.text:SetText(m.letter or "")
            self.text:SetTextColor(0.08, 0.06, 0.04)
        elseif m.state == "done" then
            UI.Fill(self.bg, "well", 1)
            self.edge:SetColor(r, g, bb, 1)
            self.text:SetText("")
        else
            self.bg:SetColorTexture(0, 0, 0, 0)
            self.edge:SetColor("edgeDim", 1)
            self.text:SetText("")
        end
        self:Show()
    end
    b:Hide()
    return b
end

---------------------------------------------------------------------------
-- Les propositions
---------------------------------------------------------------------------
local function CardTip(self)
    local c = self.card
    if not c then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(c.title .. ns.SEP .. KindName(c.kind), 1, 0.82, 0)
    -- (le temps en entier : la carte peut n'en montrer que le début, 2.6.7)
    if c.kind == "zone" and c.secs then
        GameTooltip:AddLine("~ " .. L.GUIDE_TIME_AWAY:format(S.Duration(c.secs)), 0.8, 0.8, 0.8)
    end
    GameTooltip:AddLine(L.GUIDE_WHY_TITLE, 0.65, 0.6, 0.53)
    for _, w in ipairs(c.why or {}) do
        if w[1] then
            GameTooltip:AddLine("+ " .. w[2], 0.25, 1, 0.25, true)
        else
            GameTooltip:AddLine("- " .. w[2], 1, 0.44, 0.38, true)
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.GUIDE_CARD_CLICKS, 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

-- (1.13.2, maquette « Accueil » : une proposition en carte basse, numérotée)
--   un rond de 18 px (plein d'or pour la choisie), sa nature en couleur sur
--   92 px, son titre en or, le temps à droite ; dessous, en gris, ce qu'elle
--   donne et pourquoi. Un clic (ou la croix) la choisit ; A la commence
local KIND_COLORS = {
    here = { 1, 0.82, 0 },
    dungeon = { 0.64, 0.21, 0.93 },      -- #a335ee
    zone = { 0.56, 0.72, 1 },            -- #8fb8ff
}
local ACC_CARD_H, ACC_CARD_GAP = 46, 4

local function Card(parent, i)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(ACC_CARD_H)
    b:SetPoint("TOPLEFT", 0, -(i - 1) * (ACC_CARD_H + ACC_CARD_GAP))
    b:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.index = i
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    UI.Fade(b.bg, "VERTICAL", "panelBottom", 1, "panelTop", 1)
    b.edge = UI.Border(b, "panelEdge", 1, 0, "BORDER")
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.07)
    b.ring = UI.Disc(b, 18, "ARTWORK", 0)
    b.ring:SetColorTexture(1, 0.82, 0, 1)
    b.hole = UI.Disc(b, 16, "ARTWORK", 1)
    b.hole:ClearAllPoints()
    b.hole:SetPoint("CENTER", b.ring, "CENTER")
    b.hole:SetColorTexture(1, 1, 1, 1)
    b.n = UI.Text(b, "GameFontNormalSmall", tostring(i))
    b.n:SetPoint("CENTER", b.ring, "CENTER", 0, 0)
    b.kind = UI.Text(b, "GameFontHighlightSmall")
    b.kind:SetPoint("LEFT", b.ring, "RIGHT", 7, 0)
    b.kind:SetJustifyH("LEFT")
    b.kind:SetWordWrap(false)
    b.time = UI.DimText(b, "")
    b.title = UI.Text(b, "GameFontNormal")
    b.title:SetPoint("LEFT", b.kind, "RIGHT", 4, 0)
    b.title:SetPoint("RIGHT", b.time, "LEFT", -6, 0)
    b.title:SetJustifyH("LEFT")
    b.title:SetWordWrap(false)
    b.why = UI.DimText(b, "")
    b.why:SetJustifyH("LEFT")
    b.why:SetWordWrap(false)
    -- (2.6.7 : ses deux lignes à la hauteur de leur texte, h1 et h2 ;
    -- kindW la largeur de la nature, la même pour toutes les cartes)
    function b:Place(h1, kindW)
        self.ring:ClearAllPoints()
        self.ring:SetPoint("LEFT", self, "TOPLEFT", 10, -(7 + h1 / 2))
        self.kind:SetWidth(kindW)
        self.time:ClearAllPoints()
        self.time:SetPoint("RIGHT", self, "TOPRIGHT", -10, -(7 + h1 / 2))
        self.why:ClearAllPoints()
        self.why:SetPoint("TOPLEFT", 10, -(7 + h1 + 4))
        self.why:SetPoint("RIGHT", self, "RIGHT", -10, 0)
    end
    b:Place(18, 92)
    b:SetScript("OnClick", function(self, button)
        if not self.card then return end
        if button == "RightButton" then
            ShowThere(self.card)
            return
        end
        acc.sel = self.index
        GP.Refresh()
    end)
    -- (la croix ou la souris dessus : elle devient la choisie)
    b:SetScript("OnEnter", function(self)
        if self.card and acc.sel ~= self.index then
            acc.sel = self.index
            GP.Refresh()
        end
        CardTip(self)
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:Hide()
    return b
end

local function FillCard(b, c)
    b.card = c
    local on = acc.sel == b.index
    local col = KIND_COLORS[c.kind] or KIND_COLORS.here
    b.kind:SetText(KindName(c.kind))
    b.kind:SetTextColor(col[1], col[2], col[3])
    -- (2.6.7 : « en comptant le chemin » seulement s'il a la place, Layout)
    local time = S.Duration(c.secs)
    b.timeShort = "~ " .. time
    b.timeFull = c.kind == "zone" and ("~ " .. L.GUIDE_TIME_AWAY:format(time)) or b.timeShort
    b.time:SetText(b.timeFull)
    b.title:SetText(c.title)
    local why = c.facts or ""
    if c.short and c.short ~= "" then why = why ~= "" and (why .. ns.SEP .. c.short) or c.short end
    b.why:SetText(why)
    b.hole:SetVertexColor(on and 1 or 0.05, on and 0.82 or 0.04, on and 0 or 0.03, 1)
    if on then b.n:SetTextColor(0.05, 0.04, 0.03) else b.n:SetTextColor(1, 0.82, 0) end
    if on then b.edge:SetColor(1, 0.82, 0, 1) else b.edge:SetColor("panelEdge", 1) end
    b:Show()
end

---------------------------------------------------------------------------
-- Les listes (Circuit, À prendre, Ta route) : autant de lignes que la
-- hauteur que l'hôte leur donne (la liste de la carte est plus haute que le
-- suivi)
---------------------------------------------------------------------------
-- (countW : la largeur de la colonne de droite ; 200 px sans rien dire)
local function List(parent, onClick, onEnter, countW)
    local l = CreateFrame("Frame", nil, parent)
    l.rows, l.items, l.offset = {}, {}, 0
    local function Row(i)
        local row = UI.NavButton(l, ROW_H - 2)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
        row:SetPoint("RIGHT", l, "RIGHT", 0, 0)
        row:SetLevel(2)
        row.count:SetWidth(countW or 200)
        row.count:SetWordWrap(false)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row:SetScript("OnClick", function(self, button) if self.item then onClick(self.item, button) end end)
        row:SetScript("OnEnter", function(self) if self.item and onEnter then onEnter(self, self.item) end end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        -- (l'onglet Donjons : le trait d'or d'un donjon de ton niveau, le trait sous une
        -- rubrique, la barre de ses quêtes, les cases du groupe)
        row.mark = UI.MarkBar(row)
        row.rule = row:CreateTexture(nil, "ARTWORK")
        row.rule:SetHeight(1)
        row.rule:SetPoint("BOTTOMLEFT", 0, 1)
        row.rule:SetPoint("BOTTOMRIGHT", 0, 1)
        row.rule:SetColorTexture(1, 0.82, 0, 0.22)
        row.rule:Hide()
        row.seg = Segments(row, 6)
        row.seg:SetWidth(60)
        row.seg:SetPoint("RIGHT", -8, 0)
        row.seg:Hide()
        row.boxes = {}
        for k = 1, BOXES do row.boxes[k] = Box(row) end
        row:Hide()
        return row
    end
    l:EnableMouseWheel(true)
    l:SetScript("OnMouseWheel", function(self, delta) self:SetOffset(self.offset - delta * 3) end)
    l:SetScript("OnSizeChanged", function(self)
        local n = math.max(1, math.floor((self:GetHeight() or 0) / ROW_H))
        for i = #self.rows + 1, n do self.rows[i] = Row(i) end
        for i = #self.rows, n + 1, -1 do
            self.rows[i].item = nil
            self.rows[i]:Hide()
            self.rows[i] = nil
        end
        self:SetOffset(self.offset)
    end)
    function l:Refresh()
        for i, row in ipairs(self.rows) do
            local item = self.items[self.offset + i]
            row.item = item
            if item then
                -- (une ligne d'avancée sous l'étape en cours : le texte seul, sans fond, que la croix
                -- saute ; toute la largeur, sur deux lignes s'il le faut : rien à sa droite. Une
                -- rubrique : sans fond non plus, soulignée d'or)
                local bare = item.progress or item.header
                row.count:SetWidth(item.progress and 1 or (countW or 200))
                row:SetLevel(bare and 3 or 2, true)
                row.noGamepad = bare or nil
                row.text:SetWordWrap(item.progress and true or false)
                if row.text.SetMaxLines then row.text:SetMaxLines(item.progress and 2 or 1) end
                row.text:SetText(item.label or "")
                row.count:SetText(item.right or "")
                row.mark:SetShown(item.mark and true or false)
                row.rule:SetShown(item.header and true or false)
                -- (à droite : la barre, ou les cases du groupe, et le compte juste avant)
                local n = item.boxes and math.min(#item.boxes, BOXES) or 0
                for k, b in ipairs(row.boxes) do
                    if k <= n then
                        b:ClearAllPoints()
                        b:SetPoint("RIGHT", row, "RIGHT", -8 - (n - k) * (BOX + 4), 0)
                        b:Set(item.boxes[k])
                    else
                        b:Hide()
                    end
                end
                if n > 0 then row.count:SetWidth(1) end
                row.count:ClearAllPoints()
                if item.seg then
                    row.seg:Show()
                    row.seg:Set(item.seg)
                    row.count:SetPoint("RIGHT", row.seg, "LEFT", -6, 0)
                elseif n > 0 then
                    row.seg:Hide()
                    row.count:SetPoint("RIGHT", row.boxes[1], "LEFT", -6, 0)
                else
                    row.seg:Hide()
                    row.count:SetPoint("RIGHT", -8, 0)
                end
                row:SetSelected(item.selected)
                row:Show()
            else
                row:Hide()
            end
        end
    end
    function l:SetOffset(o)
        local maxOff = math.max(0, #self.items - #self.rows)
        self.offset = math.max(0, math.min(math.floor(o), maxOff))
        self:Refresh()
    end
    function l:SetItems(items)
        self.items = items or {}
        self:SetOffset(0)
    end
    return l
end

local function GiverTip(row, item)
    local g = item.giver
    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    GameTooltip:SetText(item.name, 1, 0.82, 0)
    if g.zoneName then GameTooltip:AddLine(g.zoneName, 0.65, 0.6, 0.53) end
    local Db, QM = ns.Quests.Db, ns.Quests.Marks
    for _, id in ipairs(g.quests) do
        local q = Db.Quest(id)
        local title = (q and q.level > 0 and ("[" .. q.level .. "] ") or "") .. Db.Title(id)
        local xp = Db.XP(id)
        local r, gg, b = 1, 1, 1
        if QM and QM.Colour and q then r, gg, b = QM.Colour(q.level) end
        if xp and xp > 0 then
            GameTooltip:AddDoubleLine(title, S.XP(xp), r, gg, b, 0.55, 0.75, 1)
        else
            GameTooltip:AddLine(title, r, gg, b)
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.GUIDE_TAKE_CLICKS, 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

local function FillTake(r)
    takeIntro:SetText(L.GUIDE_TAKE_INTRO:format(r.lo, r.hi))
    local items = {}
    for _, g in ipairs(r.take) do
        local name = ns.Quests.Db.Name(g.ref) or "?"
        local label = name .. "  " .. GOLD .. ("(%d)"):format(#g.quests) .. "|r"
        if g.dungeon then label = label .. "  |cffff8020" .. L.QUESTMARK_TAG_DUNGEON .. "|r" end
        local parts = {}
        if g.zoneName then parts[#parts + 1] = g.zoneName end
        if g.dist then parts[#parts + 1] = ns.RouteHud.Yards(g.dist) end
        items[#items + 1] = { label = label, right = table.concat(parts, ns.SEP), giver = g, name = name }
    end
    if #items == 0 then items = { { label = UI.Hex("textDim") .. L.GUIDE_TAKE_NONE .. "|r", note = true } } end
    takeList:SetItems(items)
end

local function FillRoute(route)
    if not route then
        routeList:SetItems({ { label = UI.Hex("textDim") .. L.GUIDE_COMPUTING .. "|r", note = true } })
        routeDungeons:SetText("")
        return
    end
    local items = {}
    for _, step in ipairs(route) do
        local from, to = math.floor(step.from), math.min(60, math.floor(step.to + 0.5))
        local band = from == to and tostring(from) or (from .. "-" .. to)
        local label = GOLD .. band .. "|r   " .. S.ZoneName(step.zone)
        local right = step.alt and L.GUIDE_ROUTE_OR:format(S.ZoneName(step.alt)) or ""
        if step.here then right = GOLD .. L.GUIDE_ROUTE_HERE .. "|r" .. (right ~= "" and (ns.SEP .. right) or "") end
        items[#items + 1] = { label = label, right = right, step = step, selected = step.here }
    end
    if #items == 0 then items = { { label = UI.Hex("textDim") .. L.GUIDE_ROUTE_NONE .. "|r", note = true } } end
    routeList:SetItems(items)
    -- (les donjons de la route : de ton niveau jusqu'au bout de la route)
    local last = route[#route]
    local names = {}
    if last then
        for _, d in ipairs(Plan.Dungeons(UnitLevel("player") or 1, math.floor(last.to))) do
            names[#names + 1] = ns.Map.Coords.InstanceName(d.inst) .. " " .. d.inst[4] .. "-" .. (d.inst[5] or d.inst[4])
            if #names >= 10 then break end
        end
    end
    routeDungeons:SetText(#names > 0 and (GOLD .. L.GUIDE_ROUTE_DUNGEONS .. "|r  " .. table.concat(names, ns.SEP)) or "")
end

---------------------------------------------------------------------------
-- L'onglet Circuit : les étapes de la proposition lancée (Circuit.lua)
---------------------------------------------------------------------------
local function StopTip(row, item)
    local s = item.stop
    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    GameTooltip:SetText(s.label or "", 1, 0.82, 0)
    local Db = ns.Quests.Db
    for _, id in ipairs(s.quests or {}) do GameTooltip:AddLine(Db.Title(id), 1, 1, 1, true) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.GUIDE_CIRCUIT_CLICKS, 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

local function FillCircuit()
    local Circuit = mod.Circuit
    local c = Circuit.Active()
    circuitEmpty:SetShown(c == nil)
    skipButton:SetShown(c ~= nil)
    stopButton:SetShown(c ~= nil)
    if not c then
        circuitHead:SetText("")
        circuitInfo:SetText("")
        circuitList:SetItems({})
        return
    end
    circuitHead:SetText(c.title or "")
    circuitInfo:SetText(L.GUIDE_CIRCUIT_HEAD:format(math.min(c.at, #c.stops), #c.stops,
        Circuit.Duration(Circuit.Remaining())))
    local items, Db = {}, ns.Quests.Db
    for i, s in ipairs(c.stops) do
        local mark
        -- (cochée : vraiment faite ; une étape à venir dont la quête n'est pas encore prise ne l'est
        -- pas, une étape passée exprès non plus)
        if i ~= c.at and Circuit.StopFinished(s) then
            mark = CHECK
        elseif i == c.at then
            mark = GOLD .. "> " .. i .. "|r"
        else
            mark = UI.Hex("textFaint") .. i .. "|r"
        end
        local first = s.quests and s.quests[1]
        local right = first and Db.Title(first) or ""
        if s.quests and #s.quests > 1 then right = right .. (" +%d"):format(#s.quests - 1) end
        items[#items + 1] = { label = mark .. "  " .. (s.label or ""), right = right, stop = s, index = i,
            selected = i == c.at }
        -- (juste sous l'étape en cours : où on en est, objectif par objectif)
        if i == c.at then
            for _, p in ipairs(Circuit.Progress(s)) do
                local color = p.done and "|cff40c040" or (p.ready and "|cff40ff40" or "|cffffffff")
                local tick = p.done and (CHECK .. " ") or ""
                items[#items + 1] = { label = "        " .. tick .. color .. p.text .. "|r", note = true, progress = true }
            end
        end
    end
    circuitList:SetItems(items)
    -- (l'étape en cours en vue, avec ses lignes)
    if c.at + 2 > #circuitList.rows then circuitList:SetOffset(c.at - 3) end
end

---------------------------------------------------------------------------
-- L'onglet Donjons (Dungeons.lua) : la liste, un donjon, une quête
---------------------------------------------------------------------------
local function QuestColor(level)
    local QM = ns.Quests.Marks
    if QM and QM.Colour then
        local r, g, b = QM.Colour(level)
        return ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255)
    end
    return "|cffffffff"
end

-- « [18]  Rassembler des souvenirs Élite »
local function QuestLabel(e)
    local Db = ns.Quests.Db
    local label = QuestColor(e.level) .. "[" .. e.level .. "]|r  " .. (e.name or Db.Title(e.id))
    local elite = Db.EliteTag(e.id)
    if elite then label = label .. " " .. elite end
    return label
end

local function Faint(text) return UI.Hex("textFaint") .. text .. "|r" end

-- La première lettre d'un nom (UTF-8 : une lettre accentuée a plusieurs octets)
local function Initial(name) return (name or "?"):match("^[%z\1-\127\194-\244][\128-\191]*") or "?" end

local function ClassRGB(class)
    local c = class and ((CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[class]) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]))
    if c then return c.r, c.g, c.b end
    return 0.8, 0.8, 0.8
end

-- Le groupe vu de l'onglet : toi d'abord, puis ceux qui ont My Map Is Rich ;
-- et ceux qui ne l'ont pas (on ne sait rien de leurs quêtes)
local function Group()
    local Party = ns.Quests.Party
    local roster = Party and Party.Roster and Party.Roster() or {}
    local _, myClass = UnitClass("player")
    local r, g, b = ClassRGB(myClass)
    local members, blind = { { me = true, name = L.GUIDE_DG_YOU, letter = Initial(L.GUIDE_DG_YOU), r = r, g = g, b = b } }, {}
    for _, m in ipairs(roster) do
        if m.known then
            local mr, mg, mb = ClassRGB(m.class)
            members[#members + 1] = { name = m.name, colored = m.colored, letter = Initial(m.name), r = mr, g = mg, b = mb }
        else
            blind[#blind + 1] = m
        end
    end
    return members, blind, #roster > 0
end

-- Les cases d'une quête : qui l'a dans son journal, qui l'a faite
local function Boxes(e, members)
    local Party = ns.Quests.Party
    local out = {}
    for _, m in ipairs(members) do
        local state
        if m.me then
            state = (e.status == "log" and "log") or (e.status == "done" and "done") or nil
        else
            state = Party.StateOf(m.name, e.id)
        end
        out[#out + 1] = { state = state, letter = m.letter, r = m.r, g = m.g, b = m.b }
    end
    return out
end

-- Ce qui compte, à droite d'une quête du donjon
local function QuestRight(e)
    local Db, DN = ns.Quests.Db, ns.Dungeons
    if e.status == "log" then
        if e.ready then return "|cff40ff40" .. L.GUIDE_DG_READY .. "|r" end
        for _, o in ipairs(ns.Quests.Log.Objectives(e.id)) do
            local have, need = tonumber(o.have), tonumber(o.need)
            if not o.finished and have and need and need > 0 then return "|cffffffff" .. have .. "/" .. need .. "|r" end
        end
        return ""
    elseif e.status == "offer" then
        local name = Db.Name(e.giver) or ""
        local zone = DN and DN.GiverZone and DN.GiverZone(e)
        return zone and (name .. ns.SEP .. zone) or name
    elseif e.status == "lock" then
        local road = mod.Dungeons.Road(e.id)
        if road.status == "closed" then return L.GUIDE_DG_CLOSED end
        if #road.quests == 1 then return L.GUIDE_DG_AFTER_ONE end
        if #road.quests > 1 then return L.GUIDE_DG_AFTER:format(#road.quests) end
        if road.level then return L.GUIDE_DG_LEVEL:format(road.level) end
    end
    return ""
end

local function DungeonTip(row, item)
    local d = item.dungeon
    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    GameTooltip:SetText(d.name, 1, 0.82, 0)
    if d.lo then GameTooltip:AddLine(LevelText(d.lo, d.hi) .. (d.raid and ("  " .. L.GUIDE_DG_RAID) or ""), 1, 1, 1) end
    local c = d.counts
    if c.total > 0 then
        GameTooltip:AddLine(Square(1) .. " " .. L.GUIDE_DG_S_DONE:format(c.done) .. "   " .. Square(2) .. " "
            .. L.GUIDE_DG_S_LOG:format(c.log), 1, 1, 1)
        GameTooltip:AddLine(Square(3) .. " " .. L.GUIDE_DG_S_OFFER:format(c.offer) .. "   " .. Square(4) .. " "
            .. L.GUIDE_DG_S_LOCK:format(c.lock), 1, 1, 1)
    else
        GameTooltip:AddLine(L.GUIDE_DG_NONE_MINE, 0.65, 0.6, 0.53)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.GUIDE_DG_CLICKS, 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

local function QuestTip(row, item)
    local e = item.entry
    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    GameTooltip:SetText(e.name, 1, 0.82, 0)
    local tag = L["GUIDE_DG_TAG_" .. e.status:upper()]
    GameTooltip:AddLine(L.GUIDE_DG_LEVEL:format(e.level) .. ns.SEP .. ORANGE .. L.QUESTMARK_TAG_DUNGEON .. "|r" .. ns.SEP .. tag, 1, 1, 1)
    if e.status == "lock" then
        local road = mod.Dungeons.Road(e.id)
        if road.why then GameTooltip:AddLine(road.why, 1, 0.44, 0.38, true) end
    end
    -- (le groupe : chacun, et où il en est)
    if dgGroup then
        local members = Group()
        for _, m in ipairs(members) do
            if not m.me then
                local state = ns.Quests.Party.StateOf(m.name, e.id)
                local what = state == "log" and L.GUIDE_DG_TAG_LOG or state == "done" and L.GUIDE_DG_TAG_DONE or "-"
                GameTooltip:AddDoubleLine(m.colored or m.name, what, 1, 1, 1, 0.65, 0.6, 0.53)
            end
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.GUIDE_DG_Q_CLICKS, 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

local function DgShowPage(page)
    for key, f in pairs(dgw.Pages) do f:SetShown(key == page) end
end

-- La liste des donjons
local function FillDgList()
    local DG = mod.Dungeons
    local lo, hi = Plan.Window()
    dgw.Intro:SetText(L.GUIDE_DG_INTRO:format(lo, hi))
    dgw.Legend:SetText(Square(1) .. " " .. L.GUIDE_DG_L_DONE .. "    " .. Square(2) .. " " .. L.GUIDE_DG_L_LOG .. "    "
        .. Square(3) .. " " .. L.GUIDE_DG_L_OFFER .. "    " .. Square(4) .. " " .. L.GUIDE_DG_L_LOCK)
    local items, first, chosen = {}, nil, nil
    for i, d in ipairs(DG.List()) do
        local c = d.counts
        local mine = c.total > 0
        local label = (mine and "|cffffffff" .. d.name .. "|r" or Faint(d.name))
        if d.lo then label = label .. "  " .. LevelText(d.lo, d.hi) end
        if d.raid then label = label .. "  " .. Faint(L.GUIDE_DG_RAID) end
        local near = d.lo and d.lo <= hi and (d.hi or d.lo) >= lo
        local item = { label = label, dungeon = d, mark = near, selected = dgSel and dgSel.mapID == d.mapID }
        if mine then
            item.right = "|cffffffff" .. c.done .. " / " .. c.total .. "|r"
            item.seg = { c.done, c.log, c.offer, c.lock }
        else
            item.right = Faint(L.GUIDE_DG_NONE_MINE)
        end
        items[#items + 1] = item
        if near and not first then first = i end
        if item.selected then chosen = i end
    end
    local keep = dgw.List.offset
    dgw.List:SetItems(items)
    -- (la liste s'ouvre sur les donjons de ton niveau, ou sur celui qu'on vient de quitter)
    if dgw.List.placed then
        dgw.List:SetOffset(keep)
    else
        dgw.List.placed = true
        dgw.List:SetOffset(((chosen or first or 1) - 2))
    end
end

-- Un donjon : ses quêtes, par ce qu'il te reste à faire
local function FillDgDungeon()
    local DG, d = mod.Dungeons, dgSel
    local s = DG.Quests(d)
    dgw.Back:SetText("< " .. L.GUIDE_TAB_DUNGEONS)
    dgw.Title:SetText(d.name)
    local parts = {}
    if d.lo then parts[#parts + 1] = (LevelText(d.lo, d.hi):gsub("[()]", "")) end
    if d.raid then parts[#parts + 1] = L.GUIDE_DG_RAID end
    local secs, zone = DG.Away(d)
    if zone then parts[#parts + 1] = zone end
    if secs then parts[#parts + 1] = L.GUIDE_DG_AWAY:format(S.Duration(secs)) end
    dgw.Sub:SetText(table.concat(parts, ns.SEP))
    local c = DG.List() and d.counts or { done = 0, log = 0, offer = 0, lock = 0, total = 0 }
    dgw.Bar:SetShown(c.total > 0)
    dgw.Bar:Set({ c.done, c.log, c.offer, c.lock })
    dgw.BarLegend:SetText(c.total > 0 and (Square(1) .. " " .. L.GUIDE_DG_S_DONE:format(c.done) .. "   " .. Square(2) .. " "
        .. L.GUIDE_DG_S_LOG:format(c.log) .. "   " .. Square(3) .. " " .. L.GUIDE_DG_S_OFFER:format(c.offer) .. "   "
        .. Square(4) .. " " .. L.GUIDE_DG_S_LOCK:format(c.lock)) or "")
    -- (le groupe : qui a My Map Is Rich, qui ne l'a pas)
    dgw.GroupBtn:SetText(dgGroup and ("> " .. L.GUIDE_DG_GROUP) or L.GUIDE_DG_GROUP)
    local members, blind, grouped = Group()
    local top = c.total > 0 and -104 or -74
    if dgGroup then
        local line
        if not grouped then
            line = Faint(L.GUIDE_DG_GROUP_NONE)
        else
            local names = {}
            for _, m in ipairs(members) do
                names[#names + 1] = m.me and ("|cffffffff" .. m.name .. "|r") or (m.colored or m.name)
            end
            line = GOLD .. L.GUIDE_DG_GROUP_LABEL .. "|r  " .. table.concat(names, "  ") .. "\n" .. Faint(L.GUIDE_DG_GROUP_LEGEND)
            if #blind > 0 then
                local who = {}
                for _, m in ipairs(blind) do who[#who + 1] = m.name end
                line = line .. "\n" .. Faint(L.GUIDE_DG_GROUP_NOADDON:format(table.concat(who, ", ")))
            end
        end
        dgw.GroupLine:SetText(line)
        dgw.GroupLine:Show()
        dgw.GroupLine:SetPoint("TOPLEFT", 0, top)
        top = top - dgw.GroupLine:GetStringHeight() - 8
    else
        dgw.GroupLine:Hide()
    end
    dgw.QList:ClearAllPoints()
    dgw.QList:SetPoint("TOPLEFT", 0, top)
    dgw.QList:SetPoint("BOTTOMRIGHT", 0, 56)
    -- (les rubriques, dans l'ordre de ce qu'il te reste à faire ; les faites à la fin)
    local items = {}
    local groups = { { "log", L.GUIDE_DG_H_LOG }, { "offer", L.GUIDE_DG_H_OFFER }, { "lock", L.GUIDE_DG_H_LOCK },
        { "done", L.GUIDE_DG_H_DONE } }
    for _, grp in ipairs(groups) do
        local rows = {}
        for _, e in ipairs(s.list) do
            if e.status == grp[1] then
                local item = { label = QuestLabel(e), entry = e, selected = dgEntry and dgEntry.id == e.id }
                if dgGroup and grouped then item.boxes = Boxes(e, members) else item.right = QuestRight(e) end
                if e.status == "done" then item.label = Faint(e.name) end
                rows[#rows + 1] = item
            end
        end
        if #rows > 0 then
            items[#items + 1] = { label = Faint(grp[2]), right = Faint(tostring(#rows)), header = true, note = true }
            for _, r in ipairs(rows) do items[#items + 1] = r end
        end
    end
    if #items == 0 then
        items = { { label = Faint(L.GUIDE_DG_EMPTY), note = true, header = true } }
    end
    local keep = dgw.QList.offset
    dgw.QList:SetItems(items)
    dgw.QList:SetOffset(keep)
    dgw.Others:SetText(s.others > 0 and L.GUIDE_DG_OTHERS:format(s.others) or (#s.list > 0 and L.GUIDE_DG_OTHERS_NONE or ""))
end

-- Une quête : sa feuille de route
local function FillDgQuest()
    local DG, Db, Circuit = mod.Dungeons, ns.Quests.Db, mod.Circuit
    local e, d = dgEntry, dgSel
    -- (son statut a pu changer depuis : la quête prise, rendue)
    for _, x in ipairs(DG.Quests(d).list) do
        if x.id == e.id then
            e = x
            dgEntry = x
        end
    end
    local road = DG.Road(e.id)
    if road ~= dgRoad then
        dgRoad = road
        dgCircuit = road.status == "lock" and not road.item and Circuit.BuildRoad(road, e.name) or nil
    end
    local level = UnitLevel("player") or 1
    dgw.QBack:SetText("< " .. d.name)
    dgw.QTitle:SetText(e.name .. "  " .. QuestColor(e.level) .. "[" .. e.level .. "]|r")
    dgw.QTag:SetText(L["GUIDE_DG_TAG_" .. (road.status == "closed" and "CLOSED" or e.status:upper())])
    local giver = Db.Name(e.giver) or ""
    local zone = ns.Dungeons.GiverZone and ns.Dungeons.GiverZone(e)
    dgw.QSub:SetText(giver .. (zone and (ns.SEP .. zone) or "") .. ns.SEP .. ORANGE .. L.QUESTMARK_TAG_DUNGEON .. "|r")
    -- (pourquoi, en clair)
    local q = Db.Quest(e.id)
    local taker = q and q.ends[1] and Db.Name(q.ends[1]) or nil
    local why
    if e.status == "done" then
        why = L.GUIDE_DG_WHY_DONE
    elseif e.status == "log" then
        why = (e.ready and taker) and L.GUIDE_DG_READY_TO:format(taker) or L.GUIDE_DG_WHY_LOG
    elseif e.status == "offer" then
        why = L.GUIDE_DG_WHY_OFFER
    elseif road.status == "closed" then
        why = road.why or L.GUIDE_DG_CLOSED
    else
        local lines = {}
        if #road.quests == 1 then lines[#lines + 1] = L.GUIDE_DG_WHY_CHAIN_ONE end
        if #road.quests > 1 then lines[#lines + 1] = L.GUIDE_DG_WHY_CHAIN:format(#road.quests) end
        if road.level then lines[#lines + 1] = L.GUIDE_DG_WHY_LEVEL:format(road.level, level) end
        why = table.concat(lines, " ")
    end
    dgw.QWhy:SetText(why)
    -- (les étapes : celles du circuit ; une quête du journal, ce qu'il reste à faire)
    local items, secs, n = {}, 0, 0
    if e.status == "log" then
        dgw.QHead:SetText(L.GUIDE_DG_TODO_HEAD)
        for _, o in ipairs(ns.Quests.Log.Objectives(e.id)) do
            local color = o.finished and "|cff40c040" or "|cffffffff"
            items[#items + 1] = { label = (o.finished and (CHECK .. " ") or "- ") .. color .. o.text .. "|r", note = true, progress = true }
        end
        if taker then items[#items + 1] = { label = Faint(L.GUIDE_DG_TURNIN:format(taker)), note = true, progress = true } end
        dgw.QInfo:SetText("")
    elseif e.status == "offer" then
        dgw.QHead:SetText(L.GUIDE_DG_STEPS_HEAD)
        items[#items + 1] = { label = GOLD .. "> 1|r  " .. L.GUIDE_STEP_TAKE .. "  " .. e.name, right = giver,
            entry = e, selected = true }
        dgw.QInfo:SetText("")
    elseif e.status == "lock" and road.status == "lock" then
        dgw.QHead:SetText(L.GUIDE_DG_STEPS_HEAD)
        if road.level then
            n = n + 1
            items[#items + 1] = { label = "|cffff7060" .. L.GUIDE_DG_STEP_LEVEL:format(road.level) .. "|r",
                right = L.GUIDE_DG_LEVELS_LEFT:format(road.level - level), note = true }
        end
        -- (une quête de la route que commence un objet : la liste des quêtes, sans circuit)
        for _, x in ipairs(road.item and road.quests or {}) do
            n = n + 1
            local what = x.item and L.GUIDE_DG_STEP_ITEM or (x.inLog and L.GUIDE_DG_STEP_FINISH or L.GUIDE_DG_STEP_DO)
            items[#items + 1] = { label = Faint(tostring(n)) .. "  " .. what .. "  " .. Db.Title(x.id), note = true }
        end
        for i, s in ipairs(dgCircuit and dgCircuit.stops or {}) do
            n = n + 1
            secs = secs + (s.secs or 0)
            local kind = L["GUIDE_STEP_" .. s.kind:upper()] or s.kind
            local mark = (n == 1) and (GOLD .. "> " .. n .. "|r") or Faint(tostring(n))
            local title = s.quests and s.quests[1] and Db.Title(s.quests[1]) or ""
            if s.target then title = ORANGE .. title .. "|r" end
            items[#items + 1] = { label = mark .. "  " .. kind .. "  " .. title, right = s.ref and Db.Name(s.ref) or "",
                stop = s, index = i, selected = n == 1 }
        end
        if not dgCircuit and not road.item then
            items[#items + 1] = { label = Faint(L.GUIDE_DG_NO_ROAD), note = true, progress = true }
        end
        local info = road.item and L.GUIDE_DG_QUESTS_INFO:format(#road.quests) or L.GUIDE_DG_STEPS_INFO:format(n, S.Duration(secs))
        local xp = DG.RoadXP(road)
        if xp > 0 then info = info .. ns.SEP .. GOLD .. "+" .. S.XP(xp) .. "|r" end
        dgw.QInfo:SetText(info)
    else
        dgw.QHead:SetText("")
        dgw.QInfo:SetText("")
    end
    dgw.QSteps:SetItems(items)
    -- (ce que la route ouvre aussi, qui l'a dans le groupe, ce qu'on attend)
    local more = {}
    if road.status == "lock" then
        local opens = DG.Opens(road, d)
        if #opens > 0 then
            local names = {}
            for _, o in ipairs(opens) do names[#names + 1] = QuestColor(o.level) .. "[" .. o.level .. "]|r " .. GOLD .. o.name .. "|r" end
            more[#more + 1] = Faint(L.GUIDE_DG_OPENS) .. " " .. table.concat(names, ", ")
        end
        if road.item then more[#more + 1] = Faint(L.GUIDE_DG_WAIT_ITEM:format(Db.Title(road.item))) end
        if road.level then more[#more + 1] = Faint(L.GUIDE_DG_WAIT_LEVEL:format(road.level)) end
    end
    local Party = ns.Quests.Party
    for _, m in ipairs(Party and Party.Roster and Party.Roster() or {}) do
        if Party.StateOf(m.name, e.id) == "log" then more[#more + 1] = L.GUIDE_DG_HAS_IT:format(m.colored or m.name) end
    end
    dgw.QMore:SetText(table.concat(more, "\n"))
    -- (les boutons : le rouge fait ce qui avance, le gris montre)
    local main
    if e.status == "offer" then
        main = L.GUIDE_HINT_GO
    elseif e.status == "log" then
        main = L.GUIDE_DG_ROUTE_ENTRANCE
    elseif e.status == "lock" and road.status == "lock" then
        main = L.GUIDE_HINT_LAUNCH
    end
    dgw.QGo:SetShown(main ~= nil)
    dgw.QShow:SetShown(main ~= nil)
    if main then
        dgw.QGo:SetText(main)
        dgw.QGo:SetEnabled(not (e.status == "lock" and (road.level or not dgCircuit)))
        dgw.QShow:SetText(e.status == "log" and L.GUIDE_DG_OPEN_PAGE or L.GUIDE_HINT_SHOW)
    end
end

local function FillDungeons()
    if not mod.Dungeons then return end
    -- (le donjon ouvert a pu disparaître de la liste : on remonte)
    if dgPage ~= "list" and not dgSel then dgPage = "list" end
    if dgPage == "quest" and not dgEntry then dgPage = "dungeon" end
    if dgSel then dgSel = mod.Dungeons.Find(dgSel.mapID) or dgSel end
    DgShowPage(dgPage)
    if dgPage == "list" then
        FillDgList()
    elseif dgPage == "dungeon" then
        FillDgDungeon()
    else
        FillDgQuest()
    end
end

---------------------------------------------------------------------------
-- L'onglet Que faire ?
---------------------------------------------------------------------------
local function FillXP()
    local level = UnitLevel("player") or 1
    local cur, max = UnitXP("player") or 0, UnitXPMax("player") or 1
    acc.who:SetText(L.GUIDE_ACC_WHO:format(UnitName and UnitName("player") or "", level))
    if level >= 60 or max <= 0 then
        xpBar.fill:SetWidth(1)
        xpBar.fill:Hide()
        xpRight:SetText(L.GUIDE_MAX_LEVEL)
        return
    end
    local pct = math.max(0, math.min(1, cur / max))
    xpBar.fill:Show()
    xpBar.fill:SetWidth(math.max(1, (xpBar:GetWidth() - 2) * pct))
    xpRight:SetText(L.GUIDE_XP_LEFT:format(S.Num(max - cur), level + 1))
end

-- (le rythme : trois boutons, le choisi en or)
local function FillPaces()
    local pace = ns.db and ns.db.options.guidePace or "balanced"
    for _, b in ipairs(acc.paces) do b:SetSelected(b.pace == pace) end
end

-- (les rappels : les maîtres de vol pas encore appris près de toi ; rend sa hauteur)
local function FillRemind()
    local G = ns.TravelGraph
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    local list = G and G.Unlearned and G.Unlearned(here, 1600, 2) or {}
    -- (les rappels coupés dans l'écran Niveau, 1.14.0)
    if ns.db and ns.db.options.guideReminders == false then list = {} end
    for i = 1, 2 do
        local fs = acc.remind[i]
        local r = list[i]
        if r then
            fs:SetText(L.GUIDE_REMIND_FLIGHT:format(r.name) .. UI.Hex("textDim") .. ns.SEP
                .. (ns.RouteHud and ns.RouteHud.Yards(r.dist) or "") .. "|r")
            fs:Show()
        else
            fs:Hide()
        end
    end
    acc.well:SetShown(#list > 0)
    return #list
end

-- (2.6.7) L'Accueil coule : chaque ligne prend la hauteur de son texte, à la
-- taille du texte réglée (Réglages, 80 à 150 %) ; ce qui ne tient pas sur une
-- ligne passe dessous, un texte trop long finit par « … ». Avant, tout était
-- posé au pixel pour la taille du jeu, et les textes plus grands se
-- chevauchaient.
local function LineH(fs, min)
    local _, size = fs:GetFont()
    return math.max(min or 0, math.ceil((size or 12) * 1.2))
end
-- (la largeur du texte entier, même coupé par « … » dans son cadre)
local function TextW(fs)
    local get = fs.GetUnboundedStringWidth or fs.GetStringWidth
    return math.ceil(get(fs) or 0)
end

-- Des boutons rangés en lignes, sur la largeur w : autant par ligne qu'il en
-- tient, chacun élargi en proportion de son texte ; les lignes depuis y,
-- hautes de h ; rend le bas de la dernière
local function Rows(parent, list, w, y, h, gap)
    local rows, cur, used = {}, {}, 0
    for _, it in ipairs(list) do
        if #cur > 0 and used + gap + it.need > w then
            rows[#rows + 1] = cur
            cur, used = {}, 0
        end
        used = used + (#cur > 0 and gap or 0) + it.need
        cur[#cur + 1] = it
    end
    if #cur > 0 then rows[#rows + 1] = cur end
    for k, row in ipairs(rows) do
        local sum = 0
        for _, it in ipairs(row) do sum = sum + it.need end
        local extra = math.max(0, w - sum - gap * (#row - 1))
        local x = 0
        for _, it in ipairs(row) do
            local bw = math.floor(it.need + extra * it.need / sum)
            it.b:ClearAllPoints()
            it.b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -(y + (k - 1) * (h + gap)))
            it.b:SetSize(bw, h)
            x = x + bw + gap
        end
    end
    return y + #rows * (h + gap) - gap
end

-- Le haut : ton nom et l'XP qui reste (à droite, ou dessous), la barre, le
-- rythme (ses boutons à côté de « Rythme », ou dessous) ; rend le bas
local function LayoutTop(now, w)
    local y = 2
    acc.who:ClearAllPoints()
    acc.who:SetPoint("TOPLEFT", 0, -y)
    xpRight:ClearAllPoints()
    local h1 = LineH(acc.who)
    if TextW(acc.who) + 12 + TextW(xpRight) <= w then
        xpRight:SetPoint("RIGHT", now, "TOPRIGHT", 0, -(y + h1 / 2))
        y = y + math.max(h1, LineH(xpRight))
    else
        acc.who:SetPoint("RIGHT", now, "RIGHT", 0, 0)
        y = y + h1
        xpRight:SetPoint("TOPLEFT", 0, -y)
        y = y + LineH(xpRight)
    end
    y = y + 3
    xpBar:ClearAllPoints()
    xpBar:SetPoint("TOPLEFT", 0, -y)
    xpBar:SetPoint("RIGHT", now, "RIGHT", 0, 0)
    y = y + 6 + 10
    -- (le rythme)
    local bh, total = 22, -4
    for _, b in ipairs(acc.paces) do
        bh = math.max(bh, LineH(b.text) + 8)
        b:SetSize(TextW(b.text) + 14, bh)
        total = total + b:GetWidth() + 4
    end
    acc.paceLabel:ClearAllPoints()
    local x
    if TextW(acc.paceLabel) + 8 + total <= w then
        acc.paceLabel:SetPoint("LEFT", now, "TOPLEFT", 0, -(y + bh / 2))
        x = TextW(acc.paceLabel) + 8
    else
        acc.paceLabel:SetPoint("TOPLEFT", 0, -y)
        y = y + LineH(acc.paceLabel) + 4
        x = 0
    end
    for _, b in ipairs(acc.paces) do
        if x > 0 and x + b:GetWidth() > w then x, y = 0, y + bh + 4 end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", now, "TOPLEFT", x, -y)
        x = x + b:GetWidth() + 4
    end
    return y + bh + 10
end

-- Le bas : « Ta route de 1 à 60 › » et « Menu : … » côte à côte, ou l'un
-- sur l'autre ; rend leur hauteur
local function LayoutLinks(w)
    local lh = math.max(20, LineH(acc.link.text))
    local mw = TextW(acc.more.text) + 4
    acc.link:SetHeight(lh)
    acc.more:SetSize(mw, lh)
    acc.link:ClearAllPoints()
    acc.more:ClearAllPoints()
    acc.more.text:ClearAllPoints()
    if TextW(acc.link.text) + 8 + mw <= w then
        acc.more:SetPoint("BOTTOMRIGHT", 0, 4)
        acc.more.text:SetPoint("RIGHT", 0, 0)
        acc.link:SetPoint("BOTTOMLEFT", 0, 4)
        acc.link:SetPoint("RIGHT", acc.more, "LEFT", -8, 0)
        return lh + 4
    end
    acc.more:SetPoint("BOTTOMLEFT", 0, 4)
    acc.more.text:SetPoint("LEFT", 0, 0)
    acc.link:SetPoint("BOTTOMLEFT", 0, 4 + lh + 2)
    acc.link:SetPoint("RIGHT", bodies.now, "RIGHT", 0, 0)
    return 2 * lh + 6
end

local function FillNow(r)
    FillXP()
    FillPaces()
    local now = bodies.now
    -- (pas encore de taille, à la première ouverture : celle du suivi, en
    -- attendant OnSizeChanged)
    local w, hBody = math.floor(now:GetWidth() or 0), math.floor(now:GetHeight() or 0)
    if w <= 0 then w = 280 end
    if hBody <= 0 then hBody = 460 end
    local pad = hostPad and ns.PadUI() or false
    local y = LayoutTop(now, w)
    local bottom = LayoutLinks(w)
    -- (les boutons : Commencer, Ajouter au chemin, Pourquoi ? ; leur texte
    -- reste dans le bouton)
    local bh = math.max(28, LineH(acc.start:GetFontString()) + 10)
    local items = {}
    for _, b in ipairs({ acc.start, acc.add, acc.why }) do
        local fs = b:GetFontString()
        local left = (b.glyph and pad) and 28 or 6
        if b.glyph then b.glyph:SetShown(pad) end
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", left, 0)
        fs:SetPoint("RIGHT", -6, 0)
        items[#items + 1] = { b = b, need = TextW(fs) + left + 8 }
    end
    local btnH = Rows(acc.buttons, items, w, 0, bh, 6)
    acc.buttons:SetHeight(btnH)
    -- (les rappels)
    local shown = FillRemind()
    local lab, rh = LineH(acc.well.label), LineH(acc.remind[1])
    for i, fs in ipairs(acc.remind) do
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", 10, -(7 + lab + (i - 1) * (rh + 2)))
        fs:SetPoint("RIGHT", acc.well, "RIGHT", -10, 0)
    end
    local wellH = shown > 0 and (7 + lab + shown * (rh + 2) + 6) or 0
    acc.well:SetHeight(math.max(1, wellH))
    -- (les cartes : à la hauteur de leurs lignes, autant qu'il en tient)
    local h1, h2 = 18, 12
    local kindW = 0
    for i, b in ipairs(cards) do
        local c = r.cards[i]
        if c then FillCard(b, c) end
        h1 = math.max(h1, LineH(b.title), LineH(b.kind), LineH(b.time))
        h2 = math.max(h2, LineH(b.why))
        if c then kindW = math.max(kindW, TextW(b.kind)) end
    end
    kindW = math.min(kindW, math.floor(w * 0.4))
    local cardH = 7 + h1 + 4 + h2 + 7
    local room = hBody - y - bottom - 8 - (btnH + 8) - (wellH > 0 and wellH + 8 or 0)
    local fit = math.max(1, math.floor((room + ACC_CARD_GAP) / (cardH + ACC_CARD_GAP)))
    local n = math.min(#r.cards, #cards, fit)
    if acc.sel > n then acc.sel = 1 end
    for i, b in ipairs(cards) do
        if i <= n then
            FillCard(b, r.cards[i])
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", now, "TOPLEFT", 0, -(y + (i - 1) * (cardH + ACC_CARD_GAP)))
            b:SetPoint("RIGHT", now, "RIGHT", 0, 0)
            b:SetHeight(cardH)
            b:Place(h1, kindW)
            -- (« en comptant le chemin » si le titre garde au moins 80 px)
            b.time:SetText(b.timeFull)
            if 10 + 18 + 7 + kindW + 4 + 80 + 6 + TextW(b.time) + 10 > w then b.time:SetText(b.timeShort) end
        else
            b.card = nil
            b:Hide()
        end
    end
    nowEmpty:ClearAllPoints()
    nowEmpty:SetPoint("TOPLEFT", 8, -(y + 10))
    nowEmpty:SetPoint("RIGHT", now, "RIGHT", -8, 0)
    nowEmpty:SetShown(n == 0)
    nowEmpty:SetText(L.GUIDE_NONE)
    -- (sous les cartes : les boutons, les rappels ; les liens en bas)
    y = y + math.max(1, n) * (cardH + ACC_CARD_GAP) + 4
    acc.buttons:ClearAllPoints()
    acc.buttons:SetPoint("TOPLEFT", now, "TOPLEFT", 0, -y)
    acc.buttons:SetPoint("RIGHT", now, "RIGHT", 0, 0)
    acc.buttons:SetShown(n > 0)
    acc.well:ClearAllPoints()
    acc.well:SetPoint("TOPLEFT", now, "TOPLEFT", 0, -(y + (n > 0 and btnH + 8 or 0)))
    acc.well:SetPoint("RIGHT", now, "RIGHT", 0, 0)
    -- (Ta route de 1 à 60 : un clic ; à la manette, Menu, dont elle est la
    -- première ligne : plus de pastille ici, View ajoute au chemin)
    acc.linkGlyph:SetShown(false)
    acc.link.text:ClearAllPoints()
    acc.link.text:SetPoint("LEFT", 0, 0)
end

-- La proposition choisie, et ce qu'on en fait (A : la commencer ; View :
-- l'ajouter au chemin ; Y : l'itinéraire jusqu'à elle)
local function SelectedCard()
    local b = cards[acc.sel]
    return b and b:IsShown() and b.card or nil
end

local function StartCard()
    local c = SelectedCard()
    if not c then return end
    local Circuit = mod.Circuit
    Circuit.Start(Circuit.Build(c))
end

local function AddCard()
    local c = SelectedCard()
    local T = ns.Travel
    if not (c and T) then return end
    local built = mod.Circuit.Build(c)
    local goals = {}
    for _, s in ipairs(built and built.stops or {}) do
        if s.point then
            local g = T.Copy(s.point)
            g.name = g.name or mod.Circuit.Label(s)
            goals[#goals + 1] = g
        end
    end
    local n = #goals > 0 and T.EnqueueMany(goals) or 0
    if n > 0 then ns.Print(L.GUIDE_ADDED_TO_PATH:format(n, c.title or "")) end
end

-- Y : l'itinéraire jusqu'à la première étape de la proposition, sans la
-- commencer (la règle : Y l'itinéraire, View au chemin ; 6 décembre)
local function RouteCard()
    local c = SelectedCard()
    local T = ns.Travel
    if not (c and T) then return end
    local built = mod.Circuit.Build(c)
    for _, s in ipairs(built and built.stops or {}) do
        if s.point then
            local g = T.Copy(s.point)
            g.name = g.name or mod.Circuit.Label(s)
            T.Go(g)
            return
        end
    end
    ns.Print(L.TRAVEL_NO_THERE)
end
GP.StartCard, GP.AddCard = StartCard, AddCard

---------------------------------------------------------------------------
-- Le contenu
---------------------------------------------------------------------------
-- La liste des quêtes de la carte est l'hôte, et elle a la manette
local function PadHere()
    local QP = ns.QuestPanel
    return host ~= nil and QP ~= nil and QP.GuideFocused ~= nil and QP.GuideFocused()
end

local function Fill()
    if not (root and root:IsShown()) then return end
    -- (les pastilles LT / RT : sur la carte, la manette branchée ; dans le suivi, la manette est au jeu)
    local pad = hostPad and ns.PadUI() or false
    -- (1.13.2, maquette « Accueil » : plus d'onglets ; l'Accueil en haut du
    -- panneau, les autres pages sous un lien de retour)
    bar:Hide()
    for key, body in pairs(bodies) do
        body:ClearAllPoints()
        body:SetPoint("TOPLEFT", 4, key == "now" and -2 or -26)
        body:SetPoint("BOTTOMRIGHT", -4, 4)
        body:SetShown(key == tab)
    end
    acc.back:SetShown(tab ~= "now")
    for _, g in ipairs(GP.dgGlyphs or {}) do g:SetShown(pad) end
    if hostTitle then hostTitle:SetText(L.GUIDE_TITLE_LEVEL:format(UnitLevel("player") or 1)) end
    -- (les propositions seulement pour les onglets qui les montrent, 1.6.1)
    local r = (tab == "now" or tab == "take") and S.Get(function() Fill() end) or nil
    if tab == "now" then
        if r then FillNow(r) else
            FillXP()
            -- (le haut et les liens à leur place, en attendant les propositions)
            local w = math.floor(bodies.now:GetWidth() or 0)
            if w <= 0 then w = 280 end
            nowEmpty:ClearAllPoints()
            nowEmpty:SetPoint("TOPLEFT", 8, -(LayoutTop(bodies.now, w) + 10))
            nowEmpty:SetPoint("RIGHT", bodies.now, "RIGHT", -8, 0)
            LayoutLinks(w)
            for _, b in ipairs(cards) do b:Hide() end
            nowEmpty:SetText(L.GUIDE_COMPUTING)
            nowEmpty:Show()
        end
    elseif tab == "circuit" then
        FillCircuit()
    elseif tab == "take" then
        if r then FillTake(r) else
            takeList:SetItems({ { label = UI.Hex("textDim") .. L.GUIDE_COMPUTING .. "|r", note = true } })
        end
    elseif tab == "dungeons" then
        FillDungeons()
    else
        FillRoute(Plan.Route(function() Fill() end))
    end
end
GP.Refresh = Fill

-- (ce qui change le contenu affiché : une fois, un peu après)
local pending = false
local function Soon()
    if pending or not (root and root:IsShown()) then return end
    pending = true
    C_Timer.After(REFRESH_DELAY, function()
        pending = false
        Fill()
    end)
end

local function FirstFocus()
    if not root then return nil end
    if tab == "now" then
        local b = cards[acc.sel]
        if b and b:IsShown() then return b end
        for _, c in ipairs(cards) do if c:IsShown() then return c end end
        return nil
    end
    if tab == "circuit" then
        local c = mod.Circuit.Active()
        if not c then return nil end
        for _, row in ipairs(circuitList.rows) do
            if row.item and row.item.index == c.at then return row end
        end
        return circuitList.rows[1]
    end
    if tab == "dungeons" then
        if dgPage == "quest" then
            if dgw.QGo:IsShown() and dgw.QGo:IsEnabled() then return dgw.QGo end
            return dgw.QShow:IsShown() and dgw.QShow or dgw.QBack
        end
        -- (la ligne choisie, sinon la première qui n'est pas une rubrique)
        local l = dgPage == "list" and dgw.List or dgw.QList
        local first
        for _, row in ipairs(l.rows) do
            if row.item and not row.noGamepad and row:IsShown() then
                if row.item.selected then return row end
                first = first or row
            end
        end
        return first or (dgPage == "list" and dgw.List.rows[1] or dgw.Back)
    end
    local l = tab == "take" and takeList or routeList
    return l.rows[1]
end
GP.First = FirstFocus

local function FocusFirst()
    C_Timer.After(0.05, function()
        -- (dans le suivi, carte fermée, la manette est au jeu : pas de croix à poser)
        if not (root and root:IsShown()) or not PadHere() then return end
        local f = FirstFocus()
        if f and f:IsVisible() then F.SetCurrent(f) end
    end)
end

local function SetTab(key)
    -- (1.13.2 : le circuit est dans « Ta route », UI/PathView.lua ; l'Accueil à sa place)
    if key == "circuit" then key = "now" end
    tab = key
    Fill()
    FocusFirst()
end

GP.SetTab = SetTab
function GP.Tab() return tab end

local function CycleTab(dir)
    local at = 1
    for i, k in ipairs(TABS) do if k == tab then at = i end end
    SetTab(TABS[(at - 1 + dir) % #TABS + 1])
end

local function CyclePace(dir)
    if not ns.db then return end
    local at = 2
    for i, k in ipairs(PACES) do if k == ns.db.options.guidePace then at = i end end
    ns.db.options.guidePace = PACES[(at - 1 + dir) % #PACES + 1]
    ns.Fire("OPTIONS")
    Fill()
end

-- L'onglet Donjons : descendre (un donjon, une quête), remonter, le groupe
DgOpenDungeon = function(d)
    if not d then return end
    dgSel, dgEntry, dgPage = d, nil, "dungeon"
    dgw.QList.offset = 0
    Fill()
    FocusFirst()
end

DgOpenQuest = function(e)
    if not e then return end
    dgEntry, dgPage, dgRoad, dgCircuit = e, "quest", nil, nil
    Fill()
    FocusFirst()
end

-- (B : un cran plus haut ; rend vrai s'il y avait où remonter)
DgUp = function()
    if dgPage == "quest" then
        dgPage = "dungeon"
    elseif dgPage == "dungeon" then
        dgPage = "list"
    else
        return false
    end
    Fill()
    FocusFirst()
    return true
end

DgToggleGroup = function()
    dgGroup = not dgGroup
    Fill()
end

-- Le bouton rouge d'une quête : y aller, l'entrée du donjon, ou son circuit
DgMain = function()
    local e = dgEntry
    if not (e and dgSel) then return end
    if e.status == "offer" then
        if ns.Dungeons.RouteToGiver then ns.Dungeons.RouteToGiver(e) end
    elseif e.status == "log" then
        local _, _, point = mod.Dungeons.Entrance(dgSel)
        if point then S.GoTo({ point = point }) end
    elseif dgCircuit and dgw.QGo:IsEnabled() then
        -- (le circuit est refait au moment de partir : depuis là où tu es)
        local c = mod.Circuit.BuildRoad(mod.Dungeons.Road(e.id), e.name) or dgCircuit
        if mod.Circuit.Start(c) then SetTab("now") end
    end
end

-- La vue de la carte, si elle est ouverte (plein écran ou réduite), sinon nil
local function MapView()
    return ns.FullMap() and ns.MapShown() and ns.Map.View.Frame() or nil
end

-- Voir sur la carte : la carte ouverte, la vue y glisse. La carte fermée (le
-- Guide dans le suivi), l'endroit est retenu et la discussion dit d'ouvrir la
-- carte : la vue y glisse quand le joueur l'ouvre (MAP_SHOW, plus bas).
-- Jamais en ouvrant la carte d'ici (ToggleWorldMap) : son ouverture tournerait
-- au nom de l'addon, l'interface manette en prendrait son état, et le jeu
-- bloquerait ensuite SetPreferredGamepadInteractTarget jusqu'au /reload
-- (1.5.0, comme la fermeture par HideUIPanel : UI/MapChrome.lua).
local pendingShow
ShowThere = function(what)
    if not what then return end
    if MapView() then
        S.ShowOnMap(what)
        return
    end
    pendingShow = what
    ns.Print(L.GUIDE_SHOW_OPEN_MAP)
end

-- (l'entrée d'un donjon, le donneur d'une quête de l'onglet Donjons : ce que la carte montre)
local function DungeonSpot(d)
    local u, v = mod.Dungeons.Entrance(d)
    if u then return { kind = "dungeon", eu = u, ev = v } end
end

local function GiverSpot(e)
    local Pl = ns.TravelPlanner
    local here = Pl and Pl.PlayerPoint()
    local hu, hv
    if here then hu, hv = Pl.UV(here) end
    local best, bestD
    for _, p in ipairs(e and e.giver and ns.Quests.Db.Places(e.giver) or {}) do
        local dd = hu and (p[1] - hu) ^ 2 + (p[2] - hv) ^ 2 or 0
        if not bestD or dd < bestD then best, bestD = p, dd end
    end
    return best and { spot = { best[1], best[2] } } or nil
end

-- Le bouton gris d'une quête : la fiche (une quête du journal), sinon le donneur
-- ou la première étape sur la carte
local function DgShow()
    local e = dgEntry
    if not e then return end
    if e.status == "log" then
        if ns.QuestPanel and ns.QuestPanel.OpenID then ns.QuestPanel.OpenID(e.id) end
        return
    end
    local s = dgCircuit and dgCircuit.stops[1]
    ShowThere(s and { spot = { s.u, s.v } } or GiverSpot(e))
end

-- Y : la proposition, le donneur ou la zone choisis, sur la carte
local function ShowFocused()
    local f = F.Current()
    if not f then return end
    if tab == "dungeons" then
        local item = f.item
        if item and item.dungeon then
            ShowThere(DungeonSpot(item.dungeon))
        elseif item and item.entry then
            ShowThere(item.entry.status == "log" and dgSel and DungeonSpot(dgSel) or GiverSpot(item.entry))
        elseif item and item.stop then
            ShowThere({ spot = { item.stop.u, item.stop.v } })
        elseif dgPage == "quest" then
            ShowThere((dgEntry and dgEntry.status == "log" and dgSel and DungeonSpot(dgSel)) or GiverSpot(dgEntry))
        elseif dgSel then
            ShowThere(DungeonSpot(dgSel))
        end
        return
    end
    if f.card then
        ShowThere(f.card)
    elseif f.item and f.item.giver then
        ShowThere(f.item.giver)
    elseif f.item and f.item.stop then
        ShowThere({ spot = { f.item.stop.u, f.item.stop.v } })
    elseif f.item and f.item.step then
        ShowThere({ zone = f.item.step.zone })
    end
end

local function Tab(parent, key, label, prev)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(24)
    b.noGamepad = true           -- (LT / RT : la croix ne s'y arrête pas)
    b.text = UI.Text(b, "GameFontDisable", label)
    b.text:SetPoint("CENTER", 0, 1)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetHeight(2)
    b.line:SetPoint("BOTTOMLEFT", 0, 0)
    b.line:SetPoint("BOTTOMRIGHT", 0, 0)
    b.line:SetColorTexture(1, 0.82, 0, 1)
    b:SetScript("OnClick", function() SetTab(key) end)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 12, 0) end
    return b
end

-- L'onglet Donjons : trois pages au même endroit (la liste, un donjon, une quête)
local function BuildDungeons(dungeons)
    for _, key in ipairs({ "list", "dungeon", "quest" }) do
        local p = CreateFrame("Frame", nil, dungeons)
        p:SetAllPoints()
        p:Hide()
        dgw.Pages[key] = p
    end
    -- (un bouton avec la pastille de son bouton de manette, montrée la manette branchée)
    local glyphs = {}
    local function PadButton(parent, text, w, h, style, key)
        local b = UI.Button(parent, text, w, h, style)
        if key then
            b.glyph = UI.CreateGlyph(b, h >= 24 and 18 or 14)
            b.glyph:SetPoint("LEFT", 5, 0)
            b.glyph:SetKey(key)
            glyphs[#glyphs + 1] = b.glyph
        end
        return b
    end
    GP.dgGlyphs = glyphs

    -- (la liste des donjons)
    local list = dgw.Pages.list
    dgw.Intro = UI.DimText(list, "")
    dgw.Intro:SetPoint("TOPLEFT", 0, 0)
    dgw.Intro:SetPoint("RIGHT", list, "RIGHT", 0, 0)
    dgw.Intro:SetJustifyH("LEFT")
    dgw.Legend = UI.Text(list, "GameFontDisableSmall")
    dgw.Legend:SetPoint("TOPLEFT", 0, -32)
    dgw.Legend:SetPoint("RIGHT", list, "RIGHT", 0, 0)
    dgw.Legend:SetJustifyH("LEFT")
    dgw.Legend:SetWordWrap(false)
    dgw.List = List(list, function(item, button)
        if not item.dungeon then return end
        if button == "RightButton" then ShowThere(DungeonSpot(item.dungeon)) else DgOpenDungeon(item.dungeon) end
    end, DungeonTip, 50)
    dgw.List:SetPoint("TOPLEFT", 0, -50)
    dgw.List:SetPoint("BOTTOMRIGHT", 0, 0)

    -- (un donjon : en haut, remonter et le groupe ; son nom, ses niveaux, la barre de ses quêtes)
    local dun = dgw.Pages.dungeon
    dgw.Back = PadButton(dun, "", 150, 22, "grey", "PAD2")
    dgw.Back:SetPoint("TOPLEFT", 0, 0)
    dgw.Back:SetScript("OnClick", function() DgUp() end)
    dgw.GroupBtn = PadButton(dun, "", 130, 22, "grey", "PADBACK")
    dgw.GroupBtn:SetPoint("TOPRIGHT", 0, 0)
    dgw.GroupBtn:SetScript("OnClick", function() DgToggleGroup() end)
    UI.Tip(dgw.GroupBtn, L.GUIDE_DG_GROUP, L.GUIDE_DG_GROUP_TIP)
    dgw.Title = UI.Text(dun, "GameFontNormalLarge")
    dgw.Title:SetPoint("TOPLEFT", 0, -30)
    dgw.Title:SetPoint("RIGHT", dun, "RIGHT", 0, 0)
    dgw.Title:SetJustifyH("LEFT")
    dgw.Title:SetWordWrap(false)
    dgw.Sub = UI.DimText(dun, "")
    dgw.Sub:SetPoint("TOPLEFT", 0, -52)
    dgw.Sub:SetPoint("RIGHT", dun, "RIGHT", 0, 0)
    dgw.Sub:SetJustifyH("LEFT")
    dgw.Sub:SetWordWrap(false)
    dgw.Bar = Segments(dun, 10)
    dgw.Bar:SetPoint("TOPLEFT", 0, -70)
    dgw.Bar:SetPoint("RIGHT", dun, "RIGHT", 0, 0)
    dgw.BarLegend = UI.Text(dun, "GameFontHighlightSmall")
    dgw.BarLegend:SetPoint("TOPLEFT", 0, -86)
    dgw.BarLegend:SetPoint("RIGHT", dun, "RIGHT", 0, 0)
    dgw.BarLegend:SetJustifyH("LEFT")
    dgw.BarLegend:SetWordWrap(false)
    dgw.GroupLine = UI.Text(dun, "GameFontHighlightSmall")
    dgw.GroupLine:SetPoint("RIGHT", dun, "RIGHT", 0, 0)
    dgw.GroupLine:SetJustifyH("LEFT")
    dgw.GroupLine:SetSpacing(3)
    dgw.GroupLine:Hide()
    dgw.QList = List(dun, function(item, button)
        if not item.entry then return end
        if button == "RightButton" then
            ShowThere(item.entry.status == "log" and DungeonSpot(dgSel) or GiverSpot(item.entry))
        else
            DgOpenQuest(item.entry)
        end
    end, QuestTip, 150)
    dgw.Others = UI.DimText(dun, "")
    dgw.Others:SetPoint("BOTTOMLEFT", 0, 32)
    dgw.Others:SetPoint("RIGHT", dun, "RIGHT", 0, 0)
    dgw.Others:SetJustifyH("LEFT")
    dgw.Show = PadButton(dun, L.GUIDE_DG_SHOW_ENTRANCE, 180, 24, "grey", "PAD4")
    dgw.Show:SetPoint("BOTTOMLEFT", 0, 2)
    dgw.Show:SetPoint("RIGHT", dun, "BOTTOM", -3, 0)
    dgw.Show:SetScript("OnClick", function() if dgSel then ShowThere(DungeonSpot(dgSel)) end end)
    dgw.Go = UI.Button(dun, L.GUIDE_DG_ROUTE_ENTRANCE, 180, 24)
    dgw.Go:SetPoint("BOTTOMRIGHT", 0, 2)
    dgw.Go:SetPoint("LEFT", dun, "BOTTOM", 3, 0)
    dgw.Go:SetScript("OnClick", function()
        if not dgSel then return end
        local _, _, point = mod.Dungeons.Entrance(dgSel)
        if point then S.GoTo({ point = point }) end
    end)

    -- (une quête : remonter, son nom et son statut, pourquoi, ses étapes, ses deux boutons)
    local qp = dgw.Pages.quest
    dgw.QBack = PadButton(qp, "", 200, 22, "grey", "PAD2")
    dgw.QBack:SetPoint("TOPLEFT", 0, 0)
    dgw.QBack:SetScript("OnClick", function() DgUp() end)
    dgw.QTag = UI.Tag(qp, "")
    dgw.QTag:SetPoint("TOPRIGHT", 0, -32)
    dgw.QTitle = UI.Text(qp, "GameFontNormalLarge")
    dgw.QTitle:SetPoint("TOPLEFT", 0, -30)
    dgw.QTitle:SetPoint("RIGHT", dgw.QTag, "LEFT", -6, 0)
    dgw.QTitle:SetJustifyH("LEFT")
    dgw.QTitle:SetWordWrap(false)
    dgw.QSub = UI.DimText(qp, "")
    dgw.QSub:SetPoint("TOPLEFT", 0, -52)
    dgw.QSub:SetPoint("RIGHT", qp, "RIGHT", 0, 0)
    dgw.QSub:SetJustifyH("LEFT")
    dgw.QSub:SetWordWrap(false)
    dgw.QWhyBox = CreateFrame("Frame", nil, qp)
    dgw.QWhyBox:SetPoint("TOPLEFT", 0, -70)
    dgw.QWhyBox:SetPoint("RIGHT", qp, "RIGHT", 0, 0)
    dgw.QWhyBox:SetHeight(40)
    local well = dgw.QWhyBox:CreateTexture(nil, "BACKGROUND")
    well:SetAllPoints()
    UI.Fill(well, "well", 1)
    UI.Border(dgw.QWhyBox, "edgeDim", 1)
    dgw.QWhy = UI.Text(dgw.QWhyBox, "GameFontHighlightSmall")
    dgw.QWhy:SetPoint("TOPLEFT", 8, -6)
    dgw.QWhy:SetPoint("BOTTOMRIGHT", -8, 6)
    dgw.QWhy:SetJustifyH("LEFT")
    dgw.QWhy:SetJustifyV("MIDDLE")
    dgw.QHead = UI.Text(qp, "GameFontDisableSmall")
    dgw.QHead:SetPoint("TOPLEFT", 0, -120)
    dgw.QInfo = UI.DimText(qp, "")
    dgw.QInfo:SetPoint("TOPRIGHT", 0, -120)
    dgw.QInfo:SetJustifyH("RIGHT")
    local rule = qp:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 0, -134)
    rule:SetPoint("RIGHT", qp, "RIGHT", 0, 0)
    rule:SetColorTexture(1, 0.82, 0, 0.22)
    dgw.QSteps = List(qp, function(item, button)
        if item.stop then
            if button == "RightButton" then ShowThere({ spot = { item.stop.u, item.stop.v } }) else DgMain() end
        elseif item.entry then
            if button == "RightButton" then ShowThere(GiverSpot(item.entry)) else DgMain() end
        end
    end, function(row, item) if item.stop then StopTip(row, item) end end, 150)
    dgw.QSteps:SetPoint("TOPLEFT", 0, -140)
    dgw.QSteps:SetPoint("BOTTOMRIGHT", 0, 96)
    dgw.QMore = UI.Text(qp, "GameFontHighlightSmall")
    dgw.QMore:SetPoint("BOTTOMLEFT", 0, 34)
    dgw.QMore:SetPoint("RIGHT", qp, "RIGHT", 0, 0)
    dgw.QMore:SetJustifyH("LEFT")
    dgw.QMore:SetSpacing(3)
    dgw.QShow = PadButton(qp, "", 180, 24, "grey", "PAD4")
    dgw.QShow:SetPoint("BOTTOMLEFT", 0, 2)
    dgw.QShow:SetPoint("RIGHT", qp, "BOTTOM", -3, 0)
    dgw.QShow:SetScript("OnClick", DgShow)
    dgw.QGo = PadButton(qp, "", 180, 24, "red", "PAD1")
    dgw.QGo:SetPoint("BOTTOMRIGHT", 0, 2)
    dgw.QGo:SetPoint("LEFT", qp, "BOTTOM", 3, 0)
    dgw.QGo:SetScript("OnClick", function() DgMain() end)
end

local function Build()
    if root then return end
    root = CreateFrame("Frame", nil, UIParent)
    -- (2.3.6 : le Guide grossit d'un bloc avec la taille du texte ; collé aux
    -- bords de son hôte, il garde sa place, ses lignes ne se chevauchent pas)
    if UI.Zoom then UI.Zoom(root, { fit = false }) end
    root:Hide()

    -- (les onglets, entre les pastilles LT et RT)
    bar = CreateFrame("Frame", nil, root)
    bar:SetPoint("TOPLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", 0, 0)
    bar:SetHeight(TABS_H)
    lb = UI.CreateGlyph(bar, 18)
    lb:SetKey("PADLSHOULDER")
    lb:SetPoint("LEFT", 4, 0)
    tabs = {}
    local labels = { now = L.GUIDE_TAB_NOW, circuit = L.GUIDE_TAB_CIRCUIT, take = L.GUIDE_TAB_TAKE,
        route = L.GUIDE_TAB_ROUTE, dungeons = L.GUIDE_TAB_DUNGEONS }
    local prev
    for _, key in ipairs(TABS) do
        local t = Tab(bar, key, labels[key], prev)
        tabs[key] = t
        prev = t
    end
    tabs.now:SetPoint("LEFT", lb, "RIGHT", 8, 0)
    rb = UI.CreateGlyph(bar, 18)
    rb:SetKey("PADRSHOULDER")
    rb:SetPoint("LEFT", prev, "RIGHT", 8, 0)

    bodies = {}
    for _, key in ipairs(TABS) do
        local body = CreateFrame("Frame", nil, root)
        body:SetPoint("TOPLEFT", 4, -(TABS_H + 8))
        body:SetPoint("BOTTOMRIGHT", -4, 4)
        body:Hide()
        bodies[key] = body
    end

    -- L'Accueil (1.13.2, maquette « Accueil ») : ton nom et ton niveau, l'XP qui
    -- reste, la barre ; le rythme en trois boutons ; quatre propositions ;
    -- Commencer, Ajouter au chemin, Pourquoi ? ; les rappels ; « Ta route de 1
    -- à 60 › »
    local now = bodies.now
    -- (2.6.7 : l'Accueil coule, FillNow ; refait quand sa place change)
    now:SetScript("OnSizeChanged", function() if tab == "now" then Soon() end end)
    acc.who = UI.Text(now, "GameFontHighlightSmall")
    acc.who:SetWordWrap(false)
    acc.who:SetPoint("TOPLEFT", 0, -4)
    acc.who:SetJustifyH("LEFT")
    xpRight = UI.DimText(now, "")
    xpRight:SetPoint("TOPRIGHT", 0, -4)
    xpBar = CreateFrame("Frame", nil, now)
    xpBar:SetHeight(6)
    xpBar:SetPoint("TOPLEFT", 0, -20)
    xpBar:SetPoint("RIGHT", now, "RIGHT", 0, 0)
    local track = xpBar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    UI.Fill(track, "well", 1)
    UI.Border(xpBar, "edgeDim", 1)
    xpBar.fill = xpBar:CreateTexture(nil, "ARTWORK")
    xpBar.fill:SetPoint("TOPLEFT", 1, -1)
    xpBar.fill:SetPoint("BOTTOMLEFT", 1, 1)
    xpBar.fill:SetWidth(1)
    UI.Gradient(xpBar.fill, "VERTICAL", 0.54, 0.43, 0.16, 1, 1, 0.82, 0, 1)
    -- (le rythme)
    acc.paceLabel = UI.DimText(now, L.GUIDE_PACE_LABEL)
    acc.paceLabel:SetPoint("TOPLEFT", 0, -40)
    acc.paces = {}
    local prevPace
    for _, pace in ipairs(PACES) do
        local b = CreateFrame("Button", nil, now)
        b:SetHeight(22)
        b.pace = pace
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetAllPoints()
        b.edge = UI.Border(b, 1, 1, 1, 0.18)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.82, 0, 0.1)
        b.text = UI.Text(b, "GameFontNormalSmall", PaceName(pace))
        b.text:SetPoint("CENTER")
        b:SetWidth(math.ceil(b.text:GetStringWidth()) + 14)
        function b:SetSelected(on)
            self.bg:SetColorTexture(on and 1 or 0, on and 0.82 or 0, 0, on and 0.18 or 0.55)
            self.edge:SetColor(on and 1 or 1, on and 0.82 or 1, on and 0 or 1, on and 0.9 or 0.18)
            if on then self.text:SetTextColor(1, 1, 1) else self.text:SetTextColor(1, 0.82, 0) end
        end
        b:SetScript("OnClick", function(self)
            if not ns.db then return end
            ns.db.options.guidePace = self.pace
            ns.Fire("OPTIONS")
            Fill()
        end)
        UI.Tip(b, L.OPT_GUIDE_PACE, L.OPT_GUIDE_PACE_TIP)
        b.noGamepad = true          -- (LB / RB à la manette)
        if prevPace then b:SetPoint("LEFT", prevPace, "RIGHT", 4, 0) else b:SetPoint("LEFT", acc.paceLabel, "RIGHT", 8, 0) end
        prevPace = b
        acc.paces[#acc.paces + 1] = b
    end
    -- (les propositions)
    local list = CreateFrame("Frame", nil, now)
    list:SetPoint("TOPLEFT", 0, -70)
    list:SetPoint("RIGHT", now, "RIGHT", 0, 0)
    list:SetHeight(4 * (ACC_CARD_H + ACC_CARD_GAP))
    for i = 1, 4 do cards[i] = Card(list, i) end
    nowEmpty = UI.DimText(now, "", "GameFontHighlight")
    nowEmpty:SetPoint("TOPLEFT", 8, -80)
    nowEmpty:SetPoint("RIGHT", now, "RIGHT", -8, 0)
    nowEmpty:SetJustifyH("LEFT")
    -- (Commencer, Ajouter au chemin, Pourquoi ?)
    acc.buttons = CreateFrame("Frame", nil, now)
    acc.buttons:SetHeight(28)
    local function Btn(text, style, key)
        local b = UI.Button(acc.buttons, text, 100, 28, style)
        if key then
            b.glyph = UI.CreateGlyph(b, 18)
            b.glyph:SetPoint("LEFT", 6, 0)
            b.glyph:SetKey(key)
        end
        b.noGamepad = true
        return b
    end
    acc.why = Btn(L.GUIDE_WHY_BUTTON, "grey")
    acc.why:SetWidth(92)
    acc.why:SetPoint("TOPRIGHT", 0, 0)
    -- (1.14.0 : l'écran Niveau, maquette « Accueil » ; l'info-bulle de la carte dit déjà ses raisons)
    acc.why:SetScript("OnClick", function() if mod.Level then mod.Level.Open() end end)
    acc.start = Btn(L.GUIDE_START, "red", "PAD1")
    acc.start:SetPoint("TOPLEFT", 0, 0)
    acc.start:SetPoint("RIGHT", acc.buttons, "CENTER", -49, 0)
    acc.start:SetScript("OnClick", function() StartCard() end)
    acc.add = Btn(L.GUIDE_ADD_TO_PATH, "grey", "PADBACK")
    acc.add:SetPoint("LEFT", acc.start, "RIGHT", 6, 0)
    acc.add:SetPoint("RIGHT", acc.why, "LEFT", -6, 0)
    acc.add:SetScript("OnClick", function() AddCard() end)
    -- (les rappels)
    acc.well = UI.Well(now)
    acc.well.label = UI.Label(acc.well, L.GUIDE_REMINDERS)
    acc.well.label:SetPoint("TOPLEFT", 10, -7)
    acc.remind = {}
    for i = 1, 2 do
        local fs = UI.Text(acc.well, "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", 10, -(7 + 14 + (i - 1) * 16))
        fs:SetPoint("RIGHT", acc.well, "RIGHT", -10, 0)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        acc.remind[i] = fs
    end
    acc.well:Hide()
    -- (en bas : « Ta route de 1 à 60 › », View à la manette)
    acc.link = CreateFrame("Button", nil, now)
    acc.link:SetHeight(20)
    acc.link:SetPoint("BOTTOMLEFT", 0, 4)
    acc.link:SetPoint("RIGHT", now, "RIGHT", 0, 0)
    acc.linkGlyph = UI.CreateGlyph(acc.link, 16)
    acc.linkGlyph:SetPoint("LEFT", 0, 0)
    acc.linkGlyph:SetKey("PADBACK")
    acc.link.text = UI.Text(acc.link, "GameFontNormalSmall", L.GUIDE_ROUTE_LINK)
    acc.link.text:SetPoint("LEFT", 0, 0)
    acc.link:SetScript("OnClick", function() if mod.Level then mod.Level.Open() else SetTab("route") end end)
    acc.link.noGamepad = true
    -- (à droite, en gris : les pages À prendre et Donjons, par le menu)
    acc.more = CreateFrame("Button", nil, now)
    acc.more:SetHeight(20)
    acc.more:SetPoint("BOTTOMRIGHT", 0, 4)
    acc.more.text = UI.DimText(acc.more, L.GUIDE_MORE_LINK)
    acc.more.text:SetPoint("RIGHT", 0, 0)
    acc.more:SetWidth(math.ceil(acc.more.text:GetStringWidth()) + 4)
    acc.more:SetScript("OnClick", function(self) GP.MoreMenu(self) end)
    acc.more.noGamepad = true
    acc.link:SetPoint("RIGHT", acc.more, "LEFT", -8, 0)

    -- (les autres pages, depuis l'Accueil : un lien de retour en haut)
    acc.back = CreateFrame("Button", nil, root)
    acc.back:SetHeight(20)
    acc.back:SetPoint("TOPLEFT", 4, -2)
    acc.back.text = UI.Text(acc.back, "GameFontNormalSmall", L.GUIDE_BACK_HOME)
    acc.back.text:SetPoint("LEFT", 0, 0)
    acc.back:SetWidth(math.ceil(acc.back.text:GetStringWidth()) + 8)
    acc.back:SetScript("OnClick", function() SetTab("now") end)
    acc.back.noGamepad = true
    acc.back:Hide()

    -- À prendre : les donneurs
    local take = bodies.take
    takeIntro = UI.DimText(take, "")
    takeIntro:SetPoint("TOPLEFT", 0, 0)
    takeIntro:SetPoint("RIGHT", take, "RIGHT", 0, 0)
    takeIntro:SetJustifyH("LEFT")
    takeList = List(take, function(item, button)
        if item.note then return end
        if button == "RightButton" then ShowThere(item.giver) else S.GoTo(item.giver) end
    end, GiverTip)
    takeList:SetPoint("TOPLEFT", 0, -34)
    takeList:SetPoint("BOTTOMRIGHT", 0, 0)

    -- Circuit : les étapes de la proposition lancée, ses deux boutons en bas
    local circuit = bodies.circuit
    circuitHead = UI.Text(circuit, "GameFontNormalLarge")
    circuitHead:SetPoint("TOPLEFT", 0, 0)
    circuitHead:SetPoint("RIGHT", circuit, "RIGHT", -170, 0)
    circuitHead:SetJustifyH("LEFT")
    circuitHead:SetWordWrap(false)
    circuitInfo = UI.DimText(circuit, "")
    circuitInfo:SetPoint("TOPRIGHT", 0, -3)
    circuitInfo:SetJustifyH("RIGHT")
    circuitEmpty = UI.DimText(circuit, L.GUIDE_CIRCUIT_NONE, "GameFontHighlight")
    circuitEmpty:SetPoint("TOPLEFT", 8, -16)
    circuitEmpty:SetPoint("RIGHT", circuit, "RIGHT", -8, 0)
    circuitEmpty:SetJustifyH("LEFT")
    circuitList = List(circuit, function(item, button)
        if not item.stop then return end
        if button == "RightButton" then
            ShowThere({ spot = { item.stop.u, item.stop.v } })
        else
            mod.Circuit.Jump(item.index)
        end
    end, StopTip, 150)
    circuitList:SetPoint("TOPLEFT", 0, -28)
    circuitList:SetPoint("BOTTOMRIGHT", 0, 34)
    -- (Passer et Arrêter : la moitié de la largeur chacun)
    skipButton = UI.Button(circuit, L.GUIDE_CIRCUIT_SKIP, 180, 24, "grey")
    skipButton:SetPoint("BOTTOMLEFT", 0, 4)
    skipButton:SetPoint("RIGHT", circuit, "BOTTOM", -3, 0)
    skipButton:SetScript("OnClick", function() mod.Circuit.Skip() end)
    stopButton = UI.Button(circuit, L.GUIDE_CIRCUIT_STOP, 180, 24, "grey")
    stopButton:SetPoint("BOTTOMRIGHT", 0, 4)
    stopButton:SetPoint("LEFT", circuit, "BOTTOM", 3, 0)
    stopButton:SetScript("OnClick", function() mod.Circuit.Stop() end)

    -- Ta route : les zones, puis les donjons en bas
    local route = bodies.route
    routeNote = UI.DimText(route, L.GUIDE_ROUTE_INTRO)
    routeNote:SetPoint("TOPLEFT", 0, 0)
    routeNote:SetPoint("RIGHT", route, "RIGHT", 0, 0)
    routeNote:SetJustifyH("LEFT")
    routeList = List(route, function(item)
        if item.step then ShowThere({ zone = item.step.zone }) end
    end)
    routeList:SetPoint("TOPLEFT", 0, -34)
    routeList:SetPoint("BOTTOMRIGHT", 0, 72)
    routeDungeons = UI.Text(route, "GameFontHighlightSmall")
    routeDungeons:SetPoint("TOPLEFT", routeList, "BOTTOMLEFT", 0, -8)
    routeDungeons:SetPoint("RIGHT", route, "RIGHT", 0, 0)
    routeDungeons:SetJustifyH("LEFT")
    routeDungeons:SetSpacing(2)

    BuildDungeons(bodies.dungeons)
end

-- Le contenu posé dans un cadre de l'hôte, sur toute sa surface :
--   opts.title   la ligne de titre de l'hôte, qui dit « Le Guide · niveau N »
--   opts.pad     les pastilles LT / RT des onglets (la liste de la carte)
-- Un seul hôte à la fois : posé ailleurs, il y passe.
function GP.Attach(parent, opts)
    if not (parent and ns.Ready()) then return end
    opts = opts or {}
    -- (déjà là : rien à refaire, le suivi le redemande à chaque mise à jour)
    if root and host == parent and root:IsShown() then
        hostTitle = opts.title
        return
    end
    Build()
    host, hostTitle, hostPad = parent, opts.title, opts.pad and true or false
    root:SetParent(parent)
    -- (2.7.1 : dans un cadre qui grossit d'un bloc, il grossit avec lui ;
    -- ailleurs, dans le suivi des quêtes aussi, à la taille du texte)
    if UI.Rezoom then UI.Rezoom(root) end
    root:ClearAllPoints()
    root:SetAllPoints(parent)
    root:SetFrameStrata(parent:GetFrameStrata())
    root:SetFrameLevel(parent:GetFrameLevel() + 2)
    root:Show()
    Fill()
    FocusFirst()
end

-- Rendu par son hôte (seulement par celui où il est)
function GP.Detach(parent)
    if not root or (parent and parent ~= host) then return end
    host, hostTitle, hostPad = nil, nil, false
    GameTooltip_Hide()
    root:Hide()
    root:SetParent(UIParent)
    root:ClearAllPoints()
end

function GP.Shown() return root ~= nil and root:IsShown() end

-- Le nombre de ses propositions (la pastille « 3 idées » de l'onglet du
-- Guide), ou nil tant qu'elles ne sont pas prêtes. (1.6.1) La pastille ne
-- lance plus le calcul : il se fait en arrière-plan, carte fermée, après ce
-- qui le change (Suggest.lua, qui dit GUIDE_SUGGEST quand il est prêt)
function GP.Count()
    local r = S.Ready()
    return r and #r.cards or nil
end

-- La carte s'ouvre : la vue y glisse vers ce qu'on voulait voir (le Guide
-- était dans le suivi) ; elle se ferme : on l'oublie
ns.On("MAP_SHOW", function()
    C_Timer.After(0.1, function()
        local what = pendingShow
        pendingShow = nil
        if what and MapView() then S.ShowOnMap(what) end
    end)
end)
ns.On("MAP_HIDE", function() pendingShow = nil end)
-- (la taille du texte change : l'Accueil se remet en place, 2.6.7)
ns.On("TEXT_SIZE", function() Soon() end)

-- La manette dans le Guide, sur la carte (le panneau de droite le montre
-- quand l'objectif n'est pas « quêtes libres », 1.10.0 ; RT y entre) : la
-- croix et A, ceux des fenêtres ; LB / RB ses onglets (Que faire ?,
-- Circuit...), LT ⇄ Objectif (UI/GoalPicker.lua), B ou RT revient à la
-- carte, Y voir sur la carte, View passer l'étape (Circuit), X la taille de
-- la carte. Le rythme : la croix jusqu'à son bouton, puis A
P.DefineContext("guide", 53, function() return GP.Shown() and PadHere() end, "window")
local A_HINTS = { now = "GUIDE_HINT_LAUNCH", circuit = "GUIDE_HINT_JUMP", take = "GUIDE_HINT_GO", route = "GUIDE_HINT_SHOW" }
-- (l'onglet Donjons : A ouvre le donjon, puis la quête ; sur une quête, A fait ce que dit le
-- bouton rouge, depuis une étape aussi)
local function DgHintA()
    if dgPage == "list" then return "GUIDE_HINT_OPEN_DUNGEON" end
    if dgPage == "dungeon" then return "GUIDE_HINT_ROAD" end
    local f = F.Current()
    if f == dgw.QShow then return dgw.QShow:GetText() end
    if dgw.QGo and dgw.QGo:IsShown() and dgw.QGo:IsEnabled() then return dgw.QGo:GetText() end
end
-- (Menu à la manette, ou « Menu : … » en bas de l'Accueil : les pages À
-- prendre et Donjons, en attendant l'objectif Donjon, 1.15.0)
local function MoreMenu(anchor)
    local items = {
        -- (Ta route de 1 à 60, l'écran Niveau : ici depuis que View ajoute la
        -- proposition au chemin, 6 décembre)
        { L.GUIDE_ROUTE_LINK, function() if mod.Level then mod.Level.Open() else SetTab("route") end end },
        { L.GUIDE_TAB_TAKE, function() SetTab("take") end },
        { L.GUIDE_TAB_DUNGEONS, function() SetTab("dungeons") end },
    }
    local x, y = GetCursorPosition()
    local m = UI.ShowMenu(items, x, y, L.GUIDE_TAB_NOW)
    if m and anchor then
        m:ClearAllPoints()
        m:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 4)
    end
end
GP.MoreMenu = MoreMenu
GP.ShowThere = function(what) ShowThere(what) end

P.SetAction("guide", "PAD1", function()
    local f = F.Current()
    if tab == "now" then
        StartCard()
        return
    end
    if tab == "dungeons" and dgPage == "quest" and f and f.item then
        DgMain()
        return
    end
    F.Activate("LeftButton")
end, function()
    if tab == "now" then return SelectedCard() and "GUIDE_START" or nil end
    if tab == "dungeons" then return DgHintA() end
    return A_HINTS[tab]
end)
-- (LB / RB : le rythme, sur l'Accueil)
P.SetAction("guide", "PADLSHOULDER", function() if tab == "now" then CyclePace(-1) end end)
P.SetAction("guide", "PADRSHOULDER", function() if tab == "now" then CyclePace(1) end end, function()
    return tab == "now" and "GUIDE_HINT_PACE" or nil
end)
-- (LT : ⇄ Objectif, la fenêtre « Tes objectifs » ; RT : retour à la carte)
P.SetAction("guide", "PADLTRIGGER", function() if ns.GoalPicker then ns.GoalPicker.Open() end end, "HINT_GOAL")
P.SetAction("guide", "PADRTRIGGER", function() ns.QuestPanel.PadMenu() end, "HINT_BACK_MAP")
-- (Y : sur l'Accueil, l'itinéraire jusqu'à la proposition ; ailleurs, voir sur la carte)
P.SetAction("guide", "PAD4", function()
    if tab == "now" then RouteCard() else ShowFocused() end
end, function()
    if tab == "now" then return SelectedCard() and "FICHE_ROUTE" or nil end
    return "GUIDE_HINT_SHOW"
end)
P.SetAction("guide", "PAD3", ns.PadMapSize, ns.PadMapSizeHint)
-- (View : sur l'Accueil, la proposition au chemin ; sur un donjon, qui a quoi
-- dans le groupe. Ta route de 1 à 60 : Menu)
P.SetAction("guide", "PADBACK", function()
    if tab == "now" then
        AddCard()
    elseif tab == "dungeons" and dgPage == "dungeon" then
        DgToggleGroup()
    end
end, function()
    if tab == "now" then return SelectedCard() and "GUIDE_ADD_TO_PATH" or nil end
    if tab == "dungeons" and dgPage == "dungeon" then return "GUIDE_DG_GROUP" end
end)
P.SetAction("guide", "PADFORWARD", function() if tab == "now" then MoreMenu(root) end end, function()
    return tab == "now" and "GUIDE_HINT_MORE" or nil
end)
-- (B : dans les Donjons, un cran plus haut ; une autre page, l'Accueil ; sur l'Accueil, la carte)
P.SetAction("guide", "PAD2", function()
    if tab == "dungeons" and DgUp() then return end
    if tab ~= "now" then
        SetTab("now")
        return
    end
    ns.QuestPanel.Blur()
end, function()
    if tab == "dungeons" and dgPage == "quest" and dgSel then return dgSel.name end
    if tab == "dungeons" and dgPage == "dungeon" then return "GUIDE_TAB_DUNGEONS" end
    if tab ~= "now" then return "GUIDE_TAB_NOW" end
    return "HINT_BACK_MAP"
end)
F.WINDOW_CONTEXTS.guide = true

-- (ce qui change le contenu affiché)
for _, e in ipairs({ "QUESTS_CHANGED", "OPTIONS", "GUIDE_ROUTE", "GUIDE_SUGGEST", "TRAVEL", "GUIDE_CIRCUIT", "QUESTS_PARTY" }) do
    ns.On(e, Soon)
end
local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA" }) do events:RegisterEvent(e) end
events:SetScript("OnEvent", Soon)
