-- Les sujets La carte et La minimap de la famille « Ma carte » (3.4.0 ; avant,
-- les rubriques Carte, Minimap et Interface : celle-ci est passée dans « Confort
-- et manette », UI/SettingsPages.lua). Ce que montre la carte (les calques et
-- leurs détails) a ses sujets dans UI/SettingsNav.lua, et se règle aussi au rail
-- (UI/Layers.lua) ; ici, son aspect :
--   La carte   à l'ouverture, la taille de la carte réduite, le zoom maximal,
--              la taille des icônes, les zones inexplorées ; ce qu'elle écrit
--              (niveaux, grottes), Ctrl+clic, les donjons ; les quêtes cachées
--   La minimap ce que l'addon pose dessus (le trajet, les étapes du chemin, les
--              quêtes, la récolte : 2.8.1), la minimap mêlée à la carte de
--              près, le bouton autour d'elle
-- Chaque réglage passe par ns.Map (Map/Api.lua, Map/Settings.lua) ou
-- ns.db.options, et la carte se redessine aussitôt. Les pièces : le jeu de
-- UI/SettingsPages.lua (ns.SettingsKit).
-- À la manette : la croix va d'un réglage à l'autre, A coche ou presse.
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local K = ns.SettingsKit

local LABEL_W = 200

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

