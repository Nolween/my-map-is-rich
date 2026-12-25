-- Les objectifs dans la fenêtre de l'addon (3.6.0, maquette « Tes objectifs
-- dans la colonne »). Jusqu'à la 3.5.3, ce fichier était « Tes objectifs », une
-- page de plus avec sa liste et son détail : la colonne de la fenêtre
-- (UI/MainFrame.lua) la remplace, et chaque objectif s'ouvre droit sur son écran.
-- Il en reste ici les deux écrans qui n'ont besoin d'aucun module :
--   Classique       ce que montrent la carte, le suivi et ton chemin
--   Quêtes libres   la même page, avec le tri de tes quêtes. Avec le module
--                   Guide, l'écran Niveau (MyMapIsRich_Guide/Level.lua) prend sa
--                   place : il s'inscrit après, sous la même clé
--   GH.Show(clé), GH.Toggle()   la fenêtre sur un objectif, sinon le tien
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local P = ns.Pad
local F = ns.Focus
local OS = ns.ObjectiveScreens

local GH = {}
ns.GoalsHome = GH

local GAP = 12
local PAD = 22
local SORT_H = 30
local I = "Interface\\Icons\\"
local SEEN = {
    { "HOME_ON_MAP", I .. "INV_Misc_Map_01", "MAP" },
    { "HOME_ON_TRACKER", I .. "INV_Misc_Book_08", "TRACKER" },
    { "HOME_ON_PATH", I .. "Ability_Rogue_Sprint", "PATH" },
}

local wins = {}              -- clé -> le cadre de l'écran

-- (quêtes libres : le tri de tes quêtes, le même que dans le panneau de la carte)
local function BuildSorts(col, w)
    local QP = ns.QuestPanel
    local keys, labels
    if QP and QP.SortKeys then keys, labels = QP.SortKeys() end
    local label = UI.Label(col, L.HOME_CHOICE_FREE)
    label:SetPoint("TOPLEFT", col.text, "BOTTOMLEFT", 0, -24)
    local out = {}
    for i, key in ipairs(keys or {}) do
        local b = UI.NavButton(col, SORT_H)
        b:SetLevel(2)
        b:SetTextLeft(12)
        b.text:SetText(L[labels[key]] or key)
        b.sort = key
        b:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -8 - (i - 1) * (SORT_H + 4))
        b:SetWidth(w)
        b:SetScript("OnClick", function(self)
            QP.SetSort(self.sort)
            GH.Refresh()
        end)
        out[i] = b
    end
    return out
end

local function Build(key)
    if wins[key] then return wins[key] end
    local win = CreateFrame("Frame", nil, OS.Host(key))
    win:SetAllPoints()
    wins[key] = win
    local w = math.floor((OS.W - 2 * GAP) / 3)
    for i, s in ipairs(SEEN) do
        local col = UI.Inset(win)
        col:SetPoint("TOPLEFT", win, "TOPLEFT", (i - 1) * (w + GAP), 0)
        col:SetSize(w, OS.COL_H)
        local box = col:CreateTexture(nil, "ARTWORK")
        box:SetSize(48, 48)
        box:SetPoint("TOPLEFT", PAD, -PAD)
        UI.Fill(box, "well", 1)
        local icon = col:CreateTexture(nil, "OVERLAY")
        icon:SetSize(44, 44)
        icon:SetPoint("CENTER", box, "CENTER")
        icon:SetTexture(s[2])
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local title = UI.Text(col, "GameFontNormalLarge", L[s[1]])
        title:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -14)
        col.text = UI.Text(col, "GameFontHighlight", L["HOME_" .. key:upper() .. "_" .. s[3]] or "")
        col.text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
        col.text:SetWidth(w - 2 * PAD)
        col.text:SetJustifyH("LEFT")
        if col.text.SetSpacing then col.text:SetSpacing(3) end
        if key == "free" and i == 1 then win.sorts = BuildSorts(col, w - 2 * PAD) end
    end
    OS.Bar(win, {
        goal = key,
        Subject = function() return UI.GoalName(key) end,
        Followed = function() return ns.Goals ~= nil and ns.Goals.Active() == key end,
        Follow = function() if ns.Goals then ns.Goals.Set(key) end end,
        still = key == "none",
    })
    OS.Pad(key, {
        first = function()
            for _, b in ipairs(win.sorts or {}) do if b.isSelected then return b end end
            return win.bar.follow:IsShown() and win.bar.follow or nil
        end,
    })
    return win
end

function GH.Refresh()
    local QP = ns.QuestPanel
    local by = QP and QP.SortBy and QP.SortBy()
    for _, win in pairs(wins) do
        for _, b in ipairs(win:IsVisible() and win.sorts or {}) do b:SetSelected(b.sort == by) end
    end
end

local function Screen(key, label, order)
    OS.Register({ key = key, label = label, order = order,
        Open = function()
            Build(key)
            OS.Show(key)
            GH.Refresh()
        end,
        Close = function() OS.Close(key) end,
        Shown = function() return OS.Shown(key) end })
end
Screen("free", "GOAL_FREE", 1.2)
Screen("none", "GOAL_NONE", 9)

-- « Objectif » en haut du panneau de la carte, « Régler › » : la fenêtre sur cet
-- objectif, sinon sur le tien
function GH.Show(key)
    if not ns.db then return end
    if key then UI.Show("goals", key) else UI.OpenGoals() end
end

-- Le bouton « Objectif » du suivi et la touche Objectif, carte fermée : la
-- fenêtre sur ton objectif, ou refermée si elle montre déjà les objectifs
function GH.Toggle()
    if UI.Shown("goals") then UI.Hide() else GH.Show() end
end

-- À la manette : les boutons communs des écrans d'objectif (Y y aller), les
-- autres comme les fenêtres
local function Mine()
    for key, win in pairs(wins) do
        if win:IsVisible() and OS.Active(key) then return key, win end
    end
end
P.DefineContext("goalshome", 58, function() return Mine() ~= nil end, "window")
OS.PadKeys("goalshome", function() return (Mine()) end, function()
    local key, win = Mine()
    return key ~= "none" and win or nil
end)
P.SetAction("goalshome", "PAD2", function() UI.Hide() end, "HINT_CLOSE")
F.WINDOW_CONTEXTS.goalshome = true

ns.On("OPTIONS", function() GH.Refresh() end)
