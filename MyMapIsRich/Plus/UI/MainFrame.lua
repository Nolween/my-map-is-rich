-- Exception à la règle de CLAUDE.md (décision du joueur, 5 décembre 2026) :
-- cette fenêtre est dans UISpecialFrames, pour qu'Échap la ferme ; elle est à
-- part, jamais par-dessus la carte.
-- La fenêtre de l'addon (/mmir, le bouton de la minimap), comme celle de My
-- Gamepad Is Rich, d'après la charte (CHARTE.md) : portrait rond, onglets
-- dans la barre de titre, barre d'état en bas ; chaque écran a sa phrase
-- d'accueil à côté du portrait, puis ses panneaux. Depuis la 2.4.0, quatre
-- onglets (maquette « Réglages simples » ; LB / RB passent de l'un à l'autre) :
--   L'essentiel  huit grands choix, chacun avec « Plus › » (UI/SettingsPages.lua)
--   Réglages     le reste, en rubriques : Carte, Minimap, Trajets, Suivi des
--                quêtes, Groupe, Objectifs, Manette, Interface
--                (UI/SettingsPages.lua, UI/MapPage.lua)
--   Aide         les boutons, carte par carte, et les commandes (UI/HelpTab.lua)
--   Découvrir    UI/DonateTab.lua (mes projets ; don PayPal)
-- UI.Show(onglet, rubrique). Les noms d'onglets d'avant (map, display,
-- travel, goals, pad, quests, guide) mènent à leur rubrique.
-- Et la page dans Options > AddOns, qui l'ouvre (UI/Options.lua).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI

