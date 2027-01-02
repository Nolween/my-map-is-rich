-- La fenêtre de l'addon (2.7.0, maquettes « Une seule fenêtre », page 2 :
-- https://claude.ai/artifact/UZREFGnKzLpcBj3XcmVNYG). Une seule fenêtre de
-- 1448 × 740, ouverte par le bouton de la minimap, /mmir, « Régler › » :
--   à gauche     (3.6.0, maquette « Tes objectifs dans la colonne ») les
--                objectifs un par un, toujours visibles : montée guidée, quêtes
--                libres, métiers, donjon, raid, équipement, Classique ; ◆ sur
--                celui que tu suis. En montrer un ne change rien : on le suit par
--                la barre du bas. Dessous, « Sur la carte » : Ouvrir la carte,
--                Aller à…, Ton chemin (la carte s'ouvre, la fenêtre se ferme) ;
--                tout en bas, Réglages
--   en haut      le nom de l'objectif montré et sa phrase (à la toute première
--                ouverture, « Bienvenue ! » et La visite en 1 minute). Réglages :
--                « Que veux-tu régler ? » puis cinq familles, chacune avec sa
--                liste de sujets (UI/SettingsNav.lua)
--   le contenu   1248 × 614 : les écrans d'objectif y sont posés
--                (ns.ObjectiveScreens, MyMapIsRich_Dungeons/DungeonScreen.lua), les autres
--                pages se construisent à leur première ouverture
--   en bas       la barre d'état, ce que font les boutons de la manette, et en
--                petit Aide (« nouveau » après une mise à jour) et Découvrir
-- À la manette : LB / RB la ligne d'à côté dans la colonne (les objectifs, puis
-- Réglages) ; LT / RT la partie d'à côté dans l'écran (les familles de
-- Réglages) ; Y y aller, X voir sur la carte, comme sur la carte ; B recule d'un
-- pas (une famille, l'entrée de Réglages, ton objectif), et ferme au dernier.
-- Elle s'ouvre aussi par-dessus la carte (« Régler › », la carte d'un
-- donjon) : elle n'est donc plus dans UISpecialFrames (règle de CLAUDE.md,
-- 2.7.0) ; Échap la ferme par son propre capteur de touche (hors combat),
-- B à la manette (au dernier pas). Rien n'assombrit l'écran autour.
-- UI.Show(catégorie, écran, arg) ; les noms d'onglets d'avant la 2.7.0
-- (essential, map, travel, quests, guide, pad…) mènent à leur place.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local F = ns.Focus

