-- Les onglets Carte et Affichage de la fenêtre /mmir (1.16.0, maquettes
-- « Reglages-Carte » et « Reglages-Affichage » ; avant, un seul onglet Carte
-- en trois colonnes, depuis la 0.6.0 où ils ont remplacé le menu d'OpenMap) :
--   Carte      à gauche, les calques (les mêmes que le rail de la carte,
--              UI/Layers.lua : son icône, son nom, un point vert s'il est
--              allumé) ; à droite, celui choisi : son nom, ce qu'il montre,
--              « Montré sur la carte », tous ses détails en cases en retrait
--              (les citadins en grille), et les réglages qui vont avec lui
--              (les épingles partagées, les cartes des donjons, Ctrl+clic au
--              chemin, les quêtes cachées)
--   Affichage  la carte (le zoom, les icônes, les couleurs), les zones
--              inexplorées, ce qui est écrit sur la carte ; la fenêtre de la
--              carte, la minimap mêlée à la carte de près, l'interface (le
--              thème, la police, les distances, les nouveautés) ; les curseurs
--              et les réglages par défaut
-- Chaque réglage passe par ns.Map (Map/Api.lua, Map/Settings.lua) ou
-- ns.db.options, et la carte se redessine aussitôt. Les pièces : le jeu de
-- UI/SettingsPages.lua (ns.SettingsKit).
-- À la manette : la croix va d'un réglage à l'autre, A coche ou presse.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI

local GAP = UI.PAGE_GAP
local NAV_W = 236
local NAV_ROW = 32

---------------------------------------------------------------------------
-- Les réglages de la carte
---------------------------------------------------------------------------
local function Get(key) return ns.Map.Settings.Get(key) end