local WIDTH, HEIGHT = 980, 640
local TITLE_H = 40              -- (la barre de titre, liseré compris)
local TITLE_MID = -21           -- (le milieu de la barre de titre)
local STATUS_H = 24             -- (la barre d'état, en bas)
local TAB_H, TAB_GAP = 26, 4
local TAB_ORDER = { "essential", "settings", "help", "donate" }
-- (les onglets d'avant la 2.4.0 : la rubrique de Réglages où sont passés leurs réglages)
local ALIAS = { map = "map", display = "map", travel = "travel", quests = "tracker", goals = "goals",
    guide = "goals", pad = "pad" }
local ICONS = {
    essential = "Interface\\Icons\\INV_Misc_Gem_Variety_02",
    settings = "Interface\\Icons\\Trade_Engineering",
    help = "Interface\\Icons\\INV_Misc_Book_08",
    -- (un coffre au trésor : UI/DonateTab.lua, chargé avant)
    donate = UI.DONATE_ICON,
}

local frame, titleText, status, statusRight
local pages, tabs = {}, {}
local currentTab = "essential"
local refreshers = {}

---------------------------------------------------------------------------
-- Les onglets (ceux de My Gamepad Is Rich)
---------------------------------------------------------------------------
local function SetTabSelected(tab, on)
    tab.glow:SetShown(on)
    tab.selected = on
    local small = tab.small and "Small" or ""
    if on then
        UI.Fill(tab.bg, "tabOnBottom")
        tab.edge:SetColor(1, 0.82, 0, 1)
        tab.text:SetFontObject(UI.Font("GameFontHighlight" .. small, tab.text))
    else
        UI.Fade(tab.bg, "VERTICAL", "tabBottom", 1, "tabTop", 1)
        tab.edge:SetColor("panelEdge", 1)
        tab.text:SetFontObject(UI.Font("GameFontNormal" .. small, tab.text))
    end
end

local SelectTab

local function CategoryTab(parent, key, label)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(TAB_H)
    b:SetFrameLevel(parent:GetFrameLevel() + 2)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetPoint("TOPLEFT", 1, -1)
    b.bg:SetPoint("BOTTOMRIGHT", -1, 1)
    b.glow = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    b.glow:SetPoint("TOPLEFT", 1, -1)
    b.glow:SetPoint("BOTTOMRIGHT", -1, 1)
    UI.Gradient(b.glow, "HORIZONTAL", 1, 0.82, 0, 0.22, 1, 0.82, 0, 0.05)
    b.edge = UI.Border(b, "panelEdge", 1, 0, "BORDER")
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 1, -1)
    hl:SetPoint("BOTTOMRIGHT", -1, 1)
    hl:SetColorTexture(1, 0.82, 0, 0.07)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(16, 16)
    b.icon:SetTexture(ICONS[key])
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.text = UI.Text(b, "GameFontNormal", label)
    SetTabSelected(b, false)
    b:SetScript("OnClick", function()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
        SelectTab(key)
    end)
    return b
end

-- La largeur d'un texte, arrondie au-dessus, plus 2 px : à une autre
-- échelle (la taille du texte, 2.3.6), la police est dessinée à une autre
-- taille de pixels et peut s'élargir un peu
local function TextW(fs)
    return math.ceil(fs:GetStringWidth() or 0) + 2
end

local function LayoutTabs()
    if not (frame and titleText) then return end
    local x0 = 84 + TextW(titleText) + 29
    -- (les onglets : serrés, puis en petit, s'ils ne tiennent pas jusqu'à la croix)
    local room = WIDTH - 40 - x0
    local pad = 12
    local function Total()
        local t = 0
        for _, key in ipairs(TAB_ORDER) do t = t + TextW(tabs[key].text) + 16 + 6 + 2 * pad + TAB_GAP end
        return t
    end
    for _, key in ipairs(TAB_ORDER) do tabs[key].small = nil end
    if Total() > room then pad = 6 end
    if Total() > room then
        for _, key in ipairs(TAB_ORDER) do
            local tab = tabs[key]
            tab.small = true
            tab.text:SetFontObject(UI.Font(tab.selected and "GameFontHighlightSmall" or "GameFontNormalSmall", tab.text))
        end
    end
    local x = x0
    for _, key in ipairs(TAB_ORDER) do
        local tab = tabs[key]
        local w = TextW(tab.text) + 16 + 6
        tab:SetWidth(w + 2 * pad)
        tab.icon:ClearAllPoints()
        tab.icon:SetPoint("LEFT", pad, 0)
        tab.text:ClearAllPoints()
        tab.text:SetPoint("LEFT", tab.icon, "RIGHT", 6, 0)
        tab:ClearAllPoints()
        tab:SetPoint("LEFT", frame, "TOPLEFT", x, TITLE_MID)
        x = x + w + 2 * pad + TAB_GAP
    end
end

local function RefreshStatus()
    if not status then return end
    local ok = ns.Ready()
    local view = ok and ns.ViewReady()
    if not ok then
        status:SetText("|cffff7060" .. L.STATUS_BAR_NO_OPENMAP .. "|r")
    elseif not ns.PadUI() then
        status:SetText(L.STATUS_BAR_NO_PADUI)
    elseif view then
        status:SetText("|cff40ff40" .. L.STATUS_BAR_READY .. "|r")
    else
        status:SetText(L.STATUS_BAR_WAIT)
    end
    statusRight:SetText(L.TITLE .. " " .. ns.VERSION)
end

local function RefreshAll()
    for _, fn in ipairs(refreshers) do pcall(fn) end
    RefreshStatus()
end
UI.RefreshAll = RefreshAll

SelectTab = function(name)
    if ALIAS[name] then name = "settings" end
    if not pages[name] then name = "essential" end
    currentTab = name
    if ns.db then ns.db.options.tab = name end
    for key, page in pairs(pages) do page:SetShown(key == name) end
    for key, tab in pairs(tabs) do SetTabSelected(tab, key == name) end
    RefreshAll()
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local function Build()
    local f = CreateFrame("Frame", "MyMapIsRichPlusFrame", UIParent)
    frame = f
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER")
    -- (au-dessus de la carte plein écran, qui est en HIGH : Réglages › Carte
    -- s'ouvre aussi depuis la carte)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    -- (Échap la ferme, comme les autres addons ; c'est une fenêtre à part,
    -- pas une fenêtre par-dessus la carte)
    tinsert(UISpecialFrames, "MyMapIsRichPlusFrame")

    titleText = UI.WindowChrome(f, TITLE_H, L.TITLE, 84)
    local sep = f:CreateTexture(nil, "BORDER")
    sep:SetSize(1, 18)
    sep:SetPoint("LEFT", titleText, "RIGHT", 14, 0)
    UI.Fill(sep, "panelEdge")
    UI.Portrait(f, "Interface\\AddOns\\MyMapIsRich\\Media\\Icon")

    local c = CreateFrame("Frame", nil, f)
    c:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -TITLE_H)
    c:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 4)

    local labels = { essential = L.TAB_ESSENTIAL, settings = L.TAB_SETTINGS, help = L.TAB_HELP, donate = L.TAB_DONATE }
    for _, key in ipairs(TAB_ORDER) do tabs[key] = CategoryTab(f, key, labels[key]) end
    LayoutTabs()
    for _, key in ipairs(TAB_ORDER) do
        local page = CreateFrame("Frame", nil, c)
        page:SetPoint("TOPLEFT", c, "TOPLEFT", 4, -4)
        page:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -4, STATUS_H + 2)
        page:Hide()
        pages[key] = page
    end

    -- (barre d'état)
    local line = c:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.18)
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", 8, STATUS_H)
    line:SetPoint("BOTTOMRIGHT", -8, STATUS_H)
    status = UI.Text(c, "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", 12, 7)
    status:SetJustifyH("LEFT")
    statusRight = UI.Text(c, "GameFontNormalSmall")
    statusRight:SetPoint("BOTTOMRIGHT", -12, 7)

    -- (la largeur des pages : la fenêtre moins ses bords ; leur hauteur, connue
    -- une fois la fenêtre placée)
    local pageW = WIDTH - 16
    local function Add(fn) refreshers[#refreshers + 1] = fn end
    for _, key in ipairs(TAB_ORDER) do pages[key]:SetHeight(HEIGHT - TITLE_H - 8 - (STATUS_H + 2)) end
    UI.BuildEssentialPage(pages.essential, pageW, Add)
    UI.BuildSettingsPage(pages.settings, pageW, Add)
    -- (l'aide, un guide en étapes : UI/HelpTab.lua ; la page fait la hauteur
    -- de la fenêtre, moins la barre de titre, la barre d'état et les marges)
    UI.BuildHelpPage(pages.help, HEIGHT - TITLE_H - 4 - 4 - (STATUS_H + 2))
    UI.BuildDonatePage(pages.donate)
    -- (les cases et les champs du jeu aux couleurs de la charte)
    UI.SkinControls(c)

    -- (HookScript : UI.WindowChrome y a mis l'échelle de la taille du texte ;
    -- les onglets mesurés encore une image plus tard, la police dessinée)
    f:HookScript("OnShow", function()
        LayoutTabs()
        RefreshAll()
        C_Timer.After(0, LayoutTabs)
    end)
    f:Hide()
    -- (carte ouverte, la manette la mène comme les autres fenêtres : la croix,
    -- A, B la ferme, LB / RB changent d'onglet ; Pad/Focus.lua)
    if ns.Focus and ns.Focus.RegisterWindow then
        ns.Focus.RegisterWindow(f, {
            onBack = function() f:Hide() end,
            onTab = function(dir)
                local at = 1
                for i, key in ipairs(TAB_ORDER) do if key == currentTab then at = i end end
                SelectTab(TAB_ORDER[(at - 1 + dir) % #TAB_ORDER + 1])
            end,
        })
    end
end

-- La fenêtre, sur un onglet (le dernier, sinon) ; rubric : la rubrique de
-- Réglages à montrer. Un nom d'onglet d'avant la 2.4.0 mène à sa rubrique.
function UI.Show(tab, rubric)
    if not ns.db then return end
    if tab and ALIAS[tab] then
        rubric = rubric or ALIAS[tab]
        tab = "settings"
    end
    if not frame then
        local saved = ns.db.options.tab
        currentTab = (ALIAS[saved] and "settings") or saved or "essential"
        Build()
    end
    frame:Show()
    SelectTab(tab or currentTab)
    if rubric and UI.SelectRubric then UI.SelectRubric(rubric) end
end

function UI.Hide()
    if frame then frame:Hide() end
end

-- La fenêtre est-elle ouverte (sur cet onglet) ?
function UI.Shown(tab)
    if not (frame and frame:IsShown()) then return false end
    return tab == nil or tab == currentTab
end

function UI.Toggle(tab)
    if frame and frame:IsShown() and not tab then
        frame:Hide()
    else
        UI.Show(tab)
    end
end

ns.On("OPTIONS", function() if frame and frame:IsShown() then RefreshAll() end end)
-- (la taille du texte a changé : la fenêtre a pris sa nouvelle échelle, les
-- onglets se mesurent de nouveau, une image plus tard)
ns.On("TEXT_SIZE", function()
    if frame and frame:IsShown() then C_Timer.After(0, LayoutTabs) end
end)
-- (une quête masquée ou remise, le tri changé depuis le suivi : UI/Tracker.lua)
ns.On("TRACKER", function() if frame and frame:IsShown() then RefreshAll() end end)
