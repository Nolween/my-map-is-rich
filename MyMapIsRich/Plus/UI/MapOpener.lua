-- Ouvrir la carte du jeu sans la contaminer (2.8.1).
--
-- L'addon n'appelle jamais ToggleWorldMap : l'ouverture de la carte tournerait
-- en son nom, l'interface manette du jeu en prendrait l'état, et le jeu
-- bloquerait ensuite SetPreferredGamepadInteractTarget jusqu'au /reload. Le
-- blocage vient plus tard, pas dans la seconde : ns.Risky ne le voyait pas
-- (de la 1.16 à la 2.8.0, douze gestes ouvraient encore la carte ainsi).
--
-- Ce qui reste, repris de My Guild Is Rich (UI/QuestButton.lua) :
--   - au clic : un bouton sécurisé, cliqué par le joueur, clique à son tour
--     le bouton « Carte du monde » du jeu. C'est le code du jeu qui ouvre la
--     carte : rien n'est contaminé.
--       souris  : un voile invisible (MyMapIsRichPlusOpenMap) se pose sur
--                 l'élément survolé qui ouvre la carte (MO.Attach), puis le
--                 clic revient à l'élément, qui trouve la carte ouverte ;
--       manette : le bouton A du tutoriel et de la visite (les seuls pris
--                 carte fermée) est un tel bouton (MO.NewSecure, MO.Arm).
--   - sinon (une commande, un raccourci, un combat) : l'action attend que le
--     joueur ouvre la carte (MAP_SHOW), et la discussion le lui dit (MO.After).
-- Rien de tout ça en combat : le jeu fige les boutons sécurisés.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI

local MO = {}
ns.MapOpener = MO
UI.MapOpener = MO

local WAIT = 60          -- s : l'action attend l'ouverture de la carte jusque-là
local SETTLE = 0.3       -- s : la vue posée, après l'ouverture (comme avant)

-- Le bouton du jeu qui ouvre la carte
local TARGETS = { "WorldMapMicroButton", "MiniMapWorldMapButton", "QuestLogMicroButton" }
function MO.Target()
    for _, name in ipairs(TARGETS) do
        local b = _G[name]
        if type(b) == "table" and b.Click and b.IsObjectType and b:IsObjectType("Button") then return b end
    end
    return nil
end

-- Le clic d'un bouton sécurisé peut-il ouvrir la carte maintenant ?
function MO.Ready()
    return not InCombatLockdown() and not ns.Conflict() and not ns.MapShown() and MO.Target() ~= nil
end

---------------------------------------------------------------------------
-- Les boutons sécurisés
---------------------------------------------------------------------------
function MO.NewSecure(name, parent)
    local b = CreateFrame("Button", name, parent or UIParent, "SecureActionButtonTemplate")
    -- (au relâchement, comme un clic ordinaire ; sans useOnKeyDown, le
    -- réglage ActionButtonUseKeyDown du jeu ferait ignorer ces clics)
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    return b
end

local openedAt = -100    -- le dernier clic qui ouvre la carte (GetTime)

-- Prépare un bouton sécurisé : son clic ouvrira la carte (want vrai et
-- possible), ou ne fera rien. Rend vrai s'il l'ouvrira. (Hors combat : dans
-- son PreClick.)
function MO.Arm(b, want)
    if InCombatLockdown() then return false end
    local target = want and MO.Ready() and MO.Target()
    if target then
        b:SetAttribute("type", "click")
        b:SetAttribute("clickbutton", target)
        openedAt = GetTime()
        return true
    end
    b:SetAttribute("type", nil)
    b:SetAttribute("clickbutton", nil)
    return false
end

---------------------------------------------------------------------------
-- Après l'ouverture : l'action de l'élément
---------------------------------------------------------------------------
local pending            -- { run, at } : l'action qui attend la carte

local function Run(run)
    if not run then return end
    local ok, err = pcall(run)
    if not ok and geterrorhandler then geterrorhandler()(err) end
end