local WIDTH, HEIGHT = 1448, 740
local TITLE_H = 40               -- (la barre de titre, liseré compris)
local SIDE_X, SIDE_W = 10, 174   -- (la colonne)
local SIDE_TOP = 26              -- (sous le portrait, qui déborde sur la colonne)
local MAIN_X = 190               -- (le contenu, depuis le bord gauche)
local HEAD_Y, HEAD_H = 46, 28    -- (le nom de l'objectif montré et sa phrase)
local GOAL_H = 56                -- (un objectif dans la colonne)
local MAIN_Y = 80                -- (le haut du contenu)
local MAIN_W, MAIN_H = 1248, 614
local STATUS_Y = 704             -- (le trait de la barre d'état)

-- (la bande d'accueil des pages, UI.PageIntro : plus de portrait à côté, la
-- phrase part du bord ; maquette « L'essentiel » : 30 px, puis les panneaux)
UI.PAGE_INTRO_X = 4
UI.PAGE_BAND = 32
UI.PAGE_TOP = -38
UI.MAIN_W, UI.MAIN_H = MAIN_W, MAIN_H

local I = "Interface\\Icons\\"
-- (goals : les objectifs de la colonne ; les autres ont leur bouton, Réglages en
-- bas de la colonne, Aide et Découvrir en petit dans la barre d'état)
local CATS = {
    { key = "goals", label = "WIN_GOALS" },
    { key = "settings", label = "TAB_SETTINGS" },
    { key = "help", label = "TAB_HELP", icon = I .. "INV_Misc_Book_08" },
    { key = "donate", label = "TAB_DONATE", icon = UI.DONATE_ICON },
}
local CAT = {}
for _, c in ipairs(CATS) do CAT[c.key] = c end
-- (les noms d'avant : la rubrique de Réglages où sont passés leurs réglages)
-- (3.4.0 : ces noms mènent à un sujet, par ns.SettingsNav.Resolve)
local ALIAS = { map = "map", display = "map", travel = "travel", quests = "tracker", guide = "goals", pad = "pad" }
local GOAL_ICONS = {
    level = I .. "Spell_Holy_HolyBolt", free = I .. "INV_Misc_Note_01", craft = I .. "Trade_BlackSmithing",
    dungeon = I .. "INV_Misc_Bone_HumanSkull_01", raid = I .. "INV_Misc_Head_Dragon_01", gear = I .. "INV_Chest_Plate06",
    none = I .. "INV_Misc_Book_09",   -- (3.2.0 : Classique, le journal du jeu)
}

local frame, who, status, version
local side, head, hints
local catButtons, goalButtons = {}, {}
local pages = {}
local refreshers = {}
local curCat, curSub = "goals", nil
local remembered = {}            -- catégorie -> le dernier écran montré
local trail = {}                 -- les pages d'où l'on vient, pour B : { { cat, sub, depth } }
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

-- Le nom court d'un objectif (la colonne, le haut de son écran)
local function GoalName(key)
    if key == "level" then return L.WIN_LEVEL_SHORT end
    if key == "free" then return L.WIN_FREE_SHORT end
    return ns.Goals and ns.Goals.Name(key) or ""
end
UI.GoalName = GoalName

-- Ce qu'on lit sous un objectif, dans la colonne : ton choix, où tu en es
local function SideLine(key)
    local G = ns.Goals
    local ok, text = pcall(function()
        if key == "free" then
            local Log = ns.Quests and ns.Quests.Log
            return Log and L.MAIN_LOG_COUNT:format(Log.CountText())
        end
        if key == "craft" then
            local _, p = ns.CraftGoal.Chosen()
            return p and (p.skill and ("%s %d / %d"):format(p.name, p.skill, p.max or 300) or p.name)
        end
        if key == "dungeon" then
            local d = ns.DungeonGoal.Chosen()
            return d and d.name
        end
        if key == "raid" then
            local r = ns.RaidGoal.Chosen()
            return r and r.name
        end
        if key == "none" then return L.GOAL_ST_NONE end
        return G.Status(key)
    end)
    return ok and text or ""
end

---------------------------------------------------------------------------
-- Les écrans d'une catégorie
---------------------------------------------------------------------------
local function Subs(cat)
    local out = {}
    if cat == "goals" then
        -- (3.6.0 : un écran par objectif, dans l'ordre de Goals.ORDER ; ceux d'un
        -- module décoché ne sont pas là)
        local screens = {}
        local OS, GP = ns.ObjectiveScreens, ns.GoalPicker
        for _, o in ipairs(OS and OS.list or {}) do screens[o.key] = o end
        for _, key in ipairs(GP and GP.Keys() or {}) do
            if screens[key] then out[#out + 1] = { key = key, label = GoalName(key), screen = screens[key] } end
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
        -- (Réglages : la page a sa bande à elle, à la place du nom de l'objectif)
        local top = cat == "settings" and HEAD_Y or MAIN_Y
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
    if cat == "settings" and sub == "home" then
        return UI.BuildSettingsHome and function(p) UI.BuildSettingsHome(p, MAIN_W, MAIN_H + MAIN_Y - HEAD_Y, Add) end
    elseif cat == "settings" then
        return UI.BuildSettingsFamily and function(p) UI.BuildSettingsFamily(p, sub, MAIN_W, MAIN_H + MAIN_Y - HEAD_Y, Add) end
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
            status:SetText("|cff40ff40" .. L.WIN_STATUS_GOAL:format(UI.GoalName(ns.Goals.Active())) .. "|r" .. count)
        elseif view then
            status:SetText("|cff40ff40" .. L.STATUS_BAR_READY .. "|r")
        else
            status:SetText(L.STATUS_BAR_WAIT)
        end
    end
    version:SetText(ns.VERSION)
end

local LayoutSide

-- (3.2.0 : le journal a changé, la barre d'état aussi, fenêtre ouverte)
ns.On("QUESTS_CHANGED", function()
    if frame and frame:IsShown() then
        RefreshStatus()
        LayoutSide()
    end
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
local HINTS = { { "DPAD", "HINT_MOVE" }, { "PAD1", "HINT_SELECT" }, { "PADLSHOULDER", "HINT_GOAL", "PADRSHOULDER" },
    { "PADLTRIGGER", "WIN_HINT_CATEGORY", "PADRTRIGGER", only = "settings" }, { "PAD2", "HINT_CLOSE", back = true } }

local function LayoutHints()
    if not hints then return end
    local pad = ns.PadUI()
    hints:SetShown(pad)
    if not pad then return end
    local x = 0
    for _, h in ipairs(hints.items) do
        local on = not h.only or h.only == curCat
        h.g:SetShown(on)
        h.t:SetShown(on)
        if h.g2 then h.g2:SetShown(on) end
        if on then
            h.g:ClearAllPoints()
            h.g:SetPoint("LEFT", hints, "LEFT", x, 0)
            x = x + 18
            if h.g2 then
                h.g2:ClearAllPoints()
                h.g2:SetPoint("LEFT", hints, "LEFT", x + 2, 0)
                x = x + 20
            end
            -- (B : un pas en arrière, ou fermer au dernier)
            if h.back then h.t:SetText(#trail > 0 and L.HINT_BACK or L.HINT_CLOSE) end
            h.t:ClearAllPoints()
            h.t:SetPoint("LEFT", hints, "LEFT", x + 4, 0)
            x = x + 4 + TextW(h.t) + 14
        end
    end
    hints:SetWidth(math.max(1, x))
end

---------------------------------------------------------------------------
-- La colonne : les objectifs, la carte, Réglages
---------------------------------------------------------------------------
local Go

local function Click()
    if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
end

-- L'info-bulle d'un objectif : sa phrase, et ce qui change quand on le suit
local function GoalTip(key)
    local K = key:upper()
    local out = { L["GOAL_" .. K .. "_DESC"] or "", "", UI.Hex("textDim") .. L.HOME_SEEN .. "|r" }
    for _, s in ipairs({ { "HOME_ON_MAP", "MAP" }, { "HOME_ON_TRACKER", "TRACKER" }, { "HOME_ON_PATH", "PATH" } }) do
        out[#out + 1] = "|cffffd100" .. L[s[1]] .. "|r : " .. (L["HOME_" .. K .. "_" .. s[2]] or "")
    end
    return table.concat(out, "\n")
end

local GOAL_TEXT_X = 52
local function GoalButton(i)
    local b = goalButtons[i]
    if b then return b end
    b = UI.NavButton(side, GOAL_H)
    b:SetPoint("TOPLEFT", side, "TOPLEFT", 6, -SIDE_TOP - (i - 1) * (GOAL_H + 4))
    b:SetPoint("RIGHT", side, "RIGHT", -6, 0)
    b.text:Hide()
    local box = b:CreateTexture(nil, "ARTWORK")
    box:SetSize(36, 36)
    box:SetPoint("LEFT", 8, 0)
    UI.Fill(box, "well", 1)
    b.icon:ClearAllPoints()
    b.icon:SetSize(32, 32)
    b.icon:SetPoint("CENTER", box, "CENTER")
    b.icon:SetDrawLayer("OVERLAY")
    b.icon:Show()
    b.name = UI.Text(b, "GameFontNormal")
    b.name:SetJustifyH("LEFT")
    if b.name.SetMaxLines then b.name:SetMaxLines(2) end
    b.dia = Diamond(b, 6)
    b.sub = UI.DimText(b, "")
    b.sub:SetJustifyH("LEFT")
    b.sub:SetWordWrap(false)
    b:SetScript("OnClick", function(self)
        -- (à la manette, A sur la ligne déjà ouverte : entrer dans sa page)
        if curCat == "goals" and curSub == self.key and F.Current() == self then
            F.Move(1, 0)
            return
        end
        Click()
        Go("goals", self.key)
    end)
    UI.Tip(b, function() return GoalName(b.key) end, function() return GoalTip(b.key) end)
    goalButtons[i] = b
    return b
end

-- Le nom et sa ligne, centrés ensemble dans le bouton ; un nom trop long pour
-- la colonne passe en petit, sur deux lignes s'il le faut (l'allemand, le russe)
local function PlaceGoal(b, on, followed)
    local room = SIDE_W - 12 - GOAL_TEXT_X - 4
    b.name:SetFontObject(UI.Font(on and "GameFontHighlight" or "GameFontNormal", b))
    b.name:SetWidth(0)
    b.name:SetText(b.label)
    if (b.name:GetStringWidth() or 0) > room then
        b.name:SetFontObject(UI.Font(on and "GameFontHighlightSmall" or "GameFontNormalSmall", b))
    end
    b.name:SetWidth(room)
    b.sub:SetText(b.line or "")
    if followed then b.sub:SetTextColor(1, 0.82, 0) else b.sub:SetTextColor(UI.RGB("textDim")) end
    local has = (b.line or "") ~= "" or followed
    local nameH = math.ceil(b.name:GetStringHeight() or 12)
    local subH = has and math.ceil(b.sub:GetStringHeight() or 10) or 0
    local top = math.floor((GOAL_H - nameH - (has and subH + 4 or 0)) / 2)
    b.name:ClearAllPoints()
    b.name:SetPoint("TOPLEFT", b, "TOPLEFT", GOAL_TEXT_X, -top)
    b.sub:ClearAllPoints()
    b.sub:SetPoint("TOPLEFT", b, "TOPLEFT", GOAL_TEXT_X + (followed and 12 or 0), -(top + nameH + 4))
    b.sub:SetPoint("RIGHT", b, "RIGHT", -6, 0)
    b.dia:SetShown(followed)
    b.dia:ClearAllPoints()
    b.dia:SetPoint("LEFT", b.sub, "LEFT", -11, 0)
end

LayoutSide = function()
    if not side then return end
    local list = Subs("goals")
    local active = ns.Goals and ns.Goals.Active()
    for i, s in ipairs(list) do
        local b = GoalButton(i)
        b.key, b.label, b.line = s.key, s.label, SideLine(s.key)
        b.icon:SetTexture(GOAL_ICONS[s.key] or GOAL_ICONS.none)
        local on = curCat == "goals" and s.key == curSub
        b:SetSelected(on)
        PlaceGoal(b, on, s.key == active)
        b:Show()
    end
    for i = #list + 1, #goalButtons do goalButtons[i]:Hide() end
    -- (3.0.0 : des modules d'objectif décochés, leurs objectifs ne sont pas là :
    -- une ligne à leur place le dit et mène à Réglages › Modules, qui les remet)
    local names = {}
    for _, m in ipairs(ns.Modules and ns.Modules.Off() or {}) do
        if m.goal then names[#names + 1] = L[m.label] or m.key end
    end
    side.off:SetShown(#names > 0)
    side.off.names = table.concat(names, ", ")
    side.off:ClearAllPoints()
    side.off:SetPoint("TOPLEFT", side, "TOPLEFT", 6, -SIDE_TOP - #list * (GOAL_H + 4))
    side.off:SetPoint("RIGHT", side, "RIGHT", -6, 0)
    local pad = ns.PadUI()
    side.lb:SetShown(pad)
    side.rb:SetShown(pad)
    catButtons.settings:SetSelected(curCat == "settings")
    -- (Aide : « nouveau » après une mise à jour, jusqu'à ce qu'on l'ouvre)
    local seen = ns.db and ns.db.helpSeen
    for _, key in ipairs({ "help", "donate" }) do
        local b = catButtons[key]
        local tag = key == "help" and seen ~= nil and seen ~= ns.VERSION
        b.ring:SetShown(curCat == key)
        b.new:SetShown(tag)
        b:SetWidth(30 + TextW(b:GetFontString()) + 10 + (tag and b.new:GetWidth() + 6 or 0))
    end
    -- (ton chemin : combien d'étapes)
    local n = ns.Path and ns.Path.Count and ns.Path.Count() or 0
    side.path.badge:SetCount(n)
    local key = GetBindingKey and GetBindingKey("TOGGLEWORLDMAP")
    side.map.key:SetShown(key ~= nil)
    if key then side.map.key:SetKey(GetBindingText and GetBindingText(key) or key) end
end

-- Le haut de la page : l'objectif montré et sa phrase ; à la toute première
-- ouverture, « Bienvenue ! » et la visite ; Aide, Découvrir : leur nom
local function LayoutHead()
    if not head then return end
    head:SetShown(curCat ~= "settings")
    if curCat == "settings" then return end
    local goal = curCat == "goals" and curSub
    local first = goal and ns.db and not ns.db.goalsHomeSeen
    head.name:SetText(goal and GoalName(curSub) or L[CAT[curCat].label])
    head.tour:SetShown(first)
    if first then
        head.desc:SetText("|cffffd100" .. L.HOME_WELCOME .. "|r " .. L.HOME_WELCOME_TEXT)
    else
        head.desc:SetText(goal and L["GOAL_" .. curSub:upper() .. "_DESC"] or "")
    end
    head.desc:ClearAllPoints()
    head.desc:SetPoint("LEFT", head.name, "RIGHT", 14, 0)
    if first then head.desc:SetPoint("RIGHT", head.tour, "LEFT", -14, 0) else head.desc:SetPoint("RIGHT", head, "RIGHT", -4, 0) end
end

local function Title()
    if not who then return end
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
    LayoutHead()
    LayoutHints()
    RefreshStatus()
end
UI.RefreshAll = RefreshAll

---------------------------------------------------------------------------
-- Montrer une page
---------------------------------------------------------------------------
-- (à la manette : ce que la page donne à Y, l'élément choisi en premier ;
-- page.pad = { onY, yHint, first, panes }, posé par l'écran)
local padOpts = {}

local function ApplyPad(page)
    local p = page and page.pad or {}
    padOpts.onY = p.onY
    padOpts.yHint = p.yHint
    padOpts.panes = p.panes
    padOpts.first = function()
        local f = p.first and p.first()
        if f and f:IsVisible() then return f end
        for _, b in ipairs(goalButtons) do
            if curCat == "goals" and b:IsShown() and b.key == curSub then return b end
        end
        return catButtons[curCat] or goalButtons[1]
    end
end

-- L'échelle de la fenêtre, qu'elle soit ouverte ou non. Celle de UI.Zoom
-- (la taille du texte, sans dépasser l'écran, jamais moins de 100 % sauf
-- sous 100 %), puis la fenêtre tient quand même dans l'écran. k : une autre
-- taille du texte que la réglée (le suivi des quêtes prend celle de 100 %)
function UI.WindowScale(k)
    k = k or UI.TextScale()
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

-- D'où l'on vient (3.6.0) : B recule d'un pas, toujours le même. Un objectif est
-- au premier rang ; Réglages, Aide et Découvrir au-dessus de lui ; une famille de
-- Réglages au-dessus de son entrée. La fenêtre ouverte droit sur une page
-- (« Régler › » sur la carte) : rien derrière, B la ferme.
local function Depth(cat, sub)
    if cat == "goals" then return 0 end
    return (cat == "settings" and sub ~= "home") and 2 or 1
end

local function Trail(cat, sub)
    local d = Depth(cat, sub)
    if not frame:IsShown() then
        wipe(trail)
        return
    end
    while #trail > 0 and trail[#trail].depth >= d do trail[#trail] = nil end
    local was = Depth(curCat, curSub)
    if was < d then trail[#trail + 1] = { cat = curCat, sub = curSub, depth = was } end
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
    Trail(cat, sub)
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
    -- (3.6.1 : la croix retenue dans le panneau d'un donjon, RT : la fenêtre passe devant)
    if F and F.Forced and F.Forced() then F.SetForced(nil) end
    if not frame:IsShown() then frame:Show() end
    frame:Raise()
    ApplyPad(page)
    RefreshAll()
    if ns.Pad and ns.Pad.Dirty then ns.Pad.Dirty() end
end

-- Aller à un écran : celui d'un objectif s'ouvre lui-même (il choisit ce
-- qu'il montre d'abord)
Go = function(cat, sub, arg)
    -- (sans dire lequel : l'écran de ton objectif)
    if cat == "goals" and not (sub and FindSub(cat, sub)) then
        local key = ns.Goals and ns.Goals.Active()
        local list = Subs("goals")
        sub = key and FindSub("goals", key) and key or (list[1] and list[1].key)
    end
    local s = sub and FindSub(cat, sub)
    if s and s.screen then
        s.screen.Open(arg)
    else
        UI.ShowPage(cat, sub or remembered[cat], arg)
    end
end

-- LB / RB : la ligne d'à côté dans la colonne (les objectifs, puis Réglages, et
-- on revient au premier) ; depuis Aide ou Découvrir, les deux bouts de la colonne
local function CycleSide(dir)
    local list = Subs("goals")
    local n = #list + 1
    local at = curCat == "settings" and n or (dir > 0 and 0 or n + 1)
    for i, s in ipairs(list) do if curCat == "goals" and s.key == curSub then at = i end end
    local to = (at - 1 + dir) % n + 1
    if to == n then Go("settings", "home") else Go("goals", list[to].key) end
end

-- LT / RT dans Réglages : la famille d'à côté (depuis l'entrée : la première,
-- la dernière)
local function CycleFamily(dir)
    local list = Subs("settings")
    local n = #list - 1
    if n < 1 then return end
    local at = dir > 0 and 0 or n + 1
    for i, s in ipairs(list) do if i > 1 and s.key == curSub then at = i - 1 end end
    Go("settings", list[(at - 1 + dir) % n + 2].key)
end

-- B : un pas en arrière ; au dernier, la fenêtre se ferme
local function Back()
    local t = table.remove(trail)
    if t then Go(t.cat, t.sub) else frame:Hide() end
end

---------------------------------------------------------------------------
-- La croix de la manette (3.6.1). Les sept objectifs de la colonne tiennent
-- toute la hauteur : au plus proche, haut et bas y ramenaient depuis la page.
-- Quatre endroits, on ne passe de l'un à l'autre que dans un sens :
--   la colonne   haut / bas la ligne d'à côté ; droite entre dans la page
--   la page      le plus proche ; à gauche, au bord, la ligne choisie de la
--                colonne ; en haut la visite, en bas Aide et Découvrir
---------------------------------------------------------------------------
local function Zone(f)
    while f and f ~= frame do
        if f == side then return "side" end
        if f == head then return "head" end
        if f == catButtons.help or f == catButtons.donate then return "foot" end
        f = f:GetParent()
    end
    return "page"
end

local function SideRow()
    for _, b in ipairs(goalButtons) do
        if curCat == "goals" and b:IsShown() and b.key == curSub then return b end
    end
    return catButtons.settings
end

-- (3.6.2) Les volets d'un écran d'objectif, de gauche à droite : droite et
-- gauche passent au volet d'à côté, sur ce qui y est choisi, sans en sauter un.
-- Le volet de f (son rang), nil dans la barre d'action
local function PaneOf(panes, f)
    while f and f ~= frame do
        for i, p in ipairs(panes) do if f == p.frame then return i end end
        f = f:GetParent()
    end
end

-- Le premier volet qui a quelque chose à choisir, depuis le rang i
local function Enter(panes, list, i, step)
    while panes[i] do
        local at = panes[i].at()
        local first
        for _, b in ipairs(list) do
            if b == at then return b end
            if not first and PaneOf(panes, b) == i then first = b end
        end
        if first then return first end
        i = i + step
    end
end

-- Dans un volet : à droite et à gauche, seulement ce qui est sur la même ligne
local function Beside(cur, list, dx)
    local s = cur:GetEffectiveScale()
    local l, r, t, b = cur:GetLeft() * s, cur:GetRight() * s, cur:GetTop() * s, cur:GetBottom() * s
    local best, gap
    for _, f in ipairs(list) do
        if f ~= cur and f:GetLeft() then
            local fs = f:GetEffectiveScale()
            local d = dx > 0 and f:GetLeft() * fs - r or l - f:GetRight() * fs
            if d > -2 and f:GetBottom() * fs < t and f:GetTop() * fs > b and (not gap or d < gap) then
                best, gap = f, d
            end
        end
    end
    return best
end

local function PickPane(panes, cur, list, dx, dy, x, y)
    local at = PaneOf(panes, cur)
    local mine, rest = {}, {}
    for _, b in ipairs(list) do
        local p = PaneOf(panes, b)
        if p == at then mine[#mine + 1] = b end
        if not p then rest[#rest + 1] = b end
    end
    if dx ~= 0 then
        local to = Beside(cur, mine, dx)
        if to or not at then return to end
        return Enter(panes, list, at + dx, dx)
    end
    local to = F.Nearest(x, y, mine, dx, dy, cur)
    if to then return to end
    if at then return F.Nearest(x, y, rest, dx, dy, cur) end
    -- (de la barre d'action, on remonte sur ce qui est choisi dans le volet au-dessus)
    to = F.Nearest(x, y, list, dx, dy, cur)
    return to and Enter(panes, list, PaneOf(panes, to), 1)
end

local function Pick(cur, list, dx, dy)
    local zones = { side = {}, page = {}, head = {}, foot = {} }
    for _, b in ipairs(list) do
        local z = zones[Zone(b)]
        z[#z + 1] = b
    end
    local x, y = cur:GetCenter()
    local es = cur:GetEffectiveScale()
    x, y = x * es, y * es
    local function To(zone) return F.Nearest(x, y, zones[zone], dx, dy, cur) end
    local here = Zone(cur)
    local panes = curCat == "goals" and padOpts.panes and padOpts.panes() or nil
    if here == "side" then
        if dx <= 0 then return dy ~= 0 and To("side") or nil end
        local f = panes and Enter(panes, zones.page, 1, 1) or padOpts.first()
        if f and Zone(f) == "page" then return f end
        return To("page") or To("foot") or To("head")
    end
    local to
    if panes and here == "page" then
        to = PickPane(panes, cur, zones.page, dx, dy, x, y)
    else
        to = To(here)
    end
    if to then return to end
    if dx < 0 then return SideRow() end
    if here ~= "page" then
        to = dy ~= 0 and To("page") or nil
        local p = to and panes and PaneOf(panes, to)
        return p and Enter(panes, zones.page, p, 1) or to
    end
    if dy ~= 0 then return To(dy > 0 and "head" or "foot") end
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
-- Aide, Découvrir : en petit, dans la barre d'état
local function SmallButton(parent, c)
    local b = UI.Button(parent, L[c.label], 80, 26, "grey")
    b.ico = b:CreateTexture(nil, "ARTWORK")
    b.ico:SetSize(16, 16)
    b.ico:SetPoint("LEFT", 8, 0)
    b.ico:SetTexture(c.icon)
    b.ico:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local fs = b:GetFontString()
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", 30, 0)
    b.ring = UI.Border(b, 1, 0.82, 0, 1, 0, "OVERLAY")
    b.new = UI.Tag(b, L.WIN_NEW)
    b.new:SetPoint("RIGHT", -6, 0)
    b.new:Hide()
    b:SetScript("OnClick", function()
        Click()
        Go(c.key)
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
    UI.Tip(b, text, L.WIN_ON_MAP_NOTE)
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

    -- (le titre : My Map Is Rich et sa version ; à droite, ton personnage)
    local title, close = UI.WindowChrome(f, TITLE_H, L.TITLE, 84)
    f.close = close
    close.noGamepad = true       -- (B ferme)
    version = UI.Text(f, "GameFontDisableSmall")
    version:SetPoint("LEFT", title, "RIGHT", 10, 0)
    UI.Portrait(f, "Interface\\AddOns\\MyMapIsRich\\Media\\Icon")
    who = CreateFrame("Frame", nil, f)
    who:SetSize(1, 20)
    who:SetPoint("RIGHT", close, "LEFT", -12, 0)
    who.rest = UI.DimText(who, "")
    who.rest:SetPoint("RIGHT", who, "RIGHT", 0, 0)
    who.name = UI.Text(who, "GameFontNormal")
    who.name:SetPoint("RIGHT", who.rest, "LEFT", -6, 0)

    -- (la colonne, de haut en bas : les objectifs, posés par LayoutSide)
    side = UI.Inset(f)
    side:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE_X, -TITLE_H)
    side:SetSize(SIDE_W, STATUS_Y - 6 - TITLE_H)
    side.rb = UI.CreateGlyph(side, 18)
    side.rb:SetPoint("TOPRIGHT", side, "TOPRIGHT", -8, -5)
    side.rb:SetKey("PADRSHOULDER")
    side.lb = UI.CreateGlyph(side, 18)
    side.lb:SetPoint("RIGHT", side.rb, "LEFT", -4, 0)
    side.lb:SetKey("PADLSHOULDER")
    side.off = UI.NavButton(side, 30)
    side.off:SetLevel(3)
    side.off.text:SetText(L.GOAL_MODULES_BUTTON)
    side.off:SetScript("OnClick", function() Go("settings", ns.SettingsNav.Resolve("modules")) end)
    UI.Tip(side.off, L.GOAL_MODULES_BUTTON, function() return L.GOAL_MODULES_OFF:format(side.off.names or "") end)
    side.off:Hide()
    -- (tout en bas, Réglages, séparé des autres par un filet)
    local set = UI.NavButton(side, 34)
    set:SetLevel(2)
    set:SetIconTexture(I .. "Trade_Engineering")
    set.icon:SetSize(20, 20)
    set.text:SetText(L.TAB_SETTINGS)
    set:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 6, 6)
    set:SetPoint("RIGHT", side, "RIGHT", -6, 0)
    set:SetScript("OnClick", function()
        Click()
        Go("settings", "home")
    end)
    catButtons.settings = set
    local rule = UI.Rule(side)
    rule:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 10, 47)
    rule:SetPoint("BOTTOMRIGHT", side, "BOTTOMRIGHT", -10, 47)
    -- (au-dessus, Sur la carte : la carte s'ouvre là où il faut, la fenêtre se ferme)
    side.map = MapLink(side, I .. "INV_Misc_Map_01", L.WIN_OPEN_MAP, function() OnMap() end)
    side.find = MapLink(side, I .. "INV_Misc_Spyglass_02", L.WIN_GOTO, function()
        OnMap(function() if ns.Places then ns.Places.Show("search") end end)
    end)
    side.path = MapLink(side, I .. "Ability_Rogue_Sprint", L.WIN_PATH, function()
        OnMap(function() if ns.QuestPanel and ns.QuestPanel.ShowPath then ns.QuestPanel.ShowPath(false) end end)
    end)
    local y = 54
    for _, b in ipairs({ side.path, side.find, side.map }) do
        b:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 6, y)
        b:SetPoint("RIGHT", side, "RIGHT", -6, 0)
        y = y + 33
    end
    local label = UI.Label(side, L.WIN_ON_MAP)
    label:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 10, y + 3)

    -- (le nom de l'objectif montré et sa phrase, au-dessus du contenu)
    head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT", f, "TOPLEFT", MAIN_X, -HEAD_Y)
    head:SetSize(MAIN_W, HEAD_H)
    head.name = UI.Text(head, "GameFontNormalLarge")
    head.name:SetPoint("LEFT", 4, 0)
    head.desc = UI.DimText(head, "")
    head.desc:SetJustifyH("LEFT")
    head.desc:SetWordWrap(false)
    head.tour = UI.Button(head, L.HOME_TOUR, 100, 26, "grey")
    head.tour:SetWidth(TextW(head.tour:GetFontString()) + 28)
    head.tour:SetPoint("RIGHT", 0, 0)
    head.tour:SetScript("OnClick", function()
        if ns.db then ns.db.goalsHomeSeen = true end
        f:Hide()
        if ns.Tour then ns.Tour.Open("TOUR", 1) end
    end)

    -- (la barre d'état)
    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.18)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -STATUS_Y)
    line:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -STATUS_Y)
    status = UI.Text(f, "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", 16, 10)
    status:SetJustifyH("LEFT")
    catButtons.donate = SmallButton(f, CAT.donate)
    catButtons.donate:SetPoint("BOTTOMRIGHT", -10, 5)
    catButtons.help = SmallButton(f, CAT.help)
    catButtons.help:SetPoint("RIGHT", catButtons.donate, "LEFT", -6, 0)
    hints = CreateFrame("Frame", nil, f)
    hints:SetSize(1, 18)
    hints:SetPoint("RIGHT", catButtons.help, "LEFT", -10, 0)
    hints.items = {}
    for _, h in ipairs(HINTS) do
        local it = {}
        it.g = UI.CreateGlyph(hints, 18)
        it.g:SetKey(h[1])
        if h[3] then
            it.g2 = UI.CreateGlyph(hints, 18)
            it.g2:SetKey(h[3])
        end
        it.t = UI.Text(hints, "GameFontHighlightSmall", h[2] and L[h[2]] or "")
        it.only, it.back = h.only, h.back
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
    -- la colonne mesurée encore une image plus tard, la police dessinée)
    f:HookScript("OnShow", function()
        Fit()
        RefreshAll()
        C_Timer.After(0, LayoutSide)
        -- (à la manette aussi carte fermée, 3.6.1)
        if ns.Pad and ns.Pad.Wake then ns.Pad.Wake() end
    end)
    f:HookScript("OnHide", function()
        -- (la première ouverture vue : plus de « Bienvenue »)
        if ns.db then ns.db.goalsHomeSeen = true end
        if ns.Pad and ns.Pad.Dirty then ns.Pad.Dirty() end
    end)
    -- (la manette la mène comme les autres fenêtres, carte ouverte ou fermée :
    -- la croix, A, B un pas en arrière, LB / RB la ligne d'à côté ; Pad/Focus.lua)
    padOpts.pick = Pick
    padOpts.keep = true
    padOpts.onBack = Back
    padOpts.onTab = CycleSide
    padOpts.tabHint = "HINT_GOAL"
    if F and F.RegisterWindow then F.RegisterWindow(f, padOpts) end
    if ns.Map and ns.Map.Cursor and ns.Map.Cursor.AddRoot then ns.Map.Cursor.AddRoot(f) end
    -- (installé à l'instant : l'Aide n'est pas « nouvelle »)
    if ns.db and ns.db.helpSeen == nil and ns.freshInstall then ns.db.helpSeen = ns.VERSION end
    if ns.db and ns.db.helpSeen == nil then ns.db.helpSeen = false end
end

---------------------------------------------------------------------------
-- Les portes
---------------------------------------------------------------------------
-- La fenêtre sur une catégorie et un écran (sinon : l'écran de l'objectif suivi,
-- la dernière famille de Réglages) ; arg : ce que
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
    if cat ~= "goals" then sub = sub or remembered[cat] or (cat == "settings" and ns.db.options.rubric) or nil end
    -- (Réglages : un nom d'avant, un sujet, une famille mènent à leur page ;
    -- la page se rend famille, le sujet se rend arg)
    if cat == "settings" and ns.SettingsNav then sub, arg = ns.SettingsNav.Resolve(sub, arg) end
    Go(cat, sub, arg)
end

-- Les objectifs, sur l'écran de celui que tu suis
function UI.OpenGoals() if ns.db then Go("goals") end end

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
-- colonne se mesure de nouveau, une image plus tard)
ns.On("TEXT_SIZE", function()
    if not Live() then return end
    Fit()
    C_Timer.After(0, LayoutSide)
end)
for _, e in ipairs({ "TRACKER", "GOAL", "GOAL_STEPS", "PATH", "MODULES", "DUNGEON_GOAL", "CRAFTS", "RAID", "GEAR" }) do
    ns.On(e, function() if Live() then RefreshAll() end end)
end

-- (3.6.1) Ouverte sans la carte (la minimap, le suivi, /mmir, la touche
-- Objectif) : elle prend la manette quand même, hors combat, jusqu'à sa fermeture
ns.Pad.SetStandalone(function()
    return Live() and not (ns.Tour and ns.Tour.HasPad and ns.Tour.HasPad())
        and not (ns.Tutorial and ns.Tutorial.HasPad and ns.Tutorial.HasPad())
end)

-- À la manette, dans Réglages : LT / RT la famille d'à côté (comme les parties
-- d'un écran d'objectif) ; le reste comme les autres fenêtres
ns.Pad.DefineContext("settingspage", 57, function()
    return Live() and curCat == "settings" and (not F or F.Top() == frame)
end, "window")
ns.Pad.SetAction("settingspage", "PADLTRIGGER", function() CycleFamily(-1) end)
ns.Pad.SetAction("settingspage", "PADRTRIGGER", function() CycleFamily(1) end, "WIN_HINT_CATEGORY")
if F then F.WINDOW_CONTEXTS.settingspage = true end
