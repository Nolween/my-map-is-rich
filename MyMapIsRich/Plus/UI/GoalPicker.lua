-- La fenêtre « Tes objectifs » (1.10.0, la touche ⇄ Objectif de la 2.0) : un
-- seul objectif à la fois, que le panneau de droite de la carte
-- (UI/QuestPanel.lua), le suivi des quêtes (UI/Tracker.lua) et ton chemin
-- (Path/Path.lua) suivent. Une carte par objectif de Goals.ORDER
-- (Goals/Goals.lua) : sa pastille de couleur, son nom, ce qu'il fait ; celui
-- en cours est choisi (doré), « en cours » à droite. A ou un clic l'active
-- tout de suite et ferme la fenêtre ; B ou la croix la ferment.
-- Elle s'ouvre par « Changer » en haut du panneau (LT à la manette), un clic
-- sur le nom de l'objectif dans le suivi, ou le raccourci du jeu
-- MYMAPISRICH_GOAL (Bindings.xml, sans touche d'office), carte ouverte ou non.
-- Sans le module Guide, la montée guidée n'y est pas : une ligne grise le dit.
-- (Métiers, Donjon, Raid, Équipement viendront : FEUILLE_DE_ROUTE.md.)
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local F = ns.Focus

local GP = {}
ns.GoalPicker = GP

local W = 440
local CARD_H = 60
local GAP = 6
local DESC = { level = "GOAL_LEVEL_DESC", free = "GOAL_FREE_DESC", none = "GOAL_NONE_DESC" }

local win
local cards = {}

local function Pick(key)
    if ns.Goals then ns.Goals.Set(key) end
    win:Hide()
end

local function Card(i)
    local b = cards[i]
    if b then return b end
    b = UI.NavButton(win.content, CARD_H)
    b:SetPoint("TOPLEFT", win.content, "TOPLEFT", 10, -(44 + (i - 1) * (CARD_H + GAP)))
    b:SetPoint("RIGHT", win.content, "RIGHT", -10, 0)
    b.dot = b:CreateTexture(nil, "ARTWORK")
    b.dot:SetSize(12, 12)
    b.dot:SetPoint("TOPLEFT", 12, -13)
    if UI.HasAtlas("WhiteCircle-RaidBlips") then b.dot:SetAtlas("WhiteCircle-RaidBlips")
    else b.dot:SetTexture("Interface\\Buttons\\WHITE8X8") end
    b.text:ClearAllPoints()
    b.text:SetPoint("TOPLEFT", 32, -10)
    b.text:SetPoint("RIGHT", b.count, "LEFT", -6, 0)
    b.count:ClearAllPoints()
    b.count:SetPoint("TOPRIGHT", -10, -11)
    b.desc = UI.DimText(b, nil, "GameFontHighlightSmall")
    b.desc:SetPoint("TOPLEFT", 32, -30)
    b.desc:SetPoint("RIGHT", -10, 0)
    b.desc:SetJustifyH("LEFT")
    b:SetScript("OnClick", function(self) if self.key then Pick(self.key) end end)
    cards[i] = b
    return b
end

local function Fill()
    local G = ns.Goals
    if not G then return end
    local active, n = G.Active(), 0
    for _, key in ipairs(G.ORDER) do
        if G.Get(key) and G.Available(key) then
            n = n + 1
            local b = Card(n)
            b.key = key
            b.dot:SetVertexColor(G.Color(key))
            b.text:SetText(G.Name(key))
            b.count:SetText(key == active and L.QUEUE_CURRENT or "")
            b.desc:SetText(L[DESC[key]] or "")
            b:SetSelected(key == active)
            b:Show()
        end
    end
    for i = n + 1, #cards do cards[i]:Hide() end
    -- (le module Guide décoché : pas de montée guidée, on le dit)
    local noGuide = not G.Get("level")
    win.note:SetShown(noGuide)
    local h = 44 + n * (CARD_H + GAP) + (noGuide and 30 or 0) + 14
    win:SetHeight(h + 40)
end

local function Build()
    if win then return end
    win = UI.MapWindow("MyMapIsRichGoalPicker", W, 260, L.GOAL_PICK_TITLE, nil, 8800)
    win.intro = UI.DimText(win.content, L.GOAL_PICK_INTRO)
    win.intro:SetPoint("TOPLEFT", 12, -8)
    win.intro:SetPoint("RIGHT", win.content, "RIGHT", -12, 0)
    win.intro:SetJustifyH("LEFT")
    win.note = UI.DimText(win.content, L.GOAL_NO_GUIDE, "GameFontDisableSmall")
    win.note:SetPoint("BOTTOMLEFT", 12, 12)
    win.note:SetPoint("RIGHT", win.content, "RIGHT", -12, 0)
    win.note:SetJustifyH("LEFT")
    win.close:SetScript("OnClick", function() win:Hide() end)
    F.RegisterWindow(win, {
        onBack = function() win:Hide() end,
        first = function()
            for _, b in ipairs(cards) do
                if b:IsShown() and b.isSelected then return b end
            end
            return cards[1]
        end,
    })
end

function GP.Open()
    if not (ns.db and ns.Goals) then return end
    Build()
    Fill()
    win:ClearAllPoints()
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    win:Show()
    win:Raise()
end

function GP.Shown() return win and win:IsShown() or false end

function GP.Toggle()
    if GP.Shown() then win:Hide() else GP.Open() end
end

-- (l'objectif changé ailleurs pendant qu'elle est ouverte : elle suit)
ns.On("GOAL", function() if GP.Shown() then Fill() end end)
ns.On("MODULES", function() if GP.Shown() then Fill() end end)