-- Les réglages de la carte remis à leur valeur d'origine : ceux d'ici, et
-- ceux qui ne se règlent plus depuis la 2.4.0 (« Réglages par défaut », en bas
-- de l'accueil de Réglages, et /mmir reset ; la migration de Plus/Core.lua)
K.MAP_FIXED = { "darkening", "darkenColor", "colorMatch", "desaturate", "iconsFrom", "soften", "playerArrow",
    "minimapMix", "minimapFrom", "minimapDeep", "cityMinimap", "gapMinimap", "questSource", "allQuests", "questTracked" }
-- (et ceux de chaque sujet de Réglages, lus dans leur liste, mapKeys, et ceux
-- des calques, UI/Layers.lua : un réglage ajouté à un sujet revient tout seul,
-- 3.5.0. Les épingles et le chemin eux-mêmes ne changent pas)
function K.ResetMap()
    for _, key in ipairs(K.MAP_FIXED) do ns.Map.Settings.Set(key, nil) end
    for _, r in ipairs(K.RUBRICS) do
        for _, key in ipairs(r.mapKeys or {}) do ns.Map.Settings.Set(key, nil) end
    end
    if ns.Layers and ns.Layers.ResetKeys then ns.Layers.ResetKeys() end
    ns.Map.Settings.Refresh()
end

-- Un curseur de la carte (ses bornes : Map/Look.lua)
local function Slider(c, key, label, fmt, opts)
    opts = opts or {}
    local lo, hi, step = ns.Map.Look.Range(key)
    local s = K.Slider(c, label, lo, hi, step, fmt, function() return Get(key) end,
        opts.set or function(v) Set(key, v) end, { labelW = LABEL_W, barW = 240 })
    if s and opts.tip then UI.Tip(s, label, opts.tip) end
    return s
end

local I = "Interface\\Icons\\"

---------------------------------------------------------------------------
-- Carte
---------------------------------------------------------------------------
K.Rubric({ id = "map", family = "map", order = 2, label = "SET_MAP_RUBRIC", intro = "SET_MAP_DESC", icon = I .. "INV_Misc_Map_01",
    keys = { "centerOnOpen" },
    mapKeys = { "iconScale", "maxZoom", "unexplored", "zoneLevels", "underground", "ctrlClickPin", "dungeonInside",
        "dungeonMinimap", "entranceClick" },
    reset = function() ns.Map.SetSmallScale(1) end,   -- (la taille de la carte réduite, 2.3.6)
    build = function(c)
        local Look = ns.Map.Look
        local go, so = K.Opt("centerOnOpen")
        K.Stepper(c, L.OPT_OPEN_AT, { { true, L.OPT_OPEN_ME }, { false, L.OPT_OPEN_LEFT } },
            function() return go() and true or false end, so, { labelW = LABEL_W, tip = L.OPT_CENTER_OPEN_TIP })
        -- (2.3.6 : la taille de la carte réduite, de 70 à 200 % depuis la 2.5.0 ;
        -- ses textes ne changent pas, la liste des quêtes suit sa hauteur, et elle
        -- ne dépasse jamais de l'écran : Map/View.lua)
        local mapSize = K.Slider(c, L.OPT_MAP_SMALL_SCALE, 0.7, 2, 0.05, Percent, ns.Map.SmallScale, ns.Map.SetSmallScale,
            { labelW = LABEL_W, barW = 240 })
        if mapSize then UI.Tip(mapSize, L.OPT_MAP_SMALL_SCALE, L.OPT_MAP_SMALL_SCALE_TIP) end
        Slider(c, "maxZoom", L.OPT_MAP_MAX_ZOOM, Times, { tip = L.OPT_MAP_MAX_ZOOM_TIP, set = function(v) Look.SetMaxZoom(v) end })
        Slider(c, "iconScale", L.OPT_MAP_ICON_SCALE, Percent, { tip = L.OPT_MAP_ICON_SCALE_TIP })
        local grade = Look.HasGrade()
        local unexplored = { { "show", L.OPT_MAP_UNEXPLORED_SHOW } }
        if grade then unexplored[#unexplored + 1] = { "dim", L.OPT_MAP_UNEXPLORED_DIM } end
        unexplored[#unexplored + 1] = { "hide", L.OPT_MAP_UNEXPLORED_HIDE }
        K.Stepper(c, L.OPT_MAP_UNEXPLORED, unexplored, Look.Unexplored, function(v) Look.SetUnexplored(v) end,
            { labelW = LABEL_W, tip = grade and L.OPT_MAP_UNEXPLORED_TIP or L.OPT_MAP_UNEXPLORED_TIP_NODIM })
        K.Next(c)
        K.Section(c, L.SET_ON_MAP)
        local g1, s1 = MapKey("zoneLevels", true)
        local g2, s2 = MapKey("underground", true)
        local g3, s3 = MapKey("ctrlClickPin", true)
        local g4, s4 = MapKey("dungeonInside", true)
        local g5, s5 = MapKey("dungeonMinimap")
        K.Grid(c, {
            { L.OPT_MAP_ZONE_LEVELS, g1, s1, L.OPT_MAP_ZONE_LEVELS_TIP },
            { L.OPT_MAP_UNDERGROUND, g2, s2, L.OPT_MAP_UNDERGROUND_TIP },
            -- (1.9.0 : Ctrl+clic ajoute au chemin ; la clé garde son nom d'avant)
            { L.OPT_MAP_CTRL_PATH, g3, s3, L.OPT_MAP_CTRL_PATH_TIP },
            { L.OPT_MAP_DUNGEON_INSIDE, g4, s4, L.OPT_MAP_DUNGEON_INSIDE_TIP },
            { L.OPT_MAP_DUNGEON_MINIMAP, g5, s5, L.OPT_MAP_DUNGEON_MINIMAP_TIP },
            -- (Dungeon Journal et NeedRoll : des addons, s'ils sont installés)
            { L.OPT_MAP_ENTRANCE_JOURNAL, function() return Get("entranceClick") == "journal" end,
                function(on) ns.Map.Settings.Set("entranceClick", on and "journal" or "map") end, L.OPT_MAP_ENTRANCE_JOURNAL_TIP },
        })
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
    end })

---------------------------------------------------------------------------
-- Minimap
---------------------------------------------------------------------------
K.Rubric({ id = "minimap", family = "map", order = 3, label = "SET_MINIMAP", intro = "SET_MINIMAP_DESC",
    icon = I .. "INV_Misc_Spyglass_02",
    keys = { "travelMinimap" },
    mapKeys = { "pathMinimap", "questMinimap", "gatherMinimap", "minimapTerrain", "minimap" },
    -- (le bouton autour de la minimap a son propre réglage : MinimapButton.lua)
    reset = function() if ns.MinimapButton then ns.MinimapButton.SetShown(true) end end,
    build = function(c)
        -- (2.8.1 : tout ce que l'addon pose sur la minimap, ici : le trajet
        -- (Travel/Minimap.lua), les étapes du chemin (Layers/Path.lua), les quêtes
        -- (Layers/QuestMinimap.lua), la récolte (MyMapIsRich_Gathering/GatherMinimap.lua). Les trois
        -- dernières cases restent aussi dans les détails de leur calque, et la minimap
        -- ne suit plus le calque éteint ; quelles quêtes, quels métiers, quels points
        -- se choisissent toujours au calque)
        -- (une icône par case, celle de son calque ; l'aide au survol : peu de texte)
        K.Section(c, L.SET_ON_MINIMAP)
        K.OptRow(c, "travelMinimap", L.OPT_TRAVEL_MINIMAP, L.OPT_TRAVEL_MINIMAP_TIP,
            { icon = I .. "Ability_Hunter_Pathfinding", tip = true })
        local gp, sp = MapKey("pathMinimap", true)
        K.Row(c, L.OPT_MM_PATH, L.OPT_MM_PATH_TIP, gp, sp, { icon = I .. "Ability_Rogue_Sprint", tip = true })
        local gq, sq = MapKey("questMinimap", true)
        K.Row(c, L.OPT_MM_QUESTS, L.OPT_MM_QUESTS_TIP, gq, sq,
            { icon = "Interface\\GossipFrame\\AvailableQuestIcon", tip = true })
        -- (3.0.0 : la récolte, seulement avec son module, MyMapIsRich_Gathering)
        if ns.Modules and ns.Modules.Enabled("gather") then
            local gg, sg = MapKey("gatherMinimap", true)
            K.Row(c, L.OPT_MM_GATHER, L.OPT_MM_GATHER_TIP, gg, sg, { icon = I .. "Trade_Mining", tip = true })
        end
        K.Next(c)
        -- (3.1.0 : le terrain dans les villes et les cavernes, où la minimap du jeu
        -- noircit : Layers/MinimapTerrain.lua)
        local gt, st = MapKey("minimapTerrain", true)
        K.Row(c, L.OPT_MM_TERRAIN, L.OPT_MM_TERRAIN_TIP, gt, st, { icon = I .. "INV_Misc_Map_01", tip = true })
        -- (la minimap du jeu mêlée à la carte, de près : Map/Close.lua)
        local gm, sm = MapKey("minimap", true)
        K.Row(c, L.OPT_MAP_MINIMAP, L.OPT_MAP_MINIMAP_TIP, gm, sm, { icon = I .. "INV_Misc_Spyglass_02", tip = true })
        -- (le bouton autour de la minimap : réglé par MinimapButton.lua)
        K.Row(c, L.OPT_MINIMAP, L.OPT_MINIMAP_TIP,
            function() return not ns.MinimapButton or ns.MinimapButton.IsShown() end,
            function(on) if ns.MinimapButton then ns.MinimapButton.SetShown(on) end end,
            { icon = "Interface\\AddOns\\MyMapIsRich\\Media\\Icon", tip = true })
    end })
