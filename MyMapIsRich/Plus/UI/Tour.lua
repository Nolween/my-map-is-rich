-- Deux fenêtres à pages (2.5.0), de la forme du tutoriel (UI/Tutorial.lua,
-- maquette « Tuto ») : une fenêtre de 980 × 560 ; à gauche l'image de la
-- page, dessinée par l'addon ; à droite le texte (l'étiquette, le titre en
-- or, une phrase, des points, une note pâle) ; en bas la progression,
-- Précédent et Suivant.
--   CHANGES  « Bienvenue dans la 2 » : ce qui a changé depuis la 1.7 (la
--            dernière version publiée avant la 2), en huit pages. Une fois
--            par compte, à la connexion, pour qui venait d'avant la 2.0
--            (Core.lua) ; le tutoriel vient ensuite. Revue par /mmir
--            changements et le bouton « Depuis la 1.7… » de l'onglet Aide.
--   TOUR     « La visite » : tout l'addon, en dix pages. Jamais d'office :
--            proposée à la fin du tutoriel (« Faire la visite »), /mmir
--            visite, ou le bouton « La visite » de l'onglet Aide.
-- Pas dans UISpecialFrames : l'interface manette de Forever la parcourt ; la
-- croix la ferme, B à la manette recule.
--
-- La manette, comme le tutoriel : carte fermée, la fenêtre prend A, B et la
-- croix tant qu'elle est ouverte, par des raccourcis prioritaires (BindPad,
-- plus bas) ; la croix va d'un bouton à l'autre (cadre doré), A appuie, B
-- revient d'une page (à la première, il ferme). Carte ouverte, c'est
-- Pad/Focus.lua qui la mène. En combat, la manette est rendue au jeu.
--
-- Textes : L.<livre>_<page>_TITLE, _LEAD, _TEXT (les points, un par ligne),
-- _FOOT ; {mot} y est mis en or (UI.GoldWords, UI/HelpTab.lua). Les images
-- reprennent les dessins du tutoriel (ns.Tutorial.Art).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI

local R = {}
ns.Tour = R

local W, H = 980, 560
local TITLE_H = 37
local ART_W = 470
local ART_X, ART_Y = 14, -(TITLE_H + 14)
local ART_H = H - TITLE_H - 14 - 60
local TEXT_X = ART_X + ART_W + 28
local TEXT_W = W - TEXT_X - 28
local GOLD = { 1, 0.82, 0 }
local ICON = "Interface\\AddOns\\MyMapIsRich\\Media\\Icon"
local MAX_DOTS = 10

local frame, book, current, closing
local Show, Next, Back
local A                          -- (les dessins du tutoriel : Line, Dot, Path, Caption)

local function Gold(text) return UI.GoldWords and UI.GoldWords(text) or text end

local function Lines(text)
    local out = {}
    for line in (text or ""):gmatch("[^\n]+") do out[#out + 1] = line end
    return out
end

local function PadEnabled()
    local get = C_CVar and C_CVar.GetCVar or _G.GetCVar
    local ok, v = pcall(get, "GamePadEnable")
    return ok and v == "1"
end

---------------------------------------------------------------------------
-- Les images : des formes simples, dessinées dans le cadre de l'image
---------------------------------------------------------------------------
-- Un petit panneau, avec le fond et l'ombre des panneaux de la carte
local function Box(a, w, h, point, x, y)
    local b = CreateFrame("Frame", nil, a)
    b:SetSize(w, h)
    b:SetPoint(point, a, point, x, y)
    UI.PaintOverlay(b)
    return b
end

-- Une étiquette en petites capitales d'or
local function Kicker(parent, text)
    local fs = UI.Text(parent, "GameFontNormalSmall", UI.Upper(text or ""))
    fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    return fs
end

-- Une rangée d'onglets : le premier choisi (en or, souligné), les autres pâles
local function Tabs(parent, x, y, keys)
    for i, key in ipairs(keys) do
        local t = UI.Text(parent, "GameFontNormalSmall", L[key] or "")
        t:SetPoint("TOPLEFT", x, y)
        if i == 1 then
            local line = parent:CreateTexture(nil, "ARTWORK")
            line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
            line:SetHeight(2)
            line:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -3)
            line:SetPoint("TOPRIGHT", t, "BOTTOMRIGHT", 0, -3)
        else
            t:SetTextColor(UI.RGB("textDim"))
        end
        x = x + math.ceil(t:GetStringWidth() or 40) + 16
    end
end

