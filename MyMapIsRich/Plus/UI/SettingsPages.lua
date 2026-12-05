-- Les onglets de réglages de /mmir (1.16.0, maquettes « Chrome »,
-- « Reglages-Trajets », « Guide-Reglages », « Reglages-Manette ») et le petit
-- jeu de pièces qu'ils partagent avec Carte et Affichage (UI/MapPage.lua) :
--   K.Panel     un panneau de la page, qui défile s'il le faut
--   K.Section   un titre de rubrique
--   K.Row       une case en retrait : la case à cocher, le réglage, son aide
--               en gris dessous (toute la ligne se clique)
--   K.Check     une case simple (les grilles)
--   K.Stepper   un choix entre plusieurs : son nom en or, « < valeur > »
--   K.Slider    un curseur : son nom en or, la barre, la valeur
--   K.Text, K.Button
-- Trajets     trois colonnes : Itinéraires, Guidage (la Boussole, le suivi
--             des quêtes et ses réglages), Groupe et partage
-- Objectifs   le module Guide (là, coupé, à recharger), Questie (ce qu'il
--             ajoute ; l'addon n'en a pas besoin), tes objectifs (leur état,
--             « Régler › » ouvre leur écran sans les changer), au démarrage
-- Manette et touches  la manette sur la carte, la touche « Objectif » (le
--             joueur la choisit au clavier : SetBinding + SaveBindings, hors
--             combat), les boutons sur la carte
-- Tout passe par ns.db.options ou ns.Map.Settings ; un changement envoie
-- OPTIONS, et la fenêtre se relit.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI

local K = {}
ns.SettingsKit = K

local GAP = UI.PAGE_GAP
local GOOD = { 0.25, 1, 0.25 }
local BAD = { 1, 0.44, 0.38 }

---------------------------------------------------------------------------
-- Le jeu de pièces
---------------------------------------------------------------------------
-- Un contexte : ce qui se relit quand la fenêtre se met à jour
function K.Context(onRefresh)
    local ctx = { fns = {} }
    function ctx.Add(fn) ctx.fns[#ctx.fns + 1] = fn end
    function ctx.Refresh() for _, fn in ipairs(ctx.fns) do pcall(fn) end end
    onRefresh(ctx.Refresh)
    return ctx
end

function K.Changed(ctx)
    ns.Fire("OPTIONS")
    if ctx then ctx.Refresh() end
end

-- Les réglages de l'addon (ns.db.options) : get, set
function K.Opt(key)
    return function() return ns.db.options[key] end, function(v) ns.db.options[key] = v end
end

-- Un panneau : x, y depuis le haut de la page, w, h ; scroll : il défile
function K.Panel(ctx, page, x, y, w, h, scroll)
    local p = UI.Inset(page)
    p:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
    p:SetSize(w, h)
    local c = { ctx = ctx, p = p, parent = p, x = 14, y = -12, w = w - 28 }
    if scroll then
        local s = UI.Scroll(p, nil, 40)
        s:SetPoint("TOPLEFT", 8, -8)
        s:SetPoint("BOTTOMRIGHT", -22, 8)
        s.child:SetWidth(w - 34)
        c.scroll, c.parent, c.x, c.y, c.w = s, s.child, 4, -4, w - 42
    end
    return c
end

-- (la hauteur de ce qui défile, une fois tout posé)
function K.Done(c)
    if c.scroll then c.scroll.child:SetHeight(math.max(1, -c.y + 8)) end
end

function K.Section(c, text)
    if c.y < -12 then c.y = c.y - 6 end
    local fs = UI.Text(c.parent, "GameFontNormal", UI.Upper(text))
    fs:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x + 2, c.y)
    local line = c.parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.25)
    line:SetHeight(1)
    line:SetPoint("LEFT", fs, "RIGHT", 8, 0)
    line:SetPoint("RIGHT", c.parent, "TOPLEFT", c.x + c.w, c.y - 7)
    c.y = c.y - 24
    return fs
end

-- (grisé quand il ne sert à rien)
local function Enable(f, on)
    if f.SetEnabled then f:SetEnabled(on) end
    f:SetAlpha(on and 1 or 0.45)
end

