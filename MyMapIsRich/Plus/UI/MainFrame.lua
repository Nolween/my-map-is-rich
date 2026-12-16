-- La fenêtre de l'addon (2.7.0, maquettes « Une seule fenêtre », page 2 :
-- https://claude.ai/artifact/UZREFGnKzLpcBj3XcmVNYG). Une seule fenêtre de
-- 1448 × 740, ouverte par le bouton de la minimap, /mmir, « Régler › » :
--   à gauche     la colonne des catégories (comme My Guild Is Rich) :
--                Objectifs (et l'objectif suivi, ◆), Réglages ; « Sur la
--                carte » : Ouvrir la carte, Aller à…, Ton chemin (la carte
--                s'ouvre, la fenêtre se ferme) ; en bas, Aide (« nouveau »
--                après une mise à jour) et Découvrir
--   en haut      les écrans de la catégorie, en boutons rouges (celui
--                affiché cerclé d'or) : Tes objectifs (UI/GoalsHome.lua),
--                Niveau (le Guide), Métiers, Donjon, Raid, Équipement ; celui
--                de l'objectif suivi porte ◆ et où tu en es. Réglages : pas de
--                rangée (3.4.0) : « Que veux-tu régler ? » puis cinq familles,
--                chacune avec sa liste de sujets (UI/SettingsNav.lua)
--   le contenu   1248 × 614 : les écrans d'objectif y sont posés
--                (ns.ObjectiveScreens, MyMapIsRich_Dungeons/DungeonScreen.lua), les autres
--                pages se construisent à leur première ouverture
--   en bas       la barre d'état, ce que font les boutons de la manette, la version
-- Elle s'ouvre aussi par-dessus la carte (« Régler › », la carte d'un
-- donjon) : elle n'est donc plus dans UISpecialFrames (règle de CLAUDE.md,
-- 2.7.0) ; Échap la ferme par son propre capteur de touche (hors combat),
-- B à la manette. Rien n'assombrit l'écran autour.
-- UI.Show(catégorie, écran, arg) ; les noms d'onglets d'avant la 2.7.0
-- (essential, map, travel, quests, guide, pad…) mènent à leur place.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local F = ns.Focus