-- Une rangée de boutons de manette et ce qu'ils font, dans maxW au plus
local function PadRow(parent, x, y, items, maxW)
    for _, item in ipairs(items) do
        local g = UI.CreateGlyph(parent, 20)
        g:SetPoint("LEFT", parent, "TOPLEFT", x, y)
        g:SetKey(item[1])
        local t = UI.Text(parent, "GameFontHighlightSmall", item[2] or "")
        t:SetPoint("LEFT", g, "RIGHT", 5, 0)
        local w = 20 + 5 + math.ceil(t:GetStringWidth() or 40)
        if x + w > maxW then
            g:Hide()
            t:Hide()
        end
        x = x + w + 14
    end
end

-- Le suivi, en petit, sous une minimap ronde (comme l'étape 5 du tutoriel)
local function ArtTracker(a)
    local mm = UI.Disc(a, 120, "ARTWORK", 0)
    mm:ClearAllPoints()
    mm:SetPoint("TOPRIGHT", a, "TOPRIGHT", -40, -26)
    UI.Fill(mm, "panelTop")
    local box = Box(a, 276, 150, "TOPRIGHT", -20, -160)
    local G = ns.Goals
    local chip = Kicker(box, G and G.Get("level") and G.Name("level") or L.GOAL_LEVEL)
    chip:SetPoint("TOPLEFT", 12, -10)
    local lines = Lines(L.TUTO_TRACKER_EXAMPLE)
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
    A.Line(a, 120, 330, 230, 250, 2)
    A.Caption(a, L.TUTO_TRACKER_ART)
end

-- Ton chemin sur la carte, et le panneau Ta route en petit (l'étape 4 du tutoriel)
local function ArtPath(a)
    A.Path(a, { { 110, 120 }, { 80, 160 }, { 200, 290 }, { 170, 400 } }, 3)
    local p = Box(a, 200, 210, "TOPRIGHT", -14, -24)
    local G = ns.Goals
    -- (sans le module Guide, l'objectif par défaut est Quêtes libres : l'image le montre)
    local guided = G and G.Get("level") ~= nil
    local name = Kicker(p, G and G.Name(guided and "level" or "free") or L.GOAL_LEVEL)
    name:SetPoint("TOPLEFT", 12, -12)
    local title = UI.Text(p, "GameFontNormalLarge", guided and L.PANEL_TITLE_ROUTE or L.PANEL_TITLE_QUESTS)
    title:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
    local i, y = 3, 60
    for _, line in ipairs(Lines(L.TUTO_MAP_EXAMPLE)) do
        local d = A.Dot(p, 22, y, i, i == 3, 20)
        local t = UI.Text(p, "GameFontHighlightSmall", line)
        t:SetPoint("LEFT", d, "RIGHT", 8, 0)
        i, y = i + 1, y + 34
    end
end

-- Les objectifs : leur signe, leur nom à leur couleur, en deux colonnes
local function ArtGoals(a)
    local GP, G = ns.GoalPicker, ns.Goals
    local keys = GP and GP.Keys() or {}
    local PAD, GAP = 14, 10
    local rows = math.max(1, math.ceil(#keys / 2))
    local w = math.floor((ART_W - 2 * PAD - GAP) / 2)
    local h = math.min(96, math.floor((ART_H - 2 * PAD - (rows - 1) * GAP) / rows))
    for i, key in ipairs(keys) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local c = CreateFrame("Frame", nil, a)
        c:SetPoint("TOPLEFT", PAD + col * (w + GAP), -(PAD + row * (h + GAP)))
        c:SetSize(w, h)
        local bg = c:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.35)
        UI.Border(c, 1, 1, 1, 0.12)
        local m = GP.Mark(c, 36, true)
        m:SetPoint("LEFT", 14, 0)
        m:Set(key)
        local name = UI.Text(c, "GameFontNormalLarge", G.Name(key))
        name:SetPoint("LEFT", m, "RIGHT", 12, 0)
        name:SetPoint("RIGHT", c, "RIGHT", -8, 0)
        name:SetJustifyH("LEFT")
        name:SetWordWrap(false)
        name:SetTextColor(G.Color(key))
    end
end

-- Aller à… en petit : ses quatre onglets, la recherche, trois résultats
local function ArtGoto(a)
    local p = Box(a, ART_W - 60, 250, "TOP", 0, -40)
    local title = UI.Text(p, "GameFontNormalLarge", L.HINT_GOTO)
    title:SetPoint("TOPLEFT", 14, -12)
    Tabs(p, 14, -44, { "PLACES_TAB_SEARCH", "PLACES_TAB_PLACES", "PLACES_TAB_RECENT", "PLACES_TAB_PINS" })
    local field = CreateFrame("Frame", nil, p)
    field:SetPoint("TOPLEFT", 14, -72)
    field:SetPoint("RIGHT", p, "RIGHT", -14, 0)
    field:SetHeight(26)
    local fbg = field:CreateTexture(nil, "BACKGROUND")
    fbg:SetAllPoints()
    UI.Fill(fbg, "well")
    UI.Border(field, "edgeDim", 1)
    local caret = UI.Text(field, "GameFontHighlight", "|")
    caret:SetPoint("LEFT", 8, 0)
    -- (les résultats : un point à la couleur de leur genre, leur nom, leur distance)
    local colors = { { 1, 0.82, 0 }, { 0.4, 0.75, 1 }, { 0.25, 1, 0.25 } }
    for i, line in ipairs(Lines(L.TOUR_GOTO_EXAMPLE)) do
        local y = -116 - (i - 1) * 36
        local dot = UI.Disc(p, 10, "ARTWORK")
        dot:ClearAllPoints()
        dot:SetPoint("LEFT", p, "TOPLEFT", 20, y)
        local c = colors[i] or colors[1]
        dot:SetColorTexture(c[1], c[2], c[3], 1)
        local t = UI.Text(p, "GameFontHighlight", line)
        t:SetPoint("LEFT", dot, "RIGHT", 10, 0)
        t:SetPoint("RIGHT", p, "RIGHT", -14, 0)
        t:SetJustifyH("LEFT")
        t:SetWordWrap(false)
    end
    local pad = Lines(L.WHATSNEW_V2_KEYS_PAD)
    PadRow(a, 30, -320, { { "PAD1", pad[1] }, { "PAD4", pad[2] }, { "PADBACK", pad[3] } }, ART_W - 20)
end

-- Bienvenue dans la 2 : l'icône, « 1.7 › 2.x »
local function ArtV2Welcome(a)
    local icon = a:CreateTexture(nil, "ARTWORK")
    icon:SetSize(96, 96)
    icon:SetPoint("TOP", 0, -60)
    icon:SetTexture(ICON)
    local arrow = UI.Text(a, "GameFontNormalHuge", "›")
    arrow:SetPoint("TOP", icon, "BOTTOM", 0, -28)
    local from = UI.Text(a, "GameFontNormalHuge", "1.7")
    from:SetPoint("RIGHT", arrow, "LEFT", -18, 0)
    from:SetTextColor(UI.RGB("textDim"))
    local to = UI.Text(a, "GameFontNormalHuge", ns.VERSION or "2")
    to:SetPoint("LEFT", arrow, "RIGHT", 18, 0)
    A.Caption(a, L.WHATSNEW_V2_WELCOME_ART)
end

-- Tes gestes : à gauche la manette, à droite la souris
local function ArtKeys(a)
    local padHead = Kicker(a, L.TUTO_INPUT_PAD)
    padHead:SetPoint("TOPLEFT", 24, -24)
    local labels = Lines(L.WHATSNEW_V2_KEYS_PAD)
    for i, key in ipairs({ "PAD1", "PAD4", "PADBACK", "PAD3", "PADLTRIGGER" }) do
        local g = UI.CreateGlyph(a, 26)
        g:SetPoint("TOPLEFT", 24, -52 - (i - 1) * 40)
        g:SetKey(key)
        local t = UI.Text(a, "GameFontHighlight", labels[i] or "")
        t:SetPoint("LEFT", g, "RIGHT", 10, 0)
        t:SetWidth(170)
        t:SetJustifyH("LEFT")
        t:SetWordWrap(false)
    end
    local mouseHead = Kicker(a, L.TUTO_INPUT_MOUSE)
    mouseHead:SetPoint("TOPLEFT", 244, -24)
    local piece = ns.HintBar and ns.HintBar.Piece
    if piece then
        for i, c in ipairs({ { "CTRL", "HINT_M_PATH" }, { "ALT", "HINT_ACTIONS" }, { "SHIFT", "HINT_TRAVEL" } }) do
            local key = piece(a, c[1])
            key:SetPoint("LEFT", a, "TOPLEFT", 244, -65 - (i - 1) * 40)
            local plus = piece(a, "+")
            plus:SetPoint("LEFT", key, "RIGHT", 4, 0)
            local click = piece(a, "clickL")
            click:SetPoint("LEFT", plus, "RIGHT", 4, 0)
            local t = UI.Text(a, "GameFontHighlight", L[c[2]])
            t:SetPoint("LEFT", click, "RIGHT", 8, 0)
            t:SetPoint("RIGHT", a, "RIGHT", -12, 0)
            t:SetJustifyH("LEFT")
            t:SetWordWrap(false)
        end
    end
    A.Caption(a, L.WHATSNEW_V2_KEYS_ART)
end

-- Tes réglages : /mmir, sa colonne à gauche (3.6.0 : les objectifs un
-- par un, Réglages tout en bas), Réglages choisi et ses familles
-- en haut ; puis la taille du texte
local function ArtSettings(a)
    local BW = ART_W - 60
    local p = Box(a, BW, 170, "TOP", 0, -30)
    local title = UI.Text(p, "GameFontNormalLarge", "/mmir")
    title:SetPoint("TOPLEFT", 14, -12)
    -- (la colonne : la ligne choisie en or, sur un fond)
    local COL = 118
    local col = CreateFrame("Frame", nil, p)
    col:SetPoint("TOPLEFT", 10, -40)
    col:SetSize(COL, 120)
    local cbg = col:CreateTexture(nil, "BACKGROUND")
    cbg:SetAllPoints()
    cbg:SetColorTexture(0, 0, 0, 0.3)
    for _, c in ipairs({ { "WIN_LEVEL_SHORT", 8 }, { "WIN_FREE_SHORT", 25 }, { "GOAL_CRAFT", 42 },
        { "GOAL_DUNGEON", 59 }, { "GOAL_RAID", 76 }, { "TAB_SETTINGS", 100, true } }) do
        local t = UI.Text(col, c[3] and "GameFontNormalSmall" or "GameFontHighlightSmall", L[c[1]] or "")
        t:SetPoint("TOPLEFT", 10, -c[2])
        t:SetPoint("RIGHT", col, "RIGHT", -4, 0)
        t:SetJustifyH("LEFT")
        t:SetWordWrap(false)
        if c[3] then
            local mark = col:CreateTexture(nil, "ARTWORK")
            mark:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
            mark:SetSize(2, 14)
            mark:SetPoint("RIGHT", t, "LEFT", -5, 0)
            t:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        else
            t:SetTextColor(UI.RGB("textDim"))
        end
    end
    -- (en haut, les familles de Réglages, 3.4.0 : la première choisie)
    local right = COL + 22
    Tabs(p, right, -44, { "NAV_F_MAP", "NAV_F_GO" })
    -- (la famille : des cartes)
    local cw = math.floor((BW - right - 14 - 20) / 3)
    for i = 1, 3 do
        local c = CreateFrame("Frame", nil, p)
        c:SetSize(cw, 56)
        c:SetPoint("TOPLEFT", right + (i - 1) * (cw + 10), -74)
        local bg = c:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.35)
        UI.Border(c, 1, 1, 1, 0.12)
        local bar = c:CreateTexture(nil, "ARTWORK")
        bar:SetPoint("TOPLEFT", 10, -12)
        bar:SetSize(cw * 0.6, 6)
        bar:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.8)
        local bar2 = c:CreateTexture(nil, "ARTWORK")
        bar2:SetPoint("TOPLEFT", 10, -28)
        bar2:SetSize(cw * 0.8, 4)
        bar2:SetColorTexture(1, 1, 1, 0.2)
    end
    -- (la taille du texte : « Aa » en petit, en moyen, en grand)
    local label = Kicker(a, L.OPT_TEXT_SIZE)
    label:SetPoint("TOPLEFT", 44, -214)
    local x = 60
    for _, s in ipairs({ { "GameFontNormal", "80 %" }, { "GameFontNormalLarge", "100 %" }, { "GameFontNormalHuge", "150 %" } }) do
        local big = UI.Text(a, s[1], "Aa")
        big:SetPoint("BOTTOM", a, "TOPLEFT", x + 40, -300)
        local small = UI.DimText(a, s[2])
        small:SetPoint("TOP", big, "BOTTOM", 0, -8)
        x = x + 120
    end
end

-- Et maintenant : l'icône, les étapes qui viennent
local function ArtNext(a)
    local icon = a:CreateTexture(nil, "ARTWORK")
    icon:SetSize(80, 80)
    icon:SetPoint("TOP", 0, -40)
    icon:SetTexture(ICON)
    local y = 170
    for i, line in ipairs(Lines(L.WHATSNEW_V2_NEXT_ART)) do
        local d = A.Dot(a, 80, y, i, i == 1, 26)
        local t = UI.Text(a, "GameFontHighlight", line)
        t:SetPoint("LEFT", d, "RIGHT", 12, 0)
        t:SetPoint("RIGHT", a, "RIGHT", -24, 0)
        t:SetJustifyH("LEFT")
        t:SetWordWrap(false)
        y = y + 50
    end
end

-- La visite : l'icône sur un chemin d'or
local function ArtTourWelcome(a)
    A.Path(a, { { 110, 330 }, { 230, 250 }, { 360, 310 } })
    local icon = a:CreateTexture(nil, "ARTWORK")
    icon:SetSize(96, 96)
    icon:SetPoint("TOP", 0, -50)
    icon:SetTexture(ICON)
    A.Caption(a, L.TOUR_WELCOME_ART)
end

-- La carte : un point, sa fiche, et la barre d'aide en bas
local function ArtCard(a)
    A.Dot(a, 110, 190, nil, true, 22)
    A.Line(a, 122, 182, 200, 130, 2)
    local p = Box(a, 240, 130, "TOPLEFT", 200, -60)
    local lines = Lines(L.TOUR_MAP_EXAMPLE)
    local t = UI.Text(p, "GameFontNormalLarge", lines[1] or "")
    t:SetPoint("TOPLEFT", 14, -14)
    local s = UI.DimText(p, lines[2] or "")
    s:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -6)
    local pad = Lines(L.WHATSNEW_V2_KEYS_PAD)
    PadRow(p, 14, -100, { { "PAD4", pad[2] }, { "PADBACK", pad[3] } }, 230)
    -- (la barre d'aide, en bas de la carte)
    local band = CreateFrame("Frame", nil, a)
    band:SetPoint("BOTTOMLEFT", 10, 10)
    band:SetPoint("BOTTOMRIGHT", -10, 10)
    band:SetHeight(40)
    local bg = band:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.6)
    PadRow(band, 12, -20, { { "PAD1", pad[1] }, { "PAD3", pad[4] }, { "PADLTRIGGER", pad[5] } }, ART_W - 30)
