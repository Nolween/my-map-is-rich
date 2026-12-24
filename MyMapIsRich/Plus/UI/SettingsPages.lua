-- Les réglages de /mmir : le petit jeu de pièces que partagent les sujets
-- (UI/MapPage.lua, ici, UI/SettingsNav.lua) :
--   K.Panel     un panneau de la page, qui défile s'il le faut
--   K.Section   un titre
--   K.Row       une case en retrait : la case à cocher, le réglage, son aide
--               en gris dessous (toute la ligne se clique)
--   K.Check     une case simple (les grilles)
--   K.Stepper   un choix entre plusieurs : son nom en or, « < valeur > »
--   K.Slider    un curseur : son nom en or, la barre, la valeur
--   K.Text, K.Button
--   K.Rubric    un sujet de Réglages (sa famille, son nom, sa phrase, ce qu'il
--               construit ; ses clés, pour le point « modifié » et ses
--               « Réglages d'origine »)
--   K.Next      la suite du sujet dans sa deuxième colonne
-- Depuis la 3.4.0 (maquettes « Réglages repensés », page 9b du canevas), la
-- catégorie Réglages de la fenêtre (UI/MainFrame.lua) s'ouvre sur « Que veux-tu
-- régler ? » (UI/SettingsNav.lua) : cinq familles, chacune une liste de sujets
-- et la page du sujet choisi. Règle (CHARTE.md) : un réglage a une page, et des
-- portes. Tout passe par ns.db.options ou ns.Map.Settings ; un changement envoie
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
K.Enable = Enable

-- Une case en retrait : la case à cocher, le réglage, son aide dessous
-- opts : enabled() (grisé sinon), after(on) (après le changement) ;
-- icon : une icône devant le libellé (une texture) ; tip : l'aide en info-bulle
-- plutôt que dessous (2.8.1, la rubrique La minimap : moins de texte)
local ROW_ICON = 20
function K.Row(c, label, help, get, set, opts)
    opts = opts or {}
    if c.sink then c.sink(label) end
    local w = UI.Well(c.parent)
    w:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x, c.y)
    w:SetWidth(c.w)
    local cb = UI.Check(w, "")
    cb:SetPoint("TOPLEFT", 4, -4)
    local left = 32
    if opts.icon then
        local ic = w:CreateTexture(nil, "ARTWORK")
        ic:SetSize(ROW_ICON, ROW_ICON)
        ic:SetPoint("TOPLEFT", left, -6)
        ic:SetTexture(opts.icon)
        if opts.icon:find("Interface\\Icons\\", 1, true) then ic:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        left = left + ROW_ICON + 8
    end
    local title = UI.Text(w, "GameFontHighlight", label)
    title:SetPoint("TOPLEFT", left, -8)
    title:SetWidth(c.w - left - 10)
    title:SetJustifyH("LEFT")
    local h = 8 + math.ceil(title:GetStringHeight() or 14)
    if opts.tip then
        if help and help ~= "" then UI.Tip(cb, label, help) end
        help = nil
    end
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
    if c.sink then c.sink(label) end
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
-- choices : { { valeur, texte }, ... } ; opts : labelW, boxW, enabled(),
-- after(v), tip (l'info-bulle des flèches), unknown (le texte d'une valeur
-- hors de la liste : « Personnalisée » pour le style de la carte)
function K.Stepper(c, label, choices, get, set, opts)
    opts = opts or {}
    if c.sink and label ~= "" then c.sink(label) end
    local labelW = opts.labelW or 150
    local fs = UI.Text(c.parent, "GameFontNormal", label)
    fs:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x + 4, c.y - 6)
    fs:SetWidth(math.max(1, labelW - 8))
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    fs:SetShown(labelW > 0)
    local boxW = math.min(opts.boxW or 240, c.w - labelW)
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
    -- (0 : une valeur hors de la liste)
    local function At()
        local now = get()
        for i, ch in ipairs(choices) do if ch[1] == now then return i end end
        return opts.unknown and 0 or 1
    end
    local function Show()
        local i = At()
        val:SetText(i == 0 and opts.unknown or choices[i][2])
        if opts.enabled then
            local on = opts.enabled() and true or false
            Enable(prev, on)
            Enable(nxt, on)
            fs:SetAlpha(on and 1 or 0.45)
            box:SetAlpha(on and 1 or 0.45)
        end
    end
    local function Go(dir)
        local i = At()
        if i == 0 then i = dir > 0 and 0 or #choices + 1 end
        local v = choices[(i - 1 + dir) % #choices + 1][1]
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
    if c.sink and label ~= "" then c.sink(label) end
    local labelW = opts.labelW or 150
    local fs = UI.Text(c.parent, "GameFontNormal", label)
    fs:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x + 4, c.y - 4)
    fs:SetWidth(math.max(1, labelW - 8))
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    fs:SetShown(labelW > 0)
    local s = UI.Slider(c.parent, opts.barW or (c.w - labelW - 64), lo, hi, step, function(v) set(v) end, format)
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
    if c.sink and text ~= "" then c.sink(text) end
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
-- Les rubriques de l'onglet Réglages : K.Rubric{ id, order, label, intro,
-- icon, build = function(c) } (label, intro : des clés L). Elles sont
-- construites à la première ouverture de la fenêtre, tous les fichiers chargés.
---------------------------------------------------------------------------
K.RUBRICS = {}
function K.Rubric(def)
    K.RUBRICS[#K.RUBRICS + 1] = def
    table.sort(K.RUBRICS, function(a, b) return a.order < b.order end)
end

---------------------------------------------------------------------------
-- La touche « Objectif » (1.16.0) : le joueur la choisit au clavier
-- (SetBinding + SaveBindings, hors combat) ; une touche déjà prise par le
-- jeu demande « Remplacer ». Un bouton de manette ne se capture pas.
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

local function KeyText(key) return GetBindingText and GetBindingText(key) or key end

-- Le choix de la touche : cap (le bouton qui écoute), replace, clear ; say(texte
-- ou nil) dit où il en est (nil : rien à dire). Rend la fonction qui le relit.
local function GoalKeyPicker(ctx, cap, replace, clear, say)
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
    catcher:SetScript("OnKeyDown", function(_, key)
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
    -- (la page ou la fenêtre fermée, ou un combat, pendant l'écoute : le capteur
    -- s'arrête ; sinon, posé sur UIParent, il mangeait la touche suivante, et
    -- elle devenait la touche Objectif si elle était libre)
    cap:HookScript("OnHide", function() if listening then Stop() end end)
    catcher:RegisterEvent("PLAYER_REGEN_DISABLED")
    catcher:SetScript("OnEvent", function() if listening then Stop() end end)
    replace:SetScript("OnClick", function() if conflict then Apply(conflict) end end)
    clear:SetScript("OnClick", function() Apply(nil) end)
    ctx.Add(function()
        local key = GoalKey()
        if listening then
            cap:SetText("…")
            say(L.KEY_LISTEN)
        elseif conflict then
            cap:SetText(KeyText(conflict))
            say(L.KEY_USED:format(KeyText(conflict), UsedBy(conflict) or ""))
        else
            cap:SetText(key and KeyText(key) or "—")
            say(not key and L.KEY_EMPTY or nil)
        end
        replace:SetShown(conflict ~= nil and not listening)
        clear:SetShown(conflict == nil and key ~= nil and not listening)
    end)
end

---------------------------------------------------------------------------
-- Les pièces que les sujets se partagent (3.4.0 ; L'essentiel n'est plus)
---------------------------------------------------------------------------
-- (les styles de la carte, à choisir)
local STYLE_TIPS = { clean = "MAP_STYLE_CLEAN_TIP", balanced = "MAP_STYLE_BALANCED_TIP", full = "MAP_STYLE_FULL_TIP" }

function K.StyleChoices()
    local LY = ns.Layers
    local list = {}
    for _, id in ipairs(LY and LY.STYLES or {}) do list[#list + 1] = { id, LY.StyleName(id) } end
    return list
end

function K.StyleTip(style)
    return L[STYLE_TIPS[style] or "MAP_STYLE_CUSTOM_TIP"]
end

K.GoalKeyPicker = GoalKeyPicker
K.GoalKey = GoalKey
K.KeyText = KeyText

-- Le geste d'un sujet qui se remet (son style, son thème, sa place...)
local function RunReset(r)
    if not r.reset then return end
    local ok, err = pcall(r.reset)
    if not ok and geterrorhandler then geterrorhandler()(err) end
end

-- Tout remettre comme à l'origine : les réglages de l'addon, ceux de la
-- carte et de ses calques (UI/MapPage.lua : K.ResetMap), puis le geste de
-- chaque sujet (le style de la carte, sa taille, le thème, la taille du
-- texte, la Boussole, le bouton de la minimap), et la place du suivi
function K.ResetAll(ctx)
    ns.ResetOptions()
    if K.ResetMap then K.ResetMap() end
    for _, r in ipairs(K.RUBRICS) do RunReset(r) end
    if ns.Tracker and ns.Tracker.ResetPosition then ns.Tracker.ResetPosition() end
    K.Changed(ctx)
end

-- La question avant de tout remettre : le bouton de Réglages, et /mmir reset
-- (3.5.0 : la commande fait la même chose que le bouton)
function K.AskResetAll(ctx)
    UI.Confirm(L.OPT_RESET, L.OPT_RESET_TIP, nil, L.OPT_RESET, function()
        K.ResetAll(ctx)
        if UI.RefreshAll then UI.RefreshAll() end
        ns.Print(L.RESET_DONE)
    end)
end

-- Le nom d'un sujet (sa clé de texte, ou son texte : les calques)
function K.Name(r)
    return r.text or (r.label and L[r.label]) or r.id
end

-- Un sujet a-t-il quelque chose à remettre ?
function K.CanReset(r)
    return (r.keys or r.mapKeys or r.reset) ~= nil
end

-- Le joueur a-t-il changé quelque chose dans ce sujet ? (le point or de la liste)
function K.Modified(r)
    if r.modified then
        local ok, v = pcall(r.modified)
        return ok and v and true or false
    end
    local o = ns.db and ns.db.options
    if o then
        for _, key in ipairs(r.keys or {}) do
            if o[key] ~= ns.OptionDefault(key) then return true end
        end
    end
    local S = ns.Map and ns.Map.Settings
    if S and S.Default then
        for _, key in ipairs(r.mapKeys or {}) do
            if S.Get(key) ~= S.Default(key) then return true end
        end
    end
    return false
end

-- Les réglages d'origine de ce sujet seulement
function K.ResetSubject(r)
    local o = ns.db and ns.db.options
    if o then
        for _, key in ipairs(r.keys or {}) do o[key] = ns.OptionDefault(key) end
    end
    local S = ns.Map and ns.Map.Settings
    if S then
        for _, key in ipairs(r.mapKeys or {}) do S.Set(key, nil) end
        if r.mapKeys then S.Refresh() end
    end
    RunReset(r)
    ns.Fire("OPTIONS")
end

---------------------------------------------------------------------------
-- Un sujet (3.4.0, avant : une rubrique) : sa page dans une famille de Réglages.
-- Son nom et sa phrase en haut, ses réglages en deux colonnes (K.Next passe à la
-- deuxième), ce qui dépasse défile, et « Réglages d'origine de … » au pied.
-- Rend le cadre, son contexte et son défilement.
---------------------------------------------------------------------------
local COL_GAP = 24

-- La suite du sujet, dans sa deuxième colonne
function K.Next(c)
    if not c.col2 then return end
    c.maxY = math.min(c.maxY or 0, c.y)
    c.x, c.y = c.col2, c.y0
    c.col2 = nil
end

function K.BuildSubject(parent, r, width, height, onRefresh)
    local ctx = K.Context(onRefresh)
    local box = UI.Inset(parent)
    box:SetSize(width, height)
    local name = K.Name(r)
    local title = UI.Text(box, "GameFontNormalLarge", name)
    title:SetPoint("TOPLEFT", 18, -16)
    local intro = UI.DimText(box, r.intro and L[r.intro] or "")
    intro:SetPoint("LEFT", title, "RIGHT", 14, 0)
    intro:SetPoint("RIGHT", box, "RIGHT", -18, 0)
    intro:SetJustifyH("LEFT")
    intro:SetWordWrap(false)
    local rule = box:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(1, 0.82, 0, 0.25)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 18, -44)
    rule:SetPoint("TOPRIGHT", -18, -44)
    local canReset = K.CanReset(r)
    local scroll = UI.Scroll(box, nil, 40)
    scroll:SetPoint("TOPLEFT", 14, -56)
    scroll:SetPoint("BOTTOMRIGHT", -26, canReset and 52 or 12)
    local cw = width - 14 - 26 - 4
    scroll.child:SetWidth(cw)
    local colW = math.floor((cw - COL_GAP) / 2)
    r.index = {}
    local c = { ctx = ctx, parent = scroll.child, x = 0, y = -2, w = colW, y0 = -2, col2 = colW + COL_GAP,
        sink = function(label)
            if type(label) == "string" and label ~= "" then r.index[#r.index + 1] = label end
        end }
    local ok, err = pcall(r.build, c)
    if not ok and geterrorhandler then geterrorhandler()(err) end
    scroll.child:SetHeight(math.max(1, -math.min(c.y, c.maxY or 0) + 6))
    if canReset then
        local foot = box:CreateTexture(nil, "ARTWORK")
        foot:SetColorTexture(1, 0.82, 0, 0.15)
        foot:SetHeight(1)
        foot:SetPoint("BOTTOMLEFT", 18, 46)
        foot:SetPoint("BOTTOMRIGHT", -18, 46)
        local reset = UI.Button(box, L.NAV_RESET_SUBJECT:format(name), 360, 24, "grey")
        reset:SetPoint("BOTTOMLEFT", 16, 14)
        reset:SetScript("OnClick", function()
            K.ResetSubject(r)
            ctx.Refresh()
        end)
        UI.Tip(reset, L.NAV_RESET_SUBJECT:format(name), L.NAV_RESET_TIP)
    end
    box:HookScript("OnShow", function()
        scroll:ToTop()
        ctx.Refresh()
    end)
    ctx.Refresh()
    return box, ctx, scroll
end

-- (un texte d'état : « Allumé » ou « Coupé »)
local function OnOff(on) return on and L.NAV_ON or L.NAV_OFF end
K.OnOff = OnOff

---------------------------------------------------------------------------
-- Les sujets de Réglages : K.Rubric{ id, family, order, label, intro, icon,
-- keys (ns.db.options), mapKeys (ns.Map.Settings), reset, modified, state,
-- build = function(c) } (label, intro : des clés L). Les sujets de la carte
-- sont dans UI/MapPage.lua, ceux des calques dans UI/SettingsNav.lua.
---------------------------------------------------------------------------
local I = "Interface\\Icons\\"

-- Famille « Ma carte » : le style
K.Rubric({ id = "style", family = "map", order = 1, label = "MAP_STYLE", intro = "MAP_STYLE_TIP",
    icon = I .. "INV_Misc_Map_01",
    modified = function() return ns.Layers ~= nil and ns.Layers.Style() ~= "balanced" end,
    reset = function() if ns.Layers then ns.Layers.SetStyle("balanced") end end,
    state = function() return ns.Layers and ns.Layers.StyleName(ns.Layers.Style()) end,
    build = function(c)
        local LY = ns.Layers
        K.Stepper(c, L.MAP_STYLE, K.StyleChoices(), function() return LY.Style() end,
            function(v) LY.SetStyle(v) end, { labelW = 200, boxW = 280, unknown = L.MAP_STYLE_CUSTOM })
        local now = K.Text(c, "")
        c.ctx.Add(function() now:SetText(K.StyleTip(LY.Style())) end)
        c.y = c.y - 4
        for _, id in ipairs(LY.STYLES) do
            K.Text(c, LY.StyleName(id) .. ns.SEP .. L[STYLE_TIPS[id]], true)
        end
    end })

-- Famille « Aller quelque part »
K.Rubric({ id = "walk", family = "go", order = 1, label = "NAV_S_WALK", intro = "SET_TRAVEL_DESC",
    icon = I .. "Ability_Rogue_Sprint",
    keys = { "travel", "travelPath", "travelCorpse" },
    reset = function() if ns.Travel and ns.Travel.Restyle then ns.Travel.Restyle() end end,
    state = function()
        local v = ns.db.options.travelPath
        return L[v == "fastest" and "TRAVEL_STYLE_FASTEST" or v == "roads" and "TRAVEL_STYLE_ROADS" or "TRAVEL_STYLE_BALANCED"]
    end,
    build = function(c)
        K.OptRow(c, "travel", L.OPT_TRAVEL, L.OPT_TRAVEL_TIP)
        local g, s = K.Opt("travelPath")
        K.Stepper(c, L.NAV_WALK_STYLE, {
            { "balanced", L.TRAVEL_STYLE_RECOMMENDED:format(L.TRAVEL_STYLE_BALANCED) },
            { "roads", L.TRAVEL_STYLE_ROADS }, { "fastest", L.TRAVEL_STYLE_FASTEST },
        }, g, s, { labelW = 200, boxW = 280, tip = L.OPT_TRAVEL_PATH_TIP,
            after = function() if ns.Travel and ns.Travel.Restyle then ns.Travel.Restyle() end end })
        local desc = K.Text(c, "", true)
        c.ctx.Add(function()
            local v = ns.db.options.travelPath
            desc:SetText(L[v == "fastest" and "TRAVEL_STYLE_FASTEST_DESC" or v == "roads" and "TRAVEL_STYLE_ROADS_DESC"
                or "TRAVEL_STYLE_BALANCED_DESC"])
        end)
        K.Next(c)
        K.OptRow(c, "travelCorpse", L.OPT_TRAVEL_CORPSE, L.OPT_TRAVEL_CORPSE_TIP, {
            after = function(on) if on and ns.Travel then ns.Travel.CheckGhost() end end })
    end })

K.Rubric({ id = "compass", family = "go", order = 2, label = "ESSENTIAL_COMPASS", intro = "ESSENTIAL_COMPASS_DESC",
    icon = I .. "INV_Misc_Spyglass_02",
    -- (compassPos, 3.4.2 : sa place, seule, glissée à la souris ; nil = en haut au centre)
    keys = { "travelArrow", "travelSound", "travelRumble", "compassPos" },
    reset = function() if ns.Compass then ns.Compass.ResetPosition() end end,
    state = function() return OnOff(ns.db.options.travelArrow) end,
    build = function(c)
        K.OptRow(c, "travelArrow", L.ESSENTIAL_COMPASS_CHECK)
        -- (seule, elle se glisse à la souris ; le bouton la remet, à la manette aussi)
        K.Text(c, L.ESSENTIAL_COMPASS_MOVE)
        K.Button(c, L.ESSENTIAL_COMPASS_RESET, nil, function()
            if ns.Compass then ns.Compass.ResetPosition() end
            K.Changed(c.ctx)
        end)
        K.Next(c)
        -- (une case pour le son et la vibration)
        K.Row(c, L.OPT_TRAVEL_SIGNAL, L.OPT_TRAVEL_SIGNAL_TIP,
            function() return ns.db.options.travelSound or ns.db.options.travelRumble end,
            function(on)
                ns.db.options.travelSound = on
                ns.db.options.travelRumble = on
            end)
    end })

K.Rubric({ id = "button", family = "go", order = 3, label = "NAV_S_BUTTON", intro = "NAV_D_BUTTON",
    icon = I .. "Ability_Hunter_Pathfinding",
    keys = { "travelButton", "travelAlerts" },
    state = function() return OnOff(ns.db.options.travelButton) end,
    build = function(c)
        K.OptRow(c, "travelButton", L.OPT_TRAVEL_BUTTON, L.OPT_TRAVEL_BUTTON_TIP)
        K.Next(c)
        K.OptRow(c, "travelAlerts", L.OPT_TRAVEL_ALERTS, L.OPT_TRAVEL_ALERTS_TIP)
    end })

-- Famille « Mes quêtes et objectifs »
K.Rubric({ id = "tracker", family = "quests", order = 1, label = "SET_TRACKER", intro = "SET_TRACKER_DESC",
    icon = I .. "INV_Misc_Book_08",
    keys = { "tracker", "trackerItems", "trackerCombatMode", "trackerCombat", "trackerWidth", "trackerHeight" },
    reset = function() if ns.Tracker and ns.Tracker.Dirty then ns.Tracker.Dirty() end end,
    state = function() return OnOff(ns.db.options.tracker) end,
    build = function(c)
        local function TR() return ns.Tracker end
        local function TrackerOn() return ns.db.options.tracker end
        -- (le suivi lui-même ; grisé avec l'objectif Aucun, qui rend le suivi du jeu)
        K.OptRow(c, "tracker", L.ESSENTIAL_TRACKER_CHECK, L.ESSENTIAL_TRACKER_DESC, {
            enabled = function() return not (ns.Goals and ns.Goals.Active() == "none") end })
        -- (les objets de quête en face des quêtes ; les boutons posés au milieu de
        -- l'écran, objet et cible, sont retirés en 3.4.1)
        K.OptRow(c, "trackerItems", L.OPT_TRACKER_ITEMS, L.OPT_TRACKER_ITEMS_TIP, { enabled = TrackerOn })
        local g, s = K.Opt("trackerCombatMode")
        K.Stepper(c, L.OPT_TRACKER_COMBAT, {
            { "show", L.TRACKER_COMBAT_SHOW }, { "fold", L.TRACKER_COMBAT_FOLD }, { "hide", L.TRACKER_COMBAT_HIDE },
        }, g, s, { labelW = 200, enabled = TrackerOn, after = function(v) ns.db.options.trackerCombat = v == "hide" end })
        K.Next(c)
        -- (2.7.1 : sa largeur, en part de celle d'origine ; à la souris, la
        -- poignée de son bord gauche fait de même)
        local base = TR() and TR().WIDTH or 276
        local lo, hi = TR() and TR().WIDTH_MIN or 200, TR() and TR().WIDTH_MAX or 700
        local width = K.Slider(c, L.OPT_TRACKER_WIDTH, lo, hi, 4,
            function(v) return ("%d%%"):format(math.floor(v / base * 100 + 0.5)) end,
            function() return TR() and TR().Width() or base end,
            function(v)
                ns.db.options.trackerWidth = v
                if TR() then TR().Dirty() end
            end, { labelW = 200, enabled = TrackerOn })
        if width then UI.Tip(width, L.OPT_TRACKER_WIDTH, L.OPT_TRACKER_WIDTH_TIP) end
        -- (3.3.4 : sa hauteur au plus, en part de l'écran ; 0 = automatique ; à la souris,
        -- la poignée de son bord bas fait de même)
        local function ScreenH() return TR() and TR().ScreenHeight() or 1080 end
        local height = K.Slider(c, L.OPT_TRACKER_HEIGHT, 0, 100, 5,
            function(v) return v <= 0 and L.OPT_AUTO or ("%d%%"):format(v) end,
            function()
                local h = TR() and TR().Height()
                return h and math.floor(h / ScreenH() * 100 + 0.5) or 0
            end,
            function(v)
                ns.db.options.trackerHeight = v > 0 and math.floor(v / 100 * ScreenH() + 0.5) or nil
                if TR() then TR().Dirty() end
            end, { labelW = 200, enabled = TrackerOn })
        if height then UI.Tip(height, L.OPT_TRACKER_HEIGHT, L.OPT_TRACKER_HEIGHT_TIP) end
        c.y = c.y - 6
        local half = math.floor((c.w - 6) / 2)
        local reset = UI.Button(c.parent, L.OPT_TRACKER_RESET, half, 24, "grey")
        reset:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x, c.y)
        reset:SetScript("OnClick", function()
            if TR() then TR().ResetPosition() end
            K.Changed(c.ctx)   -- (la largeur aussi : le curseur la reprend)
        end)
        local unhide = UI.Button(c.parent, "", half, 24, "grey")
        unhide:SetPoint("LEFT", reset, "RIGHT", 6, 0)
        unhide:SetScript("OnClick", function() if TR() then TR().UnhideAll() end end)
        c.ctx.Add(function()
            local n = TR() and TR().NumHidden() or 0
            unhide:SetText(L.OPT_TRACKER_UNHIDE:format(n))
            unhide:SetEnabled(n > 0)
        end)
        if c.sink then c.sink(L.OPT_TRACKER_RESET) end
        c.y = c.y - 32
        -- (les autres suivis : celui d'EllesmereUI, celui de Questie ; rien s'il n'y en a pas)
        local rival = K.Text(c, "")
        rival:SetHeight(28)
        local use = K.Button(c, L.TRACKER_RIVAL_USE, nil, function()
            if not TR() then return end
            if TR().reload then
                ReloadUI()
                return
            end
            TR().UseOurs()
            c.ctx.Refresh()
        end, "red")
        c.ctx.Add(function()
            local who = TR() and TR().Rival()
            rival:SetText(who == "ellesmere" and L.TRACKER_RIVAL_ELLESMERE or who == "questie" and L.TRACKER_RIVAL_QUESTIE or "")
            rival:SetShown(who ~= nil)
            use:SetShown(who ~= nil)
            use:SetText(TR() and TR().reload and L.TRACKER_RIVAL_RELOAD or L.TRACKER_RIVAL_USE)
        end)
    end })

K.Rubric({ id = "climb", family = "quests", order = 2, label = "NAV_S_CLIMB", intro = "NAV_D_CLIMB",
    icon = I .. "Ability_Hunter_Pathfinding",
    keys = { "goalStart", "questElites" },
    build = function(c)
        local gs, ss = K.Opt("goalStart")
        K.Stepper(c, L.GOALS_START, { { "last", L.GOALS_START_LAST }, { "none", L.GOALS_START_NONE } }, gs, ss, { labelW = 200 })
        c.y = c.y - 4
        -- (2.6.3) Les quêtes élites, pour la montée de niveau (le Guide, les « ! ») ;
        -- aussi dans l'écran Niveau du Guide
        K.OptRow(c, "questElites", L.GOALS_ELITES, L.GOALS_ELITES_TIP)
        K.Next(c)
        -- (3.1.0) Métiers : J'achète ou Je récolte, le choix de l'écran Métiers
        -- (par personnage), si le module est chargé
        local CG = ns.CraftGoal
        if CG and CG.Wallet and CG.SetWallet then
            K.Stepper(c, L.SET_CRAFT_WALLET, { { "buy", L.CRAFT_WALLET_BUY }, { "gather", L.CRAFT_WALLET_GATHER } },
                function() return CG.Wallet() end,
                function(v) CG.SetWallet(v) end, { labelW = 200 })
        else
            K.Text(c, L.NAV_NO_CRAFT, true)
        end
    end })

-- Objectifs : les modules (3.0.0 : les six, un par ligne) et Questie
local MODULE_COLORS = { on = "|cff40ff40", next = "|cffffd100" }

-- (le nom du module dans la liste des AddOns : « My Map Is Rich - Donjons »)
local function ModuleTitle(folder)
    local meta = C_AddOns and C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata
    local ok, title = pcall(meta, folder, "Title")
    return ok and type(title) == "string" and title or folder
end

K.Rubric({ id = "modules", family = "quests", order = 3, label = "SET_MODULES", intro = "SET_GOALS_DESC",
    icon = I .. "Trade_Engineering",
    state = function()
        local MO = ns.Modules
        local on, n = 0, 0
        for _, m in ipairs(MO.ORDER) do
            n = n + 1
            if MO.Enabled(m.key) then on = on + 1 end
        end
        return on .. "/" .. n
    end,
    build = function(c)
        local MO = ns.Modules
        -- (1) Les modules : là, coupé, à recharger ; un seul Recharger pour tous
        for _, m in ipairs(MO.ORDER) do
            if c.sink then c.sink(L[m.label]) end
            local well = UI.Well(c.parent)
            well:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x, c.y)
            well:SetSize(c.w, 34)
            local icon = well:CreateTexture(nil, "ARTWORK")
            icon:SetSize(22, 22)
            icon:SetPoint("LEFT", 8, 0)
            icon:SetTexture(m.icon)
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            local state = UI.Text(well, "GameFontHighlight")
            state:SetPoint("LEFT", icon, "RIGHT", 8, 0)
            local toggle = UI.Button(well, "", 150, 24, "grey")
            toggle:SetPoint("RIGHT", -6, 0)
            state:SetPoint("RIGHT", toggle, "LEFT", -8, 0)
            state:SetJustifyH("LEFT")
            state:SetWordWrap(false)
            local function Tip() return L[m.desc] .. "\n\n" .. L.MODULE_TIP:format(ModuleTitle(m.folder)) end
            well:EnableMouse(true)
            UI.Tip(well, L[m.label], Tip)
            UI.Tip(toggle, L[m.label], Tip)
            toggle:SetScript("OnClick", function()
                local s = MO.State(m.key)
                MO.SetEnabled(m.key, s ~= "on" and s ~= "next")
                c.ctx.Refresh()
            end)
            c.ctx.Add(function()
                local s = MO.State(m.key)
                local key = ({ on = "MODULE_ON", next = "MODULE_NEXT", off = "MODULE_OFF", missing = "MODULE_MISSING" })[s]
                -- (chargé, décoché : il part au prochain rechargement)
                if s == "off" and MO.Enabled(m.key) then key = "MODULE_LEAVING" end
                local color = MODULE_COLORS[s] or "|cffff7060"
                state:SetText(L.MODULE_STATE:format(L[m.label], color .. L[key] .. "|r"))
                toggle:SetShown(s ~= "missing")
                toggle:SetText((s == "on" or s == "next") and L.MODULE_CUT or L.MODULE_PUT)
                icon:SetDesaturated(s ~= "on")
            end)
            c.y = c.y - 40
        end
        local reload = K.Button(c, L.MODULE_RELOAD, 220, function() ReloadUI() end, "red")
        c.ctx.Add(function() reload:SetShown(MO.Pending()) end)
        K.Text(c, L.SET_MODULES_NOTE, true)
        K.Next(c)

        -- (2) Questie : ce qu'il ajoute ; l'addon n'en a pas besoin
        if c.sink then c.sink(L.SET_QUESTIE) end
        local qwell = UI.Well(c.parent)
        qwell:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x, c.y)
        qwell:SetSize(c.w, 34)
        local dot = UI.Disc(qwell, 10, "ARTWORK")
        dot:ClearAllPoints()
        dot:SetPoint("LEFT", 12, 0)
        local qTitle = UI.Text(qwell, "GameFontHighlight")
        qTitle:SetPoint("LEFT", 30, 0)
        local qHelp = UI.DimText(qwell, "")
        qHelp:SetPoint("LEFT", qTitle, "RIGHT", 8, 0)
        qHelp:SetPoint("RIGHT", -10, 0)
        qHelp:SetJustifyH("LEFT")
        qHelp:SetWordWrap(false)
        c.ctx.Add(function()
            local on = _G.Questie ~= nil
            if on then dot:SetColorTexture(GOOD[1], GOOD[2], GOOD[3], 1) else dot:SetColorTexture(BAD[1], BAD[2], BAD[3], 1) end
            qTitle:SetText(on and L.QUESTIE_ON or L.QUESTIE_OFF)
            qHelp:SetText(on and L.QUESTIE_ON_TIP or L.QUESTIE_OFF_TIP)
        end)
        -- (son aide en entier, si elle ne tient pas sur la ligne)
        qwell:EnableMouse(true)
        UI.Tip(qwell, L.SET_QUESTIE, function() return _G.Questie and L.QUESTIE_ON_TIP or L.QUESTIE_OFF_TIP end)
        c.y = c.y - 42
    end })

-- Famille « Jouer à plusieurs »
K.Rubric({ id = "share", family = "group", order = 1, label = "NAV_S_SHARE", intro = "SET_GROUP_DESC",
    icon = I .. "Spell_Holy_PrayerOfFortitude",
    keys = { "travelShare" },
    mapKeys = { "pinsShareGroup", "pinsShared", "pinsGroupAdd", "pinsFollowNew" },
    state = function() return OnOff(ns.db.options.travelShare) end,
    build = function(c)
        local function MapGet(key) return function() return ns.Map.Settings.Get(key) ~= false end end
        local function MapSet(key) return function(v) ns.Map.Settings.Set(key, v) ns.Map.Settings.Refresh() end end
        -- (tes destinations et tes épingles vont au groupe ; celles des autres viennent à ta carte)
        K.Row(c, L.ESSENTIAL_GROUP_CHECK, L.ESSENTIAL_GROUP_DESC, function() return ns.db.options.travelShare end,
            function(on)
                ns.db.options.travelShare = on
                ns.Map.Settings.Set("pinsShareGroup", on)
                ns.Map.Settings.Refresh()
            end)
        K.Row(c, L.OPT_MAP_PINS_SHARED, L.OPT_MAP_PINS_SHARED_TIP, MapGet("pinsShared"), MapSet("pinsShared"))
        K.Next(c)
        -- (sans les épingles des autres, celles du groupe n'arrivent pas non plus : Layers/MyPins.lua)
        K.Row(c, L.OPT_MAP_PINS_ADD, L.OPT_MAP_PINS_ADD_TIP, function() return ns.Map.Settings.Get("pinsGroupAdd") end,
            MapSet("pinsGroupAdd"), { enabled = function() return ns.Map.Settings.Get("pinsShared") ~= false end })
        K.Row(c, L.OPT_MAP_PINS_FOLLOW, L.OPT_MAP_PINS_FOLLOW_TIP, MapGet("pinsFollowNew"), MapSet("pinsFollowNew"))
    end })

K.Rubric({ id = "party", family = "group", order = 2, label = "NAV_S_PARTY", intro = "NAV_D_PARTY",
    icon = I .. "INV_Misc_Book_08",
    keys = { "trackerParty" },
    state = function() return OnOff(ns.db.options.trackerParty) end,
    build = function(c)
        K.OptRow(c, "trackerParty", L.OPT_TRACKER_PARTY, L.OPT_TRACKER_PARTY_TIP,
            { enabled = function() return ns.db.options.tracker end })
    end })

-- Famille « Confort et manette »
K.Rubric({ id = "look", family = "comfort", order = 1, label = "NAV_S_LOOK", intro = "NAV_D_LOOK",
    icon = I .. "INV_Misc_Gem_Variety_02",
    keys = { "theme", "textScale", "richFont" },
    reset = function()
        UI.SetTheme(ns.db.options.theme, true)
        if UI.SetTextScale then UI.SetTextScale(ns.db.options.textScale or 1) end
    end,
    state = function() return ("%d%%"):format(math.floor(UI.TextScale() * 100 + 0.5)) end,
    build = function(c)
        -- (la taille du texte, 2.3.6 : tout suit un instant après le dernier cran)
        local size = K.Slider(c, L.OPT_TEXT_SIZE, 0.8, 1.5, 0.05, function(v) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end,
            UI.TextScale, UI.SetTextScale, { labelW = 200, barW = 200 })
        if size then UI.Tip(size, L.OPT_TEXT_SIZE, L.OPT_TEXT_SIZE_TIP) end
        K.Text(c, L.ESSENTIAL_TEXT_DESC, true)
        -- (1.8.0 : la police de Rich UI, Marcellus ; pas de case dans une langue
        -- qu'elle n'écrit pas : UI.Font garde alors la police du jeu)
        if UI.HasRichFont() then K.OptRow(c, "richFont", L.OPT_RICH_FONT, L.OPT_RICH_FONT_TIP) end
        K.Next(c)
        -- (les couleurs : un des sept thèmes de Rich UI, en pastilles, la choisie
        -- cerclée d'or, son nom en info-bulle)
        if c.sink then c.sink(L.ESSENTIAL_THEME) end
        local head = UI.Text(c.parent, "GameFontNormal", L.ESSENTIAL_THEME)
        head:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x + 4, c.y - 4)
        local picker = UI.ThemeSwatches(c.parent, c.x + 4, c.y - 28)
        picker.onRefresh = function(key)
            head:SetText(key and (L.ESSENTIAL_THEME .. "  |cffffffff" .. L[key] .. "|r") or L.ESSENTIAL_THEME)
        end
        c.ctx.Add(picker.Refresh)
        picker.Refresh()
        c.y = c.y - 62
        K.Text(c, L.ESSENTIAL_THEME_DESC, true)
    end })

K.Rubric({ id = "units", family = "comfort", order = 2, label = "NAV_S_UNITS", intro = "NAV_D_UNITS",
    icon = I .. "INV_Misc_Note_01",
    keys = { "distances", "whatsNew" },
    state = function() return ns.db.options.distances == "meters" and L.OPT_DIST_METERS or L.OPT_DIST_YARDS end,
    build = function(c)
        local gd, sd = K.Opt("distances")
        K.Stepper(c, L.OPT_DISTANCES, { { "yards", L.OPT_DIST_YARDS }, { "meters", L.OPT_DIST_METERS } }, gd, sd,
            { labelW = 200 })
        K.Next(c)
        K.OptRow(c, "whatsNew", L.OPT_WHATSNEW, L.OPT_WHATSNEW_TIP)
    end })

-- Manette : l'aimant, la barre d'aide, la caméra, les icônes des boutons
K.Rubric({ id = "pad", family = "comfort", order = 3, label = "SET_PAD", intro = "SET_PAD_DESC",
    icon = I .. "Trade_Engineering",
    keys = { "enabled", "magnet", "hints", "mapCamera", "glyphs" },
    state = function() return OnOff(ns.db.options.enabled) end,
    build = function(c)
        K.OptRow(c, "enabled", L.OPT_ENABLED)
        K.OptRow(c, "magnet", L.OPT_MAGNET, L.OPT_MAGNET_TIP)
        K.OptRow(c, "hints", L.OPT_HINTS, L.OPT_HINTS_TIP)
        K.Next(c)
        K.OptRow(c, "mapCamera", L.OPT_MAP_CAMERA, L.OPT_MAP_CAMERA_TIP)
        local g, s = K.Opt("glyphs")
        K.Stepper(c, L.OPT_GLYPHS, { { "auto", L.OPT_AUTO }, { "xbox", "Xbox" }, { "ps", "PlayStation" } }, g, s, { labelW = 200 })
        c.y = c.y - 4
        K.Button(c, L.PAD_TEST, 220, function() if ns.Diag then ns.Diag.Test() end end)
    end })

-- Ma touche Objectif (1.16.0 : le joueur la choisit au clavier, hors combat)
K.Rubric({ id = "key", family = "comfort", order = 4, label = "NAV_S_KEY", intro = "NAV_D_KEY",
    icon = I .. "INV_Misc_Key_13",
    state = function()
        local key = GoalKey()
        return key and KeyText(key) or "—"
    end,
    build = function(c)
        if c.sink then c.sink(L.BINDING_GOAL) end
        local well = UI.Well(c.parent)
        well:SetPoint("TOPLEFT", c.parent, "TOPLEFT", c.x, c.y)
        well:SetSize(c.w, 84)
        local clear = UI.Button(well, L.KEY_CLEAR, 100, 24, "grey")
        clear:SetPoint("TOPRIGHT", -10, -10)
        local replace = UI.Button(well, L.KEY_REPLACE, 100, 24, "grey")
        replace:SetPoint("TOPRIGHT", -10, -10)
        local cap = UI.Button(well, "", 110, 24, "grey")
        cap:SetPoint("RIGHT", clear, "LEFT", -6, 0)
        UI.Tip(cap, L.BINDING_GOAL, L.KEY_GOAL_TIP)
        local name = UI.Text(well, "GameFontNormal", L.BINDING_GOAL)
        name:SetPoint("LEFT", well, "TOPLEFT", 12, -22)
        name:SetPoint("RIGHT", cap, "LEFT", -8, 0)
        name:SetJustifyH("LEFT")
        name:SetWordWrap(false)
        local say = UI.DimText(well, "")
        say:SetPoint("TOPLEFT", 12, -50)
        say:SetPoint("RIGHT", well, "RIGHT", -10, 0)
        say:SetJustifyH("LEFT")
        GoalKeyPicker(c.ctx, cap, replace, clear, function(text) say:SetText(text or L.KEY_GOAL_TIP) end)
        c.y = c.y - 92
    end })
