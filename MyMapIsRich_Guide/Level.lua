-- (3.6.0) Deux objectifs s'en servent, chacun sa ligne dans la colonne de la
-- fenêtre : Montée guidée (« level ») et Quêtes libres (« free » : à la place du
-- rythme, des donjons et des rappels, le tri de tes quêtes ; une zone se met au
-- chemin, sans lancer le Guide). mode dit lequel est montré.
-- L'écran Niveau (1.14.0, maquette « Niveau ») : ce que tu vises pour monter,
-- ta feuille de route zone par zone, et la zone choisie. Depuis la 2.7.0, une
-- page de la fenêtre du cœur (Objectifs › Niveau ; Plus/UI/MainFrame.lua et
-- ns.ObjectiveScreens), ouverte par « Régler › » (Tes objectifs, Ta route),
-- « Pourquoi ? » et « Ta route de 1 à 60 › » (l'Accueil du Guide) ; ton nom,
-- ta classe, ton niveau et ta zone sont dans son titre.
--   1 · Ce que tu vises
--               ton niveau, l'XP qui reste et sa barre ; en montée guidée,
--               le rythme (2.6.1 : plus de
--               « Jusqu'au niveau », la route va toujours jusqu'au 60) ; le
--               niveau des quêtes (3.2.1 : celui des monstres avant), de −6 à
--               +3 (levelBelow, levelAbove du cœur : la fourchette du Guide ;
--               2.7.2 : on clique une case, le bord le plus proche y vient, le
--               haut peut passer sous 0 ; le Guide part du bas ; demandé
--               par un joueur, #6 : la case Tous les niveaux, levelAll) ; les donjons,
--               les rappels ; (2.6.3) les quêtes élites, pour les deux façons
--               de monter (questElites du cœur : Quests/Offers.lua, EliteOut)
--   2 · Ta feuille de route
--               une ligne par tranche de niveaux (Plan.Route) : les niveaux de
--               la zone, teintés selon ses quêtes (3.2.1), la zone, ta tranche
--               et ses quêtes ; « retour » quand la zone est déjà plus haut
--   3 · La zone choisie
--               pourquoi le Guide la choisit ; « Prendre … à la place » (l'autre
--               zone, Plan.Swap, et la suite se recalcule) ; ce qu'il y fait (tes
--               étapes, ses propositions) ou ce que tu y feras ; les rappels ;
--               comment y aller (le trajet, par étapes) ; A Reprendre le chemin
--               ou Mettre au chemin, X Voir sur la carte
-- (2.6.8) Chaque bloc prend la hauteur de son texte, le suivant se pose dessous
-- (comme l'Accueil du Guide en 2.6.7) : rien ne se chevauche, à toutes les
-- tailles du texte ; ce qui ne tient plus dans la colonne n'est pas montré.
-- À la manette (carte ouverte) : la croix d'un élément à l'autre, A les presse,
-- X voir la zone sur la carte, View la mettre au chemin, LT / RT l'autre zone,
-- Y y aller (la barre d'action du cœur, en bas : suivre cet objectif, y
-- aller, arrêter), B ferme. À la souris, tout se clique.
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

local OS = ns.ObjectiveScreens
local COL1, COL2, COL3 = 300, 440, 484
local GAP = 12
local TOP = 0
local SEC_H = OS.COL_H       -- (au-dessus de la barre d'action du cœur, 2.7.0)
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
local mode = "level"         -- l'objectif montré : "level" ou "free"
local sel = 1                -- la ligne choisie de la feuille de route
local rowTop = 0             -- (#6) la première ligne montrée, quand la feuille de route est plus longue que la colonne
local pickZone               -- (#6) la zone choisie à la main, gardée d'une ouverture à l'autre (tous les niveaux)
local rowsShown = 0          -- (#6) le nombre de lignes qui tiennent dans la colonne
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

-- La fourchette, autour de ton niveau : lo, hi (de −6 à +3 ; le haut jamais
-- sous le bas, comme Plan.Window)
local function Bounds()
    local lo, hi = -(tonumber(Opt().levelBelow) or 6), tonumber(Opt().levelAbove) or 3
    -- (tous les niveaux, levelAll : les cases du bas toutes allumées)
    if Opt().levelAll then lo = math.min(lo, -6) end
    return lo, math.max(lo, hi)
end

-- La phrase du niveau des quêtes, selon la fourchette (dans l'info-bulle des
-- cases ; 2.7.2 : le haut sous 0, des quêtes toujours plus basses que toi)
local function RangeHelp()
    if Opt().levelAll then return L.LEVEL_QLV_ALL_TIP end
    local lo, hi = Bounds()
    if hi < 0 then return L.LEVEL_QLV_LOW end
    return hi >= 3 and L.LEVEL_QLV_HARD or (lo <= -5 and L.LEVEL_QLV_EASY or L.LEVEL_QLV_RANGE_HELP)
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
    -- (ses réglages, dans une zone en retrait)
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
    -- (3.6.0, quêtes libres : le tri de tes quêtes, deux par ligne ; le même que
    -- dans le panneau de la carte)
    well.sortLabel = UI.DimText(well, L.HOME_CHOICE_FREE)
    well.sorts = {}
    local QP = ns.QuestPanel
    local keys, labels
    if QP and QP.SortKeys then keys, labels = QP.SortKeys() end
    for i, key in ipairs(keys or {}) do
        local b = Tab(well, L[labels[key]] or key, function()
            QP.SetSort(key)
            LV.Refresh()
        end)
        b.sort = key
        b:SetWidth(math.floor((COL1 - 20 - 24 - 3) / 2))
        well.sorts[i] = b
    end
    well.paceHelp = UI.Text(well, "GameFontDisableSmall")
    well.paceHelp:SetPoint("RIGHT", well, "RIGHT", -12, 0)
    well.paceHelp:SetJustifyH("LEFT")
    -- (le niveau des quêtes : dix cases de −6 à +3, la fourchette allumée ;
    -- 2.7.2 : une case cliquée y amène le bord le plus proche)
    well.mobLabel = UI.DimText(well, L.LEVEL_QLV)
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
            -- (2.7.2 : le bord le plus proche vient sur la case ; à égalité le
            -- haut, vers plus facile ; le haut peut passer sous 0)
            local lo, hi = Bounds()
            local d = self.d
            if d < lo or (d <= hi and d - lo < hi - d) then
                Opt().levelBelow = -d
                -- (tous les niveaux : une case du bas ramène le bas de la fourchette)
                Opt().levelAll = false
            elseif d ~= lo or d > hi then
                Opt().levelAbove = d
            end
            Changed()
        end)
        UI.Tip(c, L.LEVEL_QLV, function() return RangeHelp() .. "\n\n" .. L.LEVEL_QLV_CLICK end)
        well.cells[i] = c
    end
    -- (demandé par un joueur, #6 : tous les niveaux, toutes les zones, pour finir
    -- les zones ; levelAll du cœur, Plan.All)
    well.all = UI.Check(well, L.LEVEL_QLV_ALL, "GameFontHighlightSmall", 20)
    UI.Tip(well.all, L.LEVEL_QLV_ALL, L.LEVEL_QLV_ALL_TIP)
    well.all:SetScript("OnClick", function(self)
        Opt().levelAll = self:GetChecked() and true or false
        Changed()
    end)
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

-- La couleur d'un écart à ton niveau (celles du jeu : gris, vert, jaune, orange)
local function DiffColor(d)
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
    local well = s.well
    well:ClearAllPoints()
    well:SetPoint("TOPLEFT", 10, -(y + 4))
    well:SetPoint("RIGHT", s, "RIGHT", -10, 0)
    -- (dans la zone en retrait)
    local w = 12
    local guided = mode == "level"
    for _, f in ipairs({ well.paceLabel, well.paceHelp, well.dungeons, well.reminders }) do f:SetShown(guided) end
    for _, b in ipairs(well.paces) do b:SetShown(guided) end
    well.sortLabel:SetShown(not guided)
    for _, b in ipairs(well.sorts) do b:SetShown(not guided) end
    if guided then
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
    elseif #well.sorts > 0 then
        well.sortLabel:ClearAllPoints()
        well.sortLabel:SetPoint("TOPLEFT", 12, -w)
        w = w + LineH(well.sortLabel) + 4
        local tabH = LineH(well.sorts[1].text, 16) + 8
        for i, b in ipairs(well.sorts) do
            b:ClearAllPoints()
            b:SetHeight(tabH)
            b:SetPoint("TOPLEFT", 12 + ((i - 1) % 2) * (b:GetWidth() + 3), -(w + math.floor((i - 1) / 2) * (tabH + 3)))
        end
        w = w + math.ceil(#well.sorts / 2) * (tabH + 3) + 11
    end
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
    -- (la case tous les niveaux, sous les cases, pour les deux objectifs)
    w = w + cellH + 8
    for _, cb in ipairs(guided and { well.all, well.dungeons, well.reminders } or { well.all }) do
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
    local guided = mode == "level"
    local well = s.well
    local sortBy = ns.QuestPanel and ns.QuestPanel.SortBy and ns.QuestPanel.SortBy()
    for _, b in ipairs(well.sorts) do b:SetSelected(b.sort == sortBy) end
    local pace = Opt().guidePace or "balanced"
    for _, b in ipairs(well.paces) do b:SetSelected(b.pace == pace) end
    well.paceHelp:SetText(L[PACE_HELP[pace] or "LEVEL_PACE_BALANCED"])
    local lo, hi = Bounds()
    local wlo, whi = Plan.Window(level)
    well.mobAbs:SetText(L.LEVEL_QLV_RANGE:format(wlo, whi))
    for _, c in ipairs(well.cells) do
        local r, g, b = DiffColor(c.d)
        local on = c.d >= lo and c.d <= hi
        c.bg:SetColorTexture(on and r or 0, on and g or 0, on and b or 0, on and 1 or 0.35)
        c.edge:SetColor(on and r or 1, on and g or 1, on and b or 1, on and 1 or 0.12)
        if on then c.text:SetTextColor(0, 0, 0) else c.text:SetTextColor(r, g, b) end
        c:SetAlpha(on and 1 or 0.7)
    end
    well.all:SetChecked(Opt().levelAll == true)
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

-- Ta tranche : ton niveau en arrivant dans la zone, puis en la quittant
local function Band(step)
    local from, to = math.floor(step.from), math.min(60, math.floor(step.to + 0.5))
    return from == to and tostring(from) or (from .. "-" .. to)
end

-- (3.2.1) Les niveaux de la zone (« 48-55 »), ta tranche faute de mieux
local function ZoneBand(step)
    local zlo, zhi = Plan.Levels(step.zone)
    if not zlo then return Band(step) end
    return zlo == zhi and tostring(zlo) or (zlo .. "-" .. zhi)
end

-- (3.2.1) La couleur de la ligne : l'écart entre ses quêtes et ton niveau en
-- arrivant (vert : plus basses que toi)
-- (tous les niveaux, #6) Ce qui est fait dans la zone : « 12 sur 40 faites »,
-- « Tout est fait »
local function ZoneProgress(step)
    local done, total = step.done or 0, step.total or 0
    if total > 0 and done >= total then return L.LEVEL_ZONE_COMPLETE end
    return L.LEVEL_ZONE_PROGRESS:format(done, total)
end

local function StepColor(step)
    return DiffColor(math.floor((step.avg or step.from) + 0.5) - math.floor(step.from))
end

local function FillRoute(s)
    -- (#6 : une ligne quittée sans que la manette le sache, la fenêtre fermée
    -- ou la liste refaite, gardait son surlignage ; seule la ligne de la
    -- manette le garde)
    local cur = F.Current and F.Current()
    for _, r in ipairs(rows) do
        r:Hide(); r.line:Hide(); r.dot:Hide()
        if r ~= cur then r:UnlockHighlight() end
    end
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
    -- (demandé par un joueur, #6 : une liste plus longue que la colonne défile,
    -- à la molette et à la croix ; seulement les lignes qui tiennent dans la
    -- colonne, à partir de rowTop)
    local rowH = #route > 0 and LineH(Row(s, 1).zone, 18) + 14 or 0
    rowsShown = rowH > 0 and math.max(1, math.min(MAX_ROWS, math.floor((SEC_H - 10 - y + 2) / (rowH + 2)))) or 0
    rowTop = math.max(0, math.min(rowTop, #route - rowsShown))
    s.offset = rowTop
    local total, seen = 0, {}
    for i, step in ipairs(route) do
        total = total + (step.n or 0)
        local r = i > rowTop and i - rowTop <= rowsShown and Row(s, i - rowTop)
        if r then
            local here = step.here
            r.index = i
            r.step = step
            r:ClearAllPoints()
            r:SetHeight(rowH)
            r:SetPoint("TOPLEFT", s, "TOPLEFT", 8 + 18, -y)
            r:SetPoint("RIGHT", s, "RIGHT", -8, 0)
            y = y + rowH + 2
            -- (3.2.1, demandé par le joueur : les deux chiffres ; à gauche les
            -- niveaux de la zone, à la couleur de ses quêtes, à droite ta tranche)
            r.band:SetText(ZoneBand(step))
            r.band:SetTextColor(StepColor(step))
            r.zone:SetText(S.ZoneName(step.zone))
            -- (la même zone plus haut dans la route : on y revient)
            local note = L.LEVEL_ROW_YOU:format(Band(step)) .. ns.SEP
                .. (here and L.LEVEL_QUESTS_LEFT:format(step.n) or L.LEVEL_QUESTS:format(step.n))
            if seen[step.zone] then note = note .. ns.SEP .. L.LEVEL_AGAIN end
            -- (tous les niveaux, #6 : ce qui est fait dans la zone ; ta tranche, c'est ton niveau)
            if step.all then note = ZoneProgress(step) end
            r.note:SetText(note)
            if here then r.note:SetTextColor(1, 0.82, 0) else r.note:SetTextColor(UI.RGB("textDim")) end
            -- (une zone finie, en vert)
            if step.all and not here and (step.done or 0) >= (step.total or 1) then
                r.note:SetTextColor(GOOD[1], GOOD[2], GOOD[3])
            end
            r.edge:SetShown(here or i == sel)
            r.edge:SetColor(1, 0.82, 0, here and 0.55 or 0.9)
            r.bg:SetColorTexture(1, 0.82, 0, i == sel and 0.12 or 0)
            r.line:SetColorTexture(here and 0.54 or 0.18, here and 0.43 or 0.14, here and 0.16 or 0.1, 1)
            r.line:Show()
            -- (#6, tous les niveaux : le point d'or aussi pour la zone choisie)
            local lit = here or (step.all and i == sel)
            r.dot:SetSize(lit and 12 or 8, lit and 12 or 8)
            if lit then r.dot:SetVertexColor(1, 0.82, 0, 1) else r.dot:SetVertexColor(0.35, 0.29, 0.21, 1) end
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
    -- (3.6.0, quêtes libres : la zone va au chemin, le Guide ne se lance pas)
    if mode == "free" then return not step.here and "path" or nil end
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
    -- (tous les niveaux, #6 : une liste de zones, pas une route ; rien avant elle)
    if step.all then return out end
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
    local guided = mode == "level" and Gl and Gl.Active() == "level"
    local bottom = SEC_H - FOOT_H
    s.title:SetText(L.LEVEL_COL3_N:format(here and L.LEVEL_HEAD_HERE or L.LEVEL_HEAD_NEXT))
    -- (3.2.1 : en haut ta tranche, sous le nom les niveaux de la zone)
    s.side:SetText(L.LEVEL_ROW_YOU:format(Band(step)))
    s.zone:SetText(S.ZoneName(step.zone))
    s.sub:SetText((here and (L.LEVEL_YOU_ARE_HERE .. ns.SEP) or "") .. L.LEVEL_BAND:format(ZoneBand(step))
        .. ns.SEP .. (step.all and ZoneProgress(step) or L.LEVEL_QUESTS:format(step.n or 0)))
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
    elseif #list == 0 and step.all and (step.done or 0) >= (step.total or 1) then
        -- (tous les niveaux, #6 : une zone finie, plus rien à y faire)
        list = { { n = "1", t = L.LEVEL_ZONE_COMPLETE, d = "" } }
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
    pickZone = route[i].zone
    -- (#6 : une liste plus longue que la colonne défile pour garder une ligne
    -- de plus autour de la ligne choisie ; le cadre de la manette suit la ligne)
    local before = rowTop
    if rowsShown >= 3 then
        if sel > rowTop + rowsShown - 1 then rowTop = sel - rowsShown + 1 end
        if sel < rowTop + 2 then rowTop = sel - 2 end
        rowTop = math.max(0, math.min(rowTop, #route - rowsShown))
    end
    LV.Refresh()
    if rowTop ~= before and F.SetCurrent and F.Current and F.Current() then
        local r = rows[sel - rowTop]
        if r and r:IsShown() then F.SetCurrent(r) end
    end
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

-- (#6, tous les niveaux : choisir une zone, c'est faire la sienne ; les
-- « Aller à <zone> » que l'écran Niveau a mis au chemin avant (le milieu d'une
-- zone, à son nom ; le trajet en cours aussi s'il en est un) en partent, pour
-- que rien ne passe devant elle, et A pressé deux fois ne l'y met plus deux fois)
local function DropZoneStops()
    local T = ns.Travel
    if not (T and T.Queue and T.Unqueue) then return end
    local function ZoneStop(g)
        return g and g.path == "hand" and not g.questID and g.map and g.mx == 0.5 and g.my == 0.5
            and g.name == S.ZoneName(g.map)
    end
    local q = T.Queue()
    for i = #q, 1, -1 do
        if ZoneStop(q[i]) then T.Unqueue(i) end
    end
    if T.Goal and T.Cancel and ZoneStop(T.Goal()) then T.Cancel(false) end
end

-- A (2.6.1) : la zone choisie, n'importe laquelle, son circuit remplace celui
-- d'ailleurs ; ton chemin déjà le sien, il reprend ; rien à y faire, le
-- circuit d'ailleurs s'arrête et une autre zone a son milieu au chemin
function LV.Go()
    local step = route and route[sel]
    if not step then return end
    local kind = GoKind(step)
    if not kind then return end
    if Plan.All() then DropZoneStops() end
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
        if mode == "level" then StopElsewhere() end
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

-- X : la zone sur la carte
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
    -- (une page de la fenêtre du cœur, 2.7.0 ; LV.Open le pose sur la page montrée)
    win = CreateFrame("Frame", nil, OS.Host(mode))
    win:SetAllPoints()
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
    -- (#6 : la molette fait défiler une liste plus longue que la colonne ; à la
    -- croix, Pad/Focus.lua la fait défiler par rows, offset et SetOffset)
    road.rows = rows
    road.offset = 0
    function road:SetOffset(o)
        rowTop = math.max(0, o)
        LV.Refresh()
        -- (#6 : à la molette ou au stick, le cadre de la manette reste sur sa
        -- ligne, qui montre une autre zone : la zone choisie la suit)
        local cur = F.Current and F.Current()
        if cur and cur.index and cur:IsShown() and tContains(rows, cur) and cur.index ~= sel then
            Select(cur.index)
        end
    end
    road:EnableMouseWheel(true)
    road:SetScript("OnMouseWheel", function(self, delta) self:SetOffset(rowTop - delta) end)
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
    z.show.glyph:SetKey("PAD3")
    z.show:SetScript("OnClick", function() LV.Show() end)
    z.show.noGamepad = true
    z.go.noGamepad = true
    -- (en bas : la barre d'action du cœur ; suivre la montée guidée)
    OS.Bar(win, {
        goal = "level",
        Subject = function() return UI.GoalName(mode) end,
        Followed = function() return ns.Goals ~= nil and ns.Goals.Active() == mode end,
        Follow = function() if ns.Goals then ns.Goals.Set(mode) end end,
        yLabel = "LEVEL_SHOW",
        onY = function() LV.Show() end,
    })
    for _, key in ipairs({ "level", "free" }) do
        OS.Pad(key, {
            onY = function() LV.Show() end,
            yHint = "LEVEL_SHOW",
            first = function() return rows[sel - rowTop] or rows[1] end,
            panes = function()
                return {
                    { frame = win.aim, at = function()
                        local well = win.aim.well
                        local pace = Opt().guidePace or "balanced"
                        local sortBy = ns.QuestPanel and ns.QuestPanel.SortBy and ns.QuestPanel.SortBy()
                        for _, b in ipairs(well.paces) do if b:IsShown() and b.pace == pace then return b end end
                        for _, b in ipairs(well.sorts) do if b:IsShown() and b.sort == sortBy then return b end end
                    end },
                    { frame = win.road, at = function() return rows[sel - rowTop] end },
                    { frame = win.zone, at = function() return win.zone.swap end },
                }
            end,
        })
    end
end

function LV.Refresh()
    if not (win and win:IsVisible()) then return end
    local guided = mode == "level"
    FillAim(win.aim)
    -- (la route, jusqu'au 60)
    if not route then
        local all = Plan.Route(function() LV.Refresh() end)
        if all then
            route = {}
            -- (tous les niveaux, #6 : toutes tes zones, au lieu de la route)
            local list = Plan.All() and all.zones
            for _, st in ipairs(list or all) do
                if list or st.from < 60 then route[#route + 1] = st end
            end
            -- (au départ, ta tranche)
            if sel > #route then sel = 1 end
            -- (#6, tous les niveaux : la zone choisie garde sa ligne, la liste refaite)
            if Plan.All() and pickZone then
                for i, st in ipairs(route) do
                    if st.zone == pickZone then sel = i break end
                end
            end
        end
    end
    -- (2.6.1 : les propositions du Guide, qui disent ce que fait A ; pas encore
    -- calculées, par exemple en donjon : le calcul part, GUIDE_SUGGEST refait l'écran)
    if not S.Ready() then S.Get() end
    win.road.intro:SetText(Plan.All() and L.LEVEL_ROUTE_INTRO_ALL
        or (guided and L.LEVEL_ROUTE_INTRO_GUIDED or L.LEVEL_ROUTE_INTRO_FREE))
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
    if win and win:IsVisible() then LV.Refresh() end
end

-- key : "level" ou "free" ; sans lui, celui que tu suis, sinon la montée guidée
function LV.Open(key)
    if not ns.db then return end
    if key ~= "level" and key ~= "free" then
        key = ns.Goals and ns.Goals.Active() == "free" and "free" or "level"
    end
    mode = key
    Build()
    local host = OS.Host(mode)
    if win:GetParent() ~= host then
        win:SetParent(host)
        win:ClearAllPoints()
        win:SetAllPoints(host)
    end
    win:Show()
    win.bar.spec.goal = mode
    route = nil
    sel = 1
    rowTop = 0
    OS.Show(mode)
    LV.Refresh()
    -- (ta tranche choisie d'office)
    if route then
        -- (#6, tous les niveaux : la zone choisie la dernière fois, sinon la tienne)
        if not (Plan.All() and pickZone and route[sel] and route[sel].zone == pickZone) then
            for i, st in ipairs(route) do if st.here then sel = i end end
        end
        rowTop = math.max(0, sel - 2)
        LV.Refresh()
    end
end

function LV.Close() OS.Close(mode) end
function LV.Shown() return win ~= nil and win:IsVisible() end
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

P.DefineContext("level", 58, function() return OS.Active("level") or OS.Active("free") end, "window")
P.SetAction("level", "PAD1", function()
    -- (#6 : A fait la zone de la ligne que la manette entoure)
    local cur = F.Current and F.Current()
    if cur and cur.index and cur:IsShown() and tContains(rows, cur) and cur.index ~= sel then
        Select(cur.index)
    end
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
-- (Y : y aller ; X : la zone sur la carte ; LB / RB : la ligne d'à côté dans la
-- colonne de la fenêtre)
OS.PadKeys("level", function() return mode end, function() return win end)
-- (sans le Guide, les quêtes libres ont une page simple au cœur : UI/GoalsHome.lua)
OS.Register({ key = "level", label = "LEVEL_TAB", order = 1, Open = function() LV.Open("level") end,
    Close = function() LV.Close() end, Shown = function() return LV.Shown() and mode == "level" end })
OS.Register({ key = "free", label = "GOAL_FREE", order = 1.2, Open = function() LV.Open("free") end,
    Close = function() LV.Close() end, Shown = function() return LV.Shown() and mode == "free" end })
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