end

-- Les calques : le rail, son style ; les trois niveaux du calque Quêtes
local function ArtLayers(a)
    local p = Box(a, 230, 340, "TOPLEFT", 20, -24)
    local chip = Kicker(p, L.MAP_STYLE_NOW:format(L.MAP_STYLE_BALANCED))
    chip:SetPoint("TOPLEFT", 12, -12)
    local rows = { { "LAYER_PATH", true }, { "LAYER_QUESTS", true }, { "LAYER_BOATS", false }, { "LAYER_FLIGHTS", true },
        { "LAYER_DUNGEONS", true }, { "LAYER_GROUP", true }, { "LAYER_PINS", true }, { "LAYER_GATHER", false } }
    for i, r in ipairs(rows) do
        local y = -50 - (i - 1) * 36
        local dot = UI.Disc(p, 10, "ARTWORK")
        dot:ClearAllPoints()
        dot:SetPoint("LEFT", p, "TOPLEFT", 16, y)
        if r[2] then dot:SetColorTexture(0.25, 1, 0.25, 1) else dot:SetColorTexture(1, 1, 1, 0.25) end
        local t = r[2] and UI.Text(p, "GameFontHighlight", L[r[1]]) or UI.DimText(p, L[r[1]])
        t:SetPoint("LEFT", dot, "RIGHT", 10, 0)
        t:SetPoint("RIGHT", p, "RIGHT", -10, 0)
        t:SetJustifyH("LEFT")
        t:SetWordWrap(false)
    end
    -- (les détails du calque Quêtes : trois niveaux, le premier choisi)
    local d = Box(a, 190, 140, "TOPLEFT", 266, -80)
    local title = UI.Text(d, "GameFontNormal", L.LAYER_QUESTS)
    title:SetPoint("TOPLEFT", 12, -12)
    for i, key in ipairs({ "LAYER_D_QLEVEL_MINE", "LAYER_D_QLEVEL_OFFERS", "LAYER_D_QLEVEL_ALL" }) do
        local y = -48 - (i - 1) * 30
        local ring = UI.Disc(d, 12, "ARTWORK", 0)
        ring:ClearAllPoints()
        ring:SetPoint("LEFT", d, "TOPLEFT", 14, y)
        ring:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], i == 1 and 1 or 0.4)
        local t = UI.Text(d, "GameFontHighlightSmall", L[key])
        t:SetPoint("LEFT", ring, "RIGHT", 8, 0)
        t:SetPoint("RIGHT", d, "RIGHT", -8, 0)
        t:SetJustifyH("LEFT")
        t:SetWordWrap(false)
    end
    A.Line(a, 250, 110, 266, 130, 2)
