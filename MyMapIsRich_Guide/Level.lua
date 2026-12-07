-- L'écran Niveau (1.14.0, maquette « Niveau ») : ce que tu vises pour monter,
-- ta feuille de route zone par zone, et la zone choisie. Une grande fenêtre
-- (le jeu reste visible autour, 2.3.3), ouverte par « Régler › » (Tes objectifs, Ta
-- route), « Pourquoi ? » et « Ta route de 1 à 60 › » (l'Accueil du Guide).
--   l'en-tête   ton nom, ta race, ta classe et ton niveau ; l'objectif
--               (Niveau ; Donjon, Métiers… viendront) ; ta zone ; ×
--   1 · Ce que tu vises
--               ton niveau, l'XP qui reste et sa barre ; Montée guidée ou
--               Quêtes libres (l'objectif) ; le rythme (2.6.1 : plus de
--               « Jusqu'au niveau », la route va toujours jusqu'au 60) ; le niveau des monstres, de −6 à +3 (levelBelow,
--               levelAbove du cœur : la difficulté du Guide ; 2.6.8 : on clique
--               la case, sous 0 le bas, 0 et au-dessus le haut) ; les donjons,
--               les rappels ; (2.6.3) les quêtes élites, pour les deux façons
--               de monter (questElites du cœur : Quests/Offers.lua, EliteOut)
--   2 · Ta feuille de route
--               une ligne par tranche de niveaux (Plan.Route) : la tranche, la
--               zone, ses quêtes ; « retour » quand la zone est déjà plus haut
--   3 · La zone choisie
--               pourquoi le Guide la choisit ; « Prendre … à la place » (l'autre
--               zone, Plan.Swap, et la suite se recalcule) ; ce qu'il y fait (tes
--               étapes, ses propositions) ou ce que tu y feras ; les rappels ;
--               comment y aller (le trajet, par étapes) ; A Reprendre le chemin
--               ou Mettre au chemin, Y Voir sur la carte
-- (2.6.8) Chaque bloc prend la hauteur de son texte, le suivant se pose dessous
-- (comme l'Accueil du Guide en 2.6.7) : rien ne se chevauche, à toutes les
-- tailles du texte ; ce qui ne tient plus dans la colonne n'est pas montré.
-- À la manette (carte ouverte) : la croix d'un élément à l'autre, A les presse,
-- Y voir la zone sur la carte, View la mettre au chemin, LT / RT l'autre zone,
-- B ferme. À la souris, tout se clique.
-- Écarts : seul l'objectif Niveau a son écran ; les sorts à apprendre n'ont
-- pas de données (seuls les vols sont rappelés) ; pas d'XP à l'heure pour la
-- route entière ; la route part de ton niveau (pas de tranche « faite »).
local _, mod = ...
local ns = MyMapIsRich and MyMapIsRich.Plus
if not ns then return end
local L = ns.L
local UI = ns.UI
local P = ns.Pad
local F = ns.Focus

local LV = {}
mod.Level = LV

local S, Plan = mod.Suggest, mod.Plan

local W, H = 1248, 680
local HEAD_H = 48
local COL1, COL2, COL3 = 300, 440, 484
local GAP = 12
local TOP = HEAD_H + GAP
local SEC_H = H - TOP
local MAX_ROWS = 14
local FOOT_H = 62            -- (colonne 3 : sous ce bas, la règle et les boutons A, Y)
local PACES = { "fast", "balanced", "all" }
local GOLD = { 1, 0.82, 0 }
local GOOD = { 0.25, 1, 0.25 }
local BAD = { 1, 0.38, 0.38 }
local KIND_COLORS = { walk = { 1, 0.82, 0 }, flight = { 0.18, 0.42, 0.88 }, boat = { 0.35, 0.62, 1 },
    zeppelin = { 1, 0.38, 0.32 }, portal = { 0.75, 0.45, 1 }, tram = { 0.65, 0.72, 0.8 }, teleport = { 0.45, 0.85, 1 } }

local win
local rows = {}
local sel = 1                -- la ligne choisie de la feuille de route
local route                  -- la route affichée (Plan.Route), jusqu'au 60

local function Opt() return ns.db and ns.db.options or {} end
local function Level() return UnitLevel("player") or 1 end

-- (2.6.8) La hauteur d'une ligne de texte, à la taille du texte réglée ; et
-- celle d'un texte qui passe à la ligne (au moins une ligne)
local function LineH(fs, min)
    local _, size = fs:GetFont()
    return math.max(min or 0, math.ceil((size or 12) * 1.2))
end
local function TextH(fs, min)
    local h = (fs:GetText() or "") ~= "" and math.ceil(fs:GetStringHeight() or 0) or 0
    return math.max(LineH(fs, min), h)
end

---------------------------------------------------------------------------
-- Les petites pièces
---------------------------------------------------------------------------
-- Une section : le fond des panneaux, son liseré, sa barre de titre en or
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

-- Un bouton d'onglet (le rythme) : le choisi en or
local function Tab(parent, text, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(24)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.edge = UI.Border(b, 1, 1, 1, 0.18)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.1)
    b.text = UI.Text(b, "GameFontNormalSmall", text)
    b.text:SetPoint("LEFT", 2, 0)
    b.text:SetPoint("RIGHT", -2, 0)
    b.text:SetWordWrap(false)
    function b:SetSelected(on)
        self.bg:SetColorTexture(on and 1 or 0, on and 0.82 or 0, 0, on and 0.18 or 0.55)
        self.edge:SetColor(1, on and 0.82 or 1, on and 0 or 1, on and 0.9 or 0.18)
        if on then self.text:SetTextColor(1, 1, 1) else self.text:SetTextColor(1, 0.82, 0) end
    end
    b:SetScript("OnClick", onClick)
    return b
end

local function Changed()
    ns.Fire("OPTIONS")
    LV.Refresh()
end

local PACE_HELP = { fast = "LEVEL_PACE_FAST", balanced = "LEVEL_PACE_BALANCED", all = "LEVEL_PACE_ALL" }
-- (le nom court sur l'onglet, le nom entier dans son info-bulle)
local PACE_TAB = { all = "LEVEL_PACE_ALL_SHORT" }

-- La phrase du niveau des monstres, selon la fourchette (dans l'info-bulle des cases)
local function MobHelp()
    local below, above = tonumber(Opt().levelBelow) or 6, tonumber(Opt().levelAbove) or 3
    return above >= 3 and L.LEVEL_MOB_HARD or (below >= 5 and L.LEVEL_MOB_EASY or L.LEVEL_MOB_RANGE_HELP)
end

---------------------------------------------------------------------------
-- 1 · Ce que tu vises
---------------------------------------------------------------------------
local function BuildAim(s)
    s.lvl = UI.Text(s, "GameFontHighlight")
    s.lvl:SetPoint("TOPLEFT", 12, -44)
    s.xp = UI.DimText(s, "")
    s.xp:SetPoint("TOPRIGHT", -12, -45)
    local bar = CreateFrame("Frame", nil, s)
    bar:SetHeight(6)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    UI.Fill(bar.bg, "well", 1)
    UI.Border(bar, "edgeDim", 1)
    bar.fill = bar:CreateTexture(nil, "ARTWORK")
    bar.fill:SetPoint("TOPLEFT", 1, -1)
    bar.fill:SetPoint("BOTTOMLEFT", 1, 1)
    UI.Gradient(bar.fill, "VERTICAL", 0.54, 0.43, 0.16, 1, 1, 0.82, 0, 1)
    s.xpBar = bar
    -- (les deux façons de monter : l'objectif ; chaque cadre prend la hauteur
    -- de sa description, FillAim)
    s.modes = {}
    for i, m in ipairs({ { "level", L.GOAL_LEVEL, L.LEVEL_GUIDED_DESC }, { "free", L.GOAL_FREE, L.LEVEL_FREE_DESC } }) do
        local b = CreateFrame("Button", nil, s)
        b:SetHeight(54)
        b.key = m[1]
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetAllPoints()
        UI.Fade(b.bg, "VERTICAL", "panelBottom", 1, "panelTop", 1)
        b.edge = UI.Border(b, "panelEdge", 1)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.82, 0, 0.07)
        b.name = UI.Text(b, "GameFontNormal", m[2])
        b.name:SetPoint("TOPLEFT", 12, -8)
        b.desc = UI.DimText(b, m[3])
        b.desc:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -3)
        b.desc:SetPoint("RIGHT", b, "RIGHT", -12, 0)
        b.desc:SetJustifyH("LEFT")
        b:SetScript("OnClick", function(self)
            if ns.Goals then ns.Goals.Set(self.key) end
            LV.Refresh()
        end)
        s.modes[i] = b
    end
    -- (les réglages de la montée guidée, dans une zone en retrait)
    local well = UI.Well(s)
    s.well = well
    well.paceLabel = UI.DimText(well, L.GUIDE_PACE_LABEL)
    well.paces = {}
    local pw = math.floor((COL1 - 20 - 24 - 6) / 3)
    for i, pace in ipairs(PACES) do
        local key = "GUIDE_PACE_" .. pace:upper()
        local b = Tab(well, L[PACE_TAB[pace] or key], function()
            Opt().guidePace = pace
            Changed()
        end)
        b.pace = pace
        b:SetWidth(pw)
        UI.Tip(b, L[key], L[PACE_HELP[pace]])
        well.paces[i] = b
    end
    well.paceHelp = UI.Text(well, "GameFontDisableSmall")
    well.paceHelp:SetPoint("RIGHT", well, "RIGHT", -12, 0)
    well.paceHelp:SetJustifyH("LEFT")
    -- (le niveau des monstres : dix cases de −6 à +3, la fourchette allumée ;
    -- 2.6.8 : une case cliquée sous 0 fixe le bas, à 0 et au-dessus le haut)
    well.mobLabel = UI.DimText(well, L.LEVEL_MOBS)
    well.mobAbs = UI.Text(well, "GameFontHighlightSmall")
    well.cells = {}
    local cw = math.floor((COL1 - 20 - 24 - 9 * 2) / 10)
    for i = 1, 10 do
        local c = CreateFrame("Button", nil, well)
        c:SetSize(cw, 20)
        c.bg = c:CreateTexture(nil, "BACKGROUND")
        c.bg:SetAllPoints()
        c.edge = UI.Border(c, 1, 1, 1, 0.12)
        local hl = c:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.18)
        c.text = UI.Text(c, "GameFontHighlightSmall")
        c.text:SetPoint("CENTER")
        c.d = i - 7
        c.text:SetText(c.d > 0 and ("+" .. c.d) or tostring(c.d))
        c:SetScript("OnClick", function(self)
            if self.d < 0 then Opt().levelBelow = -self.d else Opt().levelAbove = self.d end
            Changed()
        end)
        UI.Tip(c, L.LEVEL_MOBS, function() return MobHelp() .. "\n\n" .. L.LEVEL_MOB_CLICK end)
        well.cells[i] = c
    end
    -- (les donjons, les rappels)
    well.dungeons = UI.Check(well, L.LEVEL_OPT_DUNGEONS, "GameFontHighlightSmall", 20)
    well.dungeons:SetScript("OnClick", function(self)
        Opt().guideDungeons = self:GetChecked() and true or false
        -- (2.6.1 : plus de donjon, le circuit d'un donjon en cours s'arrête)
        local c = not Opt().guideDungeons and mod.Circuit and mod.Circuit.Active()
        if c and c.kind == "dungeon" then mod.Circuit.Stop() end
        Changed()
    end)
    well.reminders = UI.Check(well, L.LEVEL_OPT_REMINDERS, "GameFontHighlightSmall", 20)
    well.reminders:SetScript("OnClick", function(self)
        Opt().guideReminders = self:GetChecked() and true or false
        Changed()
    end)
    -- (2.6.3 : les quêtes élites, hors de la zone en retrait : elles valent pour
    -- les deux façons de monter, le Guide et les « ! » des quêtes libres)
    s.elites = UI.Check(s, L.GOALS_ELITES, "GameFontHighlightSmall", 20)
    s.elites:SetPoint("TOPLEFT", well, "BOTTOMLEFT", 8, -8)
    UI.Tip(s.elites, L.GOALS_ELITES, L.GOALS_ELITES_TIP)
    s.elites:SetScript("OnClick", function(self)
        Opt().questElites = self:GetChecked() and true or false
        Changed()
    end)
    -- (en quêtes libres seulement : ce que valent tes zones)
    s.foot = UI.Text(s, "GameFontDisableSmall")
    s.foot:SetPoint("BOTTOMLEFT", 12, 12)
    s.foot:SetPoint("RIGHT", s, "RIGHT", -12, 0)
    s.foot:SetJustifyH("LEFT")
