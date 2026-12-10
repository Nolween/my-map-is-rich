-- Le tutoriel (1.16.4, maquette « Tuto ») : une fois par personnage (2.3.5 ;
-- et une fois pour tous à chaque T.VERSION : la 2.0, la 2.8.1, la 3.0.0), une
-- fenêtre de 980 × 560 en neuf étapes. À gauche, l'image de l'étape, dessinée
-- par l'addon ; à droite, le texte (l'étape, le titre en or, une phrase, des
-- points, une note pâle) ; en bas, la progression (neuf points), Précédent
-- et Suivant.
--   1 Bienvenue           une ligne d'or et des étapes numérotées
--   2 Ce que tu veux      (3.0.0) les modules de l'addon (Plus/Modules.lua),
--                         cochés comme ils sont : on décoche ce qu'on ne veut
--                         pas ; rien ne bouge avant l'étape 3
--   3 Ce que tu peux couper  (2.8.1) ce que l'addon fait déjà, et les addons
--                         actifs qui font la même chose, cochés (selon les
--                         modules gardés à l'étape 2) : Suivant devient
--                         « Couper et recharger » (le jeu coupe ces addons et
--                         les modules décochés pour ce personnage, remet ceux
--                         recochés, l'interface recharge une seule fois et le
--                         tutoriel reprend à l'étape 4 : ns.db.tutorialResume)
--   4 Tu joues avec…      manette ou clavier et souris (la manette sur la
--                         carte suit le choix : le réglage enabled)
--   5 Ton objectif        montée guidée, quêtes libres, métiers, donjon, raid,
--                         équipement, en deux colonnes (Goals.Set) : ceux des
--                         modules chargés
--   6 Ta carte, ton chemin  le chemin sur la carte, le panneau Ta route
--   7 En jeu              le suivi selon l'objectif
--   8 La touche Objectif  choisie au clavier (SetBinding + SaveBindings, hors
--                         combat ; une touche du jeu demande « Remplacer »)
--   9 C'est parti         le récapitulatif et le suivi des quêtes ;
--                         « Faire la visite » finit et ouvre la visite (2.5.0,
--                         UI/Tour.lua)
-- Rouvert par /mmir tuto et le bouton « Revoir le tutoriel » de l'onglet
-- Aide. Il s'ouvre aussi en veille (OpenMap chargé) : il propose de le couper.
--
-- La manette : carte fermée, la manette est au jeu (Pad/Bindings.lua ne
-- prend rien) ; la fenêtre prend A, B et la croix tant qu'elle est ouverte,
-- par des raccourcis prioritaires (BindPad, plus bas) : la croix va d'un
-- élément à l'autre (cadre doré), A appuie, B revient d'une étape (à la
-- première, il ferme). Carte ouverte, c'est Pad/Focus.lua qui la mène. En
-- combat, la manette est rendue au jeu.
--
-- Textes : L.TUTO_<clé>_TITLE, _LEAD, _TEXT (les points, un par ligne),
-- _FOOT ; {mot} y est mis en or (UI.GoldWords, UI/HelpTab.lua).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI

local T = {}
ns.Tutorial = T

-- (à monter quand le tutoriel change assez pour être remontré à tous : 2, la
-- 2.0 ; 3, la 2.8.1 : la page des addons en double, la récolte ; 4, la 3.0.0 :
-- les modules à choisir)
T.VERSION = 4

local W, H = 980, 560
local TITLE_H = 37
local ART_W = 470
local ART_X, ART_Y = 14, -(TITLE_H + 14)
local ART_H = H - TITLE_H - 14 - 60
local TEXT_X = ART_X + ART_W + 28
local TEXT_W = W - TEXT_X - 28
local GOLD = { 1, 0.82, 0 }
-- (l'encre sur l'or, le fond d'un rond : des clés de la palette, qui suivent le thème)
local function Dark() return UI.RGB("windowBottom") end
local ACTION = "MYMAPISRICH_GOAL"
local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true, UNKNOWN = true }
local IDEAS = { "O", "J", "F5", "SHIFT-O" }

local frame, current, finished, reloading
local Show, Next, Back
local usePad = true              -- (l'étape 4 : la manette, ou le clavier et la souris)
local cutOff = {}                -- (l'étape 3 : les addons cochés, à couper)
local wanted = {}                -- (l'étape 2 : les modules voulus, par clé ; nil : comme il est)

local function Opt() return ns.db.options end
-- (2.3.5 : vu par personnage, ns.char.tutorialSeen ; ns.db.tutorialSeen dit
-- que le compte l'a déjà vu)
local function Mark()
    if ns.db then ns.db.tutorialSeen = T.VERSION end
    if ns.char then ns.char.tutorialSeen = T.VERSION end
end
local function Gold(text) return UI.GoldWords and UI.GoldWords(text) or text end

local function PadEnabled()
    local get = C_CVar and C_CVar.GetCVar or _G.GetCVar
    local ok, v = pcall(get, "GamePadEnable")
    return ok and v == "1"
end

---------------------------------------------------------------------------
-- Les addons qui font la même chose : ceux qui sont chargés ; why : la
-- raison montrée (TUTO_WHY_<why>), et la ligne de l'image de l'étape 2
-- (KINDS ; DORMANT est une carte). Un nom de dossier absent ne gêne pas :
-- l'addon n'est simplement pas chargé.
---------------------------------------------------------------------------
local SIMILAR = {
    { "OpenMap", "DORMANT" }, { "OpenMapOnGamepad", "DORMANT" },
    { "Leatrix_Maps", "MAP" }, { "Mapster", "MAP" }, { "Magnify", "MAP" }, { "BetterMaps", "MAP" },
    { "HighFidelityWorldMap", "MAP" }, { "HiddenMaps", "MAP" },
    { "Questie", "QUESTS" }, { "pfQuest", "QUESTS" },
    { "EllesmereUIQuestTracker", "TRACKER" }, { "TomTom", "ARROW" },
    -- (2.8.1 : les guides de montée, seulement avec le module Guide)
    { "Guidelime", "GUIDE" }, { "RXPGuides", "GUIDE" }, { "ZygorGuidesViewerClassic", "GUIDE" },
    { "WoWPro", "GUIDE" }, { "TourGuide", "GUIDE" },
    -- (2.8.1 : la récolte, sur la carte et la minimap depuis la 2.8.0)
    { "GatherMate2", "GATHER" }, { "Gatherer", "GATHER" }, { "GatherLite", "GATHER" },
}

-- Les lignes de l'image de l'étape 2 : ce que My Map Is Rich fait déjà, et
-- des addons qui le font aussi (leurs noms ne se traduisent pas)
local KINDS = {
    { key = "MAP", names = "OpenMap, Leatrix Maps, Mapster, Magnify" },
    { key = "QUESTS", names = "Questie, pfQuest" },
    { key = "TRACKER", names = "EllesmereUI Quest Tracker" },
    { key = "ARROW", names = "TomTom" },
    { key = "GUIDE", names = "Guidelime, RestedXP, Zygor, WoW-Pro" },
    { key = "GATHER", names = "GatherMate2, Gatherer, GatherLite" },
}

local function Kind(why) return why == "DORMANT" and "MAP" or why end

-- (3.0.0) Un module voulu : ce qu'a dit l'étape 2, sinon s'il est chargé
local function Wants(key)
    if wanted[key] ~= nil then return wanted[key] end
    return ns.Modules and ns.Modules.Enabled and ns.Modules.Enabled(key) or false
end

-- (une sorte d'addons en double ne compte que si son module est gardé : sans
-- le Guide, pas de guide de montée à remplacer ; sans la Récolte, GatherMate2
-- reste utile)
local KIND_MODULE = { GUIDE = "guide", GATHER = "gather" }
local function KindWanted(kind) return not KIND_MODULE[kind] or Wants(KIND_MODULE[kind]) end

local function Loaded(name)
    local fn = C_AddOns and C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
    if not fn then return false end
    local ok, on = pcall(fn, name)
    return ok and on and true or false
end

-- Le nom d'un addon tel que la liste du jeu le montre, sans ses couleurs
local function Title(name)
    local meta = C_AddOns and C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata
    local ok, title = pcall(meta, name, "Title")
    title = ok and type(title) == "string" and title or name
    title = title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
    return title
end

-- Ceux qui sont là : { { name, why, title } }
function T.Similar()
    local out = {}
    for _, s in ipairs(SIMILAR) do
        if KindWanted(s[2]) and Loaded(s[1]) then
            out[#out + 1] = { name = s[1], why = s[2], title = Title(s[1]) }
        end
    end
    return out
end

-- Couper un addon pour ce personnage. (Sans nom de personnage : sur Forever,
-- le jeu range les addons sous le nom complet, « Prénom Nom », que UnitName
-- ne donne pas.) Rend vrai si le jeu l'a vraiment coupé.
local function Disable(name)
    local disable = C_AddOns and C_AddOns.DisableAddOn or _G.DisableAddOn
    if not (disable and pcall(disable, name)) then return false end
    local state
    if C_AddOns and C_AddOns.GetAddOnEnableState then
        local ok, v = pcall(C_AddOns.GetAddOnEnableState, name)
        if ok and not (issecretvalue and issecretvalue(v)) then state = v end
    end
    return type(state) ~= "number" or state == 0
end

---------------------------------------------------------------------------
-- La touche Objectif (comme la carte Manette et clavier de L'essentiel, UI/SettingsPages.lua)
---------------------------------------------------------------------------
local function GoalKey() return GetBindingKey and GetBindingKey(ACTION) or nil end

local function UsedBy(combo)
    local action = GetBindingAction and GetBindingAction(combo)
    if not action or action == "" or action == ACTION then return nil end
    return _G["BINDING_NAME_" .. action] or action
end

local function Bind(combo)
    if InCombatLockdown() or not (SetBinding and SaveBindings) then return false end
    for _, k in ipairs({ GetBindingKey(ACTION) }) do SetBinding(k) end
    if combo then SetBinding(combo, ACTION) end
    SaveBindings(GetCurrentBindingSet and GetCurrentBindingSet() or 1)
    return true
end

local function KeyText(combo) return combo and (GetBindingText and GetBindingText(combo) or combo) or nil end

---------------------------------------------------------------------------
-- Les images : des formes simples, dessinées dans le cadre de l'image
---------------------------------------------------------------------------
local function Line(parent, x1, y1, x2, y2, thick, r, g, b, a)
    if not parent.CreateLine then return end
    local l = parent:CreateLine(nil, "ARTWORK")
    l:SetThickness(thick or 3)
    l:SetColorTexture(r or GOLD[1], g or GOLD[2], b or GOLD[3], a or 1)
    l:SetStartPoint("TOPLEFT", parent, x1, -y1)
    l:SetEndPoint("TOPLEFT", parent, x2, -y2)
    return l
end

-- Un rond numéroté : plein d'or (now), ou sombre cerclé d'or
local function Dot(parent, x, y, n, now, size)
    size = size or (now and 30 or 26)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f:SetPoint("CENTER", parent, "TOPLEFT", x, -y)
    local ring = UI.Disc(f, size, "OVERLAY", 1)
    ring:SetColorTexture(1, 1, 1, 1)
    ring:SetVertexColor(now and 0 or GOLD[1], now and 0 or GOLD[2], now and 0 or GOLD[3], 1)
    local fill = UI.Disc(f, size - 4, "OVERLAY", 2)
    fill:SetColorTexture(1, 1, 1, 1)
    if now then fill:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1) else fill:SetVertexColor(UI.RGB("well")) end
    local t = UI.Text(f, "GameFontNormal", n and tostring(n) or "")
    t:SetPoint("CENTER", 0, 0)
    if now then t:SetTextColor(Dark()) else t:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end
    return f
end

-- Un chemin : des points { x, y } reliés, numérotés à partir de first
local function Path(parent, pts, first)
    for i = 1, #pts - 1 do Line(parent, pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2], 4) end
    for i, p in ipairs(pts) do Dot(parent, p[1], p[2], (first or 1) + i - 1, i == 1) end
end

-- Une légende en bas de l'image
local function Caption(parent, text)
    local band = CreateFrame("Frame", nil, parent)
    band:SetPoint("BOTTOMLEFT", 10, 10)
    band:SetPoint("BOTTOMRIGHT", -10, 10)
    band:SetHeight(40)
    local bg = band:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.6)
    local fs = UI.Text(band, "GameFontHighlightSmall", text)
    fs:SetPoint("LEFT", 12, 0)
    fs:SetPoint("RIGHT", -12, 0)
    fs:SetJustifyH("LEFT")
end

-- Une carte à choisir (manette ou souris, un objectif) : le choisi cerclé d'or
local function Card(parent, x, y, w, h, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetPoint("TOPLEFT", x, -y)
    b:SetSize(w, h)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(0, 0, 0, 0.35)
    b.edge = UI.Border(b, 1, 1, 1, 0.12)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.08)
    b:SetScript("OnClick", onClick)
    function b:SetOn(on, r, g, bb)
        self.edge:SetColor(on and (r or GOLD[1]) or 1, on and (g or GOLD[2]) or 1, on and (bb or GOLD[3]) or 1, on and 1 or 0.12)
        self.bg:SetColorTexture(on and 1 or 0, on and 0.82 or 0, 0, on and 0.1 or 0.35)
    end
    return b
end

-- (les mêmes dessins pour Bienvenue dans la 2 et la visite, UI/Tour.lua)
T.Art = { Line = Line, Dot = Dot, Path = Path, Caption = Caption, Card = Card }

local function ArtWelcome(a)
    Path(a, { { 210, 110 }, { 150, 230 }, { 300, 330 } })
    Caption(a, L.TUTO_WELCOME_ART)
end

-- (2.8.1) Ce que l'addon fait déjà : une ligne par chose, des addons qui la
-- font aussi en gris, « chez toi » quand l'un d'eux est actif
local function ArtAddons(a)
    local here = {}
    for _, s in ipairs(T.Similar()) do here[Kind(s.why)] = true end
    local y = 22
    for _, k in ipairs(KINDS) do
        if KindWanted(k.key) then
            local dot = UI.Disc(a, 10, "ARTWORK")
            dot:ClearAllPoints()
            dot:SetPoint("CENTER", a, "TOPLEFT", 28, -(y + 8))
            dot:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
            local name = UI.Text(a, "GameFontNormal", L["TUTO_ADDONS_KIND_" .. k.key])
            name:SetPoint("TOPLEFT", 46, -y)
            name:SetPoint("RIGHT", a, "RIGHT", -110, 0)
            name:SetJustifyH("LEFT")
            name:SetWordWrap(false)
            local ex = UI.DimText(a, k.names)
            ex:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -5)
            ex:SetPoint("RIGHT", a, "RIGHT", -16, 0)
            ex:SetJustifyH("LEFT")
            ex:SetWordWrap(false)
            if here[k.key] then
                local tag = UI.Text(a, "GameFontNormalSmall", L.TUTO_ADDONS_HERE)
                tag:SetPoint("TOPRIGHT", a, "TOPRIGHT", -16, -(y + 2))
                tag:SetTextColor(1, 0.69, 0.44)
            end
            y = y + 60
        end
    end
    Caption(a, L.TUTO_ADDONS_ART)
end

-- (3.0.0, l'étape 2) Les modules : une ligne par module présent, son icône,
-- son nom, sa phrase ; « coupé » sur ceux qu'on a décochés
local function Present()
    local out = {}
    for _, m in ipairs(ns.Modules and ns.Modules.ORDER or {}) do
        if ns.Modules.State(m.key) ~= "missing" then out[#out + 1] = m end
    end
    return out
end

local function ArtParts(a)
    local tags = {}
    local y = 22
    for _, m in ipairs(Present()) do
        local icon = a:CreateTexture(nil, "ARTWORK")
        icon:SetSize(30, 30)
        icon:SetPoint("TOPLEFT", 16, -(y + 2))
        icon:SetTexture(m.icon)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local name = UI.Text(a, "GameFontNormal", L[m.label])
        name:SetPoint("TOPLEFT", 58, -y)
        name:SetPoint("RIGHT", a, "RIGHT", -110, 0)
        name:SetJustifyH("LEFT")
        name:SetWordWrap(false)
        local ex = UI.DimText(a, L[m.desc])
        ex:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -5)
        ex:SetPoint("RIGHT", a, "RIGHT", -16, 0)
        ex:SetJustifyH("LEFT")
        ex:SetWordWrap(false)
        local tag = UI.Text(a, "GameFontNormalSmall", L.MODULE_OFF)
        tag:SetPoint("TOPRIGHT", a, "TOPRIGHT", -16, -(y + 2))
        tag:SetTextColor(1, 0.44, 0.38)
        tags[#tags + 1] = { tag = tag, icon = icon, key = m.key }
        y = y + 60
    end
    a.refresh = function()
        for _, t in ipairs(tags) do
            local on = Wants(t.key)
            t.tag:SetShown(not on)
            t.icon:SetDesaturated(not on)
        end
    end
    Caption(a, L.TUTO_PARTS_ART)
end

local function ArtInput(a)
    a.cards = {}
    local w = math.floor((ART_W - 48) / 2)
    for i, kind in ipairs({ "pad", "mouse" }) do
        local c = Card(a, 16 + (i - 1) * (w + 16), 90, w, 230, function()
            usePad = kind == "pad"
            T.Refresh()
        end)
        c.kind = kind
        if kind == "pad" then
            -- (A, B, X, Y en losange)
            local keys = { { "PAD4", 0, -28 }, { "PAD3", -28, 0 }, { "PAD2", 28, 0 }, { "PAD1", 0, 28 } }
            for _, k in ipairs(keys) do
                local g = UI.CreateGlyph(c, 28)
                g:SetPoint("CENTER", c, "TOP", k[2], -70 - k[3])
                g:SetKey(k[1])
            end
        else
            -- (le clic, Ctrl et Maj comme dans la barre d'aide : l'icône de la
            -- souris du jeu, et les noms de touches du jeu, dans sa langue)
            local piece = ns.HintBar and ns.HintBar.Piece
            local prev
            for _, what in ipairs({ "clickL", "CTRL", "SHIFT" }) do
                local k = piece and piece(c, what)
                if k then
                    if prev then k:SetPoint("LEFT", prev, "RIGHT", 8, 0) else k:SetPoint("TOP", c, "TOP", -44, -62) end
                    prev = k
                end
            end
        end
        local name = UI.Text(c, "GameFontNormalLarge", kind == "pad" and L.TUTO_INPUT_PAD or L.TUTO_INPUT_MOUSE)
        name:SetPoint("TOP", 0, -140)
        local desc = UI.DimText(c, kind == "pad" and L.TUTO_INPUT_PAD_DESC or L.TUTO_INPUT_MOUSE_DESC)
        desc:SetPoint("TOP", name, "BOTTOM", 0, -8)
        desc:SetWidth(w - 24)
        a.cards[#a.cards + 1] = c
    end
    -- (2.3.6 : la taille du texte, sous les deux cartes ; la fenêtre suit un
    -- instant après, comme tout le texte de l'addon. À la manette, la croix
    -- gauche / droite fait bouger le curseur : PadPress)
    local label = UI.Text(a, "GameFontNormal", L.OPT_TEXT_SIZE)
    label:SetPoint("TOPLEFT", 16, -340)
    local size = UI.Slider(a, ART_W - 32 - 64, 0.8, 1.5, 0.05, UI.SetTextScale,
        function(v) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end)
    size:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -8)
    local hint = UI.DimText(a, L.TUTO_INPUT_SIZE)
    hint:SetPoint("TOPLEFT", size, "BOTTOMLEFT", 0, -10)
    hint:SetWidth(ART_W - 32)
    hint:SetJustifyH("LEFT")
    a.size = size
    a.focus = { size }
    a.refresh = function()
        for _, c in ipairs(a.cards) do c:SetOn((c.kind == "pad") == usePad) end
        size:SetValueQuiet(UI.TextScale())
    end
end

-- (2.3.5, maquette « Tuto » : les six objectifs, en deux colonnes ; « Aucun »
-- n'y est pas, il se choisit plus tard)
local GOAL_TEXT = { level = { "TUTO_GOAL_LEVEL", "TUTO_GOAL_LEVEL_DESC" }, free = { "TUTO_GOAL_FREE", "TUTO_GOAL_FREE_DESC" },
    craft = { "TUTO_GOAL_CRAFT", "TUTO_GOAL_CRAFT_DESC" }, dungeon = { "TUTO_GOAL_DUNGEON", "TUTO_GOAL_DUNGEON_DESC" },
    raid = { "TUTO_GOAL_RAID", "TUTO_GOAL_RAID_DESC" }, gear = { "TUTO_GOAL_GEAR", "TUTO_GOAL_GEAR_DESC" } }

local function ArtGoals(a)
    a.cards = {}
    local GP, G = ns.GoalPicker, ns.Goals
    local keys = {}
    for _, k in ipairs(GP and GP.Keys() or {}) do if GOAL_TEXT[k] then keys[#keys + 1] = k end end
    -- (la grille de la maquette : deux colonnes, 14 px autour, 10 entre)
    local PAD, GAP = 14, 10
    local rows = math.max(1, math.ceil(#keys / 2))
    local w = math.floor((ART_W - 2 * PAD - GAP) / 2)
    local h = math.min(150, math.floor((ART_H - 2 * PAD - (rows - 1) * GAP) / rows))
    for i, key in ipairs(keys) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local c = Card(a, PAD + col * (w + GAP), PAD + row * (h + GAP), w, h, function()
            if G then G.Set(key) end
            T.Refresh()
        end)
        c.key = key
        local m = GP.Mark(c, 40, true)
        m:SetPoint("TOP", 0, -12)
        m:Set(key)
        local name = UI.Text(c, "GameFontNormalLarge", L[GOAL_TEXT[key][1]])
        name:SetPoint("TOP", m, "BOTTOM", 0, -6)
        name:SetWidth(w - 12)
        name:SetWordWrap(false)
        name:SetTextColor(G.Color(key))
        local desc = UI.DimText(c, L[GOAL_TEXT[key][2]])
        desc:SetPoint("TOP", name, "BOTTOM", 0, -4)
        desc:SetWidth(w - 20)
        desc:SetJustifyH("CENTER")
        a.cards[#a.cards + 1] = c
    end
    a.refresh = function()
        local active = G and G.Active()
        for _, c in ipairs(a.cards) do
            if c.key == active then c:SetOn(true, G.Color(c.key)) else c:SetOn(false) end
        end
    end
end

local function ArtMap(a)
    Path(a, { { 110, 120 }, { 80, 160 }, { 200, 290 }, { 170, 400 } }, 3)
    -- (le panneau Ta route, en petit)
    local p = CreateFrame("Frame", nil, a)
    p:SetPoint("TOPRIGHT", -14, -24)
    p:SetSize(200, 210)
    UI.PaintOverlay(p)
    local G = ns.Goals
    -- (sans le module Guide, l'objectif par défaut est Quêtes libres : l'image le montre)
    local guided = G and G.Get("level") ~= nil
    local name = UI.Text(p, "GameFontNormalSmall", UI.Upper(G and G.Name(guided and "level" or "free") or L.GOAL_LEVEL))
    name:SetPoint("TOPLEFT", 12, -12)
    name:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    local title = UI.Text(p, "GameFontNormalLarge", guided and L.PANEL_TITLE_ROUTE or L.PANEL_TITLE_QUESTS)
    title:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
    local i, y = 3, -60
    for line in (L.TUTO_MAP_EXAMPLE or ""):gmatch("[^\n]+") do
        local d = Dot(p, 22, -y, i, i == 3, 20)
        local t = UI.Text(p, "GameFontHighlightSmall", line)
        t:SetPoint("LEFT", d, "RIGHT", 8, 0)
        i, y = i + 1, y - 34
    end
end

local function ArtTracker(a)
    -- (le suivi, en petit, sous une minimap ronde)
    local mm = UI.Disc(a, 120, "ARTWORK", 0)
    mm:ClearAllPoints()
    mm:SetPoint("TOPRIGHT", a, "TOPRIGHT", -40, -26)
    UI.Fill(mm, "panelTop")
    local box = CreateFrame("Frame", nil, a)
    box:SetPoint("TOPRIGHT", -20, -160)
    box:SetSize(276, 150)
    UI.PaintOverlay(box)
    local chip = UI.Text(box, "GameFontNormalSmall", UI.Upper(ns.Goals and ns.Goals.Get("level") and ns.Goals.Name("level") or L.GOAL_LEVEL))
    chip:SetPoint("TOPLEFT", 12, -10)
    local lines = {}
    for line in (L.TUTO_TRACKER_EXAMPLE or ""):gmatch("[^\n]+") do lines[#lines + 1] = line end
    local title = UI.Text(box, "GameFontNormalLarge", lines[1] or "")
    title:SetPoint("TOPLEFT", chip, "BOTTOMLEFT", 0, -6)
    local arrow = box:CreateTexture(nil, "ARTWORK")
    arrow:SetSize(36, 36)
    arrow:SetPoint("TOPLEFT", 12, -64)
    arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
    arrow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    if arrow.SetRotation then arrow:SetRotation(-0.7) end
    local what = UI.Text(box, "GameFontHighlight", lines[2] or "")
    what:SetPoint("TOPLEFT", arrow, "TOPRIGHT", 10, -2)
    local sub = UI.DimText(box, lines[3] or "")
    sub:SetPoint("TOPLEFT", what, "BOTTOMLEFT", 0, -4)
    Line(a, 120, 330, 230, 250, 2)
    Caption(a, L.TUTO_TRACKER_ART)
end

local KB_ROWS = { "QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM" }

local function ArtKey(a)
    a.keys = {}
    for r, row in ipairs(KB_ROWS) do
        for c = 1, #row do
            local ch = row:sub(c, c)
            local k = CreateFrame("Frame", nil, a)
            k:SetSize(36, 36)
            k:SetPoint("TOPLEFT", 28 + (r - 1) * 18 + (c - 1) * 41, -40 - (r - 1) * 42)
            k.bg = k:CreateTexture(nil, "BACKGROUND")
            k.bg:SetAllPoints()
            k.edge = UI.Border(k, "panelEdge", 1)
            k.text = UI.Text(k, "GameFontNormal", ch)
            k.text:SetPoint("CENTER", 0, 0)
            k.ch = ch
            a.keys[#a.keys + 1] = k
        end
    end
    -- (la fenêtre Tes objectifs, en petit)
    local box = CreateFrame("Frame", nil, a)
    box:SetPoint("TOP", a, "TOP", 0, -230)
    box:SetSize(260, 150)
    UI.PaintOverlay(box)
    local t = UI.Text(box, "GameFontNormal", L.GOAL_PICK_TITLE)
    t:SetPoint("TOPLEFT", 12, -10)
    local GP, G = ns.GoalPicker, ns.Goals
    local y = -38
    for _, key in ipairs(GP and GP.Keys() or {}) do
        if y < -130 then break end
        local m = GP.Mark(box, 20, true)
        m:SetPoint("TOPLEFT", 12, y)
        m:Set(key)
        local n = UI.Text(box, "GameFontHighlightSmall", G.Name(key))
        n:SetPoint("LEFT", m, "RIGHT", 8, 0)
        y = y - 26
    end
    a.refresh = function()
        local key = GoalKey()
        for _, k in ipairs(a.keys) do
            local on = key == k.ch
            if on then
                k.bg:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
                k.text:SetTextColor(Dark())
            else
                k.bg:SetColorTexture(UI.RGBA("offTop", 1))
                k.text:SetTextColor(UI.RGB("textDim"))
            end
        end
    end
end

local function ArtDone(a)
    local icon = a:CreateTexture(nil, "ARTWORK")
    icon:SetSize(96, 96)
    icon:SetPoint("TOP", 0, -50)
    icon:SetTexture("Interface\\AddOns\\MyMapIsRich\\Media\\Icon")
    a.ready = UI.Text(a, "GameFontNormalHuge")
    a.ready:SetPoint("TOP", icon, "BOTTOM", 0, -14)
    a.recap = {}
    for i = 1, 4 do
        local fs = UI.Text(a, "GameFontHighlight")
        fs:SetPoint("TOPLEFT", 60, -230 - (i - 1) * 30)
        fs:SetPoint("RIGHT", a, "RIGHT", -30, 0)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        a.recap[i] = fs
    end
    a.refresh = function()
        a.ready:SetText(L.TUTO_READY:format(UnitName and UnitName("player") or ""))
        local check = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t  "
        local G = ns.Goals
        local key = GoalKey()
        local first = ns.Path and ns.Path.Steps and ns.Path.Steps()[1]
        local lines = {
            usePad and L.TUTO_RECAP_PAD or L.TUTO_RECAP_MOUSE,
            L.TUTO_RECAP_GOAL:format(G and G.Name() or ""),
            key and L.TUTO_RECAP_KEY:format(KeyText(key)) or L.TUTO_RECAP_NOKEY,
            first and first.label and L.TUTO_RECAP_STEP:format(first.label) or nil,
        }
        for i, fs in ipairs(a.recap) do
            fs:SetText(lines[i] and (check .. lines[i]) or "")
        end
    end
end

---------------------------------------------------------------------------
-- Ce qui va sous les points, à droite : les addons (étape 2), la touche (7), les réglages (8)
---------------------------------------------------------------------------
local catcher
local listening, conflict = false, nil

local function BuildKey(e)
    e.focus = {}
    local cap = UI.Button(e, "?", 70, 40, "grey")
    cap:SetPoint("TOPLEFT", 0, 0)
    local line = UI.Text(e, "GameFontHighlight")
    line:SetPoint("TOPLEFT", cap, "TOPRIGHT", 12, -4)
    line:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    line:SetJustifyH("LEFT")
    local sub = UI.DimText(e, "")
    sub:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -4)
    sub:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    sub:SetJustifyH("LEFT")
    e.focus[#e.focus + 1] = cap
    local ideas = UI.DimText(e, L.TUTO_KEY_IDEAS)
    ideas:SetPoint("TOPLEFT", 0, -56)
    local prev = ideas
    local apply
    for _, k in ipairs(IDEAS) do
        local b = UI.Button(e, KeyText(k), 10, 24, "grey")
        b:SetWidth(math.ceil(b:GetFontString():GetStringWidth()) + 20)
        b:SetPoint("LEFT", prev, "RIGHT", 6, 0)
        b:SetScript("OnClick", function() apply(k) end)
        e.focus[#e.focus + 1] = b
        prev = b
    end
    local replace = UI.Button(e, L.KEY_REPLACE, 110, 24, "grey")
    replace:SetPoint("TOPLEFT", 0, -90)
    e.focus[#e.focus + 1] = replace
    local conflictText = UI.Text(e, "GameFontHighlightSmall")
    conflictText:SetPoint("LEFT", replace, "RIGHT", 10, 0)
    conflictText:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    conflictText:SetJustifyH("LEFT")
    conflictText:SetTextColor(1, 0.69, 0.44)

    local function Do(combo)
        if InCombatLockdown() then
            ns.Print(L.KEY_COMBAT)
            return
        end
        Bind(combo)
        conflict = nil
        T.Refresh()
    end
    apply = function(combo)
        if UsedBy(combo) then
            conflict = combo
            T.Refresh()
        else
            Do(combo)
        end
    end
    catcher = CreateFrame("Frame", nil, UIParent)
    catcher:Hide()
    local function Stop()
        listening = false
        catcher:EnableKeyboard(false)
        catcher:Hide()
        T.Refresh()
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
        apply(combo)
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
        T.Refresh()
    end)
    replace:SetScript("OnClick", function() if conflict then Do(conflict) end end)
    e.refresh = function()
        local key = GoalKey()
        if listening then
            cap:SetText("…")
            line:SetText(L.KEY_LISTEN)
            sub:SetText("")
        elseif key then
            cap:SetText(KeyText(key))
            line:SetText(L.TUTO_KEY_SET:format(KeyText(key)))
            sub:SetText(L.TUTO_KEY_TRY)
            sub:SetTextColor(0.25, 1, 0.25)
        else
            cap:SetText("?")
            line:SetText(L.TUTO_KEY_PICK)
            sub:SetText(L.TUTO_KEY_NONE)
            sub:SetTextColor(UI.RGB("textDim"))
        end
        replace:SetShown(conflict ~= nil)
        conflictText:SetShown(conflict ~= nil)
        if conflict then conflictText:SetText(L.KEY_USED:format(KeyText(conflict), UsedBy(conflict) or "")) end
    end
    return 120
end

-- Des cases dans un puits : list = { { text, get, set, color } } ; rend la hauteur
local function Checks(e, list, rowH, font)
    e.focus = {}
    local w = UI.Well(e)
    w:SetPoint("TOPLEFT", 0, 0)
    w:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    local rows = {}
    for _, r in ipairs(list) do
        local cb = UI.Check(w, r.text, font)
        cb:SetPoint("TOPLEFT", 8, -6 - #rows * rowH)
        cb.text:SetWidth(TEXT_W - 50)
        cb.text:SetJustifyH("LEFT")
        cb.text:SetWordWrap(false)
        if r.color then cb.text:SetTextColor(r.color[1], r.color[2], r.color[3]) end
        local set = r.set
        cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) T.Refresh() end)
        cb.get = r.get
        rows[#rows + 1] = cb
        e.focus[#e.focus + 1] = cb
    end
    w:SetHeight(12 + #rows * rowH)
    e.refresh = function()
        for _, cb in ipairs(rows) do cb:SetChecked(cb.get() and true or false) end
    end
    return 12 + #rows * rowH
end

-- (3.0.0, l'étape 2) Les modules, cochés comme ils sont (chargés, ou cochés
-- pour le prochain rechargement)
local function BuildParts(e)
    local list = {}
    for _, m in ipairs(Present()) do
        local key = m.key
        if wanted[key] == nil then
            local st = ns.Modules.State(key)
            wanted[key] = st == "on" or st == "next"
        end
        list[#list + 1] = {
            text = L[m.label],
            get = function() return wanted[key] end,
            set = function(on) wanted[key] = on end,
        }
    end
    return Checks(e, list, 28)
end

-- Les modules à changer : { { key, on } }, ceux dont l'état diffère du choix
local function PartsToChange()
    local out = {}
    for _, m in ipairs(Present()) do
        local want = wanted[m.key]
        if want ~= nil then
            local st = ns.Modules.State(m.key)
            local now = st == "on" or st == "next"
            if want ~= now then out[#out + 1] = { key = m.key, on = want } end
        end
    end
    return out
end

-- (2.8.1, l'étape 3) Les addons actifs qui font la même chose, cochés
-- d'office ; OpenMap et OpenMap On Gamepad en orange (avec eux, l'addon
-- reste en veille)
local function BuildAddons(e)
    local found = T.Similar()
    if #found == 0 then
        e.focus = {}
        local none = UI.DimText(e, L.TUTO_ADDONS_NONE, "GameFontHighlight")
        none:SetPoint("TOPLEFT", 0, 0)
        none:SetWidth(TEXT_W)
        none:SetJustifyH("LEFT")
        e.refresh = function() end
        return 40
    end
    local list = {}
    for _, a in ipairs(found) do
        cutOff[a.name] = true
        local name = a.name
        list[#list + 1] = {
            text = L.TUTO_OPT_OFF:format(a.title, L["TUTO_WHY_" .. a.why]),
            get = function() return cutOff[name] end,
            set = function(on) cutOff[name] = on end,
            color = a.why == "DORMANT" and { 1, 0.69, 0.44 } or nil,
        }
    end
    -- (beaucoup d'addons : des lignes plus serrées, pour tenir au-dessus de la note)
    local tight = #list > 7
    return Checks(e, list, tight and 22 or 28, tight and "GameFontHighlightSmall" or nil)
end

-- Au moins un addon coché ?
local function AnyCut()
    for _, a in ipairs(T.Similar()) do
        if cutOff[a.name] then return true end
    end
    return false
end

local function BuildOptions(e)
    return Checks(e, { {
        text = L.TUTO_OPT_TRACKER,
        get = function() return Opt().tracker ~= false end,
        set = function(on)
            Opt().tracker = on
            ns.Fire("OPTIONS")
            if ns.Tracker and ns.Tracker.Refresh then ns.Tracker.Refresh() end
        end,
    } }, 28)
end

---------------------------------------------------------------------------
-- Les étapes
---------------------------------------------------------------------------
local STEPS = {
    { key = "WELCOME", art = ArtWelcome, kicker = "TUTO_KICK_WELCOME", next = "TUTO_START" },
    { key = "PARTS", art = ArtParts, extra = BuildParts, noPoints = true },
    -- (refaite à chaque passage : ce qu'elle montre suit les modules de l'étape 2)
    { key = "ADDONS", art = ArtAddons, extra = BuildAddons, noPoints = true, rebuild = true },
    { key = "INPUT", art = ArtInput },
    { key = "GOAL", art = ArtGoals },
    { key = "MAP", art = ArtMap },
    { key = "TRACKER", art = ArtTracker },
    { key = "KEY", art = ArtKey, extra = BuildKey, noPoints = true },
    { key = "DONE", art = ArtDone, extra = BuildOptions, noPoints = true, kicker = "TUTO_KICK_GO", next = "TUTO_FINISH" },
}

-- Le texte de Suivant ; le bouton s'élargit s'il ne tient pas (en allemand,
-- « Couper et recharger »), la pastille A comprise
local function SetNext(text)
    frame.next:SetText(text)
    local fs = frame.next:GetFontString()
    local need = fs and math.ceil(fs:GetStringWidth()) + 64 or 0
    frame.next:SetWidth(math.max(200, need))
end

function T.Refresh()
    if not (frame and current) then return end
    local step = STEPS[current]
    if step.artFrame and step.artFrame.refresh then step.artFrame.refresh() end
    if step.extraFrame and step.extraFrame.refresh then step.extraFrame.refresh() end
    -- (l'étape de la touche : la note dépend de la manette)
    if step.key == "KEY" then frame.foot:SetText(usePad and L.TUTO_KEY_FOOT_PAD or L.TUTO_KEY_FOOT) end
    -- (l'étape des addons : un addon coché, Suivant coupe et recharge ; un
    -- module changé à l'étape 2, Suivant l'applique et recharge)
    if step.key == "ADDONS" then
        SetNext((#PartsToChange() > 0 and L.TUTO_PARTS_APPLY) or (AnyCut() and L.TUTO_ADDONS_CUT) or L.TUTO_NEXT)
    end
end

---------------------------------------------------------------------------
-- La manette, carte fermée : la croix, le cadre doré
---------------------------------------------------------------------------
local focus, ring

local function Elements()
    local out = {}
    local step = current and STEPS[current]
    local function Add(list)
        for _, f in ipairs(list or {}) do
            if f:IsVisible() and (not f.IsEnabled or f:IsEnabled()) then out[#out + 1] = f end
        end
    end
    if step then
        if step.artFrame then
            Add(step.artFrame.cards)
            Add(step.artFrame.focus)
        end
        if step.extraFrame then Add(step.extraFrame.focus) end
    end
    Add({ frame.tour, frame.back, frame.next })
    return out
end

local function Leave(f)
    if f and f:GetScript("OnLeave") then pcall(f:GetScript("OnLeave"), f) end
end

local function SetFocus(f)
    if focus == f then return end
    Leave(focus)
    focus = f
    if not ring then
        ring = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
        if ring.SetBackdrop then
            ring:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
            ring:SetBackdropBorderColor(1, 0.82, 0, 1)
        end
        ring:EnableMouse(false)
    end
    if not f then ring:Hide() return end
    ring:ClearAllPoints()
    ring:SetPoint("TOPLEFT", f, "TOPLEFT", -3, 3)
    if f.label then
        ring:SetPoint("BOTTOMRIGHT", f.label, "BOTTOMRIGHT", 4, -3)
        ring:SetPoint("BOTTOM", f, "BOTTOM", 0, -3)
    else
        ring:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 3, -3)
    end
    ring:SetFrameLevel(f:GetFrameLevel() + 5)
    ring:Show()
    if f:GetScript("OnEnter") then pcall(f:GetScript("OnEnter"), f) end
end

local function Move(dir)
    local list = Elements()
    if #list == 0 then return end
    local at = 0
    for i, f in ipairs(list) do if f == focus then at = i end end
    if at == 0 then SetFocus(list[1]) return end
    SetFocus(list[(at - 1 + dir) % #list + 1])
end

-- La fenêtre prend la manette : ouverte, carte fermée, hors combat
local function OwnPad()
    return frame and frame:IsShown() and PadEnabled() and not InCombatLockdown()
        and not (ns.MapShown and ns.MapShown())
end

-- Les boutons pris : par des raccourcis prioritaires (SetOverrideBindingClick)
-- vers des boutons invisibles à nous, comme Pad/Bindings.lua. Surtout pas en
-- prenant toute la manette (EnableGamePadButton) : le jeu exécutait alors les
-- autres boutons depuis le code de l'addon, et bloquait ensuite
-- SetPreferredGamepadInteractTarget jusqu'au /reload. Seuls A, B et la croix.
local PAD_KEYS = { "PAD1", "PAD2", "PADDUP", "PADDDOWN", "PADDLEFT", "PADDRIGHT" }
local padOwner = CreateFrame("Frame")
local padButtons = {}
local bound = false

local function PadPress(key)
    if not (frame and frame:IsShown()) then return end
    -- (un curseur : la croix gauche / droite le fait bouger d'un cran)
    if (key == "PADDLEFT" or key == "PADDRIGHT") and focus and focus:IsVisible()
        and focus.GetObjectType and focus:GetObjectType() == "Slider" then
        local lo, hi = focus:GetMinMaxValues()
        local step = focus:GetValueStep() or 0.05
        focus:SetValue(math.max(lo, math.min(hi, focus:GetValue() + (key == "PADDLEFT" and -step or step))))
        return
    end
    if key == "PADDUP" or key == "PADDLEFT" then Move(-1)
    elseif key == "PADDDOWN" or key == "PADDRIGHT" then Move(1)
    elseif key == "PAD1" then
        -- (un curseur ne se presse pas : A passe à la suite)
        if focus and focus:IsVisible() and focus.Click and (not focus.IsEnabled or focus:IsEnabled()) then focus:Click() else Next() end
    elseif key == "PAD2" then Back()
    end
end

-- A va-t-il finir le tutoriel (et ouvrir la carte) ? La dernière étape, sur
-- Suivant ou sans élément choisi
local function Finishing()
    return frame and frame:IsShown() and current == #STEPS
        and (not (focus and focus:IsVisible()) or focus == frame.next)
end

for _, key in ipairs(PAD_KEYS) do
    local b
    if key == "PAD1" and ns.MapOpener then
        -- (A est un bouton sécurisé, UI/MapOpener.lua : à la dernière étape,
        -- c'est le jeu qui ouvre la carte, jamais l'addon ; au relâchement)
        b = ns.MapOpener.NewSecure("MyMapIsRichPlusTutoPad" .. key)
        b:SetScript("PreClick", function(self) ns.MapOpener.Arm(self, Finishing()) end)
        b:SetScript("PostClick", function() PadPress(key) end)
    else
        b = CreateFrame("Button", "MyMapIsRichPlusTutoPad" .. key, UIParent)
        b:RegisterForClicks("AnyDown")
        b:SetScript("OnClick", function() PadPress(key) end)
    end
    b:SetSize(1, 1)
    b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
    padButtons[key] = b
end

-- Un de nos boutons encore enfoncé ? (son relâchement irait au jeu)
local function PadHeld()
    if not (ns.Pad and ns.Pad.IsPadDown) then return false end
    for _, key in ipairs(PAD_KEYS) do
        if ns.Pad.IsPadDown(key) then return true end
    end
    return false
end

local releaseWait
local function BindPad(on, now)
    if InCombatLockdown() then return end
    if on then
        releaseWait = nil
        if bound then return end
        bound = true
        for _, key in ipairs(PAD_KEYS) do
            SetOverrideBindingClick(padOwner, true, key, padButtons[key]:GetName(), "LeftButton")
        end
        return
    end
    if not bound then return end
    -- (rendus une fois le bouton relâché, 1,5 s au plus : sinon A sur
    -- « Ouvrir ma carte » irait au jeu en remontant. now : tout de suite)
    if not now and PadHeld() and (not releaseWait or GetTime() - releaseWait < 1.5) then
        releaseWait = releaseWait or GetTime()
        C_Timer.After(0.05, function()
            if releaseWait and not OwnPad() then BindPad(false) end
        end)
        return
    end
    releaseWait = nil
    bound = false
    ClearOverrideBindings(padOwner)
end

-- (lu par Pad/Bindings.lua : ns.Active, pour que My Gamepad Is Rich s'efface)
function T.HasPad() return bound end

local function UpdatePad()
    if not frame then return end
    local on = OwnPad() and true or false
    BindPad(on)
    for _, g in ipairs(frame.glyphs) do g:SetShown(PadEnabled()) end
    frame.skipNote:SetText(PadEnabled() and L.TUTO_SKIP_PAD or L.TUTO_SKIP_MOUSE)
    if on then
        if not (focus and focus:IsVisible()) then SetFocus(frame.next) end
    else
        SetFocus(nil)
    end
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
-- (2.8.1, l'étape 3) Les addons cochés : coupés pour ce personnage ; (3.0.0)
-- les modules décochés à l'étape 2 aussi, et ceux recochés remis. Puis
-- l'interface recharge une seule fois et le tutoriel reprend à l'étape
-- suivante (T.MaybeShow, à la connexion, lit ns.db.tutorialResume). Rend vrai
-- si l'interface recharge, ou si rien ne doit bouger (en combat).
local function CutNow()
    if InCombatLockdown() then
        ns.Print(L.KEY_COMBAT)
        return true
    end
    local any, failed = false, {}
    for _, c in ipairs(PartsToChange()) do
        if ns.Modules.SetEnabled(c.key, c.on) then any = true end
    end
    for _, a in ipairs(T.Similar()) do
        if cutOff[a.name] then
            if Disable(a.name) then any = true else failed[#failed + 1] = a.title end
        end
    end
    if #failed > 0 then ns.Print(L.TUTO_ADDONS_FAILED:format(table.concat(failed, ", "))) end
    if not any then return false end
    ns.db.tutorialResume = current + 1
    reloading = true
    frame:Hide()
    ReloadUI()
    return true
end

-- thenTour : « Faire la visite » (la dernière étape) ouvre la visite au lieu de la carte
local function Finish(thenTour)
    finished = true
    Mark()
    frame:Hide()
    if thenTour and ns.Tour then
        ns.Tour.Open("TOUR", 1)
        return
    end
    -- (la carte : c'est le jeu qui l'ouvre, au clic de Suivant ou à A
    -- (UI/MapOpener.lua) ; sinon, la discussion dit de l'ouvrir. Jamais en veille)
    if not ns.Conflict() and ns.MapOpener then ns.MapOpener.After(nil) end
end

function Next()
    local step = STEPS[current]
    -- (l'étape 3 : les addons cochés sont coupés, les modules changés à
    -- l'étape 2 aussi, l'interface recharge)
    if step.key == "ADDONS" and (AnyCut() or #PartsToChange() > 0) and CutNow() then return end
    -- (l'étape 4 : la manette sur la carte suit le choix)
    if step.key == "INPUT" and ns.db then
        Opt().enabled = usePad
        ns.Fire("OPTIONS")
    end
    if current < #STEPS then
        Show(current + 1)
        return
    end
    Finish()
end

function Back()
    if current > 1 then Show(current - 1) else frame:Hide() end
end

local function Points(text)
    local list = {}
    for line in (text or ""):gmatch("[^\n]+") do list[#list + 1] = line end
    return list
end

function Show(i)
    current = math.max(1, math.min(#STEPS, i))
    local step = STEPS[current]
    for _, s in ipairs(STEPS) do
        if s.artFrame then s.artFrame:Hide() end
        if s.extraFrame then s.extraFrame:Hide() end
    end
    -- (une étape à refaire : son image et ses cases suivent ce qui a changé)
    if step.rebuild then
        step.artFrame, step.extraFrame = nil, nil
    end
    -- (l'image : faite une fois)
    if not step.artFrame then
        local a = CreateFrame("Frame", nil, frame.art)
        a:SetAllPoints(frame.art)
        step.art(a)
        step.artFrame = a
    end
    step.artFrame:Show()
    -- (le texte)
    frame.kicker:SetText(UI.Upper(step.kicker and L[step.kicker] or L.TUTO_KICK_STEP:format(current)))
    frame.title:SetText(L["TUTO_" .. step.key .. "_TITLE"])
    frame.lead:SetText(Gold(L["TUTO_" .. step.key .. "_LEAD"] or ""))
    local y = -(math.ceil(frame.title:GetStringHeight() or 30) + 30 + math.ceil(frame.lead:GetStringHeight() or 20) + 18)
    local list = step.noPoints and {} or Points(L["TUTO_" .. step.key .. "_TEXT"])
    for n, row in ipairs(frame.points) do
        local line = list[n]
        row.dot:SetShown(line ~= nil)
        row.text:SetShown(line ~= nil)
        if line then
            row.text:SetText(Gold(line))
            row.dot:ClearAllPoints()
            row.dot:SetPoint("TOPLEFT", frame.textArea, "TOPLEFT", 4, y - 6)
            row.text:ClearAllPoints()
            row.text:SetPoint("TOPLEFT", frame.textArea, "TOPLEFT", 22, y)
            row.text:SetPoint("RIGHT", frame.textArea, "RIGHT", 0, 0)
            y = y - math.ceil(row.text:GetStringHeight() or 14) - 12
        end
    end
    if step.extra then
        if not step.extraFrame then
            local e = CreateFrame("Frame", nil, frame.textArea)
            e:SetWidth(TEXT_W)
            e:SetHeight(step.extra(e))
            step.extraFrame = e
        end
        step.extraFrame:ClearAllPoints()
        step.extraFrame:SetPoint("TOPLEFT", frame.textArea, "TOPLEFT", 0, y - 6)
        step.extraFrame:SetPoint("RIGHT", frame.textArea, "RIGHT", 0, 0)
        step.extraFrame:Show()
    end
    frame.foot:SetText(L["TUTO_" .. step.key .. "_FOOT"] or "")
    -- (sans le module Guide, pas de montée guidée à conseiller)
    if step.key == "GOAL" and not (ns.Goals and ns.Goals.Get("level")) then frame.foot:SetText("") end
    -- (en bas : les huit points, Précédent, Suivant)
    for n, d in ipairs(frame.dots) do
        d:SetWidth(n == current and 28 or 8)
        if n == current then d.tex:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
        elseif n < current then d.tex:SetColorTexture(UI.RGBA("goldDim", 1))
        else d.tex:SetColorTexture(1, 1, 1, 0.2) end
    end
    frame.layoutDots()
    frame.count:SetText(("%d / %d"):format(current, #STEPS))
    frame.back:SetShown(current > 1)
    frame.tour:SetShown(current == #STEPS and ns.Tour ~= nil)
    SetNext(L[step.next or "TUTO_NEXT"])
    T.Refresh()
    if OwnPad() then SetFocus(frame.next) else SetFocus(nil) end
end

-- La pastille d'un bouton de la manette, dans un bouton
local function PadGlyph(button, key)
    local g = UI.CreateGlyph(button, 18)
    g:SetPoint("LEFT", button, "LEFT", 8, 0)
    g:SetKey(key)
    frame.glyphs[#frame.glyphs + 1] = g
end

local function Build()
    local f = CreateFrame("Frame", "MyMapIsRichPlusTutorial", UIParent)
    frame = f
    f.glyphs = {}
    local _, close = UI.WindowChrome(f, TITLE_H, L.TITLE .. ns.SEP .. L.TUTO_DISCOVER)
    close:SetScript("OnClick", function() f:Hide() end)
    f:SetSize(W, H)
    f:SetPoint("CENTER", 0, 20)
    -- (comme la fenêtre de l'addon : au-dessus de la carte plein écran. Pas
    -- dans UISpecialFrames : l'interface manette de Forever la parcourt ; la
    -- croix la ferme, B à la manette recule)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f.count = UI.DimText(f, "")
    f.count:SetPoint("TOPRIGHT", f, "TOPRIGHT", -44, -12)

    -- (l'image, à gauche : un fond sombre bordé)
    f.art = CreateFrame("Frame", nil, f)
    f.art:SetPoint("TOPLEFT", ART_X, ART_Y)
    f.art:SetSize(ART_W, ART_H)
    local bg = f.art:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    UI.Fill(bg, "well")
    UI.Border(f.art, "edgeDim", 1)

    -- (le texte, à droite)
    local t = CreateFrame("Frame", nil, f)
    t:SetPoint("TOPLEFT", TEXT_X, ART_Y - 12)
    t:SetSize(TEXT_W, ART_H - 12)
    f.textArea = t
    f.kicker = UI.Text(t, "GameFontNormalSmall")
    f.kicker:SetPoint("TOPLEFT", 0, 0)
    f.title = UI.Text(t, "GameFontNormalHuge")
    f.title:SetPoint("TOPLEFT", 0, -18)
    f.title:SetWidth(TEXT_W)
    f.title:SetJustifyH("LEFT")
    f.lead = UI.Text(t, "GameFontHighlight")
    f.lead:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -12)
    f.lead:SetWidth(TEXT_W)
    f.lead:SetJustifyH("LEFT")
    f.lead:SetSpacing(3)
    f.points = {}
    for n = 1, 4 do
        local dot = UI.Disc(t, 8, "ARTWORK")
        dot:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
        local text = UI.Text(t, "GameFontHighlight")
        text:SetJustifyH("LEFT")
        text:SetSpacing(2)
        f.points[n] = { dot = dot, text = text }
    end
    f.foot = UI.DimText(t, "")
    UI.OnTheme(f.foot, function() f.foot:SetTextColor(UI.RGB("textFaint")) end)
    f.foot:SetPoint("BOTTOMLEFT", 0, 0)
    f.foot:SetWidth(TEXT_W)
    f.foot:SetJustifyH("LEFT")

    -- (en bas : les points de la progression, Précédent, Suivant)
    f.dots = {}
    for n = 1, #STEPS do
        local d = CreateFrame("Button", nil, f)
        d:SetSize(8, 8)
        d.tex = d:CreateTexture(nil, "ARTWORK")
        d.tex:SetAllPoints()
        d.noGamepad = true
        d:SetScript("OnClick", function() Show(n) end)
        f.dots[n] = d
    end
    -- (les points se placent l'un après l'autre : la largeur du point en cours change)
    local function LayoutDots()
        local x = 16
        for _, d in ipairs(f.dots) do
            d:ClearAllPoints()
            d:SetPoint("BOTTOMLEFT", x, 26)
            x = x + d:GetWidth() + 6
        end
    end
    f.next = UI.Button(f, L.TUTO_NEXT, 200, 30)
    f.next:SetPoint("BOTTOMRIGHT", -16, 14)
    f.next:SetScript("OnClick", Next)
    -- (la dernière étape ouvre la carte : par le jeu, UI/MapOpener.lua)
    if ns.MapOpener then ns.MapOpener.Attach(f.next, function() return current == #STEPS end) end
    f.back = UI.Button(f, L.TUTO_BACK, 150, 30, "grey")
    f.back:SetPoint("RIGHT", f.next, "LEFT", -10, 0)
    f.back:SetScript("OnClick", Back)
    -- (2.5.0, la dernière étape seulement : finir et faire la visite, UI/Tour.lua)
    f.tour = UI.Button(f, L.TUTO_TOUR, 170, 30, "grey")
    f.tour:SetPoint("RIGHT", f.back, "LEFT", -10, 0)
    f.tour:SetScript("OnClick", function() Finish(true) end)
    f.tour:Hide()
    PadGlyph(f.next, "PAD1")
    PadGlyph(f.back, "PAD2")
    f.skipNote = UI.DimText(f, "")
    f.skipNote:SetPoint("TOP", f, "BOTTOM", 0, -8)

    f:HookScript("OnShow", function()   -- (HookScript : l'échelle de la taille du texte y est déjà)
        finished = false
        UpdatePad()
    end)
    f:SetScript("OnHide", function()
        SetFocus(nil)
        BindPad(false)
        if catcher then
            listening = false
            catcher:EnableKeyboard(false)
            catcher:Hide()
        end
        if reloading then return end
        if not finished then
            Mark()
            ns.Print(L.TUTO_REOPEN)
        end
        -- (les nouveautés, s'il y en a, attendaient la fin du tutoriel)
        if not ns.Conflict() and ns.WhatsNew then C_Timer.After(1, ns.WhatsNew.MaybeShow) end
    end)

    -- (carte ouverte : la manette mène la fenêtre comme les autres, Pad/Focus.lua)
    if ns.Focus and ns.Focus.RegisterWindow then
        ns.Focus.RegisterWindow(f, { onBack = Back, first = function() return f.next end })
    end
    local events = CreateFrame("Frame", nil, f)
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            BindPad(false, true)
            SetFocus(nil)
        else
            UpdatePad()
        end
    end)
    ns.On("MAP_SHOW", UpdatePad)
    ns.On("MAP_HIDE", UpdatePad)
    ns.On("OPTIONS", T.Refresh)
    ns.On("GOAL", T.Refresh)
    -- (la taille du texte a changé, 2.3.6 : l'étape se remet en page, le
    -- cadre doré reste où il était)
    ns.On("TEXT_SIZE", function()
        if not (f:IsShown() and current) then return end
        local was = focus
        Show(current)
        if was and was:IsVisible() and OwnPad() then SetFocus(was) end
    end)
    f.layoutDots = LayoutDots
    f:Hide()
end

-- Ouvre le tutoriel à une étape (son numéro ou sa clé), sinon à la première
function T.Open(step)
    if not ns.db then return end
    if InCombatLockdown() then
        ns.Print(L.TUTO_COMBAT)
        return
    end
    if not frame then Build() end
    if ns.UI and ns.UI.Hide then ns.UI.Hide() end
    local index = 1
    if type(step) == "number" then
        index = step
    elseif type(step) == "string" then
        for i, s in ipairs(STEPS) do if s.key == step then index = i end end
    end
    reloading = false
    usePad = PadEnabled()
    wanted = {}
    frame:Show()
    Show(index)
    UpdatePad()
end

-- À montrer à la connexion ? Une fois par personnage (2.3.5) : jamais vu par
-- lui, ou vu avant la 2.0. Un personnage déjà avancé (niveau 10 et plus), sur
-- un compte qui l'a vu, compte comme l'ayant vu : seuls les nouveaux le voient
function T.Pending()
    if not ns.db then return false end
    if ns.db.tutorialResume ~= nil then return true end
    local char = ns.char
    if not char then return (ns.db.tutorialSeen or 0) < T.VERSION end
    if char.tutorialSeen == nil and (ns.db.tutorialSeen or 0) >= T.VERSION
        and (UnitLevel and UnitLevel("player") or 1) >= 10 then
        char.tutorialSeen = ns.db.tutorialSeen
    end
    return (char.tutorialSeen or 0) < T.VERSION
end

-- À la connexion (Core.lua) : en combat, à la fin du combat
local waiter
function T.MaybeShow()
    if not T.Pending() then return end
    if InCombatLockdown() then
        if not waiter then
            waiter = CreateFrame("Frame")
            waiter:SetScript("OnEvent", function(self)
                self:UnregisterAllEvents()
                T.MaybeShow()
            end)
        end
        waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    T.Resume()
end

-- Ouvre le tutoriel où il s'était arrêté avant un rechargement (Couper et
-- recharger), sinon au début ; aussi depuis la fin de Bienvenue dans la 3
-- (UI/Tour.lua, 3.0.0)
function T.Resume()
    local resume = ns.db and ns.db.tutorialResume
    if ns.db then ns.db.tutorialResume = nil end
    T.Open(type(resume) == "number" and resume or 1)
end