-- (la carte se redessine une fois qu'on a fini de glisser un curseur, pas à
-- chaque cran : c'est tout son dessin qui est repris)
local pending = false
local function RefreshSoon()
    if pending then return end
    pending = true
    C_Timer.After(0.15, function()
        pending = false
        ns.Map.Settings.Refresh()
    end)
end

local function Set(key, value)
    ns.Map.Settings.Set(key, value)
    RefreshSoon()
end

-- (get, set d'un réglage de la carte ; on : allumé quand il n'est pas faux)
local function MapKey(key, onUnlessFalse)
    local get = onUnlessFalse and function() return Get(key) ~= false end or function() return Get(key) end
    return get, function(v) Set(key, v) end
end

local function Percent(v) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end
local function Times(v) return ("×%g"):format(v) end
local function TimesOrAuto(v)
    if v == 0 then return L.OPT_AUTO end
    return Times(v)
end

-- La teinte de l'ombre sur la terre inexplorée assombrie (« darkenColor ») :
-- celle du jeu (false), quelques teintes, ou celle que le joueur avait choisie
-- sous OpenMap (gardée tant qu'il ne la change pas). Ce sont des couleurs du
-- dessin de la carte, pas de l'interface : elles ne suivent pas les thèmes.
local TINTS = {
    { "sepia", { 0.22, 0.14, 0.06 } },
    { "night", { 0.03, 0.05, 0.16 } },
    { "grey", { 0.16, 0.16, 0.16 } },
}
local function SameColor(a, b)
    for i = 1, 3 do
        if math.abs((tonumber(a[i]) or -1) - b[i]) > 0.002 then return false end
    end
    return true
end
-- (le nom de la teinte du moment, et la couleur elle-même si elle n'est d'aucune liste)
local function TintNow()
    local c = ns.Map.Settings.Get("darkenColor")
    if type(c) ~= "table" then return "game" end
    for _, t in ipairs(TINTS) do
        if SameColor(c, t[2]) then return t[1] end
    end
    return "own", c
end

-- Les curseurs remis à leur valeur d'origine (le bouton du bas)
local SLIDERS = { "darkening", "colorMatch", "desaturate", "iconScale", "iconsFrom", "minimapMix", "minimapFrom", "minimapDeep" }
local function ResetSliders()
    local Look = ns.Map.Look
    for _, key in ipairs(SLIDERS) do
        local default = Look.Default(key)
        if default ~= nil then ns.Map.Settings.Set(key, default) end
    end
    local zoom = Look.Default("maxZoom")
    if zoom then Look.SetMaxZoom(zoom) end
    ns.Map.SetSmallScale(1)          -- (la taille de la carte réduite, 2.3.6)
    ns.Map.Settings.Refresh()
end

---------------------------------------------------------------------------
-- Carte : les calques et tous leurs détails
---------------------------------------------------------------------------
-- Ce que montre chaque calque (la phrase à côté de son nom)
local INTROS = {
    path = "LAYER_INTRO_PATH", dungeons = "LAYER_INTRO_DUNGEONS", flights = "LAYER_INTRO_FLIGHTS",
    boats = "LAYER_INTRO_BOATS", quests = "LAYER_INTRO_QUESTS", levels = "LAYER_INTRO_LEVELS",
    townsfolk = "LAYER_INTRO_TOWNSFOLK", group = "LAYER_INTRO_GROUP", pins = "LAYER_INTRO_PINS",
    drawings = "LAYER_INTRO_DRAWINGS",
}

-- Les réglages qui vont avec un calque, après ses détails
local function Extras(K, c, id)
    if id == "path" then
        -- (1.9.0 : Ctrl+clic ajoute au chemin ; la clé garde son nom d'avant)
        local g, s = MapKey("ctrlClickPin", true)
        K.Row(c, L.OPT_MAP_CTRL_PATH, L.OPT_MAP_CTRL_PATH_TIP, g, s)
    elseif id == "dungeons" then
        local g1, s1 = MapKey("dungeonInside", true)
        K.Row(c, L.OPT_MAP_DUNGEON_INSIDE, L.OPT_MAP_DUNGEON_INSIDE_TIP, g1, s1)
        local g2, s2 = MapKey("dungeonMinimap")
        K.Row(c, L.OPT_MAP_DUNGEON_MINIMAP, L.OPT_MAP_DUNGEON_MINIMAP_TIP, g2, s2)
        -- (Dungeon Journal et NeedRoll : des addons, s'ils sont installés)
        K.Row(c, L.OPT_MAP_ENTRANCE_JOURNAL, L.OPT_MAP_ENTRANCE_JOURNAL_TIP,
            function() return Get("entranceClick") == "journal" end,
            function(on) ns.Map.Settings.Set("entranceClick", on and "journal" or "map") end)
        K.Text(c, L.OPT_MAP_QUEST_SOURCE)
        K.Stepper(c, "", {
            { "auto", L.OPT_MAP_QUEST_SOURCE_AUTO }, { "base", "My Map Is Rich" }, { "questie", "Questie" },
            { "journal", "Dungeon Journal" }, { "needroll", "NeedRoll" },
        }, function() return Get("questSource") or "auto" end, function(v) Set("questSource", v) end, { labelW = 0 })
        K.Text(c, L.OPT_MAP_QUEST_SOURCE_TIP, true)
    elseif id == "quests" then
        -- (les quêtes cachées de la carte par ce personnage : Quests/Offers.lua)
        local Offers = ns.Quests.Offers
        local unhide = K.Button(c, "", 300, function()
            Offers.Unhide()
            ns.Print(L.OPT_MAP_UNHIDE_DONE)
            C_Timer.After(0.2, c.ctx.Refresh)
        end)
        UI.Tip(unhide, L.OPT_MAP_UNHIDE, L.OPT_MAP_UNHIDE_TIP)
        c.ctx.Add(function()
            local n = Offers.NumHidden()
            unhide:SetText(L.OPT_MAP_UNHIDE_N:format(n))
            unhide:SetEnabled(n > 0)
        end)
    elseif id == "pins" then
        local g1, s1 = MapKey("pinsShared")
        K.Row(c, L.OPT_MAP_PINS_SHARED, L.OPT_MAP_PINS_SHARED_TIP, g1, s1)
        -- (sans les épingles des autres, celles du groupe n'arrivent pas non plus : Layers/MyPins.lua)
        local g2, s2 = MapKey("pinsGroupAdd")
        K.Row(c, L.OPT_MAP_PINS_ADD, L.OPT_MAP_PINS_ADD_TIP, g2, s2, {
            enabled = function() return Get("pinsShared") ~= false end })
        local g3, s3 = MapKey("pinsFollowNew")
        K.Row(c, L.OPT_MAP_PINS_FOLLOW, L.OPT_MAP_PINS_FOLLOW_TIP, g3, s3)
    end
end

function UI.BuildMapPage(page, width, onRefresh)
    local K = ns.SettingsKit
    local LY = ns.Layers
    local ctx = K.Context(onRefresh)
    UI.PageIntro(page, L.MAP_PAGE_DESC)
    local h = K.PanelH(page)
    local layers = LY.List()
    local chosen = layers[1] and layers[1].id

    -- (à droite : le calque choisi)
    local right = UI.Inset(page)
    right:SetPoint("TOPLEFT", page, "TOPLEFT", NAV_W + GAP, UI.PAGE_TOP)
    right:SetSize(width - NAV_W - GAP, h)
    local rw = width - NAV_W - GAP
    local title = UI.Text(right, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -14)
    local shown = UI.Check(right, L.LAYERS_SHOWN)
    shown:SetPoint("TOPRIGHT", right, "TOPRIGHT", -(math.ceil(shown.text:GetStringWidth()) + 24), -10)
    local intro = UI.DimText(right, "")
    intro:SetPoint("LEFT", title, "RIGHT", 12, 0)
    intro:SetPoint("RIGHT", shown, "LEFT", -12, 0)
    intro:SetJustifyH("LEFT")
    intro:SetWordWrap(false)
    local rule = right:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(1, 0.82, 0, 0.25)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 16, -46)
    rule:SetPoint("TOPRIGHT", -16, -46)
    local scroll = UI.Scroll(right, nil, 40)
    scroll:SetPoint("TOPLEFT", 12, -56)
    scroll:SetPoint("BOTTOMRIGHT", -24, 12)
    local cw = rw - 12 - 24 - 4
    scroll.child:SetWidth(cw)

    -- (le contenu de chaque calque, fait une fois ; le choisi est montré)
    local boxes = {}
    for _, layer in ipairs(layers) do
        local box = CreateFrame("Frame", nil, scroll.child)
        box:SetPoint("TOPLEFT", 0, 0)
        box:SetWidth(cw)
        box:Hide()
        local c = { ctx = ctx, parent = box, x = 0, y = -2, w = cw - 6 }
        local function Avail(d) return function() return LY.DetailAvailable(layer, d) end end
        if layer.folk then
            -- (les citadins : une grille)
            local items = {}
            for _, d in ipairs(layer.details) do
                items[#items + 1] = { L[d[1]], function() return LY.DetailOn(d) end, function(on) LY.SetDetail(d, on) end }
            end
            K.Grid(c, items)
        else
            for _, d in ipairs(layer.details) do
                K.Row(c, L[d[1]], nil, function() return LY.DetailOn(d) end, function(on) LY.SetDetail(d, on) end,
                    { enabled = Avail(d) })
            end
        end
        Extras(K, c, layer.id)
        if #layer.details == 0 and c.y > -10 then K.Text(c, L.LAYERS_NO_DETAILS) end
        box:SetHeight(math.max(1, -c.y + 6))
        boxes[layer.id] = box
    end

    -- (à gauche : les calques)
    local nav = UI.Inset(page)
    nav:SetPoint("TOPLEFT", page, "TOPLEFT", 0, UI.PAGE_TOP)
    nav:SetSize(NAV_W, h)
    local navLabel = UI.DimText(nav, UI.Upper(L.LAYERS_TITLE))
    navLabel:SetPoint("TOPLEFT", 12, -10)
    local buttons = {}
    local Select
    for i, layer in ipairs(layers) do
        local b = UI.NavButton(nav, NAV_ROW)
        b:SetPoint("TOPLEFT", nav, "TOPLEFT", 8, -28 - (i - 1) * (NAV_ROW + 4))
        b:SetPoint("RIGHT", nav, "RIGHT", -8, 0)
        b:SetLevel(1)
        b:SetIconTexture(layer.texture)
        b.text:SetText(L[layer.label])
        b.dot = UI.Disc(b, 8, "OVERLAY")
        b.dot:ClearAllPoints()
        b.dot:SetPoint("RIGHT", -10, 0)
        b.dot:SetColorTexture(1, 1, 1, 1)
        b.layer = layer
        b:SetScript("OnClick", function(self) Select(self.layer.id) end)
        buttons[i] = b
    end

    Select = function(id)
        chosen = id
        local layer
        for _, l in ipairs(layers) do if l.id == id then layer = l end end
        if not layer then return end
        for _, b in ipairs(buttons) do b:SetSelected(b.layer.id == id) end
        for lid, box in pairs(boxes) do box:SetShown(lid == id) end
        scroll.child:SetHeight(boxes[id]:GetHeight())
        scroll:ToTop()
        title:SetText(L[layer.label])
        intro:SetText(INTROS[id] and L[INTROS[id]] or "")
        ctx.Refresh()
    end
    shown:SetScript("OnClick", function(self)
        for _, l in ipairs(layers) do
            if l.id == chosen then LY.Set(l, self:GetChecked() and true or false) end
        end
        K.Changed(ctx)
    end)
    ctx.Add(function()
        for _, b in ipairs(buttons) do
            local on = LY.IsOn(b.layer)
            if on then b.dot:SetVertexColor(0.25, 1, 0.25, 1) else b.dot:SetVertexColor(1, 1, 1, 0.15) end
        end
        for _, l in ipairs(layers) do
            if l.id == chosen then
                shown:SetChecked(LY.IsOn(l))
                shown:SetEnabled(LY.Available(l))
            end
        end
    end)
    Select(chosen)
end

---------------------------------------------------------------------------
-- Affichage : la carte, la fenêtre, la minimap, l'interface
---------------------------------------------------------------------------
function UI.BuildDisplayPage(page, width, onRefresh)
    local K = ns.SettingsKit
    local ctx = K.Context(onRefresh)
    UI.PageIntro(page, L.DISPLAY_PAGE_DESC)
    local h = K.PanelH(page)
    local half = math.floor((width - GAP) / 2)
    local Look = ns.Map.Look
    local grade = Look.HasGrade()
    local function Slider(c, key, label, fmt, opts)
        opts = opts or {}
        local lo, hi, step = Look.Range(key)
        if opts.lo then lo, hi, step = opts.lo, opts.hi, opts.step end
        local s = K.Slider(c, label, lo, hi, step, fmt, function() return Get(key) end,
            opts.set or function(v) Set(key, v) end, { labelW = 170, enabled = opts.enabled })
        if s and opts.tip then UI.Tip(s, label, opts.tip) end
        return s
    end

    -- (1) La carte, les zones inexplorées, ce qu'il y a dessus
    local a = K.Panel(ctx, page, 0, UI.PAGE_TOP, half, h, true)
    K.Section(a, L.SET_DISPLAY_MAP)
    Slider(a, "maxZoom", L.OPT_MAP_MAX_ZOOM, Times, { tip = L.OPT_MAP_MAX_ZOOM_TIP, set = function(v) Look.SetMaxZoom(v) end })
    Slider(a, "iconsFrom", L.OPT_MAP_ICONS_FROM, TimesOrAuto, { tip = L.OPT_MAP_ICONS_FROM_TIP })
    Slider(a, "iconScale", L.OPT_MAP_ICON_SCALE, Percent, { tip = L.OPT_MAP_ICON_SCALE_TIP })
    if grade then
        Slider(a, "colorMatch", L.OPT_MAP_COLOR_MATCH, Percent, { lo = 0, hi = 1, step = 0.05, tip = L.OPT_MAP_COLOR_MATCH_TIP })
    end
    Slider(a, "desaturate", L.OPT_MAP_DESATURATE, Percent, { lo = 0, hi = 0.6, step = 0.05, tip = L.OPT_MAP_DESATURATE_TIP })
    K.Section(a, L.SET_UNEXPLORED)
    local unexplored = { { "show", L.OPT_MAP_UNEXPLORED_SHOW } }
    if grade then unexplored[#unexplored + 1] = { "dim", L.OPT_MAP_UNEXPLORED_DIM } end
    unexplored[#unexplored + 1] = { "hide", L.OPT_MAP_UNEXPLORED_HIDE }
    K.Stepper(a, L.OPT_MAP_UNEXPLORED, unexplored, Look.Unexplored, function(v) Look.SetUnexplored(v) end, { labelW = 170,
        tip = grade and L.OPT_MAP_UNEXPLORED_TIP or L.OPT_MAP_UNEXPLORED_TIP_NODIM })
    K.Row(a, L.OPT_MAP_UNEXPLORED_OWN, L.OPT_MAP_UNEXPLORED_OWN_TIP, Look.UnexploredOwn, function(on)
        Look.SetUnexploredOwn(on)
        ns.Map.Settings.Refresh()
    end)
    if grade then
        local function Dim() return Look.Unexplored() == "dim" end
        Slider(a, "darkening", L.OPT_MAP_DARKENING, Percent, { lo = 0.2, hi = 1, step = 0.05, enabled = Dim,
            tip = L.OPT_MAP_DARKENING_TIP })
        -- (« Ta couleur » seulement si le joueur en avait une à lui en ouvrant la fenêtre)
        local _, own = TintNow()
        local tints = { { "game", L.OPT_MAP_DARKEN_GAME }, { "sepia", L.OPT_MAP_DARKEN_SEPIA },
            { "night", L.OPT_MAP_DARKEN_NIGHT }, { "grey", L.OPT_MAP_DARKEN_GREY } }
        if own then tints[#tints + 1] = { "own", L.OPT_MAP_DARKEN_OWN } end
        K.Stepper(a, L.OPT_MAP_DARKEN_COLOR, tints, function() return (TintNow()) end, function(v)
            local color = false
            if v == "own" then color = own end
            for _, t in ipairs(TINTS) do
                if t[1] == v then color = { t[2][1], t[2][2], t[2][3] } end
            end
            Set("darkenColor", color or false)
        end, { labelW = 170, enabled = Dim, tip = L.OPT_MAP_DARKEN_COLOR_TIP })
    end
    K.Section(a, L.SET_ON_MAP)
    local g1, s1 = MapKey("zoneLevels", true)
    local g2, s2 = MapKey("playerArrow", true)
    local g3, s3 = MapKey("soften")
    local g4, s4 = MapKey("underground", true)
    K.Grid(a, { { L.OPT_MAP_ZONE_LEVELS, g1, s1, L.OPT_MAP_ZONE_LEVELS_TIP }, { L.OPT_MAP_ARROW, g2, s2, L.OPT_MAP_ARROW_TIP },
        { L.OPT_MAP_SOFTEN, g3, s3, L.OPT_MAP_SOFTEN_TIP }, { L.OPT_MAP_UNDERGROUND, g4, s4, L.OPT_MAP_UNDERGROUND_TIP } })
    K.Done(a)

    -- (2) La fenêtre de la carte, la minimap, l'interface
    local b = K.Panel(ctx, page, half + GAP, UI.PAGE_TOP, width - half - GAP, h, true)
    K.Section(b, L.SET_MAP_WINDOW)
    local go, so = K.Opt("centerOnOpen")
    K.Stepper(b, L.OPT_OPEN_AT, { { true, L.OPT_OPEN_ME }, { false, L.OPT_OPEN_LEFT } },
        function() return go() and true or false end, so, { labelW = 150, tip = L.OPT_CENTER_OPEN_TIP })
    -- (2.3.6 : la taille de la carte réduite, de 70 à 130 % ; ses textes ne
    -- changent pas, la liste des quêtes suit sa hauteur : Map/View.lua)
    local mapSize = K.Slider(b, L.OPT_MAP_SMALL_SCALE, 0.7, 1.3, 0.05, Percent, ns.Map.SmallScale, ns.Map.SetSmallScale,
        { labelW = 150 })
    if mapSize then UI.Tip(mapSize, L.OPT_MAP_SMALL_SCALE, L.OPT_MAP_SMALL_SCALE_TIP) end
    K.Section(b, L.SET_MINIMAP)
    -- (la minimap du jeu mêlée à la carte, de près)
    local function MinimapOn() return Get("minimap") ~= false end
    local gm, sm = MapKey("minimap", true)
    K.Row(b, L.OPT_MAP_MINIMAP, L.OPT_MAP_MINIMAP_TIP, gm, sm)
    Slider(b, "minimapMix", L.OPT_MAP_MINIMAP_MIX, Percent, { lo = 0, hi = 0.8, step = 0.05, enabled = MinimapOn,
        tip = L.OPT_MAP_MINIMAP_MIX_TIP })
    Slider(b, "minimapFrom", L.OPT_MAP_MINIMAP_FROM, Times, { enabled = MinimapOn, tip = L.OPT_MAP_MINIMAP_FROM_TIP })
    Slider(b, "minimapDeep", L.OPT_MAP_MINIMAP_DEEP, Percent, { lo = 0, hi = 1, step = 0.05, enabled = MinimapOn,
        tip = L.OPT_MAP_MINIMAP_DEEP_TIP })
    local gc, sc = MapKey("cityMinimap")
    local gg, sg = MapKey("gapMinimap")
    K.Grid(b, { { L.OPT_MAP_CITY_MINIMAP, gc, sc, L.OPT_MAP_CITY_MINIMAP_TIP }, { L.OPT_MAP_GAP_MINIMAP, gg, sg, L.OPT_MAP_GAP_MINIMAP_TIP } })
    K.OptRow(b, "travelMinimap", L.OPT_TRAVEL_MINIMAP, L.OPT_TRAVEL_MINIMAP_TIP)
    -- (le bouton autour de la minimap : réglé par MinimapButton.lua)
    K.Row(b, L.OPT_MINIMAP, L.OPT_MINIMAP_TIP,
        function() return not ns.MinimapButton or ns.MinimapButton.IsShown() end,
        function(on) if ns.MinimapButton then ns.MinimapButton.SetShown(on) end end)
    -- (la minimap qui tourne avec toi : le réglage du jeu, le CVar
    -- rotateMinimap ; « Réglages par défaut » n'y touche pas. Pas de case si
    -- le jeu n'a pas ce réglage)
    if GetCVar and SetCVar and GetCVar("rotateMinimap") ~= nil then
        K.Row(b, L.OPT_MINIMAP_ROTATE, L.OPT_MINIMAP_ROTATE_TIP,
            function() return GetCVar("rotateMinimap") == "1" end,
            function(on) pcall(SetCVar, "rotateMinimap", on and "1" or "0") end)
    end
    K.Section(b, L.SET_INTERFACE)
    local themes = {}
    for _, t in ipairs(UI.THEMES) do themes[#themes + 1] = { t.id, L[t.label] } end
    K.Stepper(b, L.OPT_COLORS, themes, function() return UI.Theme() end, function(v) UI.SetTheme(v) end, { labelW = 150 })
    -- (1.8.0 : la police de Rich UI, Marcellus ; pas de case dans une langue
    -- qu'elle n'écrit pas : UI.Font garde alors la police du jeu)
    if UI.HasRichFont() then K.OptRow(b, "richFont", L.OPT_RICH_FONT, L.OPT_RICH_FONT_TIP) end
    -- (2.3.6 : la taille du texte, de 80 à 150 % ; tout suit un instant après
    -- le dernier cran, UI.SetTextScale)
    local size = K.Slider(b, L.OPT_TEXT_SIZE, 0.8, 1.5, 0.05, Percent, UI.TextScale, UI.SetTextScale, { labelW = 150 })
    if size then UI.Tip(size, L.OPT_TEXT_SIZE, L.OPT_TEXT_SIZE_TIP) end
    local gd, sd = K.Opt("distances")
    K.Stepper(b, L.OPT_DISTANCES, { { "yards", L.OPT_DIST_YARDS }, { "meters", L.OPT_DIST_METERS } }, gd, sd, { labelW = 150 })
    K.OptRow(b, "whatsNew", L.OPT_WHATSNEW, L.OPT_WHATSNEW_TIP)
    b.y = b.y - 6
    local half2 = math.floor((b.w - 6) / 2)
    local reset1 = UI.Button(b.parent, L.OPT_MAP_RESET, half2, 24, "grey")
    reset1:SetPoint("TOPLEFT", b.parent, "TOPLEFT", b.x, b.y)
    reset1:SetScript("OnClick", function()
        ResetSliders()
        C_Timer.After(0.2, ctx.Refresh)
    end)
    UI.Tip(reset1, L.OPT_MAP_RESET, L.OPT_MAP_RESET_TIP)
    local reset2 = UI.Button(b.parent, L.OPT_RESET, half2, 24, "grey")
    reset2:SetPoint("LEFT", reset1, "RIGHT", 6, 0)
    reset2:SetScript("OnClick", function()
        ns.ResetOptions()
        UI.SetTheme(ns.db.options.theme, true)
        if ns.Map.LevelSpots then ns.Map.LevelSpots.Refresh() end
        K.Changed(ctx)
    end)
    -- (il remet bien plus que cet onglet : l'info-bulle dit quoi)
    UI.Tip(reset2, L.OPT_RESET, L.OPT_RESET_TIP)
    b.y = b.y - 30
    K.Done(b)
end