end

local function MobColor(d)
    if d <= -6 then return 0.62, 0.62, 0.62 end
    if d <= -3 then return 0.25, 0.75, 0.25 end
    if d <= 2 then return 1, 1, 0 end
    return 1, 0.5, 0.25
end

-- (2.6.8) La colonne 1 de haut en bas : chaque bloc sous le précédent, à la
-- hauteur de son texte
local function LayoutAim(s)
    local y = 44
    y = y + math.max(LineH(s.lvl), LineH(s.xp)) + 6
    s.xpBar:ClearAllPoints()
    s.xpBar:SetPoint("TOPLEFT", 12, -y)
    s.xpBar:SetPoint("TOPRIGHT", -12, -y)
    y = y + 6 + 14
    for _, b in ipairs(s.modes) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 10, -y)
        b:SetPoint("RIGHT", s, "RIGHT", -10, 0)
        local h = 8 + LineH(b.name) + 3 + TextH(b.desc) + 9
        b:SetHeight(h)
        y = y + h + 6
    end
    local well = s.well
    well:ClearAllPoints()
    well:SetPoint("TOPLEFT", 10, -(y + 4))
    well:SetPoint("RIGHT", s, "RIGHT", -10, 0)
    -- (dans la zone en retrait)
    local w = 12
    well.paceLabel:ClearAllPoints()
    well.paceLabel:SetPoint("TOPLEFT", 12, -w)
    w = w + LineH(well.paceLabel) + 4
    local tabH = LineH(well.paces[1].text, 16) + 8
    for i, b in ipairs(well.paces) do
        b:ClearAllPoints()
        b:SetHeight(tabH)
        b:SetPoint("TOPLEFT", 12 + (i - 1) * (b:GetWidth() + 3), -w)
    end
    w = w + tabH + 6
    well.paceHelp:ClearAllPoints()
    well.paceHelp:SetPoint("TOPLEFT", 12, -w)
    well.paceHelp:SetPoint("RIGHT", well, "RIGHT", -12, 0)
    w = w + TextH(well.paceHelp) + 14
    well.mobLabel:ClearAllPoints()
    well.mobLabel:SetPoint("TOPLEFT", 12, -w)
    well.mobAbs:ClearAllPoints()
    well.mobAbs:SetPoint("TOPRIGHT", -12, -w)
    w = w + math.max(LineH(well.mobLabel), LineH(well.mobAbs)) + 4
    local cellH = LineH(well.cells[1].text, 16) + 6
    for i, c in ipairs(well.cells) do
        c:ClearAllPoints()
        c:SetHeight(cellH)
        c:SetPoint("TOPLEFT", 12 + (i - 1) * (c:GetWidth() + 2), -w)
    end
    w = w + cellH + 14
    for _, cb in ipairs({ well.dungeons, well.reminders }) do
        local h = LineH(cb.text, 20)
        cb:ClearAllPoints()
        cb:SetPoint("TOPLEFT", 8, -(w + (h - 20) / 2))
        w = w + h + 6
    end
    well:SetHeight(w + 4)
