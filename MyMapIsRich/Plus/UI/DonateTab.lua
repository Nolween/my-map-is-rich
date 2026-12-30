-- Onglet « Découvrir » : en haut, le Discord des addons ; puis « Mes
-- projets », les addons de l'auteur et leur page (les deux dans
-- UI/Projects.lua).
-- D'après la charte : un panneau ; en haut la bande du Discord, dessous les
-- projets.
-- Pas de don ici, ni lien ni QR code : Blizzard interdit aux addons d'en
-- demander en jeu (UI Add-On Development Policy, règle 5).
-- Ce fichier est le même dans chaque addon (My Gamepad Is Rich, My Guild Is
-- Rich, My Interface Is Rich, My Map Is Rich, My Minigame Is Rich, OpenMap On
-- Gamepad) : le
-- modifier dans tous. Le nom de l'onglet : TAB_DONATE.
local _, root = ...
local ns = root.Plus
local UI = ns.UI

local CONTENT_W = 820
local BAND_GAP = 10             -- (entre la bande du Discord et les projets)
local MARGIN = 4                -- (au moins, au-dessus et au-dessous du contenu)

-- L'icône de l'onglet : un coffre au trésor (ce qu'il y a à découvrir) ; une
-- boîte du jeu si ce client ne connaît pas le coffre
local CHEST = "Interface\\Icons\\INV_Misc_TreasureChest02b"
UI.DONATE_ICON = (GetFileIDFromPath and not GetFileIDFromPath(CHEST)) and "Interface\\Icons\\INV_Box_01" or CHEST

function UI.BuildDonatePage(page)
    -- (sous la bande d'accueil des écrans, s'il y en a une : My Gamepad Is
    -- Rich, OpenMap On Gamepad ; toute la page sinon : My Guild Is Rich)
    local box = UI.Inset(page)
    box:SetPoint("TOPLEFT", 0, UI.PAGE_TOP or 0)
    box:SetPoint("BOTTOMRIGHT", 0, 0)

    local content = CreateFrame("Frame", nil, box)
    content:SetWidth(CONTENT_W)

    -- (« Mes projets », sous la bande du Discord, posée à la fin)
    local projects, links = UI.BuildProjects(content, CONTENT_W)
    local top = -(UI.DISCORD_H + BAND_GAP)
    projects:SetPoint("TOPLEFT", content, "TOPLEFT", 0, top)
    top = top - projects:GetHeight()

    content:SetHeight(-top)
    content:SetPoint("CENTER", 0, 0)

    -- Le Discord, tout en haut (construit en dernier : la recherche de My
    -- Interface Is Rich retrouve les champs dans l'ordre où ils sont faits)
    local discord, discordLink = UI.BuildDiscord(content, CONTENT_W)
    discord:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
    links[#links + 1] = discordLink

    -- (une page trop basse, My Gamepad Is Rich, My Minigame Is Rich : le
    -- contenu rétrécit juste ce qu'il faut pour tenir)
    local function Fit()
        local h, need = box:GetHeight() or 0, content:GetHeight() + 2 * MARGIN
        content:SetScale((h > 0 and h < need) and h / need or 1)
    end
    box:SetScript("OnSizeChanged", Fit)
    box:SetScript("OnShow", Fit)
    Fit()

    page:SetScript("OnHide", function()
        for _, l in ipairs(links) do l:ClearFocus() end
    end)
end