end

-- Les itinéraires : un trajet en trois étapes, et son aperçu
local function ArtRoute(a)
    A.Path(a, { { 70, 360 }, { 150, 230 }, { 330, 100 } })
    local p = Box(a, 240, 150, "BOTTOMRIGHT", -14, 24)
    local lines = Lines(L.TOUR_ROUTE_EXAMPLE)
    local title = UI.Text(p, "GameFontNormal", lines[1] or "")
    title:SetPoint("TOPLEFT", 12, -12)
    title:SetPoint("RIGHT", p, "RIGHT", -10, 0)
    title:SetJustifyH("LEFT")
    local colors = { { 1, 1, 1 }, { 0.4, 0.75, 1 }, { 1, 1, 1 } }
    for i = 2, #lines do
        local y = -44 - (i - 2) * 30
        local dot = UI.Disc(p, 8, "ARTWORK")
        dot:ClearAllPoints()
        dot:SetPoint("LEFT", p, "TOPLEFT", 16, y)
        local c = colors[i - 1] or colors[1]
        dot:SetColorTexture(c[1], c[2], c[3], 1)
        local t = UI.Text(p, "GameFontHighlightSmall", lines[i])
        t:SetPoint("LEFT", dot, "RIGHT", 8, 0)
        t:SetPoint("RIGHT", p, "RIGHT", -10, 0)
        t:SetJustifyH("LEFT")
        t:SetWordWrap(false)
    end