local WIDTH, HEIGHT = 1448, 740
local TITLE_H = 40               -- (la barre de titre, liseré compris)
local SIDE_X, SIDE_W = 10, 174   -- (la colonne des catégories)
local SIDE_TOP = 26              -- (sous le portrait, qui déborde sur la colonne)
local MAIN_X = 190               -- (le contenu, depuis le bord gauche)
local SUB_Y, SUB_H = 46, 26      -- (la rangée des écrans)
local MAIN_Y = 80                -- (le haut du contenu)
local MAIN_W, MAIN_H = 1248, 614
local STATUS_Y = 704             -- (le trait de la barre d'état)
local SUB_MIN = 112              -- px : la largeur la plus petite d'un bouton d'écran

-- (la bande d'accueil des pages, UI.PageIntro : plus de portrait à côté, la
-- phrase part du bord ; maquette « L'essentiel » : 30 px, puis les panneaux)
UI.PAGE_INTRO_X = 4
UI.PAGE_BAND = 32
UI.PAGE_TOP = -38
UI.MAIN_W, UI.MAIN_H = MAIN_W, MAIN_H

local I = "Interface\\Icons\\"
local CATS = {
    { key = "goals", label = "WIN_GOALS", icon = I .. "Ability_Hunter_Pathfinding", h = 52 },
    { key = "settings", label = "TAB_SETTINGS", icon = I .. "Trade_Engineering", h = 46 },
    { key = "help", label = "TAB_HELP", icon = I .. "INV_Misc_Book_08", h = 30, small = true },
    { key = "donate", label = "TAB_DONATE", icon = UI.DONATE_ICON, h = 30, small = true },
}
local CAT = {}
for _, c in ipairs(CATS) do CAT[c.key] = c end
-- (les noms d'avant : la rubrique de Réglages où sont passés leurs réglages)
-- (3.4.0 : ces noms mènent à un sujet, par ns.SettingsNav.Resolve)
local ALIAS = { map = "map", display = "map", travel = "travel", quests = "tracker", guide = "goals", pad = "pad" }
-- (l'écran de chaque objectif ; quêtes libres et Aucun : Tes objectifs)
local SCREEN_OF = { level = "level", craft = "craft", dungeon = "dungeon", raid = "raid", gear = "gear" }
UI.SCREEN_OF = SCREEN_OF

local frame, titleCat, who, status, version
local side, subRow, hints
local catButtons, subButtons = {}, {}
local pages = {}
local refreshers = {}
local curCat, curSub = "goals", "home"
local remembered = {}            -- catégorie -> le dernier écran montré
local flashText, flashUntil

local function Add(fn) refreshers[#refreshers + 1] = fn end

---------------------------------------------------------------------------
-- Petites pièces
---------------------------------------------------------------------------
-- Le losange d'or de l'objectif suivi : un carré tourné (la police n'a pas « ◆ »)
local function Diamond(parent, size)
    local t = parent:CreateTexture(nil, "OVERLAY")
    t:SetSize(size or 7, size or 7)
    t:SetColorTexture(1, 0.82, 0, 1)
    if t.SetRotation then t:SetRotation(math.pi / 4) end
    return t
end
UI.Diamond = Diamond

-- La largeur d'un texte, arrondie au-dessus, plus 2 px (une autre taille du
-- texte peut élargir un peu la police)
local function TextW(fs)
    return math.ceil(fs:GetStringWidth() or 0) + 2
end

-- Ce que suit l'objectif, en peu de mots (sous Objectifs, dans la colonne)
local function FollowShort()
    local G = ns.Goals
    if not G then return "" end
    local key = G.Active()
    local ok, text = pcall(function()
        if key == "level" then return L.WIN_LEVEL_SHORT end
        if key == "free" then return L.WIN_FREE_SHORT end
        if key == "dungeon" then
            local d = ns.DungeonGoal and ns.DungeonGoal.Chosen()
            return d and d.name
        end
        if key == "raid" then
            local r = ns.RaidGoal and ns.RaidGoal.Chosen()
            return r and r.name
        end
        if key == "craft" then
            if not ns.CraftGoal then return nil end
            local _, p = ns.CraftGoal.Chosen()
            return p and p.name
        end
    end)
    return (ok and text) or G.Name(key)
end
UI.FollowShort = FollowShort

-- Où en est l'objectif suivi, en très court (sur le bouton de son écran)
local function FollowExtra(key)
    local ok, text = pcall(function()
        if key == "level" then return L.WIN_EXTRA_LEVEL:format(UnitLevel("player") or 1) end
        if key == "craft" then
            local _, p = ns.CraftGoal.Chosen()
            return p and p.skill and (p.skill .. "/" .. (p.max or 300))
        end
        if key == "dungeon" then
            local list = ns.DungeonGoal.Ready()
            local ok2 = 0
            for _, x in ipairs(list or {}) do if x.ok then ok2 = ok2 + 1 end end
            return list and #list > 0 and (ok2 .. "/" .. #list) or nil
        end
        if key == "gear" then
            local n = #ns.GearGoal.Wish()
            return n > 0 and L.WIN_EXTRA_GEAR:format(n) or nil
        end
    end)
    return ok and text or nil
end

---------------------------------------------------------------------------
-- Les écrans d'une catégorie
---------------------------------------------------------------------------
local function Subs(cat)
    local out = {}
    if cat == "goals" then
        out[1] = { key = "home", label = L.GOAL_PICK_TITLE }
        local OS = ns.ObjectiveScreens
        for _, o in ipairs(OS and OS.list or {}) do
            out[#out + 1] = { key = o.key, label = L[o.label] or o.label, screen = o }
        end
    elseif cat == "settings" then
        -- (3.4.0 : l'entrée, puis les cinq familles ; pas de rangée de boutons)
        out[1] = { key = "home", label = L.NAV_ASK }
        local Nav = ns.SettingsNav
        for _, f in ipairs(Nav and Nav.FAMILIES or {}) do out[#out + 1] = { key = f.id, label = L[f.label] } end
    end
    return out
end

local function FindSub(cat, key)
    for _, s in ipairs(Subs(cat)) do if s.key == key then return s end end
end

-- La page d'un écran (cat, sub) : 1248 × 614, à la place du contenu
local function PageKey(cat, sub) return cat .. ":" .. (sub or "main") end

local Build
function UI.Page(cat, sub)
    Build()
    local k = PageKey(cat, sub)
    local p = pages[k]
    if not p then
        p = CreateFrame("Frame", nil, frame)
        -- (Réglages : sans rangée d'écrans, la page prend sa place)
        local top = cat == "settings" and SUB_Y or MAIN_Y
        p:SetPoint("TOPLEFT", frame, "TOPLEFT", MAIN_X, -top)
        p:SetSize(MAIN_W, MAIN_H + MAIN_Y - top)
        p:Hide()
        pages[k] = p
    end
    return p
end

-- Ce que construit une page à sa première ouverture (les écrans d'objectif
-- se construisent eux-mêmes)
local function Builder(cat, sub)
    if cat == "goals" and sub == "home" then
        return UI.BuildGoalsHome and function(p) UI.BuildGoalsHome(p, MAIN_W, MAIN_H, Add) end
    elseif cat == "settings" and sub == "home" then
        return UI.BuildSettingsHome and function(p) UI.BuildSettingsHome(p, MAIN_W, MAIN_H + MAIN_Y - SUB_Y, Add) end
    elseif cat == "settings" then
        return UI.BuildSettingsFamily and function(p) UI.BuildSettingsFamily(p, sub, MAIN_W, MAIN_H + MAIN_Y - SUB_Y, Add) end
    elseif cat == "help" then
        return function(p) UI.BuildHelpPage(p, MAIN_H) end
    elseif cat == "donate" then
        return function(p) UI.BuildDonatePage(p) end
    end
end

---------------------------------------------------------------------------
-- La barre d'état
---------------------------------------------------------------------------
local function RefreshStatus()
    if not status then return end
    if flashText and GetTime() < (flashUntil or 0) then
        status:SetText(flashText)
    else
        flashText = nil
        local ok = ns.Ready()
        local view = ok and ns.ViewReady()
        if not ok then
            status:SetText("|cffff7060" .. L.STATUS_BAR_NO_OPENMAP .. "|r")
        elseif ns.Goals then
            -- (3.2.0 : le compte de ton journal sur son maximum, en gris ; en or
            -- presque plein, en rouge plein)
            local Log = ns.Quests and ns.Quests.Log
            local count = Log and ("   " .. UI.Hex("textDim") .. L.MAIN_LOG_COUNT:format(Log.CountText()) .. "|r") or ""
            status:SetText("|cff40ff40" .. L.WIN_STATUS_GOAL:format(ns.Goals.Name()) .. "|r" .. count)
        elseif view then
            status:SetText("|cff40ff40" .. L.STATUS_BAR_READY .. "|r")
        else
            status:SetText(L.STATUS_BAR_WAIT)
        end
    end
    version:SetText(L.TITLE .. " " .. ns.VERSION)
end

-- (3.2.0 : le journal a changé, la barre d'état aussi, fenêtre ouverte)
ns.On("QUESTS_CHANGED", function()
    if frame and frame:IsShown() then RefreshStatus() end
end)

-- Un message dans la barre d'état, quelques secondes (« Ton objectif : … ;
-- Annuler pendant 10 secondes »)
function UI.Flash(text, secs)
    flashText = text
    flashUntil = GetTime() + (secs or 10)
    RefreshStatus()
    C_Timer.After((secs or 10) + 0.1, function() if frame and frame:IsShown() then RefreshStatus() end end)
end

-- (à la manette : ce que font les boutons, à droite de la barre d'état)
local HINTS = { { "DPAD", "HINT_MOVE" }, { "PAD1", "HINT_SELECT" }, { "PADLSHOULDER", nil, "PADRSHOULDER" }, { "PAD2", "HINT_CLOSE" } }

local function LayoutHints()
    if not hints then return end
    local pad = ns.PadUI()
    hints:SetShown(pad)
    if not pad then return end
    local x = 0
    for _, h in ipairs(hints.items) do
        h.g:ClearAllPoints()
        h.g:SetPoint("LEFT", hints, "LEFT", x, 0)
        x = x + 18
        if h.g2 then
            h.g2:ClearAllPoints()
            h.g2:SetPoint("LEFT", hints, "LEFT", x + 2, 0)
            x = x + 20
        end
        if h.isTab then h.t:SetText(#Subs(curCat) > 1 and L.WIN_HINT_SCREEN or L.WIN_HINT_CATEGORY) end
        h.t:ClearAllPoints()
        h.t:SetPoint("LEFT", hints, "LEFT", x + 4, 0)
        x = x + 4 + TextW(h.t) + 14
    end
    hints:SetWidth(math.max(1, x))
end

---------------------------------------------------------------------------
-- La colonne et la rangée des écrans
---------------------------------------------------------------------------
local function LayoutSide()
    if not side then return end
    for _, c in ipairs(CATS) do
        local b = catButtons[c.key]
        b:SetSelected(c.key == curCat)
    end
    local goals = catButtons.goals
    goals.sub:SetText(FollowShort())
    -- (Aide : « nouveau » après une mise à jour, jusqu'à ce qu'on l'ouvre)
    local seen = ns.db and ns.db.helpSeen
    catButtons.help.new:SetShown(seen ~= nil and seen ~= ns.VERSION)
    -- (ton chemin : combien d'étapes)
    local n = ns.Path and ns.Path.Count and ns.Path.Count() or 0
    side.path.badge:SetCount(n)
    local key = GetBindingKey and GetBindingKey("TOGGLEWORLDMAP")
    side.map.key:SetShown(key ~= nil)
    if key then side.map.key:SetKey(GetBindingText and GetBindingText(key) or key) end
end

local Go

local function SubButton(i)
    local b = subButtons[i]
    if b then return b end
    b = UI.Button(subRow, "", SUB_MIN, SUB_H, "red")
    b.ring = UI.Border(b, 1, 0.82, 0, 1, 0, "OVERLAY")
    b.ring2 = UI.Border(b, 1, 0.82, 0, 0.45, -1, "OVERLAY")
    b.dia = Diamond(b, 7)
    b.extra = UI.Text(b, "GameFontDisableSmall")
    b:SetScript("OnClick", function(self)
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
        Go(self.cat, self.key)
    end)
    subButtons[i] = b
    return b
end

local function LayoutSubs()
    if not subRow then return end
    local list = curCat == "settings" and {} or Subs(curCat)   -- (Réglages : pas de rangée, 3.4.0)
    local followed = curCat == "goals" and ns.Goals and SCREEN_OF[ns.Goals.Active()] or nil
    for _, b in ipairs(subButtons) do b:Hide() end
    subRow:SetShown(#list > 0)
    if #list == 0 then return end
    local pad = ns.PadUI() and #list > 1
    subRow.lb:SetShown(pad)
    subRow.rb:SetShown(pad)
    local room = MAIN_W - (pad and 2 * 24 or 0)
    -- (les boutons : leur texte et 12 px de chaque côté, au moins SUB_MIN ;
    -- serrés, puis en petit, s'ils ne tiennent pas)
    local function Measure(margin, minW, small)
        local total, widths = 0, {}
        for i, s in ipairs(list) do
            local b = SubButton(i)
            local fs = b:GetFontString()
            fs:SetFontObject(UI.Font(small and "GameFontNormalSmall" or "GameFontNormal", b))
            b:SetText(s.label)
            local mark = s.key == followed
            local extra = mark and FollowExtra(s.key) or nil
            b.extra:SetText(extra or "")
            local w = TextW(fs) + (mark and 12 or 0) + (extra and (6 + TextW(b.extra)) or 0) + 2 * margin
            widths[i] = math.max(minW, w)
            total = total + widths[i] + 6
        end
        return total - 6, widths
    end
    local total, widths = Measure(12, SUB_MIN, false)
    if total > room then total, widths = Measure(6, 0, false) end
    local small = false
    if total > room then
        small = true
        total, widths = Measure(4, 0, true)
    end
    local x = pad and 24 or 0
    for i, s in ipairs(list) do
        local b = SubButton(i)
        b.cat, b.key = curCat, s.key
        local on = s.key == curSub
        local mark = s.key == followed
        b:SetSize(widths[i], SUB_H)
        b:ClearAllPoints()
        b:SetPoint("LEFT", subRow, "LEFT", x, 0)
        b.ring:SetShown(on)
        b.ring2:SetShown(on)
        if on then b:LockHighlight() else b:UnlockHighlight() end
        local fs = b:GetFontString()
        fs:SetFontObject(UI.Font(on and (small and "GameFontHighlightSmall" or "GameFontHighlight")
            or (small and "GameFontNormalSmall" or "GameFontNormal"), b))
        -- (le losange, le nom, où tu en es : centrés ensemble)
        local hasExtra = b.extra:GetText() ~= nil and b.extra:GetText() ~= ""
        local cw = TextW(fs) + (mark and 12 or 0) + (hasExtra and (6 + TextW(b.extra)) or 0)
        local left = math.floor((widths[i] - cw) / 2)
        b.dia:SetShown(mark)
        b.dia:ClearAllPoints()
        b.dia:SetPoint("LEFT", b, "LEFT", left + 1, 0)
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", b, "LEFT", left + (mark and 12 or 0), 0)
        b.extra:ClearAllPoints()
        b.extra:SetPoint("LEFT", fs, "RIGHT", 6, 0)
        b.extra:SetShown(hasExtra)
        b:Show()
        x = x + widths[i] + 6
    end
    subRow.rb:ClearAllPoints()
    subRow.rb:SetPoint("LEFT", subRow, "LEFT", x, 0)
end

local function Title()
    if not titleCat then return end
    local c = CAT[curCat]
    titleCat:SetText(c and L[c.label] or "")
    local zone, subz = GetRealZoneText and GetRealZoneText() or "", GetSubZoneText and GetSubZoneText() or ""
    local where = subz ~= "" and subz ~= zone and (zone .. ns.SEP .. subz) or zone
    who.name:SetText(UnitName("player") or "")
    who.rest:SetText(L.LEVEL_WHO:format(UnitRace and UnitRace("player") or "", UnitClass and UnitClass("player") or "",
        UnitLevel("player") or 1) .. (where ~= "" and (ns.SEP .. where) or ""))
end

local function RefreshAll()
    if not frame then return end
    for _, fn in ipairs(refreshers) do pcall(fn) end
    Title()
    LayoutSide()
    LayoutSubs()
    LayoutHints()
    RefreshStatus()
end
UI.RefreshAll = RefreshAll

---------------------------------------------------------------------------
-- Montrer une page
---------------------------------------------------------------------------
-- (à la manette : ce que la page donne à Y, l'élément choisi en premier ;
-- page.pad = { onY, yHint, first }, posé par l'écran)
local padOpts = {}

local function ApplyPad(page)
    local p = page and page.pad or {}
    padOpts.onY = p.onY
    padOpts.yHint = p.yHint
    padOpts.first = function()
        local f = p.first and p.first()
        if f and f:IsVisible() then return f end
        for _, b in ipairs(subButtons) do
            if b:IsShown() and b.key == curSub then return b end
        end
        return catButtons[curCat]
    end
    padOpts.tabHint = #Subs(curCat) > 1 and "WIN_HINT_SCREEN" or "WIN_HINT_CATEGORY"
end

-- L'échelle de la fenêtre, qu'elle soit ouverte ou non (2.7.1 : le suivi des
-- quêtes la prend, son texte a la taille de celui des menus). Celle de UI.Zoom
-- (la taille du texte, sans dépasser l'écran, jamais moins de 100 % sauf
-- sous 100 %), puis la fenêtre tient quand même dans l'écran
function UI.WindowScale()
    local k = UI.TextScale()
    local w, h = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
    if w <= 0 or h <= 0 then return k end
    local s = math.max(math.min(k, 0.96 * math.min(w / WIDTH, h / HEIGHT)), math.min(k, 1))
    return math.min(s, 0.96 * math.min(w / WIDTH, h / (HEIGHT + 12)))
end

local function Fit()
    if not frame then return end
    local s = UI.WindowScale()
    if math.abs((frame:GetScale() or 1) - s) > 0.001 then frame:SetScale(s) end
end

-- La page construite, sans la montrer (la recherche de Réglages bâtit toutes
-- les familles pour lire leurs libellés)
function UI.EnsurePage(cat, sub)
    if not ns.db then return end
    local page = UI.Page(cat, sub)
    if not page.built then
        page.built = true
        local b = Builder(cat, sub)
        if b then
            local ok, err = pcall(b, page)
            if not ok and geterrorhandler then geterrorhandler()(err) end
            UI.SkinControls(page)
        end
    end
    return page
end

-- La fenêtre sur cette page (sans ouvrir l'écran d'objectif : c'est lui qui
-- l'appelle, depuis son Open) ; arg : pour Réglages, le sujet à montrer
function UI.ShowPage(cat, sub, arg)
    if not ns.db then return end
    Build()
    if not CAT[cat] then cat = "goals" end
    local list = Subs(cat)
    if #list > 0 then
        if not FindSub(cat, sub) then sub = list[1].key end
    else
        sub = "main"
    end
    curCat, curSub = cat, sub
    remembered[cat] = sub
    ns.db.options.tab = cat
    if cat == "settings" and sub ~= "home" then ns.db.options.rubric = sub end
    if cat == "help" then ns.db.helpSeen = ns.VERSION end
    local page = UI.EnsurePage(cat, sub)
    if cat == "settings" and page.nav then page.nav.Select(arg) end
    for _, p in pairs(pages) do
        if p ~= page then p:Hide() end
    end
    page:Show()
    if not frame:IsShown() then frame:Show() end
    frame:Raise()
    ApplyPad(page)
    RefreshAll()
    if ns.Pad and ns.Pad.Dirty then ns.Pad.Dirty() end
end

-- Aller à un écran : celui d'un objectif s'ouvre lui-même (il choisit ce
-- qu'il montre d'abord)
Go = function(cat, sub, arg)
    local s = sub and FindSub(cat, sub)
    if s and s.screen then
        s.screen.Open(arg)
    else
        UI.ShowPage(cat, sub or remembered[cat], arg)
    end
end

-- LB / RB : l'écran d'à côté dans la catégorie ; sans écrans, la catégorie
local function CycleSub(dir)
    local list = Subs(curCat)
    if #list > 1 then
        local at = 1
        for i, s in ipairs(list) do if s.key == curSub then at = i end end
        Go(curCat, list[(at - 1 + dir) % #list + 1].key)
        return
    end
    local at = 1
    for i, c in ipairs(CATS) do if c.key == curCat then at = i end end
    Go(CATS[(at - 1 + dir) % #CATS + 1].key)
end

---------------------------------------------------------------------------
-- Sur la carte : la fenêtre se ferme, et run quand la carte est ouverte. La
-- carte, c'est le jeu qui l'ouvre au clic du bouton (UI.MapOpener.Attach sur
-- lui), ou le joueur, que la discussion prévient : jamais l'addon
---------------------------------------------------------------------------
local function OnMap(run)
    if frame then frame:Hide() end
    if ns.MapOpener then ns.MapOpener.After(run) end
end
UI.OnMap = OnMap

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local function CategoryButton(parent, c)
    local b = UI.NavButton(parent, c.h)
    b:SetLevel(c.small and 2 or 1)
    b:SetIconTexture(c.icon)
    local size = c.small and 18 or 30
    b.icon:SetSize(size, size)
    b.text:SetText(L[c.label])
    if not c.small then b.text:SetFontObject(UI.Font("GameFontNormal", b)) end
    -- (Objectifs : l'objectif suivi dessous, en gris)
    b.sub = UI.DimText(b, "")
    b.sub:SetJustifyH("LEFT")
    b.sub:SetWordWrap(false)
    b.sub:Hide()
    if c.key == "goals" then
        b.text:ClearAllPoints()
        b.text:SetPoint("BOTTOMLEFT", b.icon, "RIGHT", 8, 1)
        b.text:SetPoint("RIGHT", b, "RIGHT", -6, 0)
        b.dia = Diamond(b, 6)
        b.dia:SetPoint("TOPLEFT", b.icon, "RIGHT", 10, -6)
        b.sub:SetPoint("TOPLEFT", b.icon, "RIGHT", 20, -2)
        b.sub:SetPoint("RIGHT", b, "RIGHT", -6, 0)
        b.sub:Show()
    end
    -- (Aide : « nouveau »)
    b.new = UI.Tag(b, L.WIN_NEW)
    b.new:SetPoint("RIGHT", -6, 0)
    b.new:Hide()
    b:SetScript("OnClick", function()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
        if c.key == "goals" and curCat ~= "goals" then
            UI.OpenGoals()
        else
            Go(c.key)
        end
    end)
    return b
end

-- Un raccourci « Sur la carte » : son icône, son nom, sa touche ou son nombre
local function MapLink(parent, icon, text, onClick)
    local b = UI.NavButton(parent, 30)
    b:SetLevel(2)
    b:SetIconTexture(icon)
    b.text:SetText(text)
    b.key = UI.KeyCap(b, "", 18)
    b.key:SetPoint("RIGHT", -6, 0)
    b.key:Hide()
    b.badge = UI.Badge(b)
    b.badge:SetPoint("RIGHT", -8, 0)
    b:SetScript("OnClick", onClick)
    -- (la carte fermée, c'est le jeu qui l'ouvre au clic : UI/MapOpener.lua)
    if ns.MapOpener then ns.MapOpener.Attach(b) end
    return b
end

Build = function()
    if frame then return end
    local f = CreateFrame("Frame", "MyMapIsRichPlusFrame", UIParent)
    frame = f
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER")
    -- (par-dessus la carte plein écran et ses fenêtres : elle s'ouvre aussi
    -- depuis la carte, « Régler › », la carte d'un donjon)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetFrameLevel(8600)
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if self.SetUserPlaced then self:SetUserPlaced(false) end
    end)
    f:Hide()

    -- (le titre : My Map Is Rich | la catégorie ; à droite, ton personnage)
    local title, close = UI.WindowChrome(f, TITLE_H, L.TITLE, 84)
    f.close = close
    local sep = f:CreateTexture(nil, "BORDER")
    sep:SetSize(1, 18)
    sep:SetPoint("LEFT", title, "RIGHT", 10, 0)
    UI.Fill(sep, "panelEdge")
    titleCat = UI.Text(f, "GameFontNormalLarge")
    titleCat:SetPoint("LEFT", sep, "RIGHT", 10, 0)
    UI.Portrait(f, "Interface\\AddOns\\MyMapIsRich\\Media\\Icon")
    who = CreateFrame("Frame", nil, f)
    who:SetSize(1, 20)
    who:SetPoint("RIGHT", close, "LEFT", -12, 0)
    who.rest = UI.DimText(who, "")
    who.rest:SetPoint("RIGHT", who, "RIGHT", 0, 0)
    who.name = UI.Text(who, "GameFontNormal")
    who.name:SetPoint("RIGHT", who.rest, "LEFT", -6, 0)

    -- (la colonne des catégories)
    side = UI.Inset(f)
    side:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE_X, -TITLE_H)
    side:SetSize(SIDE_W, STATUS_Y - 6 - TITLE_H)
    local y = -SIDE_TOP
    for _, c in ipairs(CATS) do
        if not c.small then
            local b = CategoryButton(side, c)
            b:SetPoint("TOPLEFT", side, "TOPLEFT", 6, y)
            b:SetPoint("RIGHT", side, "RIGHT", -6, 0)
            catButtons[c.key] = b
            y = y - c.h - 4
        end
    end
    -- (Sur la carte : la carte s'ouvre là où il faut, la fenêtre se ferme)
    local label = UI.Label(side, L.WIN_ON_MAP)
    label:SetPoint("TOPLEFT", side, "TOPLEFT", 10, y - 14)
    y = y - 14 - 18
    side.map = MapLink(side, I .. "INV_Misc_Map_01", L.WIN_OPEN_MAP, function() OnMap() end)
    side.find = MapLink(side, I .. "INV_Misc_Spyglass_02", L.WIN_GOTO, function()
        OnMap(function() if ns.Places then ns.Places.Show("search") end end)
    end)
    side.path = MapLink(side, I .. "Ability_Rogue_Sprint", L.WIN_PATH, function()
        OnMap(function() if ns.QuestPanel and ns.QuestPanel.ShowPath then ns.QuestPanel.ShowPath(false) end end)
    end)
    for _, b in ipairs({ side.map, side.find, side.path }) do
        b:SetPoint("TOPLEFT", side, "TOPLEFT", 6, y)
        b:SetPoint("RIGHT", side, "RIGHT", -6, 0)
        y = y - 34
    end
    local note = UI.Text(side, "GameFontDisableSmall", L.WIN_ON_MAP_NOTE)
    note:SetPoint("TOPLEFT", side, "TOPLEFT", 10, y - 2)
    note:SetPoint("RIGHT", side, "RIGHT", -10, 0)
    note:SetJustifyH("LEFT")
    -- (en bas : Aide, Découvrir)
    local yb = 6
    for i = #CATS, 1, -1 do
        local c = CATS[i]
        if c.small then
            local b = CategoryButton(side, c)
            b:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 6, yb)
            b:SetPoint("RIGHT", side, "RIGHT", -6, 0)
            catButtons[c.key] = b
            yb = yb + c.h + 4
        end
    end
    local rule = UI.Rule(side)
    rule:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 10, yb + 2)
    rule:SetPoint("BOTTOMRIGHT", side, "BOTTOMRIGHT", -10, yb + 2)

    -- (la rangée des écrans, au-dessus du contenu)
    subRow = CreateFrame("Frame", nil, f)
    subRow:SetPoint("TOPLEFT", f, "TOPLEFT", MAIN_X, -SUB_Y)
    subRow:SetSize(MAIN_W, SUB_H)
    subRow.lb = UI.CreateGlyph(subRow, 18)
    subRow.lb:SetPoint("LEFT", subRow, "LEFT", 0, 0)
    subRow.lb:SetKey("PADLSHOULDER")
    subRow.rb = UI.CreateGlyph(subRow, 18)
    subRow.rb:SetKey("PADRSHOULDER")

    -- (la barre d'état)
    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.18)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -STATUS_Y)
    line:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -STATUS_Y)
    status = UI.Text(f, "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", 16, 10)
    status:SetJustifyH("LEFT")
    version = UI.Text(f, "GameFontDisableSmall")
    version:SetPoint("BOTTOMRIGHT", -16, 10)
    hints = CreateFrame("Frame", nil, f)
    hints:SetSize(1, 18)
    hints:SetPoint("RIGHT", version, "LEFT", -24, 0)
    hints.items = {}
    for _, h in ipairs(HINTS) do
        local it = {}
        it.g = UI.CreateGlyph(hints, 18)
        it.g:SetKey(h[1])
        if h[3] then
            it.g2 = UI.CreateGlyph(hints, 18)
            it.g2:SetKey(h[3])
            it.isTab = true
        end
        it.t = UI.Text(hints, "GameFontHighlightSmall", h[2] and L[h[2]] or "")
        hints.items[#hints.items + 1] = it
    end
    status:SetPoint("RIGHT", hints, "LEFT", -12, 0)
    status:SetWordWrap(false)

    -- (Échap la ferme, hors combat : son propre capteur, pas UISpecialFrames ;
    -- les autres touches passent au jeu)
    f:EnableKeyboard(true)
    pcall(f.SetPropagateKeyboardInput, f, true)
    f:SetScript("OnKeyDown", function(self, key)
        if key ~= "ESCAPE" or InCombatLockdown() then return end
        self:SetPropagateKeyboardInput(false)
        self:Hide()
        C_Timer.After(0, function()
            if not InCombatLockdown() then pcall(self.SetPropagateKeyboardInput, self, true) end
        end)
    end)

    -- (HookScript : UI.WindowChrome y a mis l'échelle de la taille du texte ;
    -- la rangée des écrans mesurée encore une image plus tard, la police dessinée)
    f:HookScript("OnShow", function()
        Fit()
        RefreshAll()
        C_Timer.After(0, LayoutSubs)
    end)
    f:HookScript("OnHide", function()
        -- (la première ouverture vue : Tes objectifs ne dit plus « Bienvenue »)
        if ns.db then ns.db.goalsHomeSeen = true end
        if ns.Pad and ns.Pad.Dirty then ns.Pad.Dirty() end
    end)
    -- (carte ouverte, la manette la mène comme les autres fenêtres : la croix,
    -- A, B la ferme, LB / RB l'écran d'à côté ; Pad/Focus.lua)
    padOpts.onBack = function() f:Hide() end
    padOpts.onTab = CycleSub
    padOpts.tabHint = "WIN_HINT_SCREEN"
    if F and F.RegisterWindow then F.RegisterWindow(f, padOpts) end
    if ns.Map and ns.Map.Cursor and ns.Map.Cursor.AddRoot then ns.Map.Cursor.AddRoot(f) end
    -- (installé à l'instant : l'Aide n'est pas « nouvelle »)
    if ns.db and ns.db.helpSeen == nil and ns.freshInstall then ns.db.helpSeen = ns.VERSION end
    if ns.db and ns.db.helpSeen == nil then ns.db.helpSeen = false end
end

---------------------------------------------------------------------------
-- Les portes
---------------------------------------------------------------------------
-- La fenêtre sur une catégorie et un écran (le dernier, sinon) ; arg : ce que
-- l'écran d'objectif reçoit (le donjon à montrer…). Les noms d'avant mènent à
-- leur place.
function UI.Show(cat, sub, arg)
    if not ns.db then return end
    if cat and ALIAS[cat] then
        sub = sub or ALIAS[cat]
        cat = "settings"
    elseif cat == "essential" then
        cat, sub = "settings", "home"
    end
    if not cat then
        local saved = ns.db.options.tab
        cat = CAT[saved] and saved or "goals"
    end
    if not CAT[cat] then cat = "goals" end
    sub = sub or remembered[cat] or (cat == "settings" and ns.db.options.rubric) or nil
    -- (Réglages : un nom d'avant, un sujet, une famille mènent à leur page ;
    -- la page se rend famille, le sujet se rend arg)
    if cat == "settings" and ns.SettingsNav then sub, arg = ns.SettingsNav.Resolve(sub, arg) end
    Go(cat, sub, arg)
end

-- La catégorie Objectifs, sur l'écran de l'objectif suivi (Tes objectifs en
-- quêtes libres ou sans objectif)
function UI.OpenGoals()
    local key = ns.Goals and ns.Goals.Active()
    local sub = key and SCREEN_OF[key]
    if sub and FindSub("goals", sub) then Go("goals", sub) else UI.ShowPage("goals", "home") end
end

function UI.Hide()
    if frame then frame:Hide() end
end

-- La fenêtre est-elle ouverte (sur cette catégorie, cet écran) ?
function UI.Shown(cat, sub)
    if not (frame and frame:IsShown()) then return false end
    if cat and cat ~= curCat then return false end
    if sub and sub ~= curSub then return false end
    return true
end

function UI.Current() return curCat, curSub end
function UI.Frame() return frame end

-- Le bouton de la minimap, /mmir : Objectifs (l'écran de ton objectif), ou
-- la fenêtre refermée
function UI.Toggle(cat)
    if frame and frame:IsShown() and (not cat or cat == curCat) then
        frame:Hide()
    elseif cat then
        UI.Show(cat)
    else
        UI.OpenGoals()
    end
end

-- (un écran d'objectif : celui qu'on montre, la fenêtre devant, à la manette)
function UI.ScreenActive(key)
    return frame ~= nil and frame:IsShown() and curCat == "goals" and curSub == key
        and (not F or not F.Top or F.Top() == frame)
end

local function Live() return frame and frame:IsShown() end
ns.On("OPTIONS", function()
    if not Live() then return end
    Fit()
    RefreshAll()
end)
-- (la taille du texte a changé : la fenêtre a pris sa nouvelle échelle, la
-- rangée des écrans se mesure de nouveau, une image plus tard)
ns.On("TEXT_SIZE", function()
    if not Live() then return end
    Fit()
    C_Timer.After(0, LayoutSubs)
end)
for _, e in ipairs({ "TRACKER", "GOAL", "GOAL_STEPS", "PATH", "MODULES" }) do
    ns.On(e, function() if Live() then RefreshAll() end end)
end
