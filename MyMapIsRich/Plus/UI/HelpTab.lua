-- Onglet « Aide » (1.16.3, maquette « Aide ») : à gauche, les quatorze
-- sujets ; à droite, le sujet choisi : son titre en or, un trait, puis son
-- texte, une phrase par paragraphe, les mots importants en or ; il défile
-- s'il est long. Au-dessus, la bande de la page : une phrase, Nouveautés et
-- Revoir le tutoriel. En bas de la liste : Crédits (les licences, UI/Credits.lua)
-- et Signaler un problème (UI/Report.lua). Avant la 1.16.3, un guide en
-- étapes numérotées, avec Précédent / Suivant.
--
-- Textes : L.HELP_<clé>_T (le titre) et L.HELP_<clé> (les paragraphes,
-- séparés par des retours à la ligne). Dans un paragraphe, {mot} est mis en
-- or et {=CLÉ} est remplacé par le libellé L.CLÉ de l'interface (sans son
-- « (%d) »), pour que l'aide nomme les onglets et boutons comme ils s'affichent.
--
-- À la manette, rien de plus : la page est dans la fenêtre de l'addon, que
-- Pad/Focus.lua mène déjà (la croix d'un sujet à l'autre et vers les
-- boutons, A choisit, B ferme, LB / RB changent d'onglet ; le stick droit
-- fait défiler le texte).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI

local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local GOLD = { 1, 0.82, 0 }
local NAV_W = 236
local NAV_ROW = 28

-- Les sujets, dans l'ordre de la maquette
local TOPICS = { "BEGIN", "BUTTONS", "PAD", "MOUSE", "QUEUE", "GOALS_MAP", "QUESTS", "GOALS", "TRACKER", "PLACES",
    "ROUTE", "GROUP", "PINS", "COMMANDS" }

local function Hex(c)
    return ("ff%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5),
        math.floor(c[3] * 255 + 0.5))
end

-- Un texte mis en forme dans la couleur color : {=CLÉ} le libellé, {mot} en couleur
local function Format(text, color)
    local hex = Hex(color)
    text = text:gsub("{=([%w_]+)}", function(key)
        local label = (L[key] or key):gsub("%s*%(%%d%)", "")
        return "|c" .. hex .. label .. "|r"
    end)
    text = text:gsub("{(.-)}", function(word) return "|c" .. hex .. word .. "|r" end)
    return text
end

-- Une texture découpée en rond (si le jeu sait masquer les textures)
local function Round(frame, tex)
    if not frame.CreateMaskTexture then return end
    local mask = frame:CreateMaskTexture()
    mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(tex)
    tex:AddMaskTexture(mask)
end

local function RoundColor(frame, layer, sublevel, size)
    local t = frame:CreateTexture(nil, layer, nil, sublevel)
    t:SetSize(size, size)
    t:SetPoint("CENTER")
    t:SetColorTexture(1, 1, 1, 1)
    Round(frame, t)
    return t
end

-- Un texte dont les {mots} sont mis en or (aussi pour le tutoriel, UI/Tutorial.lua)
function UI.GoldWords(text) return Format(text or "", GOLD) end