-- Le nom de la touche du jeu qui ouvre la carte (M d'ordinaire)
local function MapKey()
    local key = GetBindingKey and GetBindingKey("TOGGLEWORLDMAP")
    if not key then return "M" end
    return (GetBindingText and GetBindingText(key)) or key
end

local function Hint()
    if ns.Conflict() then return end
    ns.Print(L.MAP_OPEN_TO_GO:format(MapKey()))
end

-- run (ou rien) quand la carte est ouverte : tout de suite si elle l'est, un
-- instant après si un clic vient de l'ouvrir ; sinon au prochain MAP_SHOW,
-- dans la minute, et la discussion dit d'ouvrir la carte. Jamais ToggleWorldMap.
function MO.After(run)
    if ns.MapShown() then
        if GetTime() - openedAt < 1 then
            C_Timer.After(SETTLE, function() if ns.MapShown() then Run(run) end end)
        else
            Run(run)
        end
        return
    end
    pending = { run = run, at = GetTime() }
    if GetTime() - openedAt < 1 then
        -- (un clic vient d'armer l'ouverture : le message seulement si elle n'a pas eu lieu)
        C_Timer.After(1, function() if pending and not ns.MapShown() then Hint() end end)
    else
        Hint()
    end
end

---------------------------------------------------------------------------
-- À la souris : le voile posé sur l'élément survolé
---------------------------------------------------------------------------
local overlay

local function HideOverlay()
    if not overlay or InCombatLockdown() then return end
    local target = overlay.target
    overlay.target = nil
    overlay:Hide()
    overlay:ClearAllPoints()
    if target and target.UnlockHighlight then target:UnlockHighlight() end
end

local function Wants(frame)
    local w = frame and frame.mapOpener
    if w == true then return true end
    if type(w) ~= "function" then return false end
    local ok, r = pcall(w, frame)
    return ok and r and true or false
end

local function Overlay()
    if overlay then return overlay end
    overlay = MO.NewSecure("MyMapIsRichPlusOpenMap", UIParent)
    -- (le clic gauche seulement : ces éléments n'ont que lui)
    overlay:RegisterForClicks("LeftButtonUp")
    -- (pas un élément pour la manette : Pad/Focus.lua, et A ne le presse pas)
    overlay.noGamepad = true
    overlay.noPadPress = true
    overlay:Hide()
    -- (la souris passe de l'élément au voile : l'élément garde sa
    -- surbrillance et son info-bulle)
    overlay:SetScript("OnEnter", function(self)
        local target = self.target
        if not target then return end
        if target.LockHighlight then target:LockHighlight() end
        local onEnter = target:GetScript("OnEnter")
        if onEnter then pcall(onEnter, target) end
    end)
    overlay:SetScript("OnLeave", function(self)
        local target = self.target
        if target then
            local onLeave = target:GetScript("OnLeave")
            if onLeave then pcall(onLeave, target) end
        end
        HideOverlay()
    end)
    overlay:SetScript("PreClick", function(self, mouse)
        local target = self.target
        self.clicked = target
        MO.Arm(self, target and target:IsEnabled() and Wants(target))
    end)
    -- (puis le clic revient à l'élément : il trouve la carte ouverte, ou
    -- l'attend, MO.After)
    overlay:SetScript("PostClick", function(self, mouse)
        local target = self.clicked
        self.clicked = nil
        if target and target:IsVisible() and target:IsEnabled() then target:Click(mouse) end
    end)
    return overlay
end

local function ShowOverlay(frame)
    if InCombatLockdown() or not frame:IsVisible() then return end
    local o = Overlay()
    if o.target == frame and o:IsShown() then return end
    if o.target and o.target ~= frame and o.target.UnlockHighlight then o.target:UnlockHighlight() end
    o.target = frame
    -- (enfant de UIParent, jamais de nos cadres : un cadre qui porte un
    -- enfant protégé ne bougerait plus en combat)
    o:ClearAllPoints()
    o:SetFrameStrata(frame:GetFrameStrata())
    o:SetFrameLevel(math.min(65535, frame:GetFrameLevel() + 5))
    o:SetAllPoints(frame)
    o:Show()
end

-- Cet élément ouvre la carte : wants (facultatif) dit s'il l'ouvre en ce
-- moment (wants(element) ; sans lui, toujours). Son OnClick passe par MO.After.
function MO.Attach(frame, wants)
    if not frame or frame.mapOpener ~= nil then return end
    frame.mapOpener = wants or true
    frame:HookScript("OnEnter", function(self)
        -- (seulement sous la souris : la manette passe par ses propres boutons)
        if not self:IsMouseOver() then return end
        if MO.Ready() and Wants(self) then ShowOverlay(self) end
    end)
    frame:HookScript("OnHide", function(self)
        if overlay and overlay.target == self then HideOverlay() end
    end)
end

---------------------------------------------------------------------------
-- Les événements
---------------------------------------------------------------------------
-- (la carte ouverte : l'action qui l'attendait ; le voile retiré une fois le
-- clic fini, pas pendant)
ns.On("MAP_SHOW", function()
    C_Timer.After(0, HideOverlay)
    local p = pending
    pending = nil
    if not p or GetTime() - p.at > WAIT then return end
    C_Timer.After(SETTLE, function() if ns.MapShown() then Run(p.run) end end)
end)

-- (le combat commence : le voile retiré tant qu'on le peut encore)
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", HideOverlay)