end

-- Le groupe : trois amis, une destination proposée
local function ArtGroup(a)
    local cx, cy = 235, 180
    for _, f in ipairs({ { 90, 80 }, { 390, 100 }, { 120, 300 } }) do
        A.Line(a, f[1], f[2], cx, cy, 2, 0.4, 0.75, 1, 0.8)
        A.Dot(a, f[1], f[2], nil, false, 22)
    end
    A.Dot(a, cx, cy, nil, true, 34)
    A.Caption(a, L.TOUR_GROUP_ART)
end

---------------------------------------------------------------------------
-- Les deux livres
---------------------------------------------------------------------------
local BOOKS = {
    CHANGES = {
        prefix = "WHATSNEW_V2", title = "WHATSNEW_V2_TITLE", kicker = "WHATSNEW_V2_KICK", reopen = "WHATSNEW_V2_REOPEN",
        pages = {
            { key = "WELCOME", art = ArtV2Welcome, kicker = "TUTO_KICK_WELCOME" },
            { key = "PATH", art = ArtPath },
            { key = "GOALS", art = ArtGoals },
            { key = "TRACKER", art = ArtTracker },
            { key = "MAP", art = ArtGoto },
            { key = "KEYS", art = ArtKeys },
            { key = "SETTINGS", art = ArtSettings },
            { key = "NEXT", art = ArtNext, kicker = "TUTO_KICK_GO", next = "WHATSNEW_V2_SETUP", alt = true },
        },
    },
    TOUR = {
        prefix = "TOUR", title = "TOUR_TITLE", reopen = "TOUR_REOPEN",
        pages = {
            { key = "WELCOME", art = ArtTourWelcome, kicker = "TUTO_KICK_WELCOME", next = "TUTO_START" },
            { key = "MAP", art = ArtCard },
            { key = "LAYERS", art = ArtLayers },
            { key = "GOTO", art = ArtGoto },
            { key = "ROUTE", art = ArtRoute },
            { key = "PATH", art = ArtPath },
            { key = "GOALS", art = ArtGoals },
            { key = "TRACKER", art = ArtTracker },
            { key = "GROUP", art = ArtGroup },
            { key = "END", art = ArtSettings, kicker = "TUTO_KICK_GO", next = "TUTO_FINISH" },
        },
    },
}