end

local function FillAim(s)
    local level = Level()
    local cur, max = UnitXP("player") or 0, UnitXPMax("player") or 1
    s.lvl:SetText(L.LEVEL_N:format(level))
    s.xp:SetText(level < 60 and L.GUIDE_XP_LEFT:format(S.Num(max - cur), level + 1) or L.GUIDE_MAX_LEVEL)
    local goal = ns.Goals and ns.Goals.Active() or "free"
    local guided = goal == "level"
    for _, b in ipairs(s.modes) do
        local on = b.key == goal
        if on then b.edge:SetColor(1, 0.82, 0, 1) else b.edge:SetColor("panelEdge", 1) end
        b.bg:SetAlpha(on and 1 or 0.7)
    end
    local well = s.well
    well:SetAlpha(guided and 1 or 0.45)
    local pace = Opt().guidePace or "balanced"
    for _, b in ipairs(well.paces) do b:SetSelected(b.pace == pace) end
    well.paceHelp:SetText(L[PACE_HELP[pace] or "LEVEL_PACE_BALANCED"])
    local below, above = tonumber(Opt().levelBelow) or 6, tonumber(Opt().levelAbove) or 3
    local lo, hi = -below, above
    well.mobAbs:SetText(L.LEVEL_MOB_RANGE:format(math.max(1, level + lo), level + hi))
    for _, c in ipairs(well.cells) do
        local r, g, b = MobColor(c.d)
        local on = c.d >= lo and c.d <= hi
        c.bg:SetColorTexture(on and r or 0, on and g or 0, on and b or 0, on and 1 or 0.35)
        c.edge:SetColor(on and r or 1, on and g or 1, on and b or 1, on and 1 or 0.12)
        if on then c.text:SetTextColor(0, 0, 0) else c.text:SetTextColor(r, g, b) end
        c:SetAlpha(on and 1 or 0.7)
    end
    well.dungeons:SetChecked(Opt().guideDungeons ~= false)
    well.reminders:SetChecked(Opt().guideReminders ~= false)
    s.elites:SetChecked(Opt().questElites ~= false)
    s.foot:SetText(guided and "" or L.LEVEL_FOOT_FREE)
    LayoutAim(s)
    -- (la barre d'XP : la largeur de la colonne, moins ses marges)
    local pct = (max > 0 and level < 60) and math.max(0, math.min(1, cur / max)) or 1
    s.xpBar.fill:SetWidth(math.max(1, (COL1 - 24 - 2) * pct))
end

---------------------------------------------------------------------------
-- 2 · Ta feuille de route
---------------------------------------------------------------------------
local Select                 -- (plus bas)

local function Row(s, i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, s)
    r.index = i
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.edge = UI.Border(r, 1, 0.82, 0, 1)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.07)
    -- (la frise à gauche : un trait, un point ; le point d'or pour ta tranche)
    r.line = s:CreateTexture(nil, "ARTWORK")
    r.line:SetWidth(2)
    r.line:SetPoint("TOPLEFT", r, "TOPLEFT", -10, 0)
    r.line:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", -10, -1)
    r.dot = UI.Disc(s, 8, "OVERLAY", 0)
    r.dot:ClearAllPoints()
    r.dot:SetPoint("CENTER", r, "LEFT", -9, 0)
    r.dot:SetColorTexture(1, 1, 1, 1)
    -- (2.6.8 : une seule ligne, la tranche, la zone, ses quêtes à droite)
    r.band = UI.Text(r, "GameFontHighlightSmall")
    r.band:SetPoint("LEFT", 8, 0)
    r.band:SetWidth(44)
    r.band:SetJustifyH("LEFT")
    r.note = UI.Text(r, "GameFontHighlightSmall")
    r.note:SetPoint("RIGHT", -10, 0)
    r.note:SetJustifyH("RIGHT")
    r.note:SetWordWrap(false)
    r.zone = UI.Text(r, "GameFontHighlight")
    r.zone:SetPoint("LEFT", 58, 0)
    r.zone:SetPoint("RIGHT", r.note, "LEFT", -8, 0)
    r.zone:SetJustifyH("LEFT")
    r.zone:SetWordWrap(false)
    r:SetScript("OnClick", function(self) Select(self.index) end)
    r:SetScript("OnEnter", function(self) if F.PadEnter and F.PadEnter(self) then Select(self.index) end end)
    rows[i] = r
    return r
end

local function Band(step)
    local from, to = math.floor(step.from), math.min(60, math.floor(step.to + 0.5))
    return from == to and tostring(from) or (from .. "-" .. to)
end

local function FillRoute(s)
    for _, r in ipairs(rows) do r:Hide(); r.line:Hide(); r.dot:Hide() end
    -- (les lignes sous l'intro, à la hauteur de son texte)
    local y = 42 + TextH(s.intro) + 12
    s.empty:ClearAllPoints()
    s.empty:SetPoint("TOPLEFT", 16, -y)
    s.empty:SetPoint("RIGHT", s, "RIGHT", -16, 0)
    if not route then
        s.side:SetText("")
        s.empty:SetText(L.GUIDE_COMPUTING)
        s.empty:Show()
        return
    end
    s.empty:SetShown(#route == 0)
    s.empty:SetText(L.GUIDE_ROUTE_NONE)
    local total, seen = 0, {}
    for i, step in ipairs(route) do
        total = total + (step.n or 0)
        local r = i <= MAX_ROWS and Row(s, i)
        local rowH = r and LineH(r.zone, 18) + 14
        -- (seulement les lignes qui tiennent dans la colonne)
        if r and y + rowH <= SEC_H - 10 then
            local here = step.here
            r.step = step
            r:ClearAllPoints()
            r:SetHeight(rowH)
            r:SetPoint("TOPLEFT", s, "TOPLEFT", 8 + 18, -y)
            r:SetPoint("RIGHT", s, "RIGHT", -8, 0)
            y = y + rowH + 2
            r.band:SetText(Band(step))
            if here then r.band:SetTextColor(1, 0.82, 0) elseif step.from <= 20 then r.band:SetTextColor(1, 0.5, 0.13)
            else r.band:SetTextColor(1, 0.42, 0.31) end
            r.zone:SetText(S.ZoneName(step.zone))
            -- (la même zone plus haut dans la route : on y revient)
            local note = here and L.LEVEL_QUESTS_LEFT:format(step.n) or L.LEVEL_QUESTS:format(step.n)
            if seen[step.zone] then note = note .. " · " .. L.LEVEL_AGAIN end
            r.note:SetText(note)
            if here then r.note:SetTextColor(1, 0.82, 0) else r.note:SetTextColor(UI.RGB("textDim")) end
            r.edge:SetShown(here or i == sel)
            r.edge:SetColor(1, 0.82, 0, here and 0.55 or 0.9)
            r.bg:SetColorTexture(1, 0.82, 0, i == sel and 0.12 or 0)
            r.line:SetColorTexture(here and 0.54 or 0.18, here and 0.43 or 0.14, here and 0.16 or 0.1, 1)
            r.line:Show()
            r.dot:SetSize(here and 12 or 8, here and 12 or 8)
            if here then r.dot:SetVertexColor(1, 0.82, 0, 1) else r.dot:SetVertexColor(0.35, 0.29, 0.21, 1) end
            r.dot:Show()
            r:Show()
        end
        seen[step.zone] = true
    end
    s.side:SetText(L.LEVEL_ROUTE_SIDE:format(total))
end

---------------------------------------------------------------------------
-- 3 · La zone choisie
---------------------------------------------------------------------------
local function ZonePoint(mapID)
    local Pl = ns.TravelPlanner
    local p = Pl and Pl.WorldOf and Pl.WorldOf(mapID, 0.5, 0.5)
    if p then p.name = S.ZoneName(mapID) end
    return p
end

-- (2.6.1) Choisir une zone, n'importe laquelle, c'est la faire : A lance son
-- circuit, qui remplace celui d'ailleurs (un donjon, une autre zone).
-- Le circuit en cours est-il celui de cette zone ?
local function CircuitOf(step)
    local c = mod.Circuit and mod.Circuit.Active()
    return c ~= nil and c.kind ~= "dungeon" and c.zone == step.zone
end

-- La proposition du Guide pour cette zone (Suggest.lua : S.CardFor), ou nil ;
-- puis faux tant que le calcul du Guide n'est pas fait
local function CardOf(step)
    if not S.Ready() then return nil, false end
    return S.CardFor and S.CardFor(step.zone) or nil, true
end

-- Ce que fait A : "resume" (ton chemin est déjà celui de cette zone), "start"
-- (lancer son circuit ; aussi pendant le calcul, il partira à la fin), "path"
-- (une autre zone, rien à y faire dans ta difficulté : son milieu au chemin),
-- nil (ta zone, rien à y faire)
local function GoKind(step)
    if CircuitOf(step) then return "resume" end
    local card, ready = CardOf(step)
    if card or not ready then return "start" end
    if step.here then return nil end
    return "path"
end
local GO_KEYS = { resume = "LEVEL_GO_RESUME", start = "GUIDE_HINT_GO", path = "LEVEL_GO_PATH" }

-- Ses étapes, avant de la lancer (gardées pour la même proposition : C.Build
-- range tout le circuit)
local previewCard, previewStops
local function PreviewStops(card)
    if card ~= previewCard then
        previewCard = card
        local built = mod.Circuit and mod.Circuit.Build(card)
        previewStops = built and built.stops or {}
    end
    return previewStops
end

-- (le pourquoi d'une zone : celui des propositions pour ta zone ; sinon ce que
-- la route en sait. 2.6.8 : ni le nombre de quêtes, déjà sous le nom de la
-- zone, ni l'autre zone, qui a son bouton)
local function Why(step)
    local out = {}
    if step.here then
        local r = S.Ready()
        for _, c in ipairs(r and r.cards or {}) do
            if c.kind == "here" then
                for _, w in ipairs(c.why or {}) do out[#out + 1] = { w[1], w[2] } end
                break
            end
        end
        if #out > 0 then return out end
    end
    local i
    for k, st in ipairs(route or {}) do if st == step then i = k end end
    local prev = i and route[i - 1]
    if prev and prev.zone ~= step.zone then
        local a, b = Plan.Middle(prev.zone), Plan.Middle(step.zone)
        if a and b and a.cont == b.cont then out[#out + 1] = { true, L.LEVEL_WHY_NEAR:format(S.ZoneName(prev.zone)) }
        elseif a and b then out[#out + 1] = { false, L.LEVEL_WHY_FAR } end
    end
    return out
end

local zoneLines = {}          -- (les lignes de la colonne 3)
local function Line(s, k)
    local l = zoneLines[k]
    if l then return l end
    l = CreateFrame("Frame", nil, s)
    l:SetHeight(30)
    l.ring = UI.Disc(l, 20, "ARTWORK", 0)
    l.ring:ClearAllPoints()
    l.ring:SetPoint("LEFT", 0, 0)
    l.ring:SetColorTexture(1, 1, 1, 1)
    l.hole = UI.Disc(l, 18, "ARTWORK", 1)
    l.hole:ClearAllPoints()
    l.hole:SetPoint("CENTER", l.ring, "CENTER")
    l.hole:SetColorTexture(0.06, 0.05, 0.04, 1)
    l.n = UI.Text(l, "GameFontNormalSmall")
    l.n:SetPoint("CENTER", l.ring, "CENTER")
    l.right = UI.DimText(l, "")
    l.right:SetPoint("RIGHT", 0, 0)
    l.text = UI.Text(l, "GameFontHighlight")
    l.text:SetPoint("LEFT", l.ring, "RIGHT", 8, 0)
    l.text:SetPoint("RIGHT", l.right, "LEFT", -8, 0)
    l.text:SetJustifyH("LEFT")
    l.text:SetWordWrap(false)
    zoneLines[k] = l
    return l
end

-- Une zone en retrait avec son étiquette et son texte (le pourquoi, les
-- rappels), posée à y ; rend sa hauteur
local function PlaceWell(s, well, text, y)
    well:ClearAllPoints()
    well:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -y)
    well:SetPoint("RIGHT", s, "RIGHT", -10, 0)
    local h = 8 + LineH(well.label) + 6 + TextH(text) + 10
    well:SetHeight(h)
    well:Show()
    return h
end

local function FillZone(s)
    local step = route and route[sel]
    for _, l in ipairs(zoneLines) do l:Hide() end
    for _, g in ipairs(s.legs) do g:Hide() end
    s.whyWell:Hide()
    s.remWell:Hide()
    s.legsLabel:Hide()
    s.listHead:Hide()
    s.swap:Hide()
    if not step then
        s.zone:SetText("")
        s.sub:SetText("")
        s.title:SetText(L.LEVEL_COL3)
        s.side:SetText("")
        s.go:Hide()
        s.show:Hide()
        return
    end
    local here = step.here
    local Gl = ns.Goals
    local guided = Gl and Gl.Active() == "level"
    local bottom = SEC_H - FOOT_H
    s.title:SetText(L.LEVEL_COL3_N:format(here and L.LEVEL_HEAD_HERE or L.LEVEL_HEAD_NEXT))
    s.side:SetText(L.LEVEL_BAND:format(Band(step)))
    s.zone:SetText(S.ZoneName(step.zone))
    s.sub:SetText((here and (L.LEVEL_YOU_ARE_HERE .. " · ") or "") .. L.LEVEL_QUESTS:format(step.n or 0))
    local y = 44 + LineH(s.zone) + 3 + LineH(s.sub) + 12
    -- (pourquoi)
    local why = Why(step)
    if #why > 0 then
        local text = {}
        for i, w in ipairs(why) do
            if i > 3 then break end
            text[#text + 1] = (w[1] and "|cff40ff40+|r  " or "|cffff6060-|r  ") .. UI.Hex("textDim") .. w[2] .. "|r"
        end
        s.whyText:SetText(table.concat(text, "\n"))
        y = y + PlaceWell(s, s.whyWell, s.whyText, y) + 10
    end
    -- (l'autre zone de cette tranche : la route se recalcule)
    if step.alt then
        s.swap:SetText(L.LEVEL_SWAP_TO:format(S.ZoneName(step.alt)))
        local fs = s.swap:GetFontString()
        local h = LineH(fs, 16) + 10
        -- (la largeur du texte entier, même coupé dans le bouton d'avant)
        local tw = (fs.GetUnboundedStringWidth or fs.GetStringWidth)(fs)
        s.swap:SetSize(math.min(COL3 - 24, math.ceil(tw or 0) + 28), h)
        s.swap:ClearAllPoints()
        s.swap:SetPoint("TOPLEFT", s, "TOPLEFT", 12, -y)
        s.swap:Show()
        y = y + h + 14
    end
    -- (la liste : tes prochaines étapes, ou ce que tu y feras)
    local list = {}
    local head = here and L.LEVEL_LIST_HERE or L.LEVEL_LIST_NEXT
    -- (2.6.1 : les étapes de ton chemin seulement si son circuit est celui de
    -- cette zone ; sinon celles que le Guide y ferait, quelle que soit la zone)
    local n = 0
    if guided and ns.Path and CircuitOf(step) then
        for _, st in ipairs(ns.Path.Steps()) do
            if st.source ~= "hand" and st.source ~= "travel" then
                n = n + 1
                if n > 5 then break end
                list[#list + 1] = { n = tostring(st.index or n), t = st.label or "", d = "" }
            end
        end
    end
    if #list == 0 then
        local card = CardOf(step)
        for i, st in ipairs(card and PreviewStops(card) or {}) do
            if i > 5 then break end
            list[#list + 1] = { n = tostring(i), t = st.label or "", d = "" }
        end
    end
    if #list == 0 and here then
        local r = S.Ready()
        for i, c in ipairs(r and r.cards or {}) do
            if i > 5 then break end
            list[#list + 1] = { n = tostring(i), t = c.title or "", d = "~ " .. S.Duration(c.secs or 0) }
        end
    elseif #list == 0 then
        list = {
            { n = "1", t = L.LEVEL_NEXT_1:format(step.n or 0), d = "" },
            { n = "2", t = L.LEVEL_NEXT_2, d = "" },
            { n = "3", t = L.LEVEL_NEXT_3, d = "" },
        }
    end
    s.listHead:ClearAllPoints()
    s.listHead:SetPoint("TOPLEFT", s, "TOPLEFT", 14, -y)
    s.listHead:SetText(UI.Upper(head))
    s.listHead:Show()
    y = y + LineH(s.listHead) + 6
    for k, it in ipairs(list) do
        local l = Line(s, k)
        local lh = LineH(l.text, 22) + 10
        if y + lh > bottom then break end
        l:ClearAllPoints()
        l:SetHeight(lh)
        l:SetPoint("TOPLEFT", s, "TOPLEFT", 12, -y)
        l:SetPoint("RIGHT", s, "RIGHT", -12, 0)
        l.n:SetText(it.n)
        l.ring:SetVertexColor(1, 0.82, 0, 1)
        l.n:SetTextColor(1, 0.82, 0)
        l.text:SetText(it.t)
        l.right:SetText(it.d)
        l:Show()
        y = y + lh + 2
    end
    -- (les rappels : les vols pas encore appris près de toi)
    if here and Opt().guideReminders ~= false and ns.TravelGraph and ns.TravelGraph.Unlearned then
        local list2 = ns.TravelGraph.Unlearned(ns.TravelPlanner and ns.TravelPlanner.PlayerPoint(), 1600, 2)
        if #list2 > 0 then
            local t = {}
            for _, r in ipairs(list2) do t[#t + 1] = L.GUIDE_REMIND_FLIGHT:format(r.name) end
            s.remText:SetText(table.concat(t, "\n"))
            local h = PlaceWell(s, s.remWell, s.remText, y + 8)
            if y + 8 + h > bottom then s.remWell:Hide() else y = y + 8 + h + 6 end
        end
    end
    -- (comment y aller : le trajet par étapes, sa durée)
    if not here and ns.Travel and ns.Travel.Preview then
        local point = ZonePoint(step.zone)
        local p = point and ns.Travel.Preview(point)
        local g1 = s.legs[1]
        local legH = 10 + LineH(g1.how) + 2 + LineH(g1.time)
        local labelH = LineH(s.legsLabel)
        if p and p.legs and #p.legs > 0 and y + 10 + labelH + 6 + legH <= bottom then
            s.legsLabel:ClearAllPoints()
            s.legsLabel:SetPoint("TOPLEFT", s, "TOPLEFT", 14, -(y + 10))
            s.legsLabel:SetText(UI.Upper(L.LEVEL_HOW_TO_GO:format(ns.RouteHud and ns.RouteHud.Duration(p.secs) or "")))
            s.legsLabel:Show()
            y = y + 10 + labelH + 6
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
                g:SetSize(w, legH)
                local c = KIND_COLORS[leg.kind] or KIND_COLORS.walk
                g.bar:SetColorTexture(c[1], c[2], c[3], 1)
                g.how:SetText(ns.Travel.LegText(leg))
                g.time:SetText(ns.RouteHud and ns.RouteHud.Duration(leg.secs or 0) or "")
                g:Show()
                x = x + w + 3
            end
        end
    end
    -- (en bas : A, Y)
    local kind = GoKind(step)
    if kind then
        s.go:SetText(L[GO_KEYS[kind]])
        s.go:Show()
    else
        s.go:Hide()
    end
    s.show:Show()
end

---------------------------------------------------------------------------
-- Les gestes
---------------------------------------------------------------------------
Select = function(i)
    if not route or not route[i] then return end
    if sel == i then return end
    sel = i
    LV.Refresh()
end

-- ⇄ : l'autre zone de cette tranche ; la route se recalcule
function LV.Swap(i)
    local step = route and route[i or sel]
    if not (step and step.alt) then return end
    sel = i or sel
    Plan.Swap(step.zone, step.alt)
    route = nil
    LV.Refresh()
end

-- A (2.6.1) : la zone choisie, n'importe laquelle, son circuit remplace celui
-- d'ailleurs ; ton chemin déjà le sien, il reprend ; rien à y faire, le
-- circuit d'ailleurs s'arrête et une autre zone a son milieu au chemin
function LV.Go()
    local step = route and route[sel]
    if not step then return end
    local kind = GoKind(step)
    if not kind then return end
    local Ci = mod.Circuit
    local function StopElsewhere()
        if Ci and Ci.Active() and not CircuitOf(step) then Ci.Stop() end
    end
    if kind == "start" then
        local function Launch()
            local card = S.CardFor(step.zone)
            if card and Ci then
                if ns.Path and ns.Path.SetPaused then ns.Path.SetPaused(false) end
                if Ci.Start(Ci.Build(card)) then return end
            end
            StopElsewhere()
            if not step.here then LV.AddToPath(step) end
        end
        -- (le calcul du Guide pas encore fait : le circuit part à la fin)
        if S.Ready() then
            Launch()
        else
            ns.Print(L.GUIDE_COMPUTING)
            S.Get(Launch)
        end
        LV.Close()
        return
    end
    if kind == "path" then
        StopElsewhere()
        LV.AddToPath(step)
        return
    end
    if ns.Path then
        if ns.Path.SetPaused then ns.Path.SetPaused(false) end
        ns.Path.Drive(true)
    end
    LV.Close()
end

-- View : la zone au chemin (step : celle-ci, sinon la ligne choisie)
function LV.AddToPath(step)
    step = step or (route and route[sel])
    local T = ns.Travel
    if not (step and T) then return end
    local point = ZonePoint(step.zone)
    if point then
        local g = T.Copy(point)
        g.name = S.ZoneName(step.zone)
        T.Enqueue(g)
        ns.Print(L.LEVEL_ADDED:format(g.name))
    end
end

-- Y : la zone sur la carte
function LV.Show()
    local step = route and route[sel]
    if not step then return end
    if mod.Panel and mod.Panel.ShowThere then mod.Panel.ShowThere({ zone = step.zone }) end
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local function Build()
    if win then return end
    win = CreateFrame("Frame", "MyMapIsRichLevel", UIParent)
    -- (2.3.6 : la fenêtre grossit d'un bloc avec la taille du texte)
    if ns.UI.Zoom then ns.UI.Zoom(win) end
    win:SetSize(W, H)
    win:SetPoint("CENTER")
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetFrameLevel(8700)
    win:SetToplevel(true)
    win:EnableMouse(true)
    win:Hide()
    -- (l'en-tête ; le cadre de la fenêtre, qu'on tire par lui : le cœur,
    -- Plus/UI/DungeonScreen.lua)
    local head = CreateFrame("Frame", nil, win)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(HEAD_H)
    if ns.ObjectiveScreens and ns.ObjectiveScreens.Frame then ns.ObjectiveScreens.Frame(win, head) end
    head.bg = head:CreateTexture(nil, "BACKGROUND")
    head.bg:SetAllPoints()
    UI.Fade(head.bg, "VERTICAL", "headerBottom", 0.97, "headerTop", 0.97)
    UI.Border(head, "panelEdge", 1)
    head.name = UI.Text(head, "GameFontNormalLarge")
    head.name:SetPoint("LEFT", 16, 0)
    head.who = UI.DimText(head, "")
    head.who:SetPoint("LEFT", head.name, "RIGHT", 6, -1)
    head.close = UI.CloseButton(head, 26, function() LV.Close() end)
    head.close:SetPoint("RIGHT", -10, 0)
    head.close.noGamepad = true
    head.where = UI.DimText(head, "")
    head.where:SetPoint("RIGHT", head.close, "LEFT", -12, 0)
    -- (les objectifs qui ont leur écran, au milieu : Niveau, Donjon ; le cœur
    -- les tient, Plus/UI/DungeonScreen.lua : ns.ObjectiveScreens)
    win.head = head
    -- (les trois colonnes)
    win.aim = Section(0, COL1, L.LEVEL_COL1)
    BuildAim(win.aim)
    win.road = Section(COL1 + GAP, COL2, L.LEVEL_COL2)
    local road = win.road
    road.intro = UI.DimText(road, "")
    road.intro:SetPoint("TOPLEFT", 14, -42)
    road.intro:SetPoint("RIGHT", road, "RIGHT", -14, 0)
    road.intro:SetJustifyH("LEFT")
    road.empty = UI.DimText(road, "", "GameFontHighlight")
    road.empty:SetJustifyH("LEFT")
    win.zone = Section(COL1 + GAP + COL2 + GAP, COL3, L.LEVEL_COL3)
    local z = win.zone
    z.zone = UI.Text(z, "GameFontNormalLarge")
    z.zone:SetPoint("TOPLEFT", 14, -44)
    z.sub = UI.DimText(z, "")
    z.sub:SetPoint("TOPLEFT", z.zone, "BOTTOMLEFT", 0, -3)
    z.whyWell = UI.Well(z)
    z.whyWell.label = UI.Label(z.whyWell, L.LEVEL_WHY_HEAD)
    z.whyWell.label:SetPoint("TOPLEFT", 12, -8)
    z.whyText = UI.Text(z.whyWell, "GameFontHighlightSmall")
    z.whyText:SetPoint("TOPLEFT", z.whyWell.label, "BOTTOMLEFT", 0, -6)
    z.whyText:SetPoint("RIGHT", z.whyWell, "RIGHT", -12, 0)
    z.whyText:SetJustifyH("LEFT")
    if z.whyText.SetSpacing then z.whyText:SetSpacing(3) end
    z.whyWell:Hide()
    -- (2.6.8 : l'autre zone de cette tranche, sous le pourquoi ; LT / RT aussi)
    z.swap = UI.Button(z, "", 200, 26, "grey")
    z.swap:SetScript("OnClick", function() LV.Swap() end)
    z.swap:Hide()
    z.listHead = UI.Text(z, "GameFontDisableSmall")
    z.remWell = UI.Well(z)
    z.remWell.label = UI.Label(z.remWell, L.GUIDE_REMINDERS)
    z.remWell.label:SetPoint("TOPLEFT", 12, -8)
    z.remText = UI.Text(z.remWell, "GameFontHighlightSmall")
    z.remText:SetPoint("TOPLEFT", z.remWell.label, "BOTTOMLEFT", 0, -6)
    z.remText:SetPoint("RIGHT", z.remWell, "RIGHT", -12, 0)
    z.remText:SetJustifyH("LEFT")
    z.remWell:Hide()
    z.legsLabel = UI.Text(z, "GameFontDisableSmall")
    z.legs = {}
    for k = 1, 4 do
        local g = CreateFrame("Frame", nil, z)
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
        z.legs[k] = g
    end
    local rule = z:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", 1, 54)
    rule:SetPoint("BOTTOMRIGHT", -1, 54)
    UI.Fill(rule, "panelEdge", 1)
    local half = math.floor((COL3 - 20 - 6) / 2)
    z.go = UI.Button(z, "", half, 34, "red")
    z.go:SetPoint("BOTTOMLEFT", 10, 10)
    z.go.glyph = UI.CreateGlyph(z.go, 18)
    z.go.glyph:SetPoint("LEFT", 8, 0)
    z.go.glyph:SetKey("PAD1")
    z.go:SetScript("OnClick", function() LV.Go() end)
    z.show = UI.Button(z, L.LEVEL_SHOW, half, 34, "grey")
    z.show:SetPoint("LEFT", z.go, "RIGHT", 6, 0)
    z.show.glyph = UI.CreateGlyph(z.show, 18)
    z.show.glyph:SetPoint("LEFT", 8, 0)
    z.show.glyph:SetKey("PAD4")
    z.show:SetScript("OnClick", function() LV.Show() end)
    z.show.noGamepad = true
    z.go.noGamepad = true
    F.RegisterWindow(win, {
        onBack = function() LV.Close() end,
        onY = function() LV.Show() end,
        yHint = "LEVEL_SHOW",
        first = function() return rows[sel] or rows[1] end,
    })
    if ns.Map then ns.Map.Cursor.AddRoot(win) end
end

function LV.Refresh()
    if not (win and win:IsShown()) then return end
    local Gl = ns.Goals
    local guided = Gl and Gl.Active() == "level"
    -- (l'en-tête)
    local name = UnitName("player") or ""
    local race = UnitRace and UnitRace("player") or ""
    local class = UnitClass and UnitClass("player") or ""
    win.head.name:SetText(name)
    win.head.who:SetText(L.LEVEL_WHO:format(race, class, Level()))
    local zone, sub = GetRealZoneText and GetRealZoneText() or "", GetSubZoneText and GetSubZoneText() or ""
    win.head.where:SetText(sub ~= "" and sub ~= zone and (zone .. " · " .. sub) or zone)
    local OS = ns.ObjectiveScreens
    if OS then OS.Tabs(win.head, "level", OS.MakeTab) end
    FillAim(win.aim)
    -- (la route, jusqu'au 60)
    if not route then
        local all = Plan.Route(function() LV.Refresh() end)
        if all then
            route = {}
            for _, st in ipairs(all) do
                if st.from < 60 then route[#route + 1] = st end
            end
            -- (au départ, ta tranche)
            if sel > #route then sel = 1 end
        end
    end
    -- (2.6.1 : les propositions du Guide, qui disent ce que fait A ; pas encore
    -- calculées, par exemple en donjon : le calcul part, GUIDE_SUGGEST refait l'écran)
    if not S.Ready() then S.Get() end
    win.road.intro:SetText(guided and L.LEVEL_ROUTE_INTRO_GUIDED or L.LEVEL_ROUTE_INTRO_FREE)
    FillRoute(win.road)
    FillZone(win.zone)
    local pad = ns.PadUI()
    win.zone.go.glyph:SetShown(pad)
    win.zone.show.glyph:SetShown(pad)
    for _, b in ipairs({ win.zone.go, win.zone.show }) do
        b:GetFontString():ClearAllPoints()
        if pad then b:GetFontString():SetPoint("LEFT", 32, 0) else b:GetFontString():SetPoint("CENTER") end
    end
end

-- (la route se refait : une quête, un niveau, un réglage)
local function Forget()
    route = nil
    if win and win:IsShown() then LV.Refresh() end
end

function LV.Open(focusHere)
    if not ns.db then return end
    Build()
    -- (la fenêtre tient dans l'écran : plus petite sur un petit écran ; à la
    -- place commune des écrans d'objectif)
    if ns.ObjectiveScreens and ns.ObjectiveScreens.Place then
        ns.ObjectiveScreens.Place(win)
    else
        win:SetScale(math.min(1, (UIParent:GetWidth() - 20) / W, (UIParent:GetHeight() - 20) / H))
    end
    route = nil
    sel = 1
    win:Show()
    win:Raise()
    LV.Refresh()
    -- (ta tranche choisie d'office)
    if route then
        for i, st in ipairs(route) do if st.here then sel = i end end
        LV.Refresh()
    end
end

function LV.Close() if win then win:Hide() end end
function LV.Shown() return win ~= nil and win:IsShown() end
function LV.Toggle() if LV.Shown() then LV.Close() else LV.Open() end end

-- À la manette (carte ouverte) : par-dessus les fenêtres, la croix et A d'elles ;
-- View la zone au chemin, LT / RT l'autre zone, B ferme
-- (A : sur une tranche de la route, la ligne suit déjà la croix (OnEnter) ; A
-- y fait le bouton marqué A, Reprendre le chemin ou Mettre au chemin ;
-- ailleurs, A presse l'élément choisi)
local function OnRow()
    local cur = F.Current and F.Current()
    if not cur then return nil end
    for _, r in ipairs(rows) do
        if r == cur and r:IsShown() then return route and route[sel] end
    end
    return nil
end

P.DefineContext("level", 58, function() return LV.Shown() and F.Top() == win end, "window")
P.SetAction("level", "PAD1", function()
    if OnRow() then LV.Go() else F.Activate("LeftButton") end
end, function()
    local step = OnRow()
    if not step then return "HINT_SELECT" end
    local kind = GoKind(step)
    return kind and GO_KEYS[kind] or nil
end)
P.SetAction("level", "PADBACK", function() LV.AddToPath() end, "LEVEL_HINT_ADD")
P.SetAction("level", "PADLTRIGGER", function() LV.Swap() end)
P.SetAction("level", "PADRTRIGGER", function() LV.Swap() end, function()
    local step = route and route[sel]
    return step and step.alt and "LEVEL_HINT_SWAP" or nil
end)
P.SetAction("level", "PAD2", function() LV.Close() end, "HINT_CLOSE")
-- (LB / RB : l'écran de l'objectif d'à côté, Donjon)
P.SetAction("level", "PADLSHOULDER", function() if ns.ObjectiveScreens then ns.ObjectiveScreens.Cycle("level", -1) end end)
P.SetAction("level", "PADRSHOULDER", function() if ns.ObjectiveScreens then ns.ObjectiveScreens.Cycle("level", 1) end end,
    function() return ns.ObjectiveScreens and #ns.ObjectiveScreens.list > 1 and "DG_HINT_GOAL" or nil end)
if ns.ObjectiveScreens then
    ns.ObjectiveScreens.Register({ key = "level", label = "LEVEL_TAB", order = 1, Open = function() LV.Open() end,
        Close = function() LV.Close() end, Shown = function() return LV.Shown() end })
end
F.WINDOW_CONTEXTS.level = true

-- (2.6.1 : aussi le calcul du Guide fini et le circuit changé, qui disent ce que fait A)
for _, e in ipairs({ "GUIDE_ROUTE", "OPTIONS", "GOAL", "QUESTS_CHANGED", "PATH", "GUIDE_SUGGEST", "GUIDE_CIRCUIT" }) do
    ns.On(e, function()
        if e == "GUIDE_ROUTE" or e == "OPTIONS" then Forget() elseif LV.Shown() then LV.Refresh() end
    end)
end
local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA" }) do events:RegisterEvent(e) end
events:SetScript("OnEvent", function() if LV.Shown() then LV.Refresh() end end)