-- Une case en retrait : la case à cocher, le réglage, son aide dessous
-- opts : enabled() (grisé sinon), after(on) (après le changement)
function K.Row(c, label, help, get, set, opts)
    opts = opts or {}
    local w = UI.Well(c.parent)
    w:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x, c.y)
    w:SetWidth(c.w)
    local cb = UI.Check(w, "")
    cb:SetPoint("TOPLEFT", 4, -4)
    local title = UI.Text(w, "GameFontHighlight", label)
    title:SetPoint("TOPLEFT", 32, -8)
    title:SetWidth(c.w - 42)
    title:SetJustifyH("LEFT")
    local h = 8 + math.ceil(title:GetStringHeight() or 14)
    if help and help ~= "" then
        local hp = UI.DimText(w, help)
        hp:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
        hp:SetWidth(c.w - 42)
        hp:SetJustifyH("LEFT")
        h = h + 3 + math.ceil(hp:GetStringHeight() or 12)
    end
    h = math.max(32, h + 8)
    w:SetHeight(h)
    -- (toute la ligne se clique)
    cb:SetHitRectInsets(0, -(c.w - 34), 0, -(h - 28))
    cb:SetScript("OnClick", function(self)
        local on = self:GetChecked() and true or false
        set(on)
        if opts.after then opts.after(on) end
        K.Changed(c.ctx)
    end)
    c.ctx.Add(function()
        cb:SetChecked(get() and true or false)
        if opts.enabled then
            local on = opts.enabled() and true or false
            Enable(cb, on)
            w:SetAlpha(on and 1 or 0.45)
        end
    end)
    c.y = c.y - h - 5
    return cb, w
end

-- Un réglage de l'addon en case en retrait (son libellé, son aide : des clés L)
function K.OptRow(c, key, label, help, opts)
    local get, set = K.Opt(key)
    return K.Row(c, label, help, function() return get() end, set, opts)
end

-- Une case simple, en x, y dans le panneau (les grilles) ; tip : son info-bulle
function K.Check(c, x, y, w, label, get, set, tip)
    local cb = UI.Check(c.parent, label)
    if tip then UI.Tip(cb, label, tip) end
    cb:SetPoint("TOPLEFT", c.parent, "TOPLEFT", x, y)
    cb.text:SetWidth(w - 30)
    cb.text:SetJustifyH("LEFT")
    cb.text:SetWordWrap(false)
    cb:SetHitRectInsets(0, -(w - 28), 0, 0)
    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        K.Changed(c.ctx)
    end)
    c.ctx.Add(function() cb:SetChecked(get() and true or false) end)
    return cb
end

-- Une grille de cases simples, sur deux colonnes, dans une case en retrait ;
-- items : { { label, get, set, tip }, ... }
function K.Grid(c, items)
    if #items == 0 then return end
    local w = UI.Well(c.parent)
    w:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x, c.y)
    w:SetWidth(c.w)
    local colW = math.floor((c.w - 16) / 2)
    local rows = math.ceil(#items / 2)
    for i, it in ipairs(items) do
        local col, line = (i - 1) % 2, math.floor((i - 1) / 2)
        K.Check(c, c.x + 8 + col * colW, c.y - 6 - line * 26, colW, it[1], it[2], it[3], it[4])
    end
    local h = 12 + rows * 26
    w:SetHeight(h)
    c.y = c.y - h - 5
end

-- Un choix entre plusieurs : son nom en or, puis « < valeur > »
-- choices : { { valeur, texte }, ... } ; opts : labelW, enabled(), after(v), tip (l'info-bulle des flèches)
function K.Stepper(c, label, choices, get, set, opts)
    opts = opts or {}
    local labelW = opts.labelW or 150
    local fs = UI.Text(c.parent, "GameFontNormal", label)
    fs:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x + 4, c.y - 6)
    fs:SetWidth(math.max(1, labelW - 8))
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    fs:SetShown(labelW > 0)
    local boxW = math.min(240, c.w - labelW)
    local prev = UI.Button(c.parent, "<", 26, 24, "grey")
    prev:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x + labelW, c.y)
    local nxt = UI.Button(c.parent, ">", 26, 24, "grey")
    nxt:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x + labelW + boxW - 26, c.y)
    local box = UI.Well(c.parent)
    box:SetPoint("TOPLEFT", prev, "TOPRIGHT", 2, 0)
    box:SetPoint("BOTTOMRIGHT", nxt, "BOTTOMLEFT", -2, 0)
    local val = UI.Text(box, "GameFontHighlight")
    val:SetPoint("LEFT", 4, 0)
    val:SetPoint("RIGHT", -4, 0)
    val:SetWordWrap(false)
    local function At()
        local now = get()
        for i, ch in ipairs(choices) do if ch[1] == now then return i end end
        return 1
    end
    local function Show()
        val:SetText(choices[At()][2])
        if opts.enabled then
            local on = opts.enabled() and true or false
            Enable(prev, on)
            Enable(nxt, on)
            fs:SetAlpha(on and 1 or 0.45)
            box:SetAlpha(on and 1 or 0.45)
        end
    end
    local function Go(dir)
        local v = choices[(At() - 1 + dir) % #choices + 1][1]
        set(v)
        if opts.after then opts.after(v) end
        Show()
        K.Changed(c.ctx)
    end
    prev:SetScript("OnClick", function() Go(-1) end)
    nxt:SetScript("OnClick", function() Go(1) end)
    if opts.tip then
        UI.Tip(prev, label, opts.tip)
        UI.Tip(nxt, label, opts.tip)
    end
    c.ctx.Add(Show)
    c.y = c.y - 30
    return prev, nxt
end

-- Un curseur : son nom en or, la barre, la valeur à droite ; opts : labelW, enabled()
function K.Slider(c, label, lo, hi, step, format, get, set, opts)
    opts = opts or {}
    if not (lo and hi and step) then return end
    local labelW = opts.labelW or 150
    local fs = UI.Text(c.parent, "GameFontNormal", label)
    fs:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x + 4, c.y - 4)
    fs:SetWidth(labelW - 8)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    local s = UI.Slider(c.parent, c.w - labelW - 64, lo, hi, step, function(v) set(v) end, format)
    s:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x + labelW, c.y - 2)
    c.ctx.Add(function()
        local v = get()
        if type(v) ~= "number" then v = lo end
        s:SetValueQuiet(math.max(lo, math.min(hi, v)))
        if opts.enabled then
            local on = opts.enabled() and true or false
            Enable(s, on)
            fs:SetAlpha(on and 1 or 0.45)
        end
    end)
    c.y = c.y - 28
    return s