---------------------------------------------------------------------------
-- La manette, carte fermée : la croix, le cadre doré
---------------------------------------------------------------------------
local focus, ring

local function Elements()
    local out = {}
    for _, f in ipairs({ frame.alt, frame.back, frame.next }) do
        if f:IsVisible() and (not f.IsEnabled or f:IsEnabled()) then out[#out + 1] = f end
    end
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
    ring:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 3, -3)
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
-- vers des boutons invisibles à nous, comme le tutoriel et Pad/Bindings.lua.
-- Jamais toute la manette (EnableGamePadButton). Seuls A, B et la croix.
local PAD_KEYS = { "PAD1", "PAD2", "PADDUP", "PADDDOWN", "PADDLEFT", "PADDRIGHT" }
local padOwner = CreateFrame("Frame")
local padButtons = {}
local bound = false

local function PadPress(key)
    if not (frame and frame:IsShown()) then return end
    if key == "PADDUP" or key == "PADDLEFT" then Move(-1)
    elseif key == "PADDDOWN" or key == "PADDRIGHT" then Move(1)
    elseif key == "PAD1" then
        if focus and focus:IsVisible() and focus.Click and (not focus.IsEnabled or focus:IsEnabled()) then focus:Click() else Next() end
    elseif key == "PAD2" then Back()
    end
end

-- La dernière page de la visite (pas de Bienvenue dans la 2, qui ouvre le
-- tutoriel) : elle ouvre la carte
local function LastOfTour()
    return book ~= nil and book ~= "CHANGES" and BOOKS[book] ~= nil and current == #BOOKS[book].pages
end

-- A va-t-il finir la visite (et ouvrir la carte) ? Sur Suivant, ou sans élément choisi
local function Finishing()
    return frame and frame:IsShown() and LastOfTour()
        and (not (focus and focus:IsVisible()) or focus == frame.next)
end

