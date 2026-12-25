-- La barre d'aide : en bas de la carte, les boutons de la manette qui
-- servent maintenant, chacun avec son icône et ce qu'il fait (ceux de
-- l'addon en blanc, ceux du jeu et d'OpenMap en gris). Elle suit le contexte
-- (la carte seule, une fenêtre, le clavier, un donjon, la plume).
-- Sur la carte plein écran, en bas de l'écran ; à la souris, elle dit les
-- clics et les touches (la carte, le panneau des calques).
-- Elle ne prend pas la souris, et n'est posée qu'au-dessus de la carte (son
-- cadre est à nous ; il est seulement accroché à la vue de la carte).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local P = ns.Pad

local H = {}
ns.HintBar = H

local GLYPH = 20
local GAP = 14

local bar, items = nil, {}

local function Build()
    if bar then return end
    bar = CreateFrame("Frame", "MyMapIsRichPlusHints", UIParent)
    -- (2.3.6 : la fenêtre grossit d'un bloc avec la taille du texte)
    UI.Zoom(bar)
    bar:SetFrameStrata("FULLSCREEN_DIALOG")
    bar:SetFrameLevel(7000)
    bar:SetHeight(30)
    bar:EnableMouse(false)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    UI.Fade(bg, "VERTICAL", "windowBottom", 0.92, "windowTop", 0.92)
    UI.Border(bar, "windowEdge", 1)
    local line = bar:CreateTexture(nil, "BORDER")
    line:SetPoint("TOPLEFT", 1, -1)
    line:SetPoint("TOPRIGHT", -1, -1)
    line:SetHeight(1)
    line:SetColorTexture(1, 0.82, 0, 0.35)
    bar:Hide()
end

local function Item(i)
    local it = items[i]
    if it then return it end
    it = CreateFrame("Frame", nil, bar)
    it:SetHeight(GLYPH)
    it.glyph = UI.CreateGlyph(it, GLYPH)
    it.glyph:SetPoint("LEFT", 0, 0)
    it.text = UI.Text(it, "GameFontHighlightSmall")
    it.text:SetPoint("LEFT", it.glyph, "RIGHT", 4, 0)
    items[i] = it
    return it
end

-- (le pied de la carte de l'interface manette, sa propre barre d'aide, est
-- en bas de la vue quand la carte a le focus : la nôtre se met au-dessus)
local FOOTER_H = 56

local function Place()
    local map = _G.WorldMapFrame
    local sc = map and map.ScrollContainer
    local footer = map and map.worldMapFooter
    local above = type(footer) == "table" and footer.isShown and FOOTER_H or 0
    bar:ClearAllPoints()
    -- (la carte plein écran : en bas de l'écran, le pied de la carte du jeu caché
    -- dessous ; réduite, en bas de sa fenêtre)
    local view = ns.MapSmall() and ns.Map.View.Frame()
    if not ns.MapShown() then
        -- (3.6.1 : la fenêtre de l'addon menée à la manette carte fermée)
        bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 6)
    elseif view and ns.MapWindow and ns.MapWindow.Shown() then
        -- (2.6.0 : le pied de la fenêtre de la carte réduite, sous la carte ;
        -- UI/MapWindow.lua l'entoure)
        bar:SetPoint("TOP", view, "BOTTOM", 0, -(UI.PAGE_GAP or 6))
    elseif view then
        bar:SetPoint("BOTTOM", view, "BOTTOM", 0, 6)
    elseif ns.FullMap() then
        bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 6)
    elseif sc then
        bar:SetPoint("BOTTOM", sc, "BOTTOM", 0, 6 + above)
    else
        bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 40)
    end
end

-- (la croix : une icône pour les quatre directions)
local SHOWN_AS = { PADDRIGHT = "DPAD" }