end

-- Un texte gris (faint : plus pâle) sur toute la largeur
function K.Text(c, text, faint)
    local fs = UI.DimText(c.parent, text)
    if faint then UI.OnTheme(fs, function() fs:SetTextColor(UI.RGB("textFaint")) end) end
    fs:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x + 2, c.y)
    fs:SetWidth(c.w - 4)
    fs:SetJustifyH("LEFT")
    c.y = c.y - math.ceil(fs:GetStringHeight() or 12) - 8
    return fs
end

-- Un bouton gris (style : "red" pour le rouge), sur sa ligne
function K.Button(c, text, w, onClick, style)
    local b = UI.Button(c.parent, text, w or c.w, 24, style or "grey")
    b:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x, c.y)
    b:SetScript("OnClick", onClick)
    c.y = c.y - 30
    return b
end

-- (la hauteur des panneaux d'une page)
local function PanelH(page)
    local h = page:GetHeight() or 0
    if h < 200 then h = 566 end
    return h + UI.PAGE_TOP
end
K.PanelH = PanelH

---------------------------------------------------------------------------
-- Trajets : trois colonnes
---------------------------------------------------------------------------
function UI.BuildTravelPage(page, width, onRefresh)
    local ctx = K.Context(onRefresh)
    UI.PageIntro(page, L.TRAVEL_PAGE_DESC)
    local h = PanelH(page)
    local colW = math.floor((width - 2 * GAP) / 3)
    local function TR() return ns.Tracker end

    -- (1) Itinéraires
    local a = K.Panel(ctx, page, 0, UI.PAGE_TOP, colW, h, true)
    K.Section(a, L.SET_TRAVEL)
    K.OptRow(a, "travel", L.OPT_TRAVEL, L.OPT_TRAVEL_TIP)
    K.OptRow(a, "travelTerrain", L.OPT_TRAVEL_TERRAIN, L.OPT_TRAVEL_TERRAIN_TIP, {
        after = function() if ns.Travel and ns.Travel.Active() then ns.Print(L.TRAVEL_ROADS_NEXT) end end })
    K.OptRow(a, "travelCorpse", L.OPT_TRAVEL_CORPSE, L.OPT_TRAVEL_CORPSE_TIP, {
        after = function(on) if on and ns.Travel then ns.Travel.CheckGhost() end end })
    K.OptRow(a, "travelButton", L.OPT_TRAVEL_BUTTON, L.OPT_TRAVEL_BUTTON_TIP)
    K.OptRow(a, "travelAlerts", L.OPT_TRAVEL_ALERTS, L.OPT_TRAVEL_ALERTS_TIP)
    K.Button(a, L.OPT_TRAVEL_ALERTS_TRY, 140, function() if ns.Transit then ns.Transit.Sample() end end)
    local g1, s1 = K.Opt("travelPath")
    K.Stepper(a, L.OPT_TRAVEL_PATH, {
        { "balanced", L.TRAVEL_STYLE_RECOMMENDED:format(L.TRAVEL_STYLE_BALANCED) },
        { "roads", L.TRAVEL_STYLE_ROADS }, { "fastest", L.TRAVEL_STYLE_FASTEST },
    }, g1, s1, { labelW = 0, after = function() if ns.Travel and ns.Travel.Restyle then ns.Travel.Restyle() end end })
    K.Text(a, L.OPT_TRAVEL_PATH_TIP, true)
    local g2, s2 = K.Opt("travelSpeed")
    K.Text(a, L.OPT_TRAVEL_SPEED)
    K.Stepper(a, "", {
        { "auto", L.OPT_AUTO }, { "walk", L.OPT_SPEED_WALK }, { "slow", L.OPT_SPEED_SLOW }, { "fast", L.OPT_SPEED_FAST },
    }, g2, s2, { labelW = 0 })
    K.Done(a)

    -- (2) Guidage : la Boussole, le panneau de trajet, le suivi des quêtes
    local b = K.Panel(ctx, page, colW + GAP, UI.PAGE_TOP, colW, h, true)
    K.Section(b, L.SET_GUIDE)
    K.OptRow(b, "travelArrow", L.OPT_TRAVEL_ARROW, L.OPT_TRAVEL_ARROW_TIP)
    K.Button(b, L.OPT_COMPASS_RESET, nil, function() if ns.Compass then ns.Compass.ResetPosition() end end)
    K.OptRow(b, "travelHud", L.OPT_TRAVEL_HUD, L.OPT_TRAVEL_HUD_TIP)
    K.Button(b, L.OPT_TRAVEL_HUD_RESET, nil, function() if ns.RouteHud then ns.RouteHud.ResetPosition() end end)
    K.Button(b, L.OPT_TRAVEL_HUD_FOLD, nil, function() if ns.RouteHud then ns.RouteHud.ToggleFold() end end)
    K.OptRow(b, "travelMinimap", L.OPT_TRAVEL_MINIMAP, L.OPT_TRAVEL_MINIMAP_TIP)
    K.OptRow(b, "travelRumble", L.OPT_TRAVEL_RUMBLE, L.OPT_TRAVEL_RUMBLE_TIP)
    K.OptRow(b, "travelSound", L.OPT_TRAVEL_SOUND, L.OPT_TRAVEL_SOUND_TIP)
    -- (le suivi des quêtes, UI/Tracker.lua : l'ancien onglet Quêtes)
    K.Section(b, L.SET_TRACKER)
    K.OptRow(b, "tracker", L.OPT_TRACKER, L.OPT_TRACKER_TIP)
    local function TrackerOn() return ns.db.options.tracker end
    local g3, s3 = K.Opt("trackerFilter")
    K.Text(b, L.OPT_TRACKER_FILTER)
    K.Stepper(b, "", {
        { "near", L.TRACKER_FILTER_NEAR }, { "watched", L.TRACKER_FILTER_WATCHED },
        { "zone", L.TRACKER_FILTER_ZONE }, { "all", L.TRACKER_FILTER_ALL },
    }, g3, s3, { labelW = 0, enabled = TrackerOn })
    K.Slider(b, L.OPT_TRACKER_ALPHA, 0, 100, 5, function(v) return ("%d %%"):format(v) end,
        function() return math.floor((tonumber(ns.db.options.trackerAlpha) or 0.7) * 100 + 0.5) end,
        function(v)
            ns.db.options.trackerAlpha = v / 100
            if TR() then TR().Repaint() end
        end, { labelW = 110, enabled = TrackerOn })
    K.Slider(b, L.OPT_TRACKER_SCALE, 80, 150, 5, function(v) return ("%d %%"):format(v) end,
        function() return math.floor((tonumber(ns.db.options.trackerScale) or 1) * 100 + 0.5) end,
        function(v)
            ns.db.options.trackerScale = v / 100
            if TR() then TR().Rescale() end
        end, { labelW = 110, enabled = TrackerOn })
    K.OptRow(b, "trackerParty", L.OPT_TRACKER_PARTY, L.OPT_TRACKER_PARTY_TIP, { enabled = TrackerOn })
    local g4, s4 = K.Opt("trackerCombatMode")
    K.Text(b, L.OPT_TRACKER_COMBAT)
    K.Stepper(b, "", {
        { "fold", L.TRACKER_COMBAT_FOLD }, { "show", L.TRACKER_COMBAT_SHOW }, { "hide", L.TRACKER_COMBAT_HIDE },
    }, g4, s4, { labelW = 0, enabled = TrackerOn, after = function(v) ns.db.options.trackerCombat = v == "hide" end })
    K.OptRow(b, "trackerLock", L.OPT_TRACKER_LOCK, L.OPT_TRACKER_LOCK_TIP, { enabled = TrackerOn })
    K.Section(b, L.SET_TRACKER_ITEMS)
    K.OptRow(b, "trackerItems", L.OPT_TRACKER_ITEMS, L.OPT_TRACKER_ITEMS_TIP, { enabled = TrackerOn })
    local g5, s5 = K.Opt("trackerItemsSide")
    K.Text(b, L.OPT_TRACKER_ITEMS_SIDE)
    K.Stepper(b, "", {
        { "center", L.TRACKER_ITEMS_CENTER }, { "left", L.TRACKER_ITEMS_LEFT }, { "right", L.TRACKER_ITEMS_RIGHT },
    }, g5, s5, { labelW = 0, enabled = TrackerOn })
    K.Button(b, L.OPT_TRACKER_RESET, nil, function() if TR() then TR().ResetPosition() end end)
    local unhide = K.Button(b, "", nil, function() if TR() then TR().UnhideAll() end end)
    ctx.Add(function()
        local n = TR() and TR().NumHidden() or 0
        unhide:SetText(L.OPT_TRACKER_UNHIDE:format(n))
        unhide:SetEnabled(n > 0)
    end)
    -- (les autres suivis : celui d'EllesmereUI, celui de Questie)
    K.Section(b, L.SET_TRACKER_OTHER)
    local rival = K.Text(b, L.TRACKER_RIVAL_NONE)
    local use = K.Button(b, L.TRACKER_RIVAL_USE, nil, function()
        if not TR() then return end
        if TR().reload then
            ReloadUI()
            return
        end
        TR().UseOurs()
        ctx.Refresh()
    end, "red")
    ctx.Add(function()
        local who = TR() and TR().Rival()
        rival:SetText(who == "ellesmere" and L.TRACKER_RIVAL_ELLESMERE or who == "questie" and L.TRACKER_RIVAL_QUESTIE
            or L.TRACKER_RIVAL_NONE)
        use:SetShown(who ~= nil)
        use:SetText(TR() and TR().reload and L.TRACKER_RIVAL_RELOAD or L.TRACKER_RIVAL_USE)
    end)
    K.Done(b)

    -- (3) Groupe et partage
    local c = K.Panel(ctx, page, 2 * (colW + GAP), UI.PAGE_TOP, width - 2 * (colW + GAP), h, true)
    K.Section(c, L.SET_GROUP)
    K.OptRow(c, "travelShare", L.OPT_TRAVEL_SHARE, L.OPT_TRAVEL_SHARE_TIP)
    K.OptRow(c, "travelShareChat", L.OPT_TRAVEL_SHARE_CHAT, L.OPT_TRAVEL_SHARE_CHAT_TIP)
    local function MapGet(key) return function() return ns.Map.Settings.Get(key) end end
    local function MapSet(key) return function(v) ns.Map.Settings.Set(key, v) ns.Map.Settings.Refresh() end end
    K.Row(c, L.OPT_MAP_PINS_SEND, L.OPT_MAP_PINS_SEND_TIP, MapGet("pinsShareGroup"), MapSet("pinsShareGroup"))
    K.Row(c, L.OPT_MAP_PINS_ADD, L.OPT_MAP_PINS_ADD_TIP, MapGet("pinsGroupAdd"), MapSet("pinsGroupAdd"), {
        enabled = function() return ns.Map.Settings.Get("pinsShared") ~= false end })
    K.Done(c)
end

---------------------------------------------------------------------------
-- Objectifs : le module Guide, Questie, tes objectifs
---------------------------------------------------------------------------
function UI.BuildGoalsPage(page, width, onRefresh)
    local ctx = K.Context(onRefresh)
    UI.PageIntro(page, L.GOALS_PAGE_DESC)
    local h = PanelH(page)
    local half = math.floor((width - GAP) / 2)
    local MO = ns.Modules
    local pending = false

    -- (1) Le module Guide
    local a = K.Panel(ctx, page, 0, UI.PAGE_TOP, half, h)
    K.Section(a, L.SET_GUIDE_MODULE)
    local well = UI.Well(a.parent)
    well:SetPoint("TOPLEFT", a.parent, "TOPLEFT", a.x, a.y)
    well:SetWidth(a.w)
    local state = UI.Text(well, "GameFontHighlight")
    state:SetPoint("TOPLEFT", 10, -8)
    local toggle = UI.Button(well, "", 160, 24, "grey")
    toggle:SetPoint("TOPRIGHT", -8, -6)
    state:SetPoint("RIGHT", toggle, "LEFT", -8, 0)
    state:SetJustifyH("LEFT")
    local about = UI.DimText(well, L.GUIDE_MODULE_TIP)
    about:SetPoint("TOPLEFT", 10, -36)
    about:SetWidth(a.w - 20)
    about:SetJustifyH("LEFT")
    local wh = 36 + math.ceil(about:GetStringHeight() or 24) + 10
    well:SetHeight(wh)
    a.y = a.y - wh - 6
    toggle:SetScript("OnClick", function()
        local on = MO.State("guide") ~= "on" and MO.State("guide") ~= "next"
        pending = MO.SetEnabled("guide", on)
        ctx.Refresh()
    end)
    -- (à recharger : une ligne d'or, et le bouton)
    local later = UI.Text(a.parent, "GameFontNormalSmall", L.GUIDE_MODULE_LATER)
    later:SetPoint("TOPLEFT", a.parent, "TOPLEFT", a.x + 4, a.y - 6)
    later:SetWidth(a.w - 170)
    later:SetJustifyH("LEFT")
    local reload = UI.Button(a.parent, L.GUIDE_MODULE_RELOAD, 150, 24)
    reload:SetPoint("TOPRIGHT", a.parent, "TOPLEFT", a.x + a.w, a.y)
    reload:SetScript("OnClick", function() ReloadUI() end)
    a.y = a.y - 32
    ctx.Add(function()
        local s = MO.State("guide")
        local key = ({ on = "GUIDE_MODULE_ON", next = "GUIDE_MODULE_NEXT", off = "GUIDE_MODULE_OFF",
            missing = "GUIDE_MODULE_MISSING" })[s]
        local color = (s == "on" and "|cff40ff40") or (s == "next" and "|cffffd100") or "|cffff7060"
        state:SetText(L.GUIDE_MODULE_STATE:format(color .. L[key] .. "|r"))
        toggle:SetShown(s ~= "missing")
        toggle:SetText((s == "on" or s == "next") and L.GUIDE_MODULE_CUT or L.GUIDE_MODULE_PUT)
        reload:SetShown(pending)
        later:SetShown(pending)
    end)

    -- (2) Questie : ce qu'il ajoute ; l'addon n'en a pas besoin
    K.Section(a, L.SET_QUESTIE)
    local qwell = UI.Well(a.parent)
    qwell:SetPoint("TOPLEFT", a.parent, "TOPLEFT", a.x, a.y)
    qwell:SetWidth(a.w)
    local dot = UI.Disc(qwell, 10, "ARTWORK")
    dot:ClearAllPoints()
    dot:SetPoint("TOPLEFT", 10, -12)
    local qTitle = UI.Text(qwell, "GameFontHighlight")
    qTitle:SetPoint("TOPLEFT", 28, -8)
    local qHelp = UI.DimText(qwell, "")
    qHelp:SetPoint("TOPLEFT", qTitle, "BOTTOMLEFT", 0, -3)
    qHelp:SetWidth(a.w - 38)
    qHelp:SetJustifyH("LEFT")
    qwell:SetHeight(60)
    a.y = a.y - 66
    local rows = {}
    for i, key in ipairs({ "QUESTIE_ROW_ICONS", "QUESTIE_ROW_SOURCE" }) do
        local mark = UI.Text(a.parent, "GameFontHighlight")
        mark:SetPoint("TOPLEFT", a.parent, "TOPLEFT", a.x + 6, a.y - 4)
        local text = UI.Text(a.parent, "GameFontHighlight", L[key])
        text:SetPoint("TOPLEFT", a.parent, "TOPLEFT", a.x + 26, a.y - 4)
        text:SetWidth(a.w - 110)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
        local side = UI.DimText(a.parent, "")
        side:SetPoint("TOPRIGHT", a.parent, "TOPLEFT", a.x + a.w - 4, a.y - 4)
        rows[i] = { mark = mark, text = text, side = side }
        a.y = a.y - 24
    end
    ctx.Add(function()
        local on = _G.Questie ~= nil
        if on then dot:SetColorTexture(GOOD[1], GOOD[2], GOOD[3], 1) else dot:SetColorTexture(BAD[1], BAD[2], BAD[3], 1) end
        qTitle:SetText(on and L.QUESTIE_ON or L.QUESTIE_OFF)
        qHelp:SetText(on and L.QUESTIE_ON_TIP or L.QUESTIE_OFF_TIP)
        qwell:SetHeight(8 + math.ceil(qTitle:GetStringHeight() or 14) + 3 + math.ceil(qHelp:GetStringHeight() or 24) + 8)
        for _, r in ipairs(rows) do
            r.mark:SetText(on and "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t" or "·")
            if on then r.text:SetTextColor(1, 1, 1) else r.text:SetTextColor(UI.RGB("textDim")) end
            r.side:SetText(on and "" or L.QUESTIE_HIDDEN)
        end
    end)
    local foot = UI.DimText(a.parent, L.GOALS_FOOT)
    UI.OnTheme(foot, function() foot:SetTextColor(UI.RGB("textFaint")) end)
    foot:SetPoint("BOTTOMLEFT", a.parent, "BOTTOMLEFT", a.x + 2, 12)
    foot:SetWidth(a.w - 4)
    foot:SetJustifyH("LEFT")

    -- (3) Tes objectifs : leur état ; « Régler › » ouvre leur écran sans les changer
    local b = K.Panel(ctx, page, half + GAP, UI.PAGE_TOP, width - half - GAP, h)
    K.Section(b, L.GOAL_PICK_TITLE)
    local tip = K.Text(b, "")
    local lines = {}
    local G = ns.Goals
    local GP = ns.GoalPicker
    for i = 1, 6 do
        local r = UI.Well(b.parent)
        r:SetPoint("TOPLEFT", b.parent, "TOPLEFT", b.x, b.y)
        r:SetWidth(b.w)
        r:SetHeight(44)
        r.mark = GP and GP.Mark(r, 26, true) or CreateFrame("Frame", nil, r)
        r.mark:SetPoint("LEFT", 8, 0)
        r.name = UI.Text(r, "GameFontHighlight")
        r.name:SetPoint("TOPLEFT", 44, -7)
        r.state = UI.DimText(r, "")
        r.state:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
        r.set = UI.Button(r, L.GOAL_SETTINGS, 100, 24, "grey")
        r.set:SetPoint("RIGHT", -8, 0)
        r.name:SetPoint("RIGHT", r.set, "LEFT", -8, 0)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.state:SetPoint("RIGHT", r.set, "LEFT", -8, 0)
        r.state:SetJustifyH("LEFT")
        r.state:SetWordWrap(false)
        r.set:SetScript("OnClick", function(self)
            if not (self.key and G) then return end
            local MF = ns.UI
            if MF.Hide then MF.Hide() end
            G.OpenSettings(self.key)
        end)
        lines[i] = r
        b.y = b.y - 48
    end
    b.y = -(h - 44)
    local gs, ss = K.Opt("goalStart")
    K.Stepper(b, L.GOALS_START, { { "last", L.GOALS_START_LAST }, { "none", L.GOALS_START_NONE } }, gs, ss, { labelW = 140 })
    ctx.Add(function()
        local key1 = GetBindingKey and GetBindingKey("MYMAPISRICH_GOAL")
        tip:SetText(L.GOALS_LIST_TIP:format(key1 and (GetBindingText and GetBindingText(key1) or key1) or L.KEY_NONE))
        local keys = GP and GP.Keys() or {}
        local active = G and G.Active()
        for i, r in ipairs(lines) do
            local key = keys[i]
            r:SetShown(key ~= nil)
            if key then
                r.set.key = key
                if r.mark.Set then r.mark:Set(key) end
                local cr, cg, cb = G.Color(key)
                r.name:SetText(G.Name(key) .. (key == active and ("  |cff40ff40· " .. L.GOALS_ACTIVE .. "|r") or ""))
                r.name:SetTextColor(cr, cg, cb)
                local ok, st = pcall(G.Status, key)
                r.state:SetText(ok and st or "")
                local has = key ~= "none"
                r.set:SetEnabled(has)
                r.set:SetText(has and L.GOAL_SETTINGS or "—")
            end
        end
    end)
end

---------------------------------------------------------------------------
-- Manette et touches
---------------------------------------------------------------------------
local ACTION = "MYMAPISRICH_GOAL"
local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true, UNKNOWN = true }

-- Les touches de « Objectif » : la première, ou nil
local function GoalKey()
    return GetBindingKey and GetBindingKey(ACTION) or nil
end

-- Poser une touche sur « Objectif » (hors combat ; les anciennes s'en vont)
local function Bind(combo)
    if InCombatLockdown() or not (SetBinding and SaveBindings) then return false end
    local old = { GetBindingKey(ACTION) }
    for _, k in ipairs(old) do SetBinding(k) end
    if combo then SetBinding(combo, ACTION) end
    SaveBindings(GetCurrentBindingSet and GetCurrentBindingSet() or 1)
    return true
end

-- Ce qu'une touche fait déjà dans le jeu (son nom lisible), ou nil
local function UsedBy(combo)
    local action = GetBindingAction and GetBindingAction(combo)
    if not action or action == "" or action == ACTION then return nil end
    return _G["BINDING_NAME_" .. action] or action
end

function UI.BuildPadPage(page, width, onRefresh)
    local ctx = K.Context(onRefresh)
    UI.PageIntro(page, L.PAD_PAGE_DESC, 230)
    local test = UI.PageButton(page, L.PAD_TEST, 210)
    test:SetScript("OnClick", function() if ns.Diag then ns.Diag.Test() end end)
    local h = PanelH(page)
    local half = math.floor((width - GAP) / 2)

    -- (1) La manette sur la carte
    local a = K.Panel(ctx, page, 0, UI.PAGE_TOP, half, h, true)
    K.Section(a, L.SET_MAP)
    K.OptRow(a, "enabled", L.OPT_ENABLED, L.OPT_ENABLED_TIP)
    K.OptRow(a, "magnet", L.OPT_MAGNET, L.OPT_MAGNET_TIP)
    K.OptRow(a, "hints", L.OPT_HINTS, L.OPT_HINTS_TIP)
    K.OptRow(a, "mapCamera", L.OPT_MAP_CAMERA, L.OPT_MAP_CAMERA_TIP)
    local g1, s1 = K.Opt("magnetRadius")
    K.Stepper(a, L.OPT_MAGNET_RADIUS, { { 16, L.OPT_MAGNET_SMALL }, { 24, L.OPT_MAGNET_MEDIUM }, { 36, L.OPT_MAGNET_LARGE } },
        g1, s1, { labelW = 180, enabled = function() return ns.db.options.magnet end })
    local g2, s2 = K.Opt("glyphs")
    K.Stepper(a, L.OPT_GLYPHS, { { "auto", L.OPT_AUTO }, { "xbox", "Xbox" }, { "ps", "PlayStation" } }, g2, s2, { labelW = 180 })
    local g3, s3 = K.Opt("keyboard")
    K.Stepper(a, L.OPT_KEYBOARD, { { "auto", L.OPT_AUTO }, { "azerty", "AZERTY" }, { "qwerty", "QWERTY" } }, g3, s3,
        { labelW = 180 })

    -- (2) Tes touches : « Objectif », choisie au clavier
    K.Section(a, L.SET_KEYS)
    local cap = UI.Button(a.parent, "", 70, 34, "grey")
    cap:SetPoint("TOPLEFT", a.parent, "TOPLEFT", a.x, a.y)
    local name = UI.Text(a.parent, "GameFontHighlight", L.BINDING_GOAL)
    name:SetPoint("TOPLEFT", cap, "TOPRIGHT", 10, -2)
    local sub = UI.DimText(a.parent, "")
    sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -3)
    sub:SetWidth(a.w - 80 - 90)
    sub:SetJustifyH("LEFT")
    local replace = UI.Button(a.parent, L.KEY_REPLACE, 84, 22, "grey")
    replace:SetPoint("TOPRIGHT", a.parent, "TOPLEFT", a.x + a.w, a.y - 6)
    local clear = UI.Button(a.parent, L.KEY_CLEAR, 84, 22, "grey")
    clear:SetPoint("TOPRIGHT", a.parent, "TOPLEFT", a.x + a.w, a.y - 6)
    a.y = a.y - 44
    K.Text(a, L.KEYS_PAD_NOTE, true)
    K.Done(a)

    local listening, conflict = false, nil
    local catcher = CreateFrame("Frame", nil, UIParent)
    catcher:Hide()
    local function Stop()
        listening = false
        catcher:EnableKeyboard(false)
        catcher:Hide()
        ctx.Refresh()
    end
    local function Apply(combo)
        if InCombatLockdown() then
            ns.Print(L.KEY_COMBAT)
            return
        end
        Bind(combo)
        conflict = nil
        ctx.Refresh()
    end
    catcher:SetScript("OnKeyDown", function(self, key)
        if MODIFIERS[key] then return end
        if key == "ESCAPE" then
            Stop()
            return
        end
        local combo = key
        if IsShiftKeyDown() then combo = "SHIFT-" .. combo end
        if IsControlKeyDown() then combo = "CTRL-" .. combo end
        if IsAltKeyDown() then combo = "ALT-" .. combo end
        Stop()
        if UsedBy(combo) then
            conflict = combo
            ctx.Refresh()
        else
            Apply(combo)
        end
    end)
    cap:SetScript("OnClick", function()
        if InCombatLockdown() then
            ns.Print(L.KEY_COMBAT)
            return
        end
        conflict = nil
        listening = true
        catcher:Show()
        catcher:EnableKeyboard(true)
        if catcher.SetPropagateKeyboardInput then catcher:SetPropagateKeyboardInput(false) end
        ctx.Refresh()
    end)
    replace:SetScript("OnClick", function() if conflict then Apply(conflict) end end)
    clear:SetScript("OnClick", function() Apply(nil) end)
    ctx.Add(function()
        local key = GoalKey()
        if listening then
            cap:SetText("…")
            sub:SetText(L.KEY_LISTEN)
        elseif conflict then
            cap:SetText(GetBindingText and GetBindingText(conflict) or conflict)
            sub:SetText(L.KEY_USED:format(GetBindingText and GetBindingText(conflict) or conflict, UsedBy(conflict) or ""))
        else
            cap:SetText(key and (GetBindingText and GetBindingText(key) or key) or "—")
            sub:SetText(key and L.KEY_GOAL_TIP or L.KEY_EMPTY)
        end
        replace:SetShown(conflict ~= nil and not listening)
        clear:SetShown(conflict == nil and key ~= nil and not listening)
    end)

    -- (3) Les boutons sur la carte (ceux de Pad/MapNav.lua)
    local b = K.Panel(ctx, page, half + GAP, UI.PAGE_TOP, width - half - GAP, h)
    K.Section(b, L.SET_PAD_BUTTONS)
    local MAP = {
        { { "PAD1" }, "PADMAP_A" }, { { "PADBACK" }, "PADMAP_VIEW" }, { { "PAD4" }, "PADMAP_Y" },
        { { "PADRSTICK" }, "PADMAP_R3" }, { { "PAD3" }, "PADMAP_X" }, { { "PADLSHOULDER" }, "PADMAP_LB" },
        { { "PADRSHOULDER" }, "PADMAP_RB" }, { { "PADLTRIGGER", "PADRTRIGGER" }, "PADMAP_LTRT" },
        { { "RSTICK" }, "PADMAP_RS" }, { { "PAD2" }, "PADMAP_B" },
    }
    for i, m in ipairs(MAP) do
        local row = CreateFrame("Frame", nil, b.parent)
        row:SetPoint("TOPLEFT", b.parent, "TOPLEFT", b.x, b.y)
        row:SetSize(b.w, 30)
        if i % 2 == 0 then
            local bg = row:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(1, 1, 1, 0.03)
        end
        local x = 8
        for _, key in ipairs(m[1]) do
            local g = UI.CreateGlyph(row, 22)
            g:SetPoint("LEFT", x, 0)
            g:SetKey(key)
            x = x + 26
        end
        local t = UI.Text(row, "GameFontHighlight", L[m[2]])
        t:SetPoint("LEFT", 70, 0)
        t:SetPoint("RIGHT", -6, 0)
        t:SetJustifyH("LEFT")
        t:SetWordWrap(false)
        b.y = b.y - 32
    end
    b.y = b.y - 6
    K.Text(b, L.PADMAP_RULE, true)
end