for _, key in ipairs(PAD_KEYS) do
    local b
    if key == "PAD1" and ns.MapOpener then
        -- (A est un bouton sécurisé, UI/MapOpener.lua : à la dernière page,
        -- c'est le jeu qui ouvre la carte, jamais l'addon ; au relâchement)
        b = ns.MapOpener.NewSecure("MyMapIsRichPlusTourPad" .. key)
        b:SetScript("PreClick", function(self) ns.MapOpener.Arm(self, Finishing()) end)
        b:SetScript("PostClick", function() PadPress(key) end)
    else
        b = CreateFrame("Button", "MyMapIsRichPlusTourPad" .. key, UIParent)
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
    -- (rendus une fois le bouton relâché, 1,5 s au plus ; now : tout de suite)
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
function R.HasPad() return bound end

local function UpdatePad()
    if not frame then return end
    local on = OwnPad() and true or false
    BindPad(on)
    for _, g in ipairs(frame.glyphs) do g:SetShown(PadEnabled()) end
    if on then
        if not (focus and focus:IsVisible()) then SetFocus(frame.next) end
    else
        SetFocus(nil)
    end
end

---------------------------------------------------------------------------
-- Les pages
---------------------------------------------------------------------------
local function Pages() return BOOKS[book].pages end

-- La dernière page : Bienvenue dans la 2 ouvre le tutoriel, la visite ouvre la carte
local function Finish()
    if book == "CHANGES" then
        closing = "setup"
        frame:Hide()
        -- (3.0.0 : à l'étape où il s'était arrêté avant un rechargement, s'il y
        -- en a une ; avant, il repartait au début et revenait à la connexion)
        if ns.Tutorial then ns.Tutorial.Resume() end
        return
    end
    closing = "done"
    frame:Hide()
    -- (la carte : c'est le jeu qui l'ouvre, au clic de Suivant ou à A
    -- (UI/MapOpener.lua) ; sinon, la discussion dit de l'ouvrir. Jamais en veille)
    if not ns.Conflict() and ns.MapOpener then ns.MapOpener.After(nil) end
end

function Next()
    if current < #Pages() then
        Show(current + 1)
        return
    end
    Finish()
end

function Back()
    if current > 1 then Show(current - 1) else frame:Hide() end
end

function Show(i)
    local b = BOOKS[book]
    local pages = b.pages
    current = math.max(1, math.min(#pages, i))
    local page = pages[current]
    for _, other in pairs(BOOKS) do
        for _, p in ipairs(other.pages) do
            if p.artFrame then p.artFrame:Hide() end
        end
    end
    -- (l'image : faite une fois)
    if not page.artFrame then
        local a = CreateFrame("Frame", nil, frame.art)
        a:SetAllPoints(frame.art)
        page.art(a)
        page.artFrame = a
    end
    page.artFrame:Show()
    -- (le texte)
    local key = b.prefix .. "_" .. page.key
    frame.titleText:SetText(L.TITLE .. ns.SEP .. L[b.title])
    local kicker = page.kicker and L[page.kicker] or (b.kicker and L[b.kicker]) or L.TUTO_KICK_STEP:format(current)
    frame.kicker:SetText(UI.Upper(kicker))
    frame.title:SetText(L[key .. "_TITLE"])
    frame.lead:SetText(Gold(L[key .. "_LEAD"] or ""))
    local y = -(math.ceil(frame.title:GetStringHeight() or 30) + 30 + math.ceil(frame.lead:GetStringHeight() or 20) + 18)
    local list = Lines(L[key .. "_TEXT"])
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
    frame.foot:SetText(L[key .. "_FOOT"] or "")
    -- (en bas : les points de la progression, Précédent, Suivant)
    for n, d in ipairs(frame.dots) do
        d:SetShown(n <= #pages)
        d:SetWidth(n == current and 28 or 8)
        if n == current then d.tex:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
        elseif n < current then d.tex:SetColorTexture(UI.RGBA("goldDim", 1))
        else d.tex:SetColorTexture(1, 1, 1, 0.2) end
    end
    frame.layoutDots()
    frame.count:SetText(("%d / %d"):format(current, #pages))
    frame.back:SetShown(current > 1)
    frame.alt:SetShown(page.alt and true or false)
    frame.next:SetText(L[page.next or "TUTO_NEXT"])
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
    A = ns.Tutorial.Art
    local f = CreateFrame("Frame", "MyMapIsRichPlusTour", UIParent)
    frame = f
    f.glyphs = {}
    local titleText, close = UI.WindowChrome(f, TITLE_H, L.TITLE)
    f.titleText = titleText
    close:SetScript("OnClick", function() f:Hide() end)
    f:SetSize(W, H)
    f:SetPoint("CENTER", 0, 20)
    -- (comme le tutoriel : au-dessus de la carte plein écran ; pas dans
    -- UISpecialFrames, la croix la ferme, B à la manette recule)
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
    for n = 1, MAX_DOTS do
        local d = CreateFrame("Button", nil, f)
        d:SetSize(8, 8)
        d.tex = d:CreateTexture(nil, "ARTWORK")
        d.tex:SetAllPoints()
        d.noGamepad = true
        d:SetScript("OnClick", function() Show(n) end)
        f.dots[n] = d
    end
    -- (les points se placent l'un après l'autre : la largeur du point en cours change)
    f.layoutDots = function()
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
    -- (la dernière page de la visite ouvre la carte : par le jeu, UI/MapOpener.lua)
    if ns.MapOpener then ns.MapOpener.Attach(f.next, LastOfTour) end
    f.back = UI.Button(f, L.TUTO_BACK, 150, 30, "grey")
    f.back:SetPoint("RIGHT", f.next, "LEFT", -10, 0)
    f.back:SetScript("OnClick", Back)
    -- (la dernière page de Bienvenue dans la 2 : fermer, sans le tutoriel tout de suite)
    f.alt = UI.Button(f, CLOSE or "OK", 130, 30, "grey")
    f.alt:SetPoint("RIGHT", f.back, "LEFT", -10, 0)
    f.alt:SetScript("OnClick", function()
        closing = "done"
        f:Hide()
    end)
    PadGlyph(f.next, "PAD1")
    PadGlyph(f.back, "PAD2")

    f:HookScript("OnShow", function()   -- (HookScript : l'échelle de la taille du texte y est déjà)
        closing = nil
        UpdatePad()
    end)
    f:SetScript("OnHide", function()
        SetFocus(nil)
        BindPad(false)
        local how = closing
        closing = nil
        if how ~= "done" and how ~= "setup" and book and BOOKS[book].reopen then
            ns.Print(L[BOOKS[book].reopen])
        end
        -- (Bienvenue dans la 3 fermée : le tutoriel, s'il attend, 1 s après)
        if book == "CHANGES" and how ~= "setup" and ns.Tutorial then
            C_Timer.After(1, function()
                if not ns.Conflict() and not R.Shown() then ns.Tutorial.MaybeShow() end
            end)
        end
        -- (3.0.0 : la visite fermée, les nouveautés qui attendaient derrière elle)
        if book == "TOUR" and ns.WhatsNew then
            C_Timer.After(1, function()
                if not ns.Conflict() and not R.Shown() then ns.WhatsNew.MaybeShow() end
            end)
        end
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
    -- (la taille du texte a changé : la page se remet en page, le cadre doré reste)
    ns.On("TEXT_SIZE", function()
        if not (f:IsShown() and current) then return end
        local was = focus
        Show(current)
        if was and was:IsVisible() and OwnPad() then SetFocus(was) end
    end)
    f:Hide()
end

---------------------------------------------------------------------------
-- Ouvrir
---------------------------------------------------------------------------
function R.Shown() return frame ~= nil and frame:IsShown() end

-- Ouvre un livre (« CHANGES » ou « TOUR ») à une page, sinon à la première
function R.Open(which, page)
    if not ns.db then return end
    if InCombatLockdown() then
        ns.Print(L.TOUR_COMBAT)
        return
    end
    if not frame then Build() end
    if ns.UI and ns.UI.Hide then ns.UI.Hide() end
    book = BOOKS[which] and which or "TOUR"
    frame:Show()
    Show(type(page) == "number" and page or 1)
    UpdatePad()
end

-- (après un combat : fn, une fois)
local function AfterCombat(fn)
    local w = CreateFrame("Frame")
    w:RegisterEvent("PLAYER_REGEN_ENABLED")
    w:SetScript("OnEvent", function(self)
        self:UnregisterAllEvents()
        fn()
    end)
end

-- Bienvenue dans la 2 attend-elle ? Pour qui venait d'avant la 2.0 (la
-- dernière version vue, retenue par UI/WhatsNew.lua), une fois par compte
function R.ChangesPending()
    if not ns.db or ns.db.changesV2Seen then return false end
    local last = ns.db.lastVersion
    -- (rien de retenu : installé à l'instant, ou une version d'avant la 0.3.0)
    if last == nil then return not ns.freshInstall end
    return ns.WhatsNew and ns.WhatsNew.Newer("2.0.0", last) or false
end

-- À la connexion (Core.lua) : vrai si la fenêtre s'ouvre (en combat : à la
-- fin du combat). Les Nouveautés ne s'y ajoutent pas : la version est retenue.
function R.MaybeShowChanges()
    if not R.ChangesPending() then return false end
    if InCombatLockdown() then
        AfterCombat(R.MaybeShowChanges)
        return true
    end
    ns.db.changesV2Seen = true
    ns.db.lastVersion = ns.VERSION
    R.Open("CHANGES", 1)
    return true
end