---------------------------------------------------------------------------
-- À la souris, sur la carte plein écran : les clics et les touches (la
-- maquette « La barre d'aide »). Une suite de touches (Maj + clic) puis ce
-- qu'elle fait ; celles du jeu en gris.
---------------------------------------------------------------------------
local MOUSE_ATLAS = {
    clickL = { "newplayertutorial-icon-mouse-leftbutton", "NPE_LeftClick" },
    clickR = { "newplayertutorial-icon-mouse-rightbutton", "NPE_RightClick" },
    wheel = { "newplayertutorial-icon-mouse-middlebutton", "NPE_MiddleClick" },
}
local MOUSE_SHORT = { clickL = "L", clickR = "R", wheel = "M" }
local KEYS = {
    SHIFT = { "SHIFT_KEY_TEXT", "Shift" }, CTRL = { "CTRL_KEY_TEXT", "Ctrl" },
    ALT = { "ALT_KEY_TEXT", "Alt" }, ESC = { "KEY_ESCAPE", "Esc" },
}
local MOUSE_HINTS = {
    map = {
        { { "clickL" }, "HINT_M_PICK" },
        { { "SHIFT", "+", "clickL" }, "HINT_TRAVEL" },
        { { "CTRL", "+", "clickL" }, "HINT_M_PATH" },
        { { "ALT", "+", "clickL" }, "HINT_ACTIONS" },
        { { "CTRL", "+", "F" }, "HINT_GOTO" },
        { { "clickR" }, "HINT_ZOOM_OUT", true },
        { { "wheel" }, "HINT_ZOOM", true },
        { { "ESC" }, "HINT_CLOSE", true },
    },
    rail = {
        { { "clickL" }, "HINT_TOGGLE" },
        { { "clickR" }, "HINT_LAYER_DETAILS" },
        { { "ESC" }, "HINT_CLOSE_MAP", true },
    },
    -- (la liste des quêtes, la souris dessus : UI/QuestPanel.lua)
    quests = {
        { { "clickL" }, "HINT_QUESTS_OPEN" },
        { { "SHIFT", "+", "clickL" }, "HINT_ROUTE_NOW" },
        { { "clickR" }, "HINT_QUESTS_MENU" },
        { { "ESC" }, "HINT_CLOSE_MAP", true },
    },
    -- (la fiche d'une quête)
    questpage = {
        { { "wheel" }, "HINT_SCROLL" },
        { { "ESC" }, "HINT_CLOSE_MAP", true },
    },
    -- (le Guide à la place de la liste : MyMapIsRich_Guide)
    guide = {
        { { "clickR" }, "GUIDE_HINT_SHOW" },
        { { "wheel" }, "HINT_SCROLL" },
        { { "ESC" }, "HINT_CLOSE_MAP", true },
    },
}

local function KeyText(key)
    local k = KEYS[key]
    if not k then return key end
    local name = _G[k[1]]
    return type(name) == "string" and name ~= "" and name or k[2]
end

-- Une touche : un petit carré sombre bordé, son nom en blanc (UI.KeyCap)
local function Chip(parent, text)
    return UI.KeyCap(parent, text)
end

-- Un élément de la suite : un clic (l'atlas de la souris du jeu), « + », ou une touche
local function Piece(parent, what)
    if what == "+" then
        local fs = UI.DimText(parent, "+", "GameFontHighlightSmall")
        return fs, math.ceil(fs:GetStringWidth())
    end
    local atlases = MOUSE_ATLAS[what]
    if atlases then
        for _, name in ipairs(atlases) do
            if UI.HasAtlas(name) then
                local t = parent:CreateTexture(nil, "ARTWORK")
                t:SetAtlas(name)
                t:SetSize(16, 20)
                return t, 16
            end
        end
        local chip = Chip(parent, MOUSE_SHORT[what])
        return chip, chip:GetWidth()
    end
    local chip = Chip(parent, KeyText(what))
    return chip, chip:GetWidth()
end
-- (le tutoriel montre le clic, Ctrl et Maj de la même façon)
H.Piece = Piece

local mouseSets = {}

local function MouseSet(ctx)
    local set = mouseSets[ctx]
    if set then return set end
    set = CreateFrame("Frame", nil, bar)
    set:SetAllPoints(bar)
    -- (une indication : ses morceaux, et sa droite depuis le bord de la barre ;
    -- H.Refresh cache celles qui ne tiennent pas)
    set.hints = {}
    local x = 10
    for _, hint in ipairs(MOUSE_HINTS[ctx]) do
        local parts = {}
        for _, what in ipairs(hint[1]) do
            local piece, w = Piece(set, what)
            piece:SetPoint("LEFT", set, "LEFT", x, 0)
            parts[#parts + 1] = piece
            x = x + w + 3
        end
        local text = UI.Text(set, "GameFontHighlightSmall", L[hint[2]] or hint[2])
        text:SetPoint("LEFT", set, "LEFT", x + 2, 0)
        if hint[3] then UI.OnTheme(text, function() text:SetTextColor(UI.RGB("textDim")) end) end
        parts[#parts + 1] = text
        x = x + 2 + math.ceil(text:GetStringWidth())
        set.hints[#set.hints + 1] = { parts = parts, right = x }
        x = x + GAP
    end
    set:Hide()
    mouseSets[ctx] = set
    return set
end

-- Le dernier appareil dont le joueur s'est servi (1.8.0) : le jeu prévient
-- quand la manette devient l'entrée active, ou cesse de l'être
-- (GAME_PAD_ACTIVE_CHANGED). nil tant qu'il n'a rien dit (ou sur un client
-- qui ne le dit pas) : c'est l'interface manette du jeu qui décide.
local padActive = nil

local function UsingMouse()
    if padActive == nil then return not ns.PadUI() end
    return not padActive
end

-- La souris a la carte plein écran (l'interface manette éteinte, ou la
-- souris prise en dernier : les contextes des fenêtres peuvent se poser
-- quand même, leurs boutons ne servent pas)
local function MouseMode()
    return ns.MapShown() and ns.FullMap() and UsingMouse()
end

-- La largeur que la barre peut prendre : celle de la carte réduite, ou de
-- l'écran (moins une marge), à l'échelle de la barre
local function MaxWidth()
    local view = ns.MapSmall() and ns.Map.View.Frame()
    local f = view or UIParent
    local w = (f:GetWidth() or 0) * f:GetEffectiveScale() / bar:GetEffectiveScale()
    return math.max(200, w - 24)
end

function H.Refresh()
    if not ns.db then return end
    local mouse = MouseMode()
    if not (ns.db.options.hints and (P.current or mouse)) then
        if bar then bar:Hide() end
        return
    end
    Build()
    for _, set in pairs(mouseSets) do set:Hide() end
    -- (la barre ne sort pas de la carte : les indications qui ne tiennent
    -- plus tombent, les dernières d'abord, celles du jeu en gris)
    local maxW = MaxWidth()
    if mouse then
        for i = 1, #items do items[i]:Hide() end
        local ctx = "map"
        if ns.Layers and ns.Layers.PanelShown() then ctx = "rail"
        elseif ns.QuestPanel and ns.QuestPanel.Shown() and ns.QuestPanel.MouseOver() then
            -- (la liste des quêtes est toujours là : son aide quand la souris
            -- est dessus, celle de la carte sinon)
            local v = ns.QuestPanel.View()
            ctx = v == "quest" and "questpage" or v == "guide" and "guide" or "quests"
        end
        local set = MouseSet(ctx)
        local width, fits = 10, true
        for _, hint in ipairs(set.hints) do
            fits = fits and hint.right + 10 <= maxW
            for _, part in ipairs(hint.parts) do part:SetShown(fits) end
            if fits then width = hint.right + 10 end
        end
        set:Show()
        bar:SetWidth(width)
        Place()
        bar:Show()
        return
    end
    local hints = P.Hints()
    local x, shown = 10, 0
    for i, h in ipairs(hints) do
        local it = Item(i)
        it.glyph:SetKey(SHOWN_AS[h.key] or h.key)
        it.text:SetText(tostring(h.text or ""))
        if h.passive then it.text:SetTextColor(UI.RGB("textDim")) else it.text:SetTextColor(1, 1, 1) end
        it:SetWidth(GLYPH + 4 + it.text:GetStringWidth())
        if shown == i - 1 and x + it:GetWidth() + 10 <= maxW then
            it:ClearAllPoints()
            it:SetPoint("LEFT", bar, "LEFT", x, 0)
            it:Show()
            x = x + it:GetWidth() + GAP
            shown = i
        else
            it:Hide()
        end
    end
    for i = #hints + 1, #items do items[i]:Hide() end
    bar:SetWidth(x - GAP + 10)
    Place()
    bar:SetShown(shown > 0)
end

-- (les libellés dépendent de l'état : mode épingle, étages... revus souvent)
local ticker = CreateFrame("Frame")
local wait = 0
ticker:SetScript("OnUpdate", function(_, elapsed)
    wait = wait - elapsed
    if wait > 0 then return end
    wait = 0.4
    if P.current or (bar and bar:IsShown()) or MouseMode() then H.Refresh() end
end)

-- (l'appareil change : la barre suit tout de suite, sans attendre le tic)
local device = CreateFrame("Frame")
if pcall(device.RegisterEvent, device, "GAME_PAD_ACTIVE_CHANGED") then
    device:SetScript("OnEvent", function(_, _, isActive)
        padActive = isActive and true or false
        if ns.MapShown() then H.Refresh() end
    end)
end

-- (le cadre, pour la fenêtre de la carte réduite qui l'entoure : UI/MapWindow.lua)
function H.Frame() return bar end

ns.On("CONTEXT", H.Refresh)
-- (la fenêtre de la carte réduite paraît ou part : la barre en pied, ou dans la carte)
ns.On("MAP_WINDOW", function() if bar and bar:IsShown() then Place() end end)
ns.On("OPTIONS", H.Refresh)
ns.On("MAP_SHOW", function() C_Timer.After(0.1, ns.Timing("HintBar.Refresh", H.Refresh)) end)
ns.On("MAP_HIDE", function() if bar then bar:Hide() end end)

-- (/mmir sonde processeur : son temps, pendant une mesure seulement ; Core.lua)
ns.MeterScript(ticker, "OnUpdate", "UI/HintBar")