-- Une icône dans un rond cerclé d'or, sur le fond « well » (le tutoriel,
-- UI/Tutorial.lua). Rend le cadre ; f.icon : la texture, à remplir par
-- f.icon:SetTexture
function UI.RoundIcon(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    local ring = RoundColor(f, "BORDER", 0, size)
    ring:SetVertexColor(0.69, 0.54, 0.24, 1)
    local back = RoundColor(f, "BORDER", 1, size - 6)
    UI.Tint(back, "well")
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(size - 10, size - 10)
    f.icon:SetPoint("CENTER")
    Round(f, f.icon)
    return f
end

-- L'onglet Aide de la fenêtre (UI/MainFrame.lua). height : la hauteur de la
-- page (la fenêtre n'est pas encore affichée quand on la construit).
function UI.BuildHelpPage(page, height)
    UI.PageIntro(page, L.HELP_INTRO, 650)
    -- (le tutoriel du premier lancement : UI/Tutorial.lua ; les nouveautés :
    -- UI/WhatsNew.lua ; la visite et Bienvenue dans la 2 : UI/Tour.lua)
    local tuto = UI.PageButton(page, L.TUTO_REPLAY, 180, nil, "red")
    tuto:SetScript("OnClick", function() if ns.Tutorial then ns.Tutorial.Open(1) end end)
    UI.Tip(tuto, L.TUTO_REPLAY, L.TUTO_REPLAY_TIP)
    local tour = UI.PageButton(page, L.TOUR_BUTTON, 140, tuto)
    tour:SetScript("OnClick", function() if ns.Tour then ns.Tour.Open("TOUR", 1) end end)
    UI.Tip(tour, L.TOUR_BUTTON, L.TOUR_BUTTON_TIP)
    local news = UI.PageButton(page, L.WHATSNEW_BUTTON, 150, tour)
    news:SetScript("OnClick", function() if ns.WhatsNew then ns.WhatsNew.Open() end end)
    UI.Tip(news, L.WHATSNEW_BUTTON, L.WHATSNEW_BUTTON_TIP)
    local v2 = UI.PageButton(page, L.WHATSNEW_V2_BUTTON, 150, news)
    v2:SetScript("OnClick", function() if ns.Tour then ns.Tour.Open("CHANGES", 1) end end)
    UI.Tip(v2, L.WHATSNEW_V2_BUTTON, L.WHATSNEW_V2_BUTTON_TIP)

    local h = (height and height > 0) and (height + UI.PAGE_TOP) or 520

    -- (à droite : le sujet)
    local card = UI.Inset(page)
    card:SetPoint("TOPLEFT", page, "TOPLEFT", NAV_W + UI.PAGE_GAP, UI.PAGE_TOP)
    card:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    local scroll = UI.Scroll(card, nil, 40)
    scroll:SetPoint("TOPLEFT", 20, -16)
    scroll:SetPoint("BOTTOMRIGHT", -28, 16)
    local child = scroll.child
    local title = UI.Text(child, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetJustifyH("LEFT")
    local rule = child:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(1, 0.82, 0, 0.25)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    rule:SetPoint("RIGHT", child, "RIGHT", 0, 0)
    local body = UI.Text(child, "GameFontHighlight")
    body:SetPoint("TOPLEFT", rule, "BOTTOMLEFT", 0, -12)
    body:SetPoint("RIGHT", child, "RIGHT", 0, 0)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetSpacing(4)

    -- (à gauche : les sujets, puis Crédits et Signaler un problème)
    local nav = UI.Inset(page)
    nav:SetPoint("TOPLEFT", page, "TOPLEFT", 0, UI.PAGE_TOP)
    nav:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0)
    nav:SetWidth(NAV_W)
    local buttons = {}
    local current = 1
    local function Show(i)
        current = math.max(1, math.min(#TOPICS, i or current))
        local key = TOPICS[current]
        for n, b in ipairs(buttons) do b:SetSelected(n == current) end
        title:SetText(L["HELP_" .. key .. "_T"])
        -- (un paragraphe par ligne, une ligne vide entre eux)
        body:SetText((Format(L["HELP_" .. key] or "", GOLD):gsub("\n", "\n\n")))
        local w = (scroll:GetWidth() or 0)
        if w < 100 then w = 964 - NAV_W - UI.PAGE_GAP - 48 end
        child:SetWidth(w)
        child:SetHeight(math.max(1, math.ceil(title:GetStringHeight() or 20) + 23 + math.ceil(body:GetStringHeight() or 100) + 16))
        scroll:ToTop()
    end
    local pitch = math.max(NAV_ROW + 1, math.min(NAV_ROW + 4, math.floor((h - 16 - 64) / #TOPICS)))
    for i, key in ipairs(TOPICS) do
        local b = UI.NavButton(nav, NAV_ROW)
        b:SetPoint("TOPLEFT", nav, "TOPLEFT", 8, -8 - (i - 1) * pitch)
        b:SetPoint("RIGHT", nav, "RIGHT", -8, 0)
        b:SetLevel(1)
        b.text:SetText(L["HELP_" .. key .. "_T"])
        b:SetScript("OnClick", function() Show(i) end)
        buttons[i] = b
    end
    local half = math.floor((NAV_W - 16 - 6) / 2)
    local credits = UI.Button(nav, L.CREDITS_BUTTON, half, 24, "grey")
    credits:SetPoint("BOTTOMLEFT", nav, "BOTTOMLEFT", 8, 8)
    credits:SetScript("OnClick", function() if ns.Credits then ns.Credits.Open(page) end end)
    UI.Tip(credits, L.CREDITS_BUTTON, L.CREDITS_BUTTON_TIP)
    local report = UI.Button(nav, L.REPORT_BUTTON, half, 24, "grey")
    report:SetPoint("LEFT", credits, "RIGHT", 6, 0)
    report:SetScript("OnClick", function()
        UI.Hide()
        if ns.Report then ns.Report.Open() end
    end)
    -- (la carte fermée, c'est le jeu qui l'ouvre au clic : UI/MapOpener.lua)
    if ns.MapOpener then ns.MapOpener.Attach(report) end
    UI.Tip(report, L.REPORT_TITLE, L.REPORT_BUTTON_TIP)

    page:SetScript("OnShow", function() Show(current) end)
    Show(1)
end
