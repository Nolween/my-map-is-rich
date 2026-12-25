-- Les quêtes sur la carte plein écran (maquette « Les quêtes sur la carte
-- plein écran ») : un panneau à droite, sous les boutons du haut, sur toute
-- la hauteur.
--
-- Toujours affiché avec la carte, plein écran ou réduite : rien ne le cache,
-- que la carte qui se ferme. Plein écran, il est sur la carte, à droite ; la
-- carte réduite le pose dehors, collé à son bord droit.
-- À la manette, sur la carte plein écran, la manette y entre à l'ouverture
-- si la carte n'a pas son curseur, et le stick gauche y va de quête en quête
-- au lieu de faire marcher le personnage (en bas du fichier). Sinon, il reste
-- au repos (padPassive). RT y entre (Pad/MapNav.lua), comme A sur une quête au
-- curseur et la croix droite du jeu (son journal) : plus de curseur sur la carte, la
-- croix va de quête en quête (la carte y glisse), Y, X, LT le tri. RT, B ou la
-- croix gauche en ressortent (la croix gauche du jeu redonne ensuite le
-- curseur à la carte). Rien n'est écrit dans les cadres du jeu : ses gestes
-- sont seulement observés (hooksecurefunc, HookScript).
--
-- Le panneau (1.10.0) suit ton objectif (Goals/Goals.lua) : en haut, sa
-- pastille, son nom et « Changer » (LT : la fenêtre de l'addon sur Tes objectifs,
-- par-dessus la carte, 2.8.0 ; UI/GoalsHome.lua). Dessous :
--   quêtes libres,    les quêtes du journal, quatre tris à LB / RB (Proches,
--   Classique         Suivies, Par zone, Tout), une recherche (Classique,
--                     l'objectif « none », 3.2.0 : comme le journal du jeu) ;
--   montée guidée     le Guide (le module MyMapIsRich_Guide) : son circuit, ou
--                     « Que faire ? » ; sans le module, la liste.
-- En haut, le compte du journal sur son maximum, quel que soit l'objectif
-- (3.2.0) ; presque plein, « Abandonner les grises » à côté de la recherche.
-- A ou un clic sur une quête ouvre sa fiche à la place de la liste, comme le
-- journal de la carte du jeu : ses objectifs, son histoire, ses récompenses
-- (les objets, l'argent, l'expérience), le temps depuis toi ; Itinéraire (Y :
-- part tout de suite), Ajouter au chemin (View), Suivre (A), Abandonner (Menu,
-- deux appuis). B revient à la liste. La carte glisse jusqu'à la quête.
-- Le menu d'une quête : Y dans la liste, ou un clic droit, ouvre toutes ses
-- actions sans passer par la fiche (voir la quête, itinéraire, chemin,
-- suivre, partager, lien dans la discussion, abandonner après confirmation).
-- À la souris : clic la fiche, Maj+clic l'itinéraire tout de suite, clic
-- droit le menu.
-- Avec Spoken (facultatif), une quête qu'il double se lit à voix haute : le
-- haut-parleur de sa ligne, Écouter dans sa fiche, ou son menu (la manette).
local _, root = ...
local ns = root.Plus
local L = ns.L
local UI = ns.UI
local P = ns.Pad
local F = ns.Focus
local Db = ns.Quests.Db

local QP = {}
ns.QuestPanel = QP

local WIDTH = 400
local TOP = 64               -- px : sous les boutons du haut
local BOTTOM = 76            -- px : au-dessus des coordonnées et de la barre d'aide
local EDGE = 12
local ROW_H = 26
local OBJ_H = 16             -- px : la ligne d'un objectif, sous sa quête (2.3.3)
local PAGE_W = WIDTH - 12 - 22 - 6   -- px : le texte de la fiche (la barre de défilement à droite)
local ITEM_H = 40                    -- px : la case d'une récompense
local OPEN_QUIET = 0.35      -- s : le journal du jeu rouvert avec la carte (son état gardé) n'ouvre pas le nôtre
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t "   -- (la coche : la police du jeu n'a pas « ✓ »)
local QUEST_ICON = "|TInterface\\GossipFrame\\AvailableQuestIcon:12:12|t "   -- (3.2.0 : devant le compte du journal)

local panel, list, page, search
local entries = {}           -- les quêtes du journal : { index, questID, title, level, complete, zone, point, dist }
local items = {}             -- ce que la liste montre : { head = zone, count }, { quest = q }, ou
                             -- { obj = texte, done, owner = q } un objectif sous sa quête (2.3.3)
local sortBy = "zone"        -- "near" (proches), "watched" (suivies), "zone", "all" (tout, dans l'ordre du journal)
local SORTS = { "near", "watched", "zone", "all" }
local SORT_LABELS = { near = "TRACKER_FILTER_NEAR", watched = "TRACKER_FILTER_WATCHED", zone = "QUESTS_BY_ZONE",
    all = "TRACKER_FILTER_ALL" }

-- La largeur d'un texte entier, même quand il est coupé par « … » (2.5.0)
local function TextW(fs)
    return math.ceil(fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth())
end

-- (un onglet des tris : 12 px de part et d'autre de son nom, 2 de marge)
local TAB_TEXT_LEFT = 12
local TAB_PAD = TAB_TEXT_LEFT + 12 + 2

-- Les tris tiennent dans la largeur du panneau (2.5.0) : chaque onglet à la
-- largeur de son nom ; si la ligne dépasse (le texte agrandi, l'allemand), tous
-- rapetissent d'autant et leur nom finit par « … ». Sans manette, LB n'est
-- pas montré et Proches part du bord
local function FitTabs()
    if not (panel and panel.tabs) then return end
    local gap = 4
    local avail = WIDTH - 24
    local first = panel.tabs[SORTS[1]]
    first:ClearAllPoints()
    if panel.lb:IsShown() then
        first:SetPoint("LEFT", panel.lb, "RIGHT", gap, 0)
        avail = avail - panel.lb:GetWidth() - gap
    else
        first:SetPoint("LEFT", panel.sortRow, "LEFT", 0, 0)
    end
    if panel.rb:IsShown() then avail = avail - panel.rb:GetWidth() - gap end
    avail = avail - gap * (#SORTS - 1)
    local want, total = {}, 0
    for i, key in ipairs(SORTS) do
        want[i] = TextW(panel.tabs[key].text) + TAB_PAD
        total = total + want[i]
    end
    local k = total > avail and avail / total or 1
    for i, key in ipairs(SORTS) do
        panel.tabs[key]:SetWidth(math.max(30, math.floor(want[i] * k)))
    end
end

local selected               -- le questID choisi
local view = "list"          -- "list", "quest" (la fiche de la quête choisie), "guide" (le Guide à la place de la liste)
                             -- ou "route" (« Ta route », UI/PathView.lua, 1.13.1),
                             -- ou "dungeon" (l'objectif Donjon, MyMapIsRich_Dungeons/DungeonPanel.lua, 1.15.1),
                             -- ou "gear" (l'objectif Équipement, MyMapIsRich_Gear/GearPanel.lua, 2.1.1),
                             -- ou "craft" (l'objectif Métiers, MyMapIsRich_Crafts/CraftPanel.lua, 2.2.1),
                             -- ou "raid" (l'objectif Raid, MyMapIsRich_Raids/RaidPanel.lua, 2.3.1)
local readCache = {}         -- questID → ce que le journal dit de la quête (Details)
local openedAt, userAt = -10, -10
local focused = false        -- la manette dans le panneau (QP.Focus)
local focusedAt = 0          -- ... depuis quand (GetTime)
local armed                  -- le questID dont l'abandon attend sa confirmation (AbandonPress)
local menuFrame              -- le cadre du menu d'une quête (UI.ShowMenu)
local menuQuest              -- le questID du menu ouvert (nil : pas de menu à nous)
local SetFocused             -- (plus bas)
local spotlit                -- la quête annoncée aux marqueurs (Layers/QuestMarks.lua), ou nil
local moved = false          -- la manette a choisi une quête dans la liste (pas seulement la première)

-- La quête choisie pour de bon (sa fiche ouverte, ou une quête où la manette
-- est allée dans la liste) : les marqueurs des autres quêtes pâlissent
-- (« QUEST_SPOTLIGHT »)
local function Spot()
    local id = panel and panel:IsShown() and (view == "quest" or (focused and moved)) and selected or nil
    if id == spotlit then return end
    spotlit = id
    ns.Fire("QUEST_SPOTLIGHT", id)
end

local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    local results = { pcall(fn, ...) }
    if not results[1] then return end
    return unpack(results, 2)
end

local function Map() return _G.WorldMapFrame end
local function T() return ns.Travel end
local function Pl() return ns.TravelPlanner end

local function Duration(secs)
    if ns.RouteHud and ns.RouteHud.Duration then return ns.RouteHud.Duration(secs) end
    return tostring(math.floor(secs or 0))
end

local function Yards(d)
    if ns.RouteHud and ns.RouteHud.Yards then return ns.RouteHud.Yards(d) end
    return tostring(math.floor(d or 0))
end

---------------------------------------------------------------------------
-- Le journal du jeu (l'API moderne, sinon celle de Classic)
---------------------------------------------------------------------------
-- (la lecture du journal est celle de tout l'addon : Quests/Log.lua)
local function NumEntries() return ns.Quests.Log.NumEntries() end

local function InfoAt(i) return ns.Quests.Log.InfoAt(i) end

local function Objectives(q)
    local out = {}
    for _, o in ipairs(ns.Quests.Log.Objectives(q.questID, q.index)) do out[#out + 1] = { o.text, o.finished } end
    return out
end

-- La progression d'une quête, en une colonne : « 13/15 », « Terminée »
local function Progress(q)
    if q.complete then return L.QUESTS_DONE, true end
    local have, need = 0, 0
    for _, o in ipairs(Objectives(q)) do
        local a, b = o[1]:match("(%d+)%s*/%s*(%d+)")
        if a then have, need = have + tonumber(a), need + tonumber(b) end
    end
    if need > 0 then return ("%d/%d"):format(have, need), false end
    return "", false
end

-- (Quests/Log.lua : le type de suivi de Forever d'abord)
local function Watched(q)
    return ns.Quests.Log.IsWatched(q.questID, q.index) and true or false
end

-- Suivre une quête la met aussi en avant pour le jeu (sa flèche, son icône
-- dorée, et ce que suit WaypointUI : Quests/Log.lua, depuis la 1.7.1) ; ne
-- plus la suivre la retire, si c'était elle. A sur la fiche, la case de la
-- liste, son menu et celui du suivi passent tous par ici
local function ToggleWatch(q)
    local on = Watched(q)
    if C_QuestLog and C_QuestLog.AddQuestWatch and q.questID then
        local Log = ns.Quests and ns.Quests.Log
        if on then
            Call(C_QuestLog.RemoveQuestWatch, q.questID)
            if Log then Log.Unfocus(q.questID) end
        else
            Call(C_QuestLog.AddQuestWatch, q.questID)
            if Log then Log.Focus(q.questID) end
        end
    elseif on then
        Call(_G.RemoveQuestWatch, q.index)
    else
        Call(_G.AddQuestWatch, q.index)
    end
end

---------------------------------------------------------------------------
-- La voix de Spoken : la quête lue à voix haute, comme le bouton de lecture
-- de son journal (caché sous notre liste). Par sa porte publique
-- (Spoken/API.lua, « Stories ») : seulement s'il est là, compatible, et que
-- la quête a une voix (son module Quêtes allumé, un paquet de voix qui la
-- double). Spoken_Quests ne déclare ses quêtes qu'à l'entrée dans le monde :
-- tout se demande au moment de s'en servir.
---------------------------------------------------------------------------
local function Spoken()
    local S = _G.Spoken
    if type(S) ~= "table" or type(S.IsCompatible) ~= "function" or type(S.PlayStory) ~= "function"
        or type(S.HasStory) ~= "function" then return nil end
    if not Call(S.IsCompatible, S, 1) then return nil end
    return S
end

-- Pour savoir si une quête a une voix, et pour la lire, Spoken prépare sa
-- lecture : il choisit un instant la quête dans le journal du jeu pour en lire
-- le texte, puis rend celle d'avant. Un geste noté, comme les nôtres
-- (ns.Risky, Plus/Core.lua), et la réponse gardée par quête (questID → vrai /
-- faux) jusqu'à ce que Spoken change ses voix (ListenSpoken, plus bas) : il
-- n'est pas refait à chaque remplissage de la liste
local voiced = {}

local function HasVoice(q)
    local id = q and q.questID
    local S = id and Spoken()
    if not S then return false end
    if voiced[id] == nil then
        if not ns.Risky("SelectQuest") then return false end
        voiced[id] = Call(S.HasStory, S, "quest", id) and true or false
    end
    return voiced[id]
end

-- Spoken installé, son module Quêtes allumé, mais pas de voix pour la quête
-- (le plus souvent : aucun paquet de voix) : la phrase grise de sa fiche. Rien
-- si le joueur a coupé le module lui-même, ou si la réponse n'est pas connue
-- (le geste coupé par la garde)
local function VoiceNote(q)
    if not (q and q.questID and voiced[q.questID] == false) then return nil end
    local S = Spoken()
    if not S then return nil end
    if type(S.IsPartOn) == "function" and not Call(S.IsPartOn, S, "quests") then return nil end
    return L.QUESTS_LISTEN_NONE
end

-- (elle parle : ni en attente derrière une autre ligne, ni en pause ; Spoken
-- le lit dans sa file, sans rien préparer)
local function VoicePlaying(q)
    local S = q and q.questID and Spoken()
    return S and type(S.IsPlayingStory) == "function" and Call(S.IsPlayingStory, S, "quest", q.questID) and true or false
end

-- Lue si elle se tait (tout de suite, ou après la ligne en cours), arrêtée si
-- elle parle
local function ToggleVoice(q)
    local S = q and q.questID and Spoken()
    if not S then return end
    if VoicePlaying(q) and type(S.StopStory) == "function" then
        Call(S.StopStory, S, "quest", q.questID)
    elseif ns.Risky("SelectQuest") then
        Call(S.PlayStory, S, "quest", q.questID)
    end
end

-- La quête choisie dans le journal du jeu le temps de fn, puis celle d'avant
-- rendue (l'API moderne, celle de la carte de Forever, sinon celle de Classic)
local function WithSelected(q, fn)
    local CQ = C_QuestLog
    local index = q.index
    if CQ and CQ.GetLogIndexForQuestID and q.questID then
        local i = Plain(Call(CQ.GetLogIndexForQuestID, q.questID))
        if type(i) == "number" and i > 0 then index = i end
    end
    local ok, result
    -- (choisir une quête dans le journal du jeu coupé par la garde, Plus/Core.lua :
    -- lu sans la choisir ; l'API moderne lit par l'index et le questID)
    if not ns.Risky("SelectQuest") then
        ok, result = pcall(fn, index)
    elseif CQ and CQ.SetSelectedQuest and q.questID then
        local before = Plain(Call(CQ.GetSelectedQuest))
        Call(CQ.SetSelectedQuest, q.questID)
        ok, result = pcall(fn, index)
        if type(before) == "number" and before > 0 and before ~= q.questID then Call(CQ.SetSelectedQuest, before) end
    else
        local before = Plain(Call(_G.GetQuestLogSelection))
        Call(_G.SelectQuestLogEntry, index)
        ok, result = pcall(fn, index)
        if type(before) == "number" and before > 0 and before ~= index then Call(_G.SelectQuestLogEntry, before) end
    end
    if ok then return result end
end

local function Share(q)
    if not (IsInGroup and IsInGroup()) then
        ns.Print(L.SHARE_NO_GROUP)
        return
    end
    WithSelected(q, function() Call(_G.QuestLogPushQuest) end)
end

-- Abandonner une quête, comme le bouton du journal du jeu : la quête choisie
-- dans son journal, désignée comme celle à abandonner, puis abandonnée. Rien
-- n'est abandonné si le jeu ne confirme pas que c'est bien elle (la garde de
-- Plus/Core.lua qui couperait le choix laisserait une autre quête choisie).
-- (vrai : abandonnée)
local function Abandon(q)
    local CQ = C_QuestLog
    local set = (CQ and CQ.SetAbandonQuest) or _G.SetAbandonQuest
    local go = (CQ and CQ.AbandonQuest) or _G.AbandonQuest
    if type(set) ~= "function" or type(go) ~= "function" or not q.questID then return false end
    if not ns.Risky("SelectQuest") then return false end
    local index = q.index
    if CQ and CQ.GetLogIndexForQuestID then
        local i = Plain(Call(CQ.GetLogIndexForQuestID, q.questID))
        if type(i) == "number" and i > 0 then index = i end
    end
    -- (les deux journaux, le moderne et celui de Classic : Forever peut mêler
    -- leurs fonctions)
    if CQ and CQ.SetSelectedQuest then Call(CQ.SetSelectedQuest, q.questID) end
    if _G.SelectQuestLogEntry then Call(_G.SelectQuestLogEntry, index) end
    Call(set)
    local sure
    if CQ and CQ.GetAbandonQuest then
        sure = Plain(Call(CQ.GetAbandonQuest)) == q.questID
    elseif _G.GetAbandonQuestName then
        sure = Plain(Call(_G.GetAbandonQuestName)) == q.title
    elseif _G.GetQuestLogSelection then
        sure = Plain(Call(_G.GetQuestLogSelection)) == index
    elseif CQ and CQ.GetSelectedQuest then
        sure = Plain(Call(CQ.GetSelectedQuest)) == q.questID
    end
    if not sure then return false end
    local ok = pcall(go)
    return ok
end

local function Num(v)
    v = Plain(v)
    return type(v) == "number" and v or 0
end

local function Str(v)
    v = Plain(v)
    return type(v) == "string" and v or ""
end

-- Ce que le journal dit d'une quête, comme sa fiche dans le jeu : son
-- histoire, le résumé de ses objectifs, les objets au choix, les objets
-- donnés, l'argent, l'expérience, les sorts appris
local function Details(q)
    return WithSelected(q, function(index)
        local d = { choices = {}, rewards = {}, spells = {} }
        d.story, d.summary = Call(_G.GetQuestLogQuestText, index)
        d.story, d.summary = Str(d.story), Str(d.summary)
        local id = q.questID
        local function Items(kind, n, info, out)
            for i = 1, n do
                local name, texture, count, quality = info(i)
                name = Str(name)
                if name ~= "" then
                    out[#out + 1] = { kind = kind, i = i, name = name, texture = Plain(texture), count = Num(count),
                        quality = Plain(quality), link = Plain(Call(_G.GetQuestLogItemLink, kind, i, id)) }
                end
            end
        end
        Items("choice", Num(Call(_G.GetNumQuestLogChoices, id, true)),
            function(i) return Call(_G.GetQuestLogChoiceInfo, i, id) end, d.choices)
        Items("reward", Num(Call(_G.GetNumQuestLogRewards, id)),
            function(i) return Call(_G.GetQuestLogRewardInfo, i, id) end, d.rewards)
        d.money = Num(Call(_G.GetQuestLogRewardMoney, id))
        d.xp = Num(Call(_G.GetQuestLogRewardXP, id))
        local QI = C_QuestInfoSystem
        if QI and QI.GetQuestRewardSpells then
            local ids = Call(QI.GetQuestRewardSpells, id)
            for _, spellID in ipairs(type(ids) == "table" and ids or {}) do
                local info = QI.GetQuestRewardSpellInfo and Call(QI.GetQuestRewardSpellInfo, id, spellID)
                if type(info) == "table" and Str(info.name) ~= "" then
                    d.spells[#d.spells + 1] = { kind = "spell", name = Str(info.name), texture = Plain(info.texture), spellID = spellID }
                end
            end
        elseif _G.GetQuestLogRewardSpell then
            local texture, name = Call(_G.GetQuestLogRewardSpell)
            if Str(name) ~= "" then d.spells[1] = { kind = "spell", name = Str(name), texture = Plain(texture) } end
        end
        return d
    end)
end

-- (2.7.2, demandé par le joueur) Le résumé des objectifs d'une quête du
-- journal, comme le jeu l'écrit : le suivi des quêtes le montre sous la quête
-- de l'étape en cours. Lu une fois par quête, hors combat (la quête choisie un
-- instant dans le journal du jeu, comme pour la fiche), puis gardé : il ne
-- change pas. nil s'il n'y en a pas
QP.summaries = {}
function QP.Summary(questID, index)
    if not questID then return nil end
    local s = QP.summaries[questID]
    if s ~= nil then return s or nil end
    if InCombatLockdown() then return nil end
    -- (le choix coupé par la garde de Plus/Core.lua : le jeu rendrait le
    -- résumé de la quête déjà choisie, peut-être une autre ; rien plutôt)
    if not ns.Risky("SelectQuest") then return nil end
    local text = WithSelected({ questID = questID, index = index }, function(i)
        local _, summary = Call(_G.GetQuestLogQuestText, i)
        return Str(summary)
    end)
    QP.summaries[questID] = (type(text) == "string" and text ~= "") and text or false
    return QP.summaries[questID] or nil
end

-- (ce que la fiche montre, lu une fois par ouverture : relu à chaque
-- changement du journal, choisir une quête pourrait en annoncer un)
local function Read1(q, fresh)
    if fresh or not readCache[q.questID] then readCache[q.questID] = Details(q) or { choices = {}, rewards = {}, spells = {} } end
    return readCache[q.questID]
end

-- (/mmir focus : ce que la lecture trouve sur ce client)
function QP.Probe()
    local CQ = C_QuestLog or {}
    local function Has(f) return type(f) == "function" and L.YES or "-" end
    local line = ("SetSelectedQuest %s · SelectQuestLogEntry %s · GetQuestLogQuestText %s · GetNumQuestLogChoices %s · GetQuestLogRewardXP %s · GetQuestLogItemLink %s")
        :format(Has(CQ.SetSelectedQuest), Has(_G.SelectQuestLogEntry), Has(_G.GetQuestLogQuestText),
            Has(_G.GetNumQuestLogChoices), Has(_G.GetQuestLogRewardXP), Has(_G.GetQuestLogItemLink))
    local q
    for _, e in ipairs(entries) do
        if e.questID == selected then q = e break end
    end
    if q then
        local d = Details(q) or {}
        line = line .. ("\n  %s : histoire %d car. · résumé %d car. · au choix %d · donnés %d · argent %d · xp %d · sorts %d")
            :format(q.title, #(d.story or ""), #(d.summary or ""), #(d.choices or {}), #(d.rewards or {}),
                d.money or 0, d.xp or 0, #(d.spells or {}))
        -- (l'étiquette, 1 élite : celle de la base, celle du jeu)
        local base = Db.Quest(q.questID)
        line = line .. ("\n  étiquette : base %s · jeu %s · C_QuestLog.GetQuestTagInfo %s · GetQuestTagInfo %s")
            :format(tostring(base and base.tag or "-"), tostring(Db.GameTag(q.questID) or "-"),
                Has(CQ.GetQuestTagInfo), Has(_G.GetQuestTagInfo))
    end
    return line
end

local function LevelColor(level)
    if type(level) == "number" and GetQuestDifficultyColor then
        local c = GetQuestDifficultyColor(level)
        if type(c) == "table" and c.r then return c.r, c.g, c.b end
    end
    return 1, 0.82, 0
end

---------------------------------------------------------------------------
-- Les quêtes et la liste
---------------------------------------------------------------------------
-- (le point d'une quête sur la carte : plusieurs appels au jeu par quête, et
-- le journal change souvent à l'ouverture de la carte ; gardé 3 s)
local POINT_TTL = 3
local pointCache = {}           -- questID → { at, point }

local function QuestPoint(questID)
    local now = GetTime()
    local c = pointCache[questID]
    if c and now - c.at < POINT_TTL then return c.point end
    local okP, point = pcall(ns.TravelQuests.Point, questID)
    point = okP and point or nil
    pointCache[questID] = { at = now, point = point }
    return point
end

local function Read()
    wipe(entries)
    local here = Pl().PlayerPoint()
    local zone
    for i = 1, NumEntries() do
        local info = InfoAt(i)
        if info and info.title then
            if info.isHeader then
                zone = info.title
            elseif info.questID then
                -- (finie : ce que dit la ligne, sinon le journal relu par Quests/Log.lua, qui
                -- demande à C_QuestLog.IsComplete quand l'API moderne ne le dit pas)
                local lq = ns.Quests.Log.Quests()[info.questID]
                local q = { index = i, questID = info.questID, title = info.title, level = info.level,
                    complete = info.complete == true or info.complete == 1 or (lq and lq.complete) or false,
                    zone = zone or "" }
                local point = QuestPoint(q.questID)
                if point then
                    q.point = point
                    if here and here.cont == point.cont then q.dist = ns.TravelGraph.Dist(here, point) end
                end
                -- (la distance au plus proche de ce qu'il reste à faire, comme le
                -- suivi des quêtes : Quests/Where.lua ; sinon celle du point du jeu)
                local w = ns.Quests.Where and ns.Quests.Where.Of(q.questID, here or false)
                if w and w.dist then q.dist = w.dist end
                entries[#entries + 1] = q
            end
        end
    end
end

local function Filtered()
    -- (les minuscules et les accents de la recherche des lieux, UI/Places.lua :
    -- le cyrillique aussi ; « :lower() » ne touche qu'aux lettres A à Z)
    local norm = ns.Places and ns.Places.Norm or string.lower
    local text = search and norm(strtrim(search:GetText() or "")) or ""
    local out = {}
    for _, q in ipairs(entries) do
        if (text == "" or norm(q.title):find(text, 1, true) or norm(q.zone):find(text, 1, true))
            and (sortBy ~= "watched" or Watched(q)) then
            out[#out + 1] = q
        end
    end
    return out
end

-- (1.13.3) Les quêtes de ton chemin (Path/Path.lua) : questID -> le rang de
-- leur étape ; le losange d'or de la liste, « étape 3 de ton chemin » et
-- « Déjà dans ton chemin » dans la fiche
local inPath = {}
local function ReadPath()
    wipe(inPath)
    for i, st in ipairs(ns.Path and ns.Path.Steps() or {}) do
        local id = st.point and st.point.questID
        if id and not inPath[id] then inPath[id] = i end
        for _, qid in ipairs(st.quests or {}) do
            if not inPath[qid] then inPath[qid] = i end
        end
    end
end

-- (par distance, la plus proche d'abord ; sans distance, l'ordre du journal)
local function ByDist(a, b)
    if a.dist and b.dist then return a.dist < b.dist end
    if a.dist then return true end
    if b.dist then return false end
    return a.index < b.index
end

-- Les lignes (maquette « Carte-Journal ») : Proches, par distance ; Suivies,
-- celles à rendre d'abord, puis par distance ; Tout, en rubriques À rendre et
-- En cours, par niveau ; Par zone, une rubrique par zone

-- Une quête, puis, si elle n'est pas finie, ses objectifs (les choses à tuer
-- ou à ramasser, demandées par le joueur en 2.3.3) : une ligne chacun, sans
-- « quest », pour que la croix de la manette passe de quête en quête
local function AddQuest(q)
    items[#items + 1] = { quest = q }
    if q.complete then return end
    for _, o in ipairs(Objectives(q)) do
        items[#items + 1] = { obj = o[1], done = o[2], owner = q }
    end
end

local function BuildItems()
    wipe(items)
    ReadPath()
    local quests = Filtered()
    if sortBy == "all" then
        local turnin, active = {}, {}
        for _, q in ipairs(quests) do table.insert(q.complete and turnin or active, q) end
        local function ByLevel(a, b)
            if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
            return a.index < b.index
        end
        table.sort(turnin, ByLevel)
        table.sort(active, ByLevel)
        if #turnin > 0 then
            items[#items + 1] = { head = L.TRACKER_TURNIN_HEAD, count = #turnin }
            for _, q in ipairs(turnin) do AddQuest(q) end
        end
        if #active > 0 then
            items[#items + 1] = { head = L.TRACKER_ACTIVE_HEAD, count = #active }
            for _, q in ipairs(active) do AddQuest(q) end
        end
        return
    end
    if sortBy == "near" or sortBy == "watched" then
        table.sort(quests, function(a, b)
            if sortBy == "watched" and (a.complete and true or false) ~= (b.complete and true or false) then
                return a.complete and true or false
            end
            return ByDist(a, b)
        end)
        for _, q in ipairs(quests) do AddQuest(q) end
        return
    end
    local zones, byZone = {}, {}
    for _, q in ipairs(quests) do
        if not byZone[q.zone] then
            byZone[q.zone] = {}
            zones[#zones + 1] = q.zone
        end
        table.insert(byZone[q.zone], q)
    end
    for _, z in ipairs(zones) do
        items[#items + 1] = { head = z, count = #byZone[z] }
        for _, q in ipairs(byZone[z]) do AddQuest(q) end
    end
end

local function Selected()
    for _, q in ipairs(entries) do
        if q.questID == selected then return q end
    end
end

-- (une quête du journal par son questID, telle que relue en dernier)
local function Fresh(questID)
    for _, q in ipairs(entries) do
        if q.questID == questID then return q end
    end
end

-- (le menu d'une quête fermé, s'il est ouvert)
local function CloseQuestMenu()
    if menuQuest and UI.MenuShown() then UI.HideMenu() end
    menuQuest = nil
end

local FillPage           -- (plus bas)

-- (l'icône de la voix d'une ligne : grise, dorée pendant la lecture)
local function PaintRowVoice(row)
    local q = row.item and row.item.quest
    if q and VoicePlaying(q) then
        row.voice.icon:SetVertexColor(1, 0.82, 0, 1)
    else
        row.voice.icon:SetVertexColor(UI.RGBA("textDim", 0.9))
    end
end

local function FillRow(row, it)
    row.item = it
    row.obj:SetShown(it.obj ~= nil)
    if it.obj then
        -- (un objectif sous sa quête : vert quand il est fait, gris sinon ; le
        -- fond doré de la quête choisie le prend aussi, la croix ne s'y arrête pas)
        row:EnableMouse(false)
        row.selected:SetShown(it.owner.questID == selected)
        row.watch:Hide()
        row.voice:Hide()
        row.path:Hide()
        row.level:SetText("")
        row.title:SetText("")
        row.elite:Hide()
        row.prog:SetText("")
        row.dist:SetText("")
        row.band:Hide()
        row.bar:Hide()
        row.line:Hide()
        row.head:Hide()
        row.count:Hide()
        row.obj:SetText(it.obj)
        if it.done then row.obj:SetTextColor(UI.RGB("good")) else row.obj:SetTextColor(UI.RGB("textDim")) end
        row:Show()
    elseif it.head then
        -- (le nom d'une zone : en grand, sur son bandeau, avec son nombre de quêtes)
        row:EnableMouse(false)
        row.selected:Hide()
        row.watch:Hide()
        row.voice:Hide()
        row.level:SetText("")
        row.title:SetText("")
        row.elite:Hide()
        row.prog:SetText("")
        row.dist:SetText("")
        -- (1.13.3, maquette « Carte-Journal » : le nom en or, petit, son nombre
        -- en pâle juste après, un trait d'or léger dessous)
        row.path:Hide()
        row.head:SetText(it.head .. "  " .. UI.Hex("textFaint") .. tostring(it.count) .. "|r")
        row.count:SetText("")
        row.band:Hide()
        row.bar:Hide()
        row.line:Show()
        row.head:Show()
        row.count:Hide()
        row:Show()
    else
        local q = it.quest
        row:EnableMouse(true)
        row.band:Hide()
        row.bar:Hide()
        row.line:Hide()
        row.head:Hide()
        row.count:Hide()
        row.selected:SetShown(q.questID == selected)
        -- (1.13.3 : plus de case « suivre » ; Suivre est dans la fiche et le menu)
        row.watch:Hide()
        row.path:SetShown(inPath[q.questID] ~= nil)
        row.level:SetText(q.level and ("[" .. q.level .. "]") or "")
        row.level:SetTextColor(LevelColor(q.level))
        row.title:SetFontObject(UI.Font("GameFontHighlightSmall", row.title))
        row.title:SetText(q.title)
        if q.questID == selected then row.title:SetTextColor(1, 1, 1) else row.title:SetTextColor(1, 0.82, 0) end
        local prog, done = Progress(q)
        row.prog:SetText(prog)
        if done then row.prog:SetTextColor(UI.RGB("good")) else row.prog:SetTextColor(1, 1, 1) end
        row.dist:SetText(q.dist and Yards(q.dist) or "")
        -- (la voix de Spoken, si la quête en a une : le titre s'arrête avant elle)
        local talks = HasVoice(q)
        row.voice:SetShown(talks)
        if talks then PaintRowVoice(row) end
        -- (élite : le mot en rose vif après le titre, qui s'arrête avant lui ;
        -- un titre trop long est coupé, pas le mot)
        local right, gap = row.prog, -6
        if talks then right, gap = row.voice, -4 end
        local elite = Db.EliteTag(q.questID)
        row.elite:SetShown(elite ~= nil)
        if elite then
            row.elite:SetText(elite)
            row.elite:ClearAllPoints()
            row.elite:SetPoint("RIGHT", right, "LEFT", gap, 0)
            right, gap = row.elite, -6
        end
        row.title:SetPoint("RIGHT", right, "LEFT", gap, 0)
        row:Show()
    end
end

-- La hauteur d'une ligne : une quête ou une zone, ROW_H ; un objectif, OBJ_H
-- (à la taille du texte réglée, 2.3.6 : UI.LineH)
local function ItemH(it) return UI.LineH(it.obj and OBJ_H or ROW_H) end

-- Les largeurs des colonnes d'une ligne, à la taille du texte réglée
local function SizeRow(row)
    row.level:SetWidth(UI.LineH(26))
    row.dist:SetWidth(UI.LineH(58))
    row.obj:SetPoint("LEFT", UI.LineH(36), 0)
end

-- Le décalage qui met l'élément k tout en bas de la vue (les lignes n'ont pas
-- toutes la même hauteur : on remonte depuis lui tant que ça tient)
local function OffsetEnding(k)
    local room = list and list:GetHeight() or 0
    local y, first = 0, k
    for j = k, 1, -1 do
        local h = items[j] and ItemH(items[j]) or UI.LineH(ROW_H)
        if y + h > room and j < k then break end
        y = y + h
        first = j
    end
    return first - 1
end

-- Les lignes réutilisées, remplies depuis le décalage et posées les unes sous
-- les autres tant qu'elles tiennent (list.shown : combien sont posées)
local function FillList()
    if not list then return end
    local rows = list.rows
    local room = list:GetHeight() or 0
    list.offset = math.max(0, math.min(list.offset or 0, OffsetEnding(#items)))
    local y, shown = 0, 0
    for i, row in ipairs(rows) do
        local it = items[list.offset + i]
        local h = it and ItemH(it)
        if it and (y + h <= room or i == 1) then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
            row:SetPoint("RIGHT", list, "RIGHT", 0, 0)
            row:SetHeight(h)
            SizeRow(row)
            FillRow(row, it)
            y = y + h
            shown = i
        else
            -- (la suite ne tient plus : cachée, même si une ligne plus basse tiendrait)
            room = -1
            row.item = nil
            row:Hide()
        end
    end
    list.shown = shown
    list.empty:SetShown(#items == 0)
    list.empty:SetText(#entries == 0 and L.QUESTS_NONE
        or (sortBy == "watched" and L.QUESTS_NONE_WATCHED) or L.QUESTS_NONE_FOUND)
end

-- La lecture de Spoken a changé (lancée, finie, arrêtée de ses sous-titres) :
-- les icônes des lignes et le bouton de la fiche suivent, sans relire le journal
local function PaintVoice()
    if not (panel and panel:IsShown() and list) then return end
    for _, row in ipairs(list.rows) do
        if row:IsShown() and row.voice:IsShown() then PaintRowVoice(row) end
    end
    if view == "quest" and page and page.voice:IsShown() then
        page.voice:SetText(VoicePlaying(Selected()) and L.QUESTS_LISTEN_STOP or L.QUESTS_LISTEN)
    end
end

-- Les avis de Spoken écoutés une fois, dès qu'il est prêt (demandé à chaque
-- remplissage de la liste tant qu'il ne l'est pas) ; rien si la veille de
-- Plus/Core.lua a vu OpenMap
local listening = false
local function ListenSpoken()
    if listening or (ns.Conflict and ns.Conflict()) then return end
    local S = Spoken()
    if not (S and type(S.RegisterCallback) == "function") then return end
    listening = true
    Call(S.RegisterCallback, S, "AUDIO_CHANGED", PaintVoice)
    -- (son module Quêtes allumé ou coupé, ses paquets de voix chargés : ce
    -- qu'on savait des voix est oublié, les icônes paraissent ou disparaissent)
    local function Again()
        wipe(voiced)
        if not (panel and panel:IsShown()) then return end
        FillList()
        if view == "quest" then FillPage(false) end
    end
    Call(S.RegisterCallback, S, "PART_SWITCHED", Again)
    Call(S.RegisterCallback, S, "VOICE_PACKS_LOADED", Again)
end

-- Le Guide (le module MyMapIsRich_Guide, s'il est là : Plus/Modules.lua) :
-- son contenu se loge à la place de la liste (la vue « guide »)
local function Guide()
    local G = ns.Modules and ns.Modules.Get("guide")
    return G and G.Body and G or nil
end

local PaintGreyButton        -- (plus bas : « Abandonner les grises », journal presque plein)

local function FillHead()
    for key, tab in pairs(panel.tabs) do tab:SetSelected(key == sortBy) end
    -- (« Suivies 4 », maquette « Carte-Journal »)
    local nWatched = 0
    for _, q in ipairs(entries) do if Watched(q) then nWatched = nWatched + 1 end end
    local wt = panel.tabs.watched
    if wt then
        wt.text:SetText(L[SORT_LABELS.watched] .. " " .. UI.Hex("textDim") .. nWatched .. "|r")
    end
    local pad = ns.PadUI()
    local isList = view == "list"
    panel.lb:SetShown(pad and isList)
    panel.rb:SetShown(pad and isList)
    FitTabs()
    panel.goalButton.glyph:SetShown(pad)
    for _, b in ipairs(page.actions) do if b.glyph then b.glyph:SetShown(pad) end end
    -- (Partager : à la souris ; à la manette, le menu de la quête. Abandonner,
    -- 3.2.0, demandé par le joueur : aussi à la manette, Menu, deux appuis)
    page.share:SetShown(not pad)
    page.abandon.glyph:SetShown(pad)
    page.abandon:Fit()
    page.back.glyph:SetShown(pad)
    -- (l'objectif : son nom à sa couleur, en capitales ; Classique (« none ») :
    -- « Suivi classique », en gris ; puis le titre)
    local G = ns.Goals
    local key = G and G.Active() or "free"
    if key == "none" or not G then
        panel.goalName:SetText(UI.Upper(L.PANEL_NO_GOAL))
        panel.goalName:SetTextColor(UI.RGB("textDim"))
    else
        panel.goalName:SetText(UI.Upper(G.Name(key)))
        panel.goalName:SetTextColor(G.Color(key))
    end
    local title
    -- (tes quêtes ouvertes par-dessus le panneau d'un objectif : leur titre ;
    -- 3.2.0, Classique : tes quêtes aussi, comme le journal du jeu)
    local over = isList and QP.ListOver and QP.ListOver()
    local quests = key == "free" or key == "none" or over
    if quests then
        title = L.PANEL_TITLE_QUESTS
    elseif key == "dungeon" then
        title = L.GOAL_DUNGEON
    elseif key == "gear" then
        title = L.GEAR_WISH
    elseif key == "craft" then
        -- (2.3.5, maquette « Carte-Objectifs » : « Récolte » pour Minage et
        -- Herboristerie, « Courses » pour un métier qui fabrique)
        local CG = ns.CraftGoal
        local id = CG and CG.Chosen and CG.Chosen()
        local gather = id ~= nil and CG.Gathering and CG.Gathering(id)
        title = gather and L.LAYER_GATHER or L.PANEL_TITLE_SHOPPING
    elseif key == "raid" then
        title = L.PANEL_TITLE_SHOPPING
    elseif key ~= "none" and G.Call("Current") ~= nil then
        title = L.PANEL_TITLE_ROUTE
    else
        title = L.TRACKER_WHAT_NOW
    end
    -- (3.6.0 : un donjon qu'on regarde sans qu'il soit ton objectif)
    if view == "dungeon" then title = L.GOAL_DUNGEON end
    panel.goalTitle:SetText(title)
    -- (3.2.0 : le compte de ton journal sur son maximum, quel que soit
    -- l'objectif ; à côté d'un autre titre que « Tes quêtes », l'icône d'une
    -- quête dit de quoi il s'agit)
    local count = ns.Quests.Log.CountText()
    panel.goalCount:SetText((quests and isList) and count or (QUEST_ICON .. count))
    PaintGreyButton()
    -- (ton chemin, s'il a des étapes : en quêtes libres et sans objectif, la liste
    -- ne le montre pas ; Menu ou ce lien l'ouvrent)
    local steps = ns.Path and ns.Path.Count() or 0   -- (PathSteps est déclaré plus bas)
    -- (le panneau d'un objectif, Donjon, Équipement, Métiers, Raid, montre déjà
    -- ses étapes : le lien n'y paraît que pour les tiennes, ajoutées à la main)
    local own = view == "dungeon" or view == "gear" or view == "craft" or view == "raid"
    local mine = own and ns.Path and ns.Path.Mine and ns.Path.Mine() or 0
    -- (« Objectif » : la pastille LT à la manette, l'icône à la souris)
    local b = panel.goalButton
    b.icon:ClearAllPoints()
    b.icon:SetPoint("LEFT", pad and 28 or 8, 0)
    b:GetFontString():ClearAllPoints()
    b:GetFontString():SetPoint("LEFT", b.icon, "RIGHT", 5, 0)
    b:SetWidth((pad and 28 or 8) + 12 + 5 + TextW(b:GetFontString()) + 10)
    -- (le titre à la largeur de son texte, le compte juste après ; trop long, il se
    -- coupe pour que le compte reste avant « Objectif » : il passait dessous, 3.6.0)
    panel.goalTitle:SetWidth(math.max(20, math.min(math.ceil(TextW(panel.goalTitle)) + 2,
        WIDTH - 2 - 12 - 8 - math.ceil(TextW(panel.goalCount)) - 10 - b:GetWidth() - 8 - 22 - 10)))
    local link = panel.pathLink
    link:SetShown(ns.PathView ~= nil and ((isList and steps > 0) or mine > 0 or (over and key == "dungeon")))
    if link:IsShown() then
        -- (tes quêtes par-dessus le Donjon : le lien ramène à l'ordre de ses quêtes)
        local back = over and key == "dungeon"
        link:SetText(back and L.DG_ORDER_LINK or L.PATH_LINK:format(own and mine or steps))
        -- (Menu l'ouvre, sauf en Donjon où Menu montre le butin)
        -- (ni pour revenir au Donjon : B le fait)
        link.glyph:SetShown(pad and view ~= "dungeon" and not back)
        local fs = link:GetFontString()
        local left = pad and not back and 26 or 8
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", left, 0)
        fs:SetPoint("RIGHT", -6, 0)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        -- (2.5.0 : le nom de l'objectif passe d'abord ; le lien prend ce qui
        -- reste entre lui et « Objectif », et se coupe par « … » s'il le faut.
        -- La ligne : 12 px, le nom, 8, le lien, 8, Objectif, 8, ×, 10)
        local room = WIDTH - 2 - 12 - 8 - 8 - b:GetWidth() - 8 - 22 - 10
        local want = left + TextW(fs) + 8
        link:SetWidth(math.max(left + 40, math.min(want, room - TextW(panel.goalName))))
    end
    -- (le nom de l'objectif s'arrête avant le lien, ou avant « Objectif »)
    panel.goalName:SetPoint("RIGHT", link:IsShown() and link or panel.goalButton, "LEFT", -8, 0)
end

local ShowView               -- (plus bas)

-- (sa durée rangée : /mmir carte temps)
function QP.Refresh() return ns.Timed("QP.Refresh", QP.RefreshNow) end

function QP.RefreshNow()
    if not (panel and panel:IsShown()) then return end
    ListenSpoken()
    Read()
    -- (la quête du menu rendue ou abandonnée : le menu se ferme)
    if menuQuest and not Fresh(menuQuest) then CloseQuestMenu() end
    if selected and not Selected() then
        selected = nil
        -- (la quête de la fiche rendue ou abandonnée : retour à la liste)
        if view == "quest" then ShowView("list") end
    end
    if not selected and entries[1] then selected = entries[1].questID end
    BuildItems()
    FillHead()
    FillList()
    if view == "quest" then FillPage(false) end
    Spot()
end

---------------------------------------------------------------------------
-- La quête choisie : le détail, et la carte qui y glisse
---------------------------------------------------------------------------
local function ShowOnMap(q)
    local mv = ns.Map.View
    if not (q and q.point) then
        mv.QuestArea(nil)
        return
    end
    local u, v = Pl().UV(q.point)
    if not u then return end
    if ns.MapNav then ns.MapNav.SetFollow(false) end
    local _, _, zoom = mv.Now()
    if q.point.map then
        local fit = mv.FitZoom(q.point.map)
        if fit then zoom = math.max(zoom or 1, fit) end
    end
    mv.Glide(u, v, zoom)
    mv.QuestArea(q.questID, q.point.map)
end

local function Select(q, glide)
    if not q then return end
    selected = q.questID
    FillList()
    if glide then
        ShowOnMap(q)
        moved = true
    end
    Spot()
end

---------------------------------------------------------------------------
-- La fiche d'une quête, comme dans le journal du jeu : ses objectifs, son
-- histoire, ses récompenses
---------------------------------------------------------------------------
-- (un texte du jeu, déjà traduit, sinon le nôtre)
local function GameText(name, key)
    local s = _G[name]
    if type(s) == "string" and s ~= "" then return s end
    return L[key]
end

-- (depuis toi : le trajet calculé, pas lancé)
local function FromText(q)
    if q.point and T() then
        local p = T().Preview(q.point)
        if not p then return L.TRAVEL_ALREADY end
        local kinds = {}
        local K = { walk = "KIND_WALK", flight = "KIND_FLIGHT", boat = "KIND_BOAT", zeppelin = "KIND_ZEPPELIN", portal = "KIND_PORTAL", tram = "KIND_TRAM", teleport = "KIND_TELEPORT" }
        for i, leg in ipairs(p.legs) do kinds[i] = L[K[leg.kind] or "KIND_WALK"] end
        return L.FICHE_ABOUT:format(Duration(p.secs)) .. ns.SEP .. table.concat(kinds, ", ")
    end
    if not q.point then return L.TRAVEL_NO_QUEST:format(q.title) end
    return ""
end

-- (la couleur de qualité d'un objet et l'argent en pièces : UI/Widgets.lua)
local QualityColor, Coins = UI.QualityColor, UI.Coins

local function Big(n)
    if BreakUpLargeNumbers then
        local s = Call(BreakUpLargeNumbers, n)
        if type(s) == "string" then return s end
    end
    return tostring(n)
end

-- L'info-bulle du jeu d'une récompense : par son lien, sinon par le journal
local function RewardTip(self)
    local it = self.data
    if not it then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    local ok = false
    if it.link then ok = pcall(GameTooltip.SetHyperlink, GameTooltip, it.link) end
    if not ok and it.spellID and GameTooltip.SetSpellByID then ok = pcall(GameTooltip.SetSpellByID, GameTooltip, it.spellID) end
    if not ok and it.kind ~= "spell" and GameTooltip.SetQuestLogItem then
        local q = Selected()
        if q then
            ok = WithSelected(q, function()
                GameTooltip:SetQuestLogItem(it.kind, it.i, q.questID)
                return true
            end) and true or false
        end
    end
    if not ok then GameTooltip:SetText(it.name, QualityColor(it.quality)) end
    GameTooltip:Show()
end

-- (une case de récompense : l'icône et son nombre, le nom dans la couleur de
-- sa qualité ; réutilisée d'une fiche à l'autre)
local function RewardButton(i)
    local b = page.items[i]
    if b then return b end
    b = CreateFrame("Button", nil, page.child)
    b:SetSize(page.colW, ITEM_H)
    b.isReward = true
    b.noGamepad = true      -- (la croix gauche / droite y va : PageReward)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    UI.Fill(b.bg, "inputBg", 1)
    UI.Border(b, "edgeLight", 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(ITEM_H - 6, ITEM_H - 6)
    b.icon:SetPoint("LEFT", 3, 0)
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.count:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", -1, 1)
    b.name = UI.Text(b, "GameFontHighlightSmall")
    b.name:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    b.name:SetPoint("RIGHT", b, "RIGHT", -4, 0)
    b.name:SetJustifyH("LEFT")
    b:SetScript("OnEnter", RewardTip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    page.items[i] = b
    return b
end

local function LabelText(i)
    local fs = page.labels[i]
    if fs then return fs end
    fs = UI.Text(page.child, "GameFontNormalSmall")
    fs:SetWidth(PAGE_W)
    fs:SetJustifyH("LEFT")
    page.labels[i] = fs
    return fs
end

-- (un titre de section, comme UI.Section : doré, un trait jusqu'au bord)
local function Head(i, text, y)
    local h = page.heads[i]
    h.fs:SetText(text)
    h.fs:ClearAllPoints()
    h.fs:SetPoint("TOPLEFT", page.child, "TOPLEFT", 0, -y)
    h.line:SetWidth(math.max(1, PAGE_W - h.fs:GetStringWidth() - 8))
    h.fs:Show()
    h.line:Show()
    return y + h.fs:GetStringHeight() + 8
end

-- (un paragraphe : posé à y, sa hauteur mesurée)
local function Para(fs, text, y, gap)
    if not text or text == "" then
        fs:Hide()
        return y
    end
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", page.child, "TOPLEFT", 0, -y)
    fs:SetText(text)
    fs:Show()
    return y + fs:GetStringHeight() + (gap or 10)
end

-- La chaîne d'une quête, une ligne par étape : faite (cochée), celle-ci, dans
-- ton journal, à venir ; sous l'étape qui suit celle-ci, qui la donne et où.
-- nil : la quête est seule, ou la base ne la connaît pas. `around` : seulement tant d'étapes de chaque côté
-- de celle-ci, « ... » pour les autres (la fiche d'une quête à prendre, UI/PointCard.lua : QP.ChainText)
local function ChainText(questID, around)
    local Db, Log = ns.Quests.Db, ns.Quests.Log
    if not (questID and Db.Has()) then return end
    local chain, at = Db.Chain(questID)
    if #chain < 2 then return end
    local first, last = 1, #chain
    if around then first, last = math.max(1, at - around), math.min(#chain, at + around) end
    local inLog = Log.Quests()
    local lines = {}
    if first > 1 then lines[#lines + 1] = UI.Hex("textDim") .. "...|r" end
    for i = first, last do
        local id = chain[i]
        local title = Db.Title(id)
        if id == questID then
            lines[#lines + 1] = ("|cffffd100» %d. %s|r"):format(i, title)
        elseif Log.Done(id) then
            lines[#lines + 1] = ("|cff40ff40%s%d. %s|r"):format(CHECK, i, title)
        elseif inLog[id] then
            lines[#lines + 1] = ("|cffffffff" .. ns.BULLET .. "%d. %s|r"):format(i, title)
        else
            lines[#lines + 1] = ("%s" .. ns.BULLET .. "%d. %s|r"):format(UI.Hex("textDim"), i, title)
        end
        -- (une étape élite : le mot en rose vif, après sa couleur)
        local elite = not Log.Done(id) and Db.EliteTag(id)
        if elite then lines[#lines] = lines[#lines] .. " " .. elite end
        -- (l'étape suivante : son donneur, et sa zone)
        if i == at + 1 then
            local q = Db.Quest(id)
            local giver = q and q.starts[1]
            local name = giver and Db.Name(giver)
            if name then
                local spot = Db.Places(giver)[1]
                local zone = spot and ns.Map.Coords.ZoneAt(spot[1], spot[2])
                local info = zone and C_Map.GetMapInfo and C_Map.GetMapInfo(zone)
                local where = info and info.name
                lines[#lines + 1] = ("%s     %s|r"):format(UI.Hex("textDim"),
                    where and L.QUESTS_CHAIN_GIVER_AT:format(name, where) or L.QUESTS_CHAIN_GIVER:format(name))
            end
        end
    end
    if last < #chain then lines[#lines + 1] = UI.Hex("textDim") .. "...|r" end
    return table.concat(lines, "\n")
end
QP.ChainText = ChainText

function FillPage(fresh)
    local q = Selected()
    if not (page and q) then return end
    local d = Read1(q, fresh)
    page.title:SetText(q.title)
    -- (élite : le mot en rose vif avant le niveau)
    local elite = Db.EliteTag(q.questID)
    local level = q.level and L.QUESTS_LEVEL:format(q.level) or ""
    page.level:SetText(elite and (elite .. (level ~= "" and "  " or "") .. level) or level)
    page.level:SetTextColor(LevelColor(q.level))
    page.zone:SetText(q.zone)
    -- (le temps depuis toi ; et sa place dans ton chemin, s'il y est)
    local rank = inPath[q.questID]
    local from = FromText(q)
    if rank then from = (from ~= "" and (from .. ns.SEP) or "") .. L.QUESTS_PATH_STEP:format(rank) end
    page.from:SetText(from)
    local canGo = q.point ~= nil and ns.db.options.travel and true or false
    page.route:SetEnabled(canGo)
    page.queue:SetText(rank and L.QUESTS_IN_PATH or L.ACT_QUEUE)
    page.queue:SetEnabled(canGo and not rank)
    page.track:SetText(Watched(q) and L.QUESTS_UNTRACK or L.QUESTS_TRACK)
    -- (Écouter, si Spoken a une voix pour la quête : Arrêter pendant la lecture)
    local talks = HasVoice(q)
    page.voice:SetShown(talks)
    if talks then page.voice:SetText(VoicePlaying(q) and L.QUESTS_LISTEN_STOP or L.QUESTS_LISTEN) end
    -- (une autre quête : l'abandon demandé pour la précédente est oublié)
    if armed ~= q.questID then armed = nil end
    page.abandon:SetText(armed and (UI.Hex("bad") .. L.QUESTS_ABANDON_SURE .. "|r") or L.QUESTS_ABANDON)
    page.abandon:Fit()
    for _, h in ipairs(page.heads) do
        h.fs:Hide()
        h.line:Hide()
    end
    for _, fs in ipairs(page.labels) do fs:Hide() end
    for _, b in ipairs(page.items) do
        b.data = nil
        b:Hide()
    end
    -- (Spoken là, sans voix pour la quête : une ligne grise le dit, en tête)
    local y = Para(page.voiceNote, VoiceNote(q), 0, 10)
    -- (les objectifs : le résumé du jeu, puis chacun, fait ou non)
    y = Head(1, GameText("QUEST_OBJECTIVES", "QUESTS_OBJECTIVES_HEAD"), y)
    y = Para(page.summary, d.summary, y, 8)
    local lines = {}
    for _, o in ipairs(Objectives(q)) do
        lines[#lines + 1] = (o[2] and ("|cff40ff40" .. CHECK) or ("|cffffffff" .. ns.BULLET)) .. o[1] .. "|r"
    end
    if q.complete and #lines == 0 then lines[1] = "|cff40ff40" .. CHECK .. L.QUESTS_DONE .. "|r" end
    y = Para(page.objs, table.concat(lines, "\n"), y, 14)
    -- (l'histoire)
    if d.story ~= "" then
        y = Head(2, GameText("QUEST_DESCRIPTION", "QUESTS_STORY"), y)
        y = Para(page.story, d.story, y, 14)
    else
        page.story:Hide()
    end
    -- (sa chaîne, d'après la base des quêtes : chaque étape, et qui donne la suivante)
    local chain = ChainText(q.questID)
    if chain then
        y = Head(4, L.QUESTS_CHAIN, y)
        y = Para(page.chain, chain, y, 14)
    else
        page.chain:Hide()
    end
    -- (les récompenses : au choix, données, puis l'argent et l'expérience)
    page.money:Hide()
    local given = {}
    for _, it in ipairs(d.rewards) do given[#given + 1] = it end
    for _, it in ipairs(d.spells) do given[#given + 1] = it end
    if #d.choices + #given > 0 or d.money > 0 or d.xp > 0 then
        y = Head(3, GameText("QUEST_REWARDS", "QUESTS_REWARDS"), y)
        local nLabel, nItem, before = 0, 0, false
        local function Label(text)
            nLabel = nLabel + 1
            y = Para(LabelText(nLabel), text, y, 6)
        end
        local function Grid(set)
            for k, it in ipairs(set) do
                nItem = nItem + 1
                local b = RewardButton(nItem)
                b.data = it
                b.icon:SetTexture(it.texture or 134400)
                b.count:SetText((it.count or 0) > 1 and tostring(it.count) or "")
                b.name:SetText(it.name)
                b.name:SetTextColor(QualityColor(it.quality))
                local col, row = (k - 1) % 2, math.floor((k - 1) / 2)
                b.top = y + row * (ITEM_H + 4)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", page.child, "TOPLEFT", col * (page.colW + 6), -b.top)
                b:Show()
            end
            y = y + math.ceil(#set / 2) * (ITEM_H + 4) + 6
        end
        if #d.choices > 0 then
            Label(GameText("REWARD_CHOICES", "QUESTS_CHOOSE"))
            Grid(d.choices)
            before = true
        end
        if #given > 0 then
            Label(before and GameText("REWARD_ITEMS", "QUESTS_ALSO") or GameText("REWARD_ITEMS_ONLY", "QUESTS_RECEIVE"))
            Grid(given)
            before = true
        end
        if d.money > 0 or d.xp > 0 then
            Label(before and GameText("REWARD_ITEMS", "QUESTS_ALSO") or GameText("REWARD_ITEMS_ONLY", "QUESTS_RECEIVE"))
            local parts = {}
            if d.money > 0 then parts[#parts + 1] = Coins(d.money) end
            if d.xp > 0 then parts[#parts + 1] = L.QUESTS_XP:format(Big(d.xp)) end
            y = Para(page.money, table.concat(parts, "\n"), y, 10)
        end
    end
    page.child:SetHeight(math.max(1, y + 8))
    if fresh then page.scroll:ToTop() end
end

-- La liste, la fiche ou le Guide, à la même place. En haut, l'objectif avec
-- la liste et le Guide ; la fiche a sa propre ligne (Retour, Abandonner)
function ShowView(v)
    local G = Guide()
    if v == "guide" and not G then v = "list" end
    if v == "route" and not ns.PathView then v = "list" end
    if v == "dungeon" and not ns.DungeonPanel then v = "list" end
    if v == "gear" and not ns.GearPanel then v = "list" end
    if v == "craft" and not ns.CraftPanel then v = "list" end
    if v == "raid" and not ns.RaidPanel then v = "list" end
    view = v
    CloseQuestMenu()
    local isList, isGuide = v == "list", v == "guide"
    panel.switch:SetShown(v ~= "quest")
    for _, tab in pairs(panel.tabs) do tab:SetShown(isList) end
    panel.sortRow:SetShown(isList)
    if not isList and search:HasFocus() then search:ClearFocus() end
    search:SetShown(isList)
    PaintGreyButton()
    list:SetShown(isList)
    page:SetShown(v == "quest")
    if isGuide then
        G.Body.Attach(panel.guideHost, { pad = true })
    elseif G then
        G.Body.Detach(panel.guideHost)
    end
    -- (« Ta route » : la montée guidée avec un circuit, UI/PathView.lua)
    if ns.PathView then
        if v == "route" then ns.PathView.Attach(panel.routeHost) else ns.PathView.Detach(panel.routeHost) end
    end
    -- (l'objectif Donjon : MyMapIsRich_Dungeons/DungeonPanel.lua)
    if ns.DungeonPanel then
        if v == "dungeon" then ns.DungeonPanel.Attach(panel.dungeonHost) else ns.DungeonPanel.Detach(panel.dungeonHost) end
    end
    -- (l'objectif Équipement : MyMapIsRich_Gear/GearPanel.lua)
    if ns.GearPanel then
        if v == "gear" then ns.GearPanel.Attach(panel.gearHost) else ns.GearPanel.Detach(panel.gearHost) end
    end
    -- (l'objectif Métiers : MyMapIsRich_Crafts/CraftPanel.lua)
    if ns.CraftPanel then
        if v == "craft" then ns.CraftPanel.Attach(panel.gearHost) else ns.CraftPanel.Detach(panel.gearHost) end
    end
    -- (l'objectif Raid : MyMapIsRich_Raids/RaidPanel.lua)
    if ns.RaidPanel then
        if v == "raid" then ns.RaidPanel.Attach(panel.gearHost) else ns.RaidPanel.Detach(panel.gearHost) end
    end
    if isList then
        GameTooltip:Hide()
        armed = nil
    end
    -- (2.6.0 : la carte « Maintenant », selon la vue)
    if ns.NowCard then
        ns.NowCard.SetView(v == "dungeon" and ns.DungeonPanel.Card() or v)
    end
    FillHead()
    P.Dirty()
    Spot()
end

function QP.View() return QP.Shown() and view or nil end

-- A ou un clic sur une quête : sa fiche, et la carte qui y glisse
local function OpenQuest(q)
    if not (q and page) then return end
    selected = q.questID
    ShowView("quest")
    FillList()
    FillPage(true)
    ShowOnMap(q)
    Spot()
end

-- Ce que le panneau montre sous l'objectif : le Donjon (1.15.1), « Ta route »
-- (montée guidée avec un circuit, 1.13.1), le Guide (montée guidée sans
-- circuit, son module là ; plus pour Classique depuis la 3.2.0), sinon la
-- liste des quêtes
-- (1.16.1 : ton chemin, ouvert à la main dans le panneau, en quêtes libres ou
-- sans objectif : Aller à… n'a plus d'onglet Chemin. QP.ShowPath, Menu, le
-- lien « Ton chemin » de l'en-tête ; B revient à tes quêtes)
-- (décision du joueur, 6 décembre : en Donjon, Équipement, Métiers et Raid,
-- le journal du jeu (L, sa croix droite) montre quand même tes quêtes,
-- par-dessus le panneau de l'objectif ; un second appui, ou B, y revient.
-- Ton chemin ouvert à la main (/mmir chemin, Menu) passe aussi devant)
local pathOpen = false
local listOpen = false
-- (3.6.0 : le donjon dont tu regardes le plan sans en avoir fait ton objectif ;
-- son mapID. Le panneau est le sien le temps de le regarder)
local peek
local function PathSteps() return ns.Path and ns.Path.Count() or 0 end

-- Le panneau propre à l'objectif (Donjon, Équipement, Métiers, Raid), ou nil
local function OwnPanel(key)
    if ns.DungeonPanel and key == "dungeon" then return "dungeon" end
    if ns.GearPanel and key == "gear" then return "gear" end
    if ns.CraftPanel and key == "craft" then return "craft" end
    if ns.RaidPanel and key == "raid" then return "raid" end
    return nil
end

local function BodyView()
    local Gl = ns.Goals
    local key = Gl and Gl.Active()
    if peek and ns.DungeonPanel then return "dungeon" end
    if pathOpen and ns.PathView and PathSteps() > 0 then return "route" end
    local own = OwnPanel(key)
    if own then return listOpen and "list" or own end
    if ns.PathView and key and key ~= "free" and key ~= "none" and Gl.Call("Current") ~= nil then return "route" end
    -- (3.2.0 : le Guide pour la montée guidée seulement ; Classique, l'objectif
    -- « none », montre tes quêtes comme le journal du jeu, demandé par le joueur)
    if Guide() and key == "level" then return "guide" end
    return "list"
end

-- B ou Retour : la liste, sur la même quête (et la manette avec) ; le Guide
-- si c'est lui que l'objectif montre
local function BackToList()
    local cur = F.Current and F.Current()
    if cur and cur.isReward then F.SetCurrent(nil) end
    local body = BodyView()
    if body == "guide" or body == "route" or body == "dungeon" or body == "gear" or body == "craft" or body == "raid" then
        ShowView(body)
        return
    end
    ShowView("list")
    for k, it in ipairs(items) do
        if it.quest and it.quest.questID == selected then
            local shown = math.max(1, list.shown or #list.rows)
            if k <= list.offset or k > list.offset + shown then
                list.offset = math.max(0, k - math.floor(shown / 2))
            end
            break
        end
    end
    FillList()
    if focused and F.SetCurrent then
        for _, row in ipairs(list.rows) do
            if row:IsShown() and row.item and row.item.quest and row.item.quest.questID == selected then
                F.SetCurrent(row)
                break
            end
        end
    end
end

-- Le Guide ou les quêtes : depuis la 1.10.0, c'est l'objectif qui le décide
-- (Goals/Goals.lua), pour la carte comme pour le suivi des quêtes
-- (UI/Tracker.lua). Le Guide va dans le panneau de la carte quand elle est
-- affichée, sinon dans le suivi. Sans son module, c'est les quêtes.
function QP.GuideOn()
    return BodyView() == "guide"
end

-- Montrer ce que l'objectif demande ; focus : à la manette, la carte
-- ouverte, elle y entre
function QP.ShowBody(focus)
    local want = BodyView()
    if QP.Shown() then
        if view ~= want then
            if want == "list" then BackToList() else ShowView(want) end
        end
        if focus and ns.PadUI() then QP.Focus() end
    elseif want == "guide" and focus and not (ns.Tracker and ns.Tracker.Active()) then
        -- (carte fermée et suivi coupé : le Guide n'a pas où s'afficher)
        ns.Print(L.GUIDE_NO_TRACKER)
    end
    ns.Fire("QUESTS_GUIDE", want == "guide")
end

-- (d'avant la 1.10.0 : le Guide, ou les quêtes, par l'objectif)
function QP.SetGuide(on, focus)
    if not (ns.Goals and Guide()) then return end
    if on and ns.Goals.Active() == "free" then ns.Goals.Set("level") end
    if not on then ns.Goals.Set("free") end
    QP.ShowBody(focus)
end

-- L'objectif a changé : l'onglet du Guide qui va avec (son circuit s'il en a
-- un, sinon « Que faire ? »), puis le panneau
-- Ton chemin dans le panneau (focus : à la manette, la carte ouverte, elle y entre)
function QP.ShowPath(focus)
    if PathSteps() == 0 then
        ns.Print(L.PATH_EMPTY)
        return
    end
    pathOpen = true
    if QP.Shown() then QP.ShowBody(focus) end
end

-- Ton chemin ouvert à la main (pas Ta route d'un objectif)
function QP.PathOpen() return pathOpen and QP.Shown() and view == "route" end

-- Le refermer : retour à tes quêtes
function QP.ClosePath(focus)
    pathOpen = false
    if QP.Shown() then QP.ShowBody(focus) end
end

-- Le panneau montre ce donjon le temps qu'on le regarde (mapID ; nil : il
-- revient à ton objectif). MyMapIsRich_Dungeons/DungeonPanel.lua
function QP.Peeked() return peek end
function QP.Peek(mapID)
    if peek == mapID and (view == "dungeon" or not mapID) then return end
    peek = mapID
    if mapID or view == "dungeon" then listOpen, pathOpen = false, false end
    if QP.Shown() then QP.ShowBody() end
end

-- Tes quêtes par-dessus le panneau de l'objectif (Donjon, Équipement,
-- Métiers, Raid) : ouvertes ? les refermer (retour au panneau de l'objectif)
function QP.ListOver() return listOpen and QP.Shown() and view == "list" end
-- (le pied du suivi, « Toutes tes quêtes, sur la carte » : la carte qui
-- s'ouvre montre tes quêtes, même par-dessus le panneau de l'objectif)
function QP.WantList()
    if not OwnPanel(ns.Goals and ns.Goals.Active()) then return end
    listOpen = true
    if QP.Shown() then QP.ShowBody() end
end
function QP.CloseList(focus)
    listOpen = false
    if QP.Shown() then QP.ShowBody(focus) end
end

ns.On("PATH", function()
    if pathOpen and PathSteps() == 0 then QP.ClosePath() end
    -- (la liste, et les panneaux d'objectif : le lien « Ton chemin » des tiennes)
    if QP.Shown() and view ~= "quest" then FillHead() end
end)

ns.On("GOAL", function()
    pathOpen, listOpen, peek = false, false, nil
    local G = Guide()
    if G and G.Body.SetTab and ns.Goals.Active() ~= "free" then
        G.Body.SetTab(ns.Goals.Call("Current") and "circuit" or "now")
    end
    if QP.Shown() then
        if view ~= "quest" then QP.ShowBody() end
        FillHead()
    else
        ns.Fire("QUESTS_GUIDE", BodyView() == "guide")
    end
end)

-- La manette dans le Guide de la liste (son contexte : MyMapIsRich_Guide/Panel.lua)
function QP.GuideFocused()
    return QP.Focused() and view == "guide" and F.Top() == panel
end

-- La manette dans « Ta route » (son contexte : UI/PathView.lua)
function QP.RouteFocused()
    return QP.Focused() and view == "route" and F.Top() == panel
end

-- La manette dans le Donjon (son contexte : MyMapIsRich_Dungeons/DungeonPanel.lua)
function QP.DungeonFocused()
    return QP.Focused() and view == "dungeon" and F.Top() == panel
end

-- La manette dans l'Équipement (son contexte : MyMapIsRich_Gear/GearPanel.lua)
function QP.GearFocused()
    return QP.Focused() and view == "gear" and F.Top() == panel
end

-- La manette dans les Métiers (son contexte : MyMapIsRich_Crafts/CraftPanel.lua)
function QP.CraftFocused()
    return QP.Focused() and view == "craft" and F.Top() == panel
end

-- La manette dans le Raid (son contexte : MyMapIsRich_Raids/RaidPanel.lua)
function QP.RaidFocused()
    return QP.Focused() and view == "raid" and F.Top() == panel
end

-- (un circuit lancé ou fini : « Ta route » ou le Guide, et le titre)
ns.On("GOAL_STEPS", function()
    if not QP.Shown() then return end
    if view ~= "quest" and view ~= BodyView() then QP.ShowBody() end
    FillHead()
end)

-- (la manette dans la fiche : la croix haut / bas fait défiler, gauche /
-- droite va de récompense en récompense, avec son info-bulle)
local function PageScroll(dir)
    local s = page.scroll
    local max = math.max(0, s:GetVerticalScrollRange() or 0)
    s:SetVerticalScroll(math.max(0, math.min(max, s:GetVerticalScroll() + dir * 48)))
    local cur = F.Current and F.Current()
    if cur and cur.isReward then F.SetCurrent(nil) end
end

local function ShownRewards()
    local out = {}
    for _, b in ipairs(page.items) do
        if b.data and b:IsShown() then out[#out + 1] = b end
    end
    return out
end

local function PageReward(dir)
    local shown = ShownRewards()
    if #shown == 0 then return end
    local cur = F.Current and F.Current()
    local k = 0
    for i, b in ipairs(shown) do
        if b == cur then k = i break end
    end
    if k == 0 then
        k = dir > 0 and 1 or #shown
    else
        k = k + dir
        if k < 1 then k = #shown elseif k > #shown then k = 1 end
    end
    local b = shown[k]
    local s = page.scroll
    local viewH, at = s:GetHeight() or 0, s:GetVerticalScroll()
    local max = math.max(0, s:GetVerticalScrollRange() or 0)
    if b.top < at then
        s:SetVerticalScroll(math.max(0, b.top - 6))
    elseif b.top + ITEM_H > at + viewH then
        s:SetVerticalScroll(math.min(max, b.top + ITEM_H - viewH + 6))
    end
    if F.SetCurrent then F.SetCurrent(b) end
end

-- Le point d'une quête pour un itinéraire : son apparition la plus proche
-- (Quests/Where.lua, celle dont la liste dit la distance), sinon le point du jeu
local function RoutePoint(q)
    local Where = ns.Quests and ns.Quests.Where
    return (Where and Where.Point(q.questID)) or q.point
end

-- Itinéraire : part tout de suite, depuis où tu es (pas d'aperçu à confirmer)
local function Route()
    local q = Selected()
    local point = q and RoutePoint(q)
    if point and T() then T().Go(point) end
end

local function Queue()
    local q = Selected()
    local point = q and RoutePoint(q)
    if point and T() then T().Enqueue(point) end
end

-- Abandonner (Menu à la manette depuis la 3.2.0, ou le bouton) : un premier
-- appui demande de confirmer (le bouton dit « Vraiment abandonner ? », en
-- rouge, 4 s), le second abandonne et revient à la liste
local ABANDON_WAIT = 4       -- s : le temps de confirmer

local function PaintAbandon()
    if not page then return end
    local q = Selected()
    if q and armed == q.questID then
        page.abandon:SetText(UI.Hex("bad") .. L.QUESTS_ABANDON_SURE .. "|r")
    else
        page.abandon:SetText(L.QUESTS_ABANDON)
    end
    page.abandon:Fit()
    P.Dirty()
end

local function Disarm()
    if not armed then return end
    armed = nil
    PaintAbandon()
end

local function AbandonPress()
    local q = Selected()
    if not q then return end
    if armed ~= q.questID then
        armed = q.questID
        PaintAbandon()
        local id = q.questID
        C_Timer.After(ABANDON_WAIT, function()
            if armed == id then Disarm() end
        end)
        return
    end
    armed = nil
    PaintAbandon()
    if Abandon(q) then
        readCache[q.questID] = nil
        BackToList()
    else
        ns.Print(L.QUESTS_ABANDON_FAILED)
    end
end

local function Sort(key)
    sortBy = key
    if ns.db then ns.db.options.questsSort = key end
    if list then list.offset = 0 end
    BuildItems()
    FillHead()
    FillList()
end

-- (2.7.0) Le tri choisi ailleurs (Tes objectifs, les quêtes libres) ; le
-- panneau pas encore fait le lira à sa construction
function QP.SortKeys() return SORTS, SORT_LABELS end
function QP.SortBy() return sortBy end
function QP.SetSort(key)
    if not SORT_LABELS[key] then return end
    if panel then Sort(key) else
        sortBy = key
        if ns.db then ns.db.options.questsSort = key end
    end
end

---------------------------------------------------------------------------
-- Le menu d'une quête (Y à la manette, ou un clic droit, dans la liste) :
-- toutes ses actions sans ouvrir sa fiche. C'est le menu de l'addon
-- (UI.ShowMenu, celui d'Alt+clic sur la carte), posé à gauche de la ligne de
-- la quête, sur la carte. À la manette, c'est la fenêtre du dessus
-- (Pad/Focus.lua) : la croix va de ligne en ligne, A choisit, B ou Y le
-- ferment (le contexte « questmenu », plus bas).
---------------------------------------------------------------------------
local ShowQuestMenu          -- (plus bas)
local GreyQuests, ShowAbandonGreyMenu

-- (la ligne d'une quête, si la liste la montre)
local function RowOf(questID)
    if not list then return end
    for _, row in ipairs(list.rows) do
        if row:IsShown() and row.item and row.item.quest and row.item.quest.questID == questID then return row end
    end
end

-- Le lien d'une quête, celui que le jeu met dans la discussion : par son
-- questID (l'API de Forever), sinon par sa place dans le journal (celle de
-- Classic) ; gardé seulement s'il désigne bien cette quête
local function QuestLink(q)
    if type(_G.GetQuestLink) ~= "function" or not q.questID then return nil end
    local mark = "quest:" .. q.questID .. "[:|]"
    local function Try(arg)
        local link = Plain(Call(_G.GetQuestLink, arg))
        if type(link) == "string" and link:find(mark) then return link end
    end
    local index = q.index
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local i = Plain(Call(C_QuestLog.GetLogIndexForQuestID, q.questID))
        if type(i) == "number" and i > 0 then index = i end
    end
    return Try(q.questID) or (index and Try(index)) or nil
end

-- Le lien dans la saisie de la discussion déjà ouverte, sinon la discussion
-- ouverte avec lui
local function LinkInChat(q)
    local link = QuestLink(q)
    if not link then return end
    local done = type(_G.ChatEdit_InsertLink) == "function" and Call(_G.ChatEdit_InsertLink, link)
    if not done and type(_G.ChatFrame_OpenChat) == "function" then Call(_G.ChatFrame_OpenChat, link) end
end

-- (une action du menu : sur la quête telle que relue au moment du choix)
local function OnQuest(questID, fn)
    return function()
        local q = Fresh(questID)
        if q then fn(q) end
    end
end

-- Le menu ouvert : à gauche de la ligne de la quête (la liste est au bord
-- droit), sinon au curseur ; à la manette, sa première ligne choisie
local function OpenMenu(items, q, row)
    local x, y = GetCursorPosition()
    menuFrame = UI.ShowMenu(items, x, y, q.title)
    if not menuFrame then return end
    if not menuFrame.questHooked then
        menuFrame.questHooked = true
        -- (notre propre cadre : fermé par un choix, un clic ailleurs, B)
        menuFrame:HookScript("OnHide", function()
            menuQuest = nil
            P.Dirty()
        end)
    end
    menuQuest = q.questID
    row = row or RowOf(q.questID)
    if row then
        menuFrame:ClearAllPoints()
        menuFrame:SetPoint("TOPRIGHT", row, "TOPLEFT", -6, 0)
    end
    if ns.PadUI() and F.SetCurrent and menuFrame.rows and menuFrame.rows[1] then F.SetCurrent(menuFrame.rows[1]) end
    P.Dirty()
end

-- Abandonner, confirmé dans le même menu : Annuler d'abord (A deux fois de
-- suite n'abandonne rien), puis « Vraiment abandonner ? » en rouge. (Le trait
-- entre les deux donne au menu les 90 px qui en font une fenêtre pour la
-- manette : Pad/Focus.lua, IsWindow.)
local function ShowAbandonMenu(q, row)
    local id = q.questID
    OpenMenu({
        { GameText("CANCEL", "HINT_BACK"), OnQuest(id, function(cur) ShowQuestMenu(cur, RowOf(id)) end) },
        { UI.Hex("bad") .. L.QUESTS_ABANDON_SURE .. "|r", OnQuest(id, function(cur)
            if Abandon(cur) then
                readCache[id] = nil
            else
                ns.Print(L.QUESTS_ABANDON_FAILED)
            end
        end), sep = true },
    }, q, row)
end

function ShowQuestMenu(q, row)
    if not q then return end
    local id = q.questID
    local pad = ns.PadUI()
    local shift = ns.MapChrome and ns.MapChrome.KeyName and ns.MapChrome.KeyName("SHIFT_KEY_TEXT", "Shift") or "Shift"
    local travel = ns.db and ns.db.options.travel
    local goal = T() and T().Goal()
    local going = goal and goal.questID == id
    local items = {}
    items[#items + 1] = { L.HINT_QUESTS_OPEN, OnQuest(id, function(cur)
        OpenQuest(cur)
        if ns.PadUI() and not focused then QP.Focus() end
    end), key = pad and "A" or nil }
    -- (la quête lue à voix haute par Spoken, s'il en a la voix : à la manette,
    -- c'est le seul chemin, aucun bouton ne lui est donné)
    if HasVoice(q) then
        items[#items + 1] = { VoicePlaying(q) and L.QUESTS_LISTEN_STOP or L.QUESTS_LISTEN, OnQuest(id, ToggleVoice) }
    end
    -- (l'itinéraire tout de suite, comme R3 et Maj+clic : sur la quête du
    -- trajet en cours, il l'annule)
    if travel and (q.point or going) then
        items[#items + 1] = { going and L.HINT_TRAVEL_CANCEL or L.FICHE_ROUTE, OnQuest(id, function(cur)
            Select(cur, false)
            if T() then T().AtQuest(cur.questID) end
        end), key = pad and "R3" or L.MENU_CLICK:format(shift) }
    end
    if travel and q.point then
        items[#items + 1] = { L.ACT_QUEUE, OnQuest(id, function(cur)
            Select(cur, false)
            Queue()
        end), key = pad and "View" or nil }
    end
    items[#items + 1] = { Watched(q) and L.QUESTS_UNTRACK or L.QUESTS_TRACK, OnQuest(id, function(cur)
        ToggleWatch(cur)
        FillList()
        if view == "quest" then FillPage(false) end
    end), sep = true }
    -- (le suivi des quêtes, à droite de l'écran : UI/Tracker.lua)
    local TR = ns.Tracker
    if TR then
        items[#items + 1] = { TR.IsHidden(id) and L.TRACKER_UNHIDE or L.TRACKER_HIDE, function() TR.ToggleHidden(id) end }
    end
    items[#items + 1] = { L.QUESTS_SHARE, OnQuest(id, Share) }
    if QuestLink(q) then items[#items + 1] = { L.QUESTS_LINK, OnQuest(id, LinkInChat) } end
    items[#items + 1] = { L.QUESTS_ABANDON .. "…", OnQuest(id, function(cur) ShowAbandonMenu(cur, RowOf(id)) end), sep = true }
    -- (toutes les quêtes grises du journal, pas finies : confirmé dans le même menu)
    local grey = GreyQuests()
    if #grey > 0 then
        items[#items + 1] = { L.QUESTS_ABANDON_GREY:format(#grey) .. "…", function() ShowAbandonGreyMenu(q, row) end }
    end
    OpenMenu(items, q, row)
end

---------------------------------------------------------------------------
-- Les mêmes gestes par le questID, pour le suivi des quêtes (UI/Tracker.lua)
---------------------------------------------------------------------------
local function ById(questID)
    local lq = questID and ns.Quests.Log.Quests()[questID]
    if not lq then return end
    return { questID = questID, index = lq.index, title = lq.title, level = lq.level, complete = lq.complete }
end

function QP.IsWatched(questID)
    local q = ById(questID)
    return q and Watched(q) or false
end

function QP.ToggleWatch(questID)
    local q = ById(questID)
    if not q then return end
    ToggleWatch(q)
    if QP.Shown() then FillList() end
end

function QP.Share(questID)
    local q = ById(questID)
    if q then Share(q) end
end

function QP.HasLink(questID)
    local q = ById(questID)
    return q and QuestLink(q) ~= nil or false
end

function QP.Link(questID)
    local q = ById(questID)
    if q then LinkInChat(q) end
end

-- (la voix de Spoken, plus haut)
function QP.HasVoice(questID) return HasVoice(ById(questID)) end

function QP.ToggleVoice(questID)
    local q = ById(questID)
    if q then ToggleVoice(q) end
end

-- La fiche d'une quête sur la carte : la carte ouverte, puis sa fiche, comme
-- A sur la quête dans la liste. La carte, c'est le jeu qui l'ouvre (le clic
-- sur « Voir au journal », UI/MapOpener.lua), ou le joueur : jamais l'addon
local OPEN_TRIES = { 0, 0.15, 0.4, 0.8 }
function QP.OpenID(questID)
    local function Try()
        if not QP.Shown() then return false end
        QP.Refresh()
        local q = Fresh(questID)
        if not q then return true end
        OpenQuest(q)
        return true
    end
    if Try() then return end
    if not ns.MapOpener then return end
    ns.MapOpener.After(function()
        local done = false
        for _, t in ipairs(OPEN_TRIES) do
            C_Timer.After(t, function()
                if not done then done = Try() end
            end)
        end
    end)
end

-- Les quêtes grises du journal (trop faciles pour toi), pas finies : leurs
-- questID. (3.2.0 : lues dans le journal, pas dans la liste, pour que le suivi
-- des quêtes les trouve carte fermée)
function GreyQuests()
    local out = {}
    local mine = Plain(UnitLevel("player")) or 1
    local range = (GetQuestGreenRange and Plain(GetQuestGreenRange("player"))) or 8
    for id, lq in pairs(ns.Quests.Log.Quests()) do
        if lq.level and lq.level > 0 and mine - lq.level > range and not lq.complete then out[#out + 1] = id end
    end
    table.sort(out)
    return out
end
QP.GreyQuests = GreyQuests

-- (3.2.0) Abandonner par le questID, pour le suivi des quêtes ; vrai : abandonnée
function QP.Abandon(questID)
    local q = ById(questID)
    if not q then return false end
    if Abandon(q) then
        readCache[questID] = nil
        return true
    end
    ns.Print(L.QUESTS_ABANDON_FAILED)
    return false
end

-- Abandonner les grises, une quête par instant (le jeu en abandonne une à la
-- fois), puis dire combien
function QP.AbandonGrey()
    local grey = GreyQuests()
    local n = 0
    for i, id in ipairs(grey) do
        C_Timer.After(0.8 * (i - 1), function()
            -- (la quête relue : les lignes du journal ont bougé depuis le premier abandon)
            local cur = ById(id)
            if cur and not cur.complete and Abandon(cur) then
                readCache[id] = nil
                n = n + 1
            end
            if i == #grey then ns.Print(L.QUESTS_ABANDONED_GREY:format(n)) end
        end)
    end
end

-- Abandonner les grises : Annuler d'abord, puis « Vraiment ? » en rouge
function ShowAbandonGreyMenu(q, row)
    local grey = GreyQuests()
    OpenMenu({
        { GameText("CANCEL", "HINT_BACK"), function() end },
        { UI.Hex("bad") .. L.QUESTS_ABANDON_GREY_SURE:format(#grey) .. "|r", QP.AbandonGrey, sep = true },
    }, q, row)
end

-- (3.2.0) « Abandonner N grises », à droite de la recherche, quand ton
-- journal est presque plein et qu'il en a. À la souris : à la manette, le
-- menu d'une quête (Y) les propose déjà
function PaintGreyButton()
    local b = panel and panel.greyButton
    if not b then return end
    local Log = ns.Quests.Log
    local max = Log.Max()
    local grey = (view == "list" and max and Log.Count() >= max - Log.ALMOST) and GreyQuests() or nil
    local show = grey ~= nil and #grey > 0
    b:SetShown(show)
    if show then
        b:SetText(L.QUESTS_ABANDON_GREY_SHORT:format(#grey))
        b:SetWidth(TextW(b:GetFontString()) + 20)
    end
    search:SetPoint("TOPRIGHT", panel, "TOPRIGHT", show and -(14 + b:GetWidth() + 6) or -14, search.y or 0)
end

local function GreyButtonMenu(b)
    local grey = GreyQuests()
    if #grey == 0 then return end
    local x, y = GetCursorPosition()
    local m = UI.ShowMenu({
        { GameText("CANCEL", "HINT_BACK"), function() end },
        { UI.Hex("bad") .. L.QUESTS_ABANDON_GREY_SURE:format(#grey) .. "|r", QP.AbandonGrey, sep = true },
    }, x, y, L.QUESTS_ABANDON_GREY:format(#grey))
    if not m then return end
    m:ClearAllPoints()
    m:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", 0, -4)
end

---------------------------------------------------------------------------
-- La construction
---------------------------------------------------------------------------
local function Button(parent, text, w, h, style, key)
    local b = UI.Button(parent, text, w, h, style)
    if key then
        b.glyph = UI.CreateGlyph(b, 18)
        b.glyph:SetPoint("LEFT", 6, 0)
        b.glyph:SetKey(key)
    end
    return b
end

-- La carte réduite se tire par la liste (son fond, son en-tête, ses lignes) :
-- tenir le clic gauche et glisser la déplace, hors combat (Map/View.lua). Une
-- ligne tirée ne s'ouvre pas : dragged, lu par son clic. En plein écran,
-- rien ne bouge
local function Grip(f)
    f:RegisterForDrag("LeftButton")
    f:HookScript("OnMouseDown", function(self) self.dragged = false end)
    f:SetScript("OnDragStart", function(self)
        if ns.MapSmall() and ns.Map.StartMove(panel) then
            self.dragged = true
            GameTooltip:Hide()
        end
    end)
    f:SetScript("OnDragStop", function() ns.Map.StopMove() end)
end

local function Tab(parent, text, key)
    local b = UI.NavButton(parent, 22)
    b:SetLevel(2)
    b:SetTextLeft(TAB_TEXT_LEFT)
    b.text:SetText(text)
    b:SetWidth(TextW(b.text) + TAB_PAD)   -- (FitTabs la reprend)
    b:SetScript("OnClick", function() Sort(key) end)
    return b
end

-- (sa place et sa hauteur : FillList, qui pose les lignes les unes sous les
-- autres ; parent : la liste, sinon un cadre d'attente, spare.Adopt)
local function Row(parent)
    parent = parent or list
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    row:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    row:Hide()
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.selected = row:CreateTexture(nil, "BACKGROUND")
    row.selected:SetAllPoints()
    UI.Gradient(row.selected, "HORIZONTAL", 1, 0.82, 0, 0.2, 1, 0.82, 0, 0.05)
    row.selected:Hide()
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.07)
    -- (l'en-tête d'une zone : un bandeau plus clair que la liste, un trait d'or
    -- à gauche, un liseré d'or dessous ; 3 px de vide au-dessus, qui le
    -- détachent de la quête d'avant)
    row.band = row:CreateTexture(nil, "BACKGROUND")
    row.band:SetPoint("TOPLEFT", 0, -3)
    row.band:SetPoint("BOTTOMRIGHT", 0, 0)
    UI.Fade(row.band, "HORIZONTAL", "goldDim", 0.55, "headerTop", 0.9)
    row.band:Hide()
    row.bar = row:CreateTexture(nil, "ARTWORK")
    row.bar:SetPoint("TOPLEFT", row.band, "TOPLEFT", 0, 0)
    row.bar:SetPoint("BOTTOMLEFT", row.band, "BOTTOMLEFT", 0, 0)
    row.bar:SetWidth(3)
    row.bar:SetColorTexture(1, 0.82, 0, 1)
    row.bar:Hide()
    row.line = row:CreateTexture(nil, "ARTWORK")
    row.line:SetPoint("BOTTOMLEFT", 0, 0)
    row.line:SetPoint("BOTTOMRIGHT", 0, 0)
    row.line:SetHeight(1)
    row.line:SetColorTexture(1, 0.82, 0, 0.22)
    row.head = UI.Text(row, "GameFontNormalSmall")
    row.head:SetPoint("BOTTOMLEFT", 4, 3)
    row.head:SetTextColor(1, 0.82, 0)
    row.head:SetJustifyH("LEFT")
    row.head:SetWordWrap(false)
    row.head:SetShadowOffset(1, -1)
    row.head:Hide()
    row.count = UI.Text(row, "GameFontHighlight")
    row.count:SetPoint("RIGHT", -8, -1)
    row.count:SetJustifyH("RIGHT")
    row.count:Hide()
    row.head:SetPoint("RIGHT", row.count, "LEFT", -8, 0)
    -- (suivie ou non : une case à gauche, d'or quand la quête est suivie ; un
    -- clic la suit ou ne la suit plus, sans ouvrir sa fiche. La croix de la
    -- manette ne s'y arrête pas : à la manette, Suivre est dans le menu de la quête, Y)
    local watch = CreateFrame("Button", nil, row)
    watch:SetSize(12, 12)
    watch:SetPoint("LEFT", 5, 0)
    watch.noGamepad = true
    watch.edge = UI.Border(watch, 1, 0.82, 0, 0.45, 0, "BORDER")
    watch.fill = watch:CreateTexture(nil, "ARTWORK")
    watch.fill:SetPoint("TOPLEFT", 3, -3)
    watch.fill:SetPoint("BOTTOMRIGHT", -3, 3)
    watch.fill:SetColorTexture(1, 0.82, 0, 1)
    watch.fill:Hide()
    local whl = watch:CreateTexture(nil, "HIGHLIGHT")
    whl:SetAllPoints()
    whl:SetColorTexture(1, 0.82, 0, 0.2)
    watch:SetScript("OnClick", function()
        local it = row.item
        if not (it and it.quest) then return end
        ToggleWatch(it.quest)
        GameTooltip:Hide()
        FillList()
        if view == "quest" then FillPage(false) end
    end)
    UI.Tip(watch, function()
        local it = row.item
        return it and it.quest and Watched(it.quest) and L.QUESTS_UNTRACK or L.QUESTS_TRACK
    end)
    watch:Hide()
    row.watch = watch
    row.level = UI.Text(row, "GameFontHighlightSmall")
    row.level:SetPoint("LEFT", 6, 0)
    row.level:SetWidth(26)
    row.dist = UI.DimText(row, nil, "GameFontHighlightSmall")
    row.dist:SetPoint("RIGHT", -4, 0)
    row.dist:SetWidth(58)
    row.dist:SetJustifyH("RIGHT")
    -- (le losange d'or : la quête est dans ton chemin ; la police n'a pas « ◆ »)
    row.path = row:CreateTexture(nil, "ARTWORK")
    row.path:SetSize(6, 6)
    row.path:SetPoint("CENTER", row.dist, "LEFT", -11, 0)
    row.path:SetColorTexture(1, 0.82, 0, 1)
    if row.path.SetRotation then row.path:SetRotation(math.pi / 4) end
    row.path:Hide()
    row.prog = UI.Text(row, "GameFontHighlightSmall")
    row.prog:SetPoint("RIGHT", row.dist, "LEFT", -22, 0)
    -- (la voix de Spoken : un haut-parleur avant la progression, sur les quêtes
    -- qu'il double ; un clic la lit ou l'arrête, sans ouvrir la fiche. La croix
    -- de la manette ne s'y arrête pas : Y, le menu de la quête, a « Écouter »)
    local voice = CreateFrame("Button", nil, row)
    voice:SetSize(14, 14)
    voice:SetPoint("RIGHT", row.prog, "LEFT", -4, 0)
    voice.noGamepad = true
    voice.icon = voice:CreateTexture(nil, "ARTWORK")
    voice.icon:SetAllPoints()
    UI.SetIcon(voice.icon, "Interface\\Common\\VoiceChat-Speaker", "voicechat-icon-speaker")
    local vhl = voice:CreateTexture(nil, "HIGHLIGHT")
    vhl:SetPoint("TOPLEFT", -2, 2)
    vhl:SetPoint("BOTTOMRIGHT", 2, -2)
    vhl:SetColorTexture(1, 0.82, 0, 0.2)
    voice:SetScript("OnClick", function()
        local it = row.item
        if not (it and it.quest) then return end
        ToggleVoice(it.quest)
        GameTooltip:Hide()
        PaintRowVoice(row)
    end)
    UI.Tip(voice, function()
        local it = row.item
        return it and it.quest and VoicePlaying(it.quest) and L.QUESTS_LISTEN_STOP or L.QUESTS_LISTEN
    end, L.QUESTS_LISTEN_TIP)
    voice:Hide()
    row.voice = voice
    row.title = UI.Text(row, "GameFontHighlightSmall")
    row.title:SetPoint("LEFT", row.level, "RIGHT", 4, 0)
    row.title:SetPoint("RIGHT", row.prog, "LEFT", -6, 0)
    row.title:SetJustifyH("LEFT")
    row.title:SetWordWrap(false)
    row.elite = UI.Text(row, "GameFontHighlightSmall")
    row.elite:SetWordWrap(false)
    row.elite:Hide()
    -- (un objectif, 2.3.3 : sous le titre de sa quête, en retrait du niveau)
    row.obj = UI.Text(row, "GameFontHighlightSmall")
    row.obj:SetPoint("LEFT", 36, 0)
    row.obj:SetPoint("RIGHT", -8, 0)
    row.obj:SetJustifyH("LEFT")
    row.obj:SetWordWrap(false)
    row.obj:Hide()
    Grip(row)
    row:SetScript("OnClick", function(self, button)
        -- (la carte réduite qu'on vient de tirer par cette ligne : pas un clic)
        if self.dragged then
            self.dragged = false
            return
        end
        local it = self.item
        if not (it and it.quest) then return end
        local q = it.quest
        if button == "RightButton" then
            Select(q, false)
            ShowQuestMenu(q, self)
        elseif IsShiftKeyDown() then
            if T() then T().AtQuest(q.questID) end
        elseif IsControlKeyDown() then
            -- (1.13.3 : Ctrl+clic ajoute au chemin, comme sur la carte)
            local point = RoutePoint(q)
            if point and T() then T().Enqueue(point) end
        else
            OpenQuest(q)
            -- (à la manette, A au curseur sur une quête : la manette entre dans la fiche)
            if ns.PadUI() and not focused then QP.Focus() end
        end
    end)
    -- (la manette dans la liste : la croix qui arrive sur une quête la choisit,
    -- et la carte y glisse ; Pad/Focus.lua appelle OnEnter de l'élément choisi)
    row:SetScript("OnEnter", function(self)
        local it = self.item
        if not (focused and ns.PadUI() and F.PadEnter(self) and it and it.quest) then return end
        if it.quest.questID ~= selected then Select(it.quest, true) end
    end)
    return row
end

-- Les lignes de la liste faites d'avance, pendant l'écran de chargement
-- (2.7.1) : créées à la première ouverture de la carte, elles la figeaient
-- (662 ms pour 25 lignes, mesuré le 2026-12-07). Autant de lignes que la
-- dernière fois (questRows), sinon de quoi remplir la hauteur de l'écran ;
-- la liste en crée d'autres si elle grandit. Le temps pris est rangé dans
-- openTimes.rows (/mmir carte temps). (Une seule locale : le fichier en a
-- presque 200, la limite de Lua)
local spare = {}
function spare.Make()
    if list or #spare > 0 or (ns.Conflict and ns.Conflict()) then return end
    local want = ns.db and tonumber(ns.db.questRows)
    if not want then want = math.ceil((UIParent:GetHeight() or 768) / OBJ_H) + 2 end
    want = math.max(1, math.min(want, 120))
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:Hide()
    local clock = debugprofilestop
    local t0 = clock and clock()
    local first
    for i = 1, want do
        spare[i] = Row(holder)
        if i == 1 and t0 then first = clock() - t0 end
    end
    if t0 and ns.db then
        local saved = type(ns.db.openTimes) == "table" and ns.db.openTimes or {}
        saved.rows = ("%d lignes : la première %.1f ms, toutes %.1f ms"):format(want, first or 0, clock() - t0)
        ns.db.openTimes = saved
    end
end

-- (la liste créée : elle prend les lignes faites d'avance)
function spare.Adopt()
    for i, row in ipairs(spare) do
        row:SetParent(list)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, 0)
        row:SetPoint("RIGHT", list, "RIGHT", 0, 0)
        list.rows[i] = row
    end
    for i = #spare, 1, -1 do spare[i] = nil end    -- (pas wipe : Make et Adopt restent)
end

-- Sa place : en plein écran, sous les boutons du haut, et sous la bande des
-- boutons de la manette quand elle est là (UI/MapChrome.lua : ButtonsBottom) ;
-- la carte réduite (ns.MapSmall), hors de la carte, contre son bord droit, de
-- toute sa hauteur
function QP.Place()
    if not (panel and panel.chrome) then return end
    panel:ClearAllPoints()
    if ns.MapSmall() then
        -- (2.6.0 : dans la fenêtre de la carte réduite, à 6 px de la carte ;
        -- UI/MapWindow.lua l'entoure)
        panel:SetPoint("TOPLEFT", panel.chrome, "TOPRIGHT", UI.PAGE_GAP or 6, 0)
        panel:SetPoint("BOTTOMLEFT", panel.chrome, "BOTTOMRIGHT", UI.PAGE_GAP or 6, 0)
        if ns.DungeonView then ns.DungeonView.Place() end
        return
    end
    -- (l'habillage grossit d'un bloc avec la taille du texte, 2.3.6 : ses
    -- mesures, en pixels de l'habillage, passent à son échelle)
    local z = UI.ZoomOf(panel.chrome)
    local top = TOP * z
    if ns.MapChrome and ns.MapChrome.ButtonsBottom then top = math.max(top, ns.MapChrome.ButtonsBottom() * z + 6) end
    panel:SetPoint("TOPRIGHT", panel.chrome, "TOPRIGHT", -EDGE * z, -top)
    panel:SetPoint("BOTTOMRIGHT", panel.chrome, "BOTTOMRIGHT", -EDGE * z, BOTTOM * z)
    -- (le plan d'un donjon s'arrête au bord du panneau)
    if ns.DungeonView then ns.DungeonView.Place() end
end

-- Un objectif pas encore réglé (Équipement sans liste, Donjon sans donjon,
-- Métiers sans métier, Raid sans courses ; demandé par le joueur) : le bouton
-- qui ouvre son écran grossit et monte juste sous la phrase qui le dit, pour
-- qu'on ait envie de cliquer ; à la manette, il montre A. Réglé, il redescend
-- en bas du panneau, à sa taille, avec View.
--   f     le cadre d'un panneau d'objectif (MyMapIsRich_Gear/GearPanel.lua…) : son bouton
--         du bas f.main (à pastille), sa phrase f.empty, son liseré f.sep
--   big   l'objectif n'est pas réglé
--   w     la largeur du panneau, moins ses marges
--   pad   la manette est dans le panneau (la pastille est montrée)
-- (appelé après que le panneau a écrit et placé le texte de f.main)
local CALL_H = 44            -- px : le gros bouton
function QP.SetupButton(f, big, w, pad)
    local b = f and f.main
    if not (b and b.glyph) then return end
    local fs = b:GetFontString()
    b:ClearAllPoints()
    b.glyph:ClearAllPoints()
    if f.sep then f.sep:SetShown(not big) end
    if big then
        b:SetPoint("TOPLEFT", f.empty, "BOTTOMLEFT", -4, -14)
        b:SetSize(w, CALL_H)
        b:SetNormalFontObject(UI.Font("GameFontNormalLarge"))
        b:SetHighlightFontObject(UI.Font("GameFontHighlightLarge"))
        b.glyph:SetSize(26, 26)
        b.glyph:SetPoint("LEFT", 10, 0)
        b.glyph:SetKey("PAD1")
        if fs then
            fs:ClearAllPoints()
            fs:SetPoint("CENTER", pad and 14 or 0, 0)
        end
    else
        b:SetPoint("BOTTOMLEFT", 4, 6)
        b:SetHeight(30)
        b:SetNormalFontObject(UI.Font("GameFontNormal"))
        b:SetHighlightFontObject(UI.Font("GameFontHighlight"))
        b.glyph:SetSize(18, 18)
        b.glyph:SetPoint("LEFT", 6, 0)
        b.glyph:SetKey("PADBACK")
    end
end

-- L'en-tête (1.10.0) : l'objectif, sa pastille et son nom, le nombre de
-- quêtes dans la liste ; à droite « Changer » (LT à la manette)
local SWITCH_H = 44          -- px : l'en-tête
local SORT_H = 22            -- px : la ligne des tris, et la recherche
-- (les idées du Guide prêtes : l'en-tête)
ns.On("GUIDE_SUGGEST", function() if QP.Shown() then FillHead() end end)

-- L'en-tête, les tris, la recherche, la liste et la place des autres vues, à
-- la taille du texte réglée (2.3.6 : UI.LineH) ; refait quand elle change
local function LayoutHead()
    if not panel then return end
    local head = UI.LineH(SWITCH_H)
    local sortH = UI.LineH(SORT_H)
    -- (2.6.0 : la carte « Maintenant » sous l'en-tête, UI/NowCard.lua ; le reste
    -- descend d'autant)
    local NC = ns.NowCard
    if NC then NC.Place(panel, 8, head + 6) end
    local now = NC and NC.Height() or 0
    if now > 0 then now = now + 6 end
    local sortY = -(head + 8 + now)
    panel.switch:SetHeight(head)
    panel.sortRow:ClearAllPoints()
    panel.sortRow:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, sortY)
    panel.sortRow:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -12, sortY)
    panel.sortRow:SetHeight(sortH)
    for _, t in pairs(panel.tabs) do t:SetHeight(sortH) end
    FitTabs()
    search:ClearAllPoints()
    search:SetHeight(sortH)
    search.y = sortY - sortH - 6
    search:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, search.y)
    search:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -14, search.y)
    -- (« Abandonner N grises », à droite de la recherche : PaintGreyButton)
    local grey = panel.greyButton
    if grey then
        grey:ClearAllPoints()
        grey:SetHeight(sortH)
        grey:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -14, search.y)
        PaintGreyButton()
    end
    list:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, sortY - 2 * sortH - 12)
    for _, host in ipairs({ panel.guideHost, panel.routeHost, panel.dungeonHost, panel.gearHost }) do
        host:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -(head + 6 + now))
    end
end
-- (la carte « Maintenant » a changé de hauteur : tout se remet en place)
ns.On("NOWCARD_LAYOUT", function() LayoutHead() end)

local function Build(chrome)
    if panel then return end
    panel = UI.Overlay(chrome)
    -- (sur la carte du jeu, pas sur la vue : la vue coupe ce qui dépasse, et la
    -- carte réduite pose la liste dehors ; la strate et le niveau de l'habillage)
    local host = _G.WorldMapFrame
    if host then panel:SetParent(host) end
    -- (la carte réduite plus grande ou plus petite, 2.3.6 : la carte du jeu
    -- change d'échelle, la liste prend l'inverse, comme la vue ; ses textes
    -- gardent leur taille, sa hauteur suit la carte. Et elle reste à l'écran
    -- avec elle : Map/View.lua)
    panel:SetScale(1 / (ns.Map.View.Applied and ns.Map.View.Applied() or 1))
    ns.On("MAP_SCALED", function(k) panel:SetScale(1 / (k or 1)) end)
    ns.Map.SetGrip(panel)
    local strata = ns.Map.View.Strata()
    if strata then panel:SetFrameStrata(strata) end
    panel:SetWidth(WIDTH)
    panel.chrome = chrome
    panel:EnableMouse(true)
    Grip(panel)
    panel:SetFrameLevel(chrome:GetFrameLevel() + 20)
    -- (l'en-tête : l'objectif, et « Changer »)
    panel.switch = CreateFrame("Frame", nil, panel)
    panel.switch:SetPoint("TOPLEFT", panel, "TOPLEFT", 1, -1)
    panel.switch:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -1, -1)
    local under = panel.switch:CreateTexture(nil, "BORDER")
    under:SetHeight(1)
    under:SetPoint("BOTTOMLEFT", 0, -1)
    under:SetPoint("BOTTOMRIGHT", 0, -1)
    UI.Fill(under, "panelEdge")
    -- (1.13.0, maquettes « Carte-Objectifs » et « Accueil » : à gauche, sur
    -- deux lignes, le nom de l'objectif en petites capitales à sa couleur, puis
    -- le titre en or (« Ta route », « Tes quêtes », « Que faire maintenant ? ») ;
    -- à droite, « Objectif » en rouge (LT : la fenêtre Tes objectifs) et × qui
    -- ferme le panneau jusqu'à la prochaine ouverture de la carte)
    panel.close = UI.CloseButton(panel.switch, 22, function() QP.UserHide() end)
    panel.close:SetPoint("TOPRIGHT", -10, -9)
    panel.close.noGamepad = true
    panel.goalButton = Button(panel.switch, L.TRACKER_GOAL_BUTTON, 110, 26, "red", "PADLTRIGGER")
    panel.goalButton:SetPoint("RIGHT", panel.close, "LEFT", -8, 0)
    panel.goalButton.noGamepad = true
    panel.goalButton.icon = panel.goalButton:CreateTexture(nil, "ARTWORK")
    panel.goalButton.icon:SetSize(12, 12)
    panel.goalButton.icon:SetTexture("Interface\\Buttons\\UI-RefreshButton")
    panel.goalButton:SetScript("OnClick", function() if ns.GoalPicker then ns.GoalPicker.Open() end end)
    UI.Tip(panel.goalButton, L.GOAL_CHANGE, L.GOAL_CHANGE_TIP)
    panel.goalName = UI.Text(panel.switch, "GameFontNormalSmall")
    panel.goalName:SetPoint("TOPLEFT", 12, -8)
    panel.goalName:SetPoint("RIGHT", panel.goalButton, "LEFT", -8, 0)
    panel.goalName:SetJustifyH("LEFT")
    panel.goalName:SetWordWrap(false)
    panel.goalTitle = UI.Text(panel.switch, "GameFontNormalLarge")
    panel.goalTitle:SetPoint("TOPLEFT", panel.goalName, "BOTTOMLEFT", 0, -1)
    panel.goalTitle:SetJustifyH("LEFT")
    panel.goalTitle:SetWordWrap(false)
    -- (le nombre de quêtes à côté de « Tes quêtes », en gris : maquette « Carte-Journal »)
    panel.goalCount = UI.DimText(panel.switch, nil, "GameFontHighlightSmall")
    panel.goalCount:SetPoint("BOTTOMLEFT", panel.goalTitle, "BOTTOMRIGHT", 8, 1)
    -- (sur la ligne du nom de l'objectif, à gauche de « Objectif »)
    panel.pathLink = Button(panel.switch, "", 120, 18, "grey", "PADFORWARD")
    panel.pathLink:SetPoint("TOPRIGHT", panel.goalButton, "TOPLEFT", -8, 4)
    panel.goalName:SetPoint("RIGHT", panel.pathLink, "LEFT", -8, 0)
    panel.pathLink.noGamepad = true
    panel.pathLink:SetScript("OnClick", function()
        if QP.ListOver() and ns.Goals and ns.Goals.Active() == "dungeon" then QP.CloseList() else QP.ShowPath(false) end
    end)
    panel.pathLink:Hide()
    -- (les tris, sur leur ligne : LB, Proches, Suivies, Par zone, Tout, RB)
    panel.sortRow = CreateFrame("Frame", nil, panel)
    panel.lb = UI.CreateGlyph(panel.sortRow, 16)
    panel.lb:SetPoint("LEFT", 0, 0)
    panel.lb:SetKey("PADLSHOULDER")
    panel.tabs = {}
    local prev = panel.lb
    for _, key in ipairs(SORTS) do
        local t = Tab(panel.sortRow, L[SORT_LABELS[key]], key)
        t:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        panel.tabs[key] = t
        prev = t
    end
    panel.rb = UI.CreateGlyph(panel.sortRow, 16)
    panel.rb:SetPoint("LEFT", prev, "RIGHT", 4, 0)
    panel.rb:SetKey("PADRSHOULDER")
    -- (la recherche, sous les tris)
    search = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    search:SetAutoFocus(false)
    search:SetFontObject(UI.InputFont("ChatFontNormal", search))
    UI.SkinInput(search)
    search.hint = UI.DimText(search, L.QUESTS_SEARCH, "GameFontDisableSmall")
    search.hint:SetPoint("LEFT", 2, 0)
    search:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "")
        if list then list.offset = 0 end
        BuildItems()
        FillList()
    end)
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    -- (3.2.0, ton journal presque plein : « Abandonner N grises » ; placé par
    -- LayoutHead, montré par PaintGreyButton)
    panel.greyButton = Button(panel, "", 120, SORT_H, "grey")
    panel.greyButton.noGamepad = true
    panel.greyButton:SetScript("OnClick", function(self) GreyButtonMenu(self) end)
    UI.Tip(panel.greyButton, L.QUESTS_ABANDON_GREY_TIP)
    panel.greyButton:Hide()
    -- (la liste : des lignes réutilisées, qui défilent à la molette et à la croix)
    list = CreateFrame("Frame", nil, panel)
    list:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 8)
    list:EnableMouseWheel(true)
    list.rows, list.offset = {}, 0
    spare.Adopt()
    function list:SetOffset(o)
        self.offset = math.max(0, o)
        FillList()     -- (qui le ramène dans les bornes)
    end
    list:SetScript("OnMouseWheel", function(self, delta) self:SetOffset(self.offset - delta * 3) end)
    list:SetScript("OnSizeChanged", ns.Timing("QP.Rows", function(self)
        -- (assez de lignes pour une vue pleine d'objectifs, les plus basses ;
        -- gardées si la liste rapetisse : FillList cache ce qui ne tient pas)
        local n = math.max(1, math.floor((self:GetHeight() or 0) / OBJ_H))
        for i = #self.rows + 1, n do self.rows[i] = Row() end
        -- (combien en faire d'avance à la prochaine connexion : spare.Make)
        if ns.db and n > (tonumber(ns.db.questRows) or 0) then ns.db.questRows = n end
        FillList()
    end))
    list.empty = UI.DimText(list, nil, "GameFontHighlightSmall")
    list.empty:SetPoint("TOP", 0, -20)
    -- (la fiche d'une quête, à la place de la liste : Retour, le titre, la
    -- zone et le temps depuis toi ; ce qui défile ; les boutons du bas)
    page = CreateFrame("Frame", nil, panel)
    page:SetAllPoints(panel)
    page:Hide()
    page.back = Button(page, L.HINT_BACK, 110, 22, "grey", "PAD2")
    page.back:SetPoint("TOPLEFT", 10, -10)
    page.back:SetScript("OnClick", function() BackToList() end)
    -- (Abandonner, en haut à droite, loin des autres boutons : deux appuis)
    -- (× : le panneau se ferme, maquette « Carte-Journal »)
    page.close = UI.CloseButton(page, 22, function() QP.UserHide() end)
    page.close:SetPoint("TOPRIGHT", -10, -10)
    page.close.noGamepad = true
    -- (3.2.0, demandé par le joueur : aussi à la manette, par Menu, deux
    -- appuis ; avant, seulement le menu de la quête, B puis Y. Sa largeur suit
    -- son texte, « Vraiment abandonner ? » compris)
    page.abandon = Button(page, L.QUESTS_ABANDON, 160, 22, "grey", "PADFORWARD")
    page.abandon:SetPoint("TOPRIGHT", page.close, "TOPLEFT", -6, 0)
    page.abandon:SetScript("OnClick", function() AbandonPress() end)
    page.abandon.noGamepad = true
    function page.abandon:Fit()
        local fs = self:GetFontString()
        local pad = self.glyph:IsShown()
        fs:ClearAllPoints()
        if pad then fs:SetPoint("LEFT", 28, 0) else fs:SetPoint("CENTER") end
        self:SetWidth(math.max(100, TextW(fs) + (pad and 40 or 24)))
    end
    -- (Écouter, entre les deux, si Spoken a la voix de la quête : à la souris ;
    -- à la manette, B puis Y, le menu de la quête)
    page.voice = Button(page, L.QUESTS_LISTEN, 96, 22, "grey")
    page.voice:SetPoint("LEFT", page.back, "RIGHT", 6, 0)
    page.voice.noGamepad = true
    page.voice:SetScript("OnClick", function()
        local q = Selected()
        if not q then return end
        ToggleVoice(q)
        page.voice:SetText(VoicePlaying(q) and L.QUESTS_LISTEN_STOP or L.QUESTS_LISTEN)
    end)
    UI.Tip(page.voice, L.QUESTS_LISTEN_TIP)
    page.voice:Hide()
    page.level = UI.Text(page, "GameFontHighlightSmall")
    page.level:SetPoint("TOPRIGHT", -12, -44)
    page.title = UI.Text(page, "GameFontNormalLarge")
    page.title:SetPoint("TOPLEFT", 12, -40)
    page.title:SetPoint("RIGHT", page.level, "LEFT", -8, 0)
    page.title:SetJustifyH("LEFT")
    page.title:SetWordWrap(false)
    page.zone = UI.DimText(page, nil, "GameFontHighlightSmall")
    page.zone:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -4)
    page.from = UI.Text(page, "GameFontHighlightSmall")
    page.from:SetPoint("TOPLEFT", page.zone, "BOTTOMLEFT", 0, -3)
    page.from:SetPoint("RIGHT", page, "RIGHT", -12, 0)
    page.from:SetJustifyH("LEFT")
    page.from:SetWordWrap(false)
    page.scroll = UI.Scroll(page, nil, 40)
    page.scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 12, -100)
    page.scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -22, 78)
    page.child = page.scroll.child
    page.child:SetWidth(PAGE_W)
    page.colW = math.floor((PAGE_W - 6) / 2)
    page.heads, page.labels, page.items = {}, {}, {}
    for i = 1, 4 do
        local fs = UI.Text(page.child, "GameFontNormalLarge")
        local line = page.child:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(1, 0.82, 0, 0.25)
        line:SetHeight(1)
        line:SetPoint("LEFT", fs, "RIGHT", 8, 0)
        page.heads[i] = { fs = fs, line = line }
    end
    local function Paragraph(font)
        local fs = UI.Text(page.child, font)
        fs:SetWidth(PAGE_W)
        fs:SetJustifyH("LEFT")
        fs:SetJustifyV("TOP")
        fs:SetWordWrap(true)
        if fs.SetSpacing then fs:SetSpacing(2) end
        return fs
    end
    -- (la phrase grise de la voix de Spoken absente, au-dessus des objectifs)
    page.voiceNote = Paragraph("GameFontHighlightSmall")
    UI.OnTheme(page.voiceNote, function() page.voiceNote:SetTextColor(UI.RGB("textDim")) end)
    page.summary = Paragraph("GameFontHighlight")
    page.objs = Paragraph("GameFontHighlightSmall")
    page.story = Paragraph("GameFontHighlight")
    page.chain = Paragraph("GameFontHighlightSmall")
    page.money = Paragraph("GameFontHighlight")
    local half = math.floor((WIDTH - 24 - 6) / 2)
    page.route = Button(page, L.FICHE_ROUTE, half, 28, nil, "PAD4")
    page.route:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 12, 42)
    page.route:SetScript("OnClick", Route)
    -- (à la manette, View, comme partout ; X ne fait que la taille de la carte)
    page.queue = Button(page, L.ACT_QUEUE, half, 28, "grey", "PADBACK")
    page.queue:SetPoint("LEFT", page.route, "RIGHT", 6, 0)
    page.queue:SetScript("OnClick", Queue)
    page.track = Button(page, L.QUESTS_TRACK, half, 24, "grey", "PAD1")
    page.track:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 12, 12)
    page.track:SetScript("OnClick", function()
        local q = Selected()
        if q then
            ToggleWatch(q)
            FillPage(false)
        end
    end)
    page.share = Button(page, L.QUESTS_SHARE, half, 24, "grey")
    page.share:SetPoint("LEFT", page.track, "RIGHT", 6, 0)
    page.share:SetScript("OnClick", function()
        local q = Selected()
        if q then Share(q) end
    end)
    -- (à la manette, ses boutons se pressent par leurs pastilles : la croix
    -- fait défiler la fiche et va de récompense en récompense)
    page.actions = { page.route, page.queue, page.track, page.share, page.abandon }
    page.back.noGamepad = true
    page.scroll.bar.noGamepad = true
    for _, b in ipairs(page.actions) do b.noGamepad = true end
    -- (le Guide à la place de la liste, sous l'en-tête : MyMapIsRich_Guide)
    panel.guideHost = CreateFrame("Frame", nil, panel)
    panel.guideHost:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 8)
    -- (« Ta route », au même endroit : UI/PathView.lua)
    panel.routeHost = CreateFrame("Frame", nil, panel)
    panel.routeHost:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 8)
    -- (le Donjon, au même endroit : MyMapIsRich_Dungeons/DungeonPanel.lua)
    panel.dungeonHost = CreateFrame("Frame", nil, panel)
    panel.dungeonHost:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 8)
    -- (l'Équipement, au même endroit : MyMapIsRich_Gear/GearPanel.lua)
    panel.gearHost = CreateFrame("Frame", nil, panel)
    panel.gearHost:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 8)
    -- (l'en-tête, les tris, la recherche et la liste à la taille du texte ;
    -- de nouveau quand elle change)
    LayoutHead()
    ns.On("TEXT_SIZE", function()
        QP.Place()
        LayoutHead()
        if list then FillList() end
        if view == "quest" and panel:IsShown() then FillPage(false) end
    end)
    -- (le tri gardé d'une session à l'autre ; « dist » : son nom d'avant la 1.10.0)
    local saved = ns.db and ns.db.options.questsSort
    sortBy = (saved == "dist" and "near") or (SORT_LABELS[saved] and saved) or "zone"
    QP.Place()
    panel:Hide()
    -- (2.6.0 : ouvert ou fermé, la fenêtre de la carte réduite s'élargit ou se
    -- resserre aussitôt ; UI/MapWindow.lua)
    for _, script in ipairs({ "OnShow", "OnHide" }) do
        panel:HookScript(script, function()
            if ns.MapWindow then ns.MapWindow.Refresh() end
            if ns.DungeonView then ns.DungeonView.Place() end
        end)
    end
    panel.padPassive = true    -- (au repos tant que Menu n'y entre pas)
    ns.Map.Cursor.AddRoot(panel)
    F.RegisterWindow(panel, {
        onBack = function() QP.Blur() end,
        first = function()
            -- (le Guide : sa première proposition, ou la première ligne de son onglet)
            if view == "guide" then
                local G = Guide()
                return G and G.Body.First() or nil
            end
            if view == "route" then return ns.PathView and ns.PathView.First() or nil end
            if view == "dungeon" then return ns.DungeonPanel and ns.DungeonPanel.First() or nil end
            if view == "gear" then return ns.GearPanel and ns.GearPanel.First() or nil end
            if view == "craft" then return ns.CraftPanel and ns.CraftPanel.First() or nil end
            if view == "raid" then return ns.RaidPanel and ns.RaidPanel.First() or nil end
            -- (dans la fiche, rien n'est choisi d'avance : la croix fait défiler)
            if view ~= "list" then return nil end
            for _, row in ipairs(list.rows) do
                if row:IsShown() and row.item and row.item.quest and row.item.quest.questID == selected then return row end
            end
            -- (sinon la première quête affichée : la première ligne peut être un objectif)
            for _, row in ipairs(list.rows) do
                if row:IsShown() and row.item and row.item.quest then return row end
            end
            return list.rows[1]
        end,
    })
end

-- (LB / RB : le tri d'avant, celui d'après)
local function CycleSort(dir)
    local at = 1
    for i, k in ipairs(SORTS) do if k == sortBy then at = i end end
    Sort(SORTS[(at - 1 + dir) % #SORTS + 1])
end

---------------------------------------------------------------------------
-- Ouvrir, fermer ; le journal du jeu suivi
---------------------------------------------------------------------------
local function SidePanelShown()
    local map = Map()
    if not map then return false end
    if map.IsSidePanelShown then return Call(map.IsSidePanelShown, map) and true or false end
    local log = map.QuestLog or _G.QuestMapFrame
    return log and log:IsShown() or false
end

-- La liste est toujours là, carte plein écran ou réduite : elle s'affiche
-- avec la carte, et seule la carte qui se ferme la cache
function QP.Show()
    if not (panel and ns.FullMap() and ns.MapShown()) or panel:IsShown() then return end
    QP.Place()
    panel:Show()
    QP.Refresh()
    FillHead()
    local body = BodyView()
    if body == "route" or body == "dungeon" or body == "gear" or body == "craft" or body == "raid" then
        ShowView(body)
    elseif QP.GuideOn() then
        -- (le Guide, selon l'objectif : il quitte le suivi pour le panneau de
        -- la carte ; sa durée rangée : /mmir carte temps)
        ns.Timed("QP.Guide", ShowView, "guide")
        ns.Fire("QUESTS_GUIDE", true)
    else
        local q = Selected()
        if q then ShowOnMap(q) end
    end
    -- (le plan d'un donjon déjà ouvert : le panneau est le sien)
    local inst = ns.Map.Dungeons.Inst and ns.Map.Dungeons.Inst()
    if inst and ns.DungeonPanel then ns.DungeonPanel.Welcome(inst) end
    P.Dirty()
end

function QP.Hide()
    if not panel then return end
    CloseQuestMenu()
    SetFocused(false)
    -- (rouvert, le panneau montre ce que veut l'objectif, pas la liste ouverte par-dessus)
    listOpen = false
    if not panel:IsShown() then return end
    -- (rouvert, le panneau montre la liste, ou le Guide s'il est choisi)
    local guide = view == "guide"
    if view ~= "list" then ShowView("list") end
    panel:Hide()
    ns.Map.View.QuestArea(nil)
    P.Dirty()
    Spot()
    -- (le Guide revient dans le suivi)
    if guide then ns.Fire("QUESTS_GUIDE", true) end
end

function QP.Shown() return panel and panel:IsShown() or false end
function QP.Frame() return panel end
function QP.MouseOver() return panel and panel:IsVisible() and panel:IsMouseOver() or false end

-- La manette dans le panneau, ou pas : affiché avec la carte, il reste au
-- repos (la carte garde la manette et son curseur ; Pad/Focus.lua :
-- padPassive) ; RT y entre, B en ressort
-- (la manette sort de la liste : nos raccourcis ôtés, la manette revient au
-- jeu ; sa croix gauche, « Carte », redonne le curseur à la carte. L'addon ne
-- le fait pas lui-même : voir plus bas, la manette n'est jamais donnée à la
-- carte par l'addon)
function SetFocused(on)
    if on and not focused then focusedAt = GetTime() end
    focused = on and true or false
    if not focused then moved = false end
    if panel then panel.padPassive = not focused end
    P.Dirty()
    Spot()
end

-- × : le panneau se ferme jusqu'à la prochaine ouverture de la carte ; RT
-- (QP.PadMenu) ou le journal du jeu (L) le rouvrent
local userHidden = false
function QP.UserHide()
    userHidden = true
    QP.Hide()
end

-- « Ton objectif », en haut à droite de la carte (UI/MapChrome.lua, 1.13.4) :
-- le panneau fermé ou rouvert
function QP.Toggle()
    if QP.Shown() then
        QP.UserHide()
        return
    end
    userHidden = false
    QP.Show()
end

function QP.Focus() if QP.Shown() then SetFocused(true) end end
function QP.Blur() SetFocused(false) end
function QP.Focused() return QP.Shown() and focused end

-- RT à la manette (Pad/MapNav.lua) : la manette entre dans la liste (plus de
-- curseur : la croix va de quête en quête) ; dedans, elle revient à la carte.
-- La liste reste affichée.
function QP.PadMenu()
    userHidden = false
    QP.Show()
    if focused then QP.Blur() else QP.Focus() end
end

-- Le journal du jeu ouvert par un geste du joueur (sa croix droite, son
-- bouton, L) : la manette va dans notre liste, comme le jeu la donne à son
-- journal
local fromGameAt = 0
local function ShowFromGame()
    userHidden = false
    peek = nil
    -- (un objectif qui a son panneau : le journal y met tes quêtes, un second
    -- appui y revient, comme le jeu ouvre et ferme son journal. Un même geste
    -- arrive parfois deux fois, le panneau latéral puis le journal : un seul
    -- changement par geste)
    local key = ns.Goals and ns.Goals.Active()
    local again = GetTime() - fromGameAt < 0.3
    fromGameAt = GetTime()
    if OwnPanel(key) and not again then
        -- (en Donjon, la carte qui s'ouvre par le journal montre d'abord
        -- l'ordre de ses quêtes ; un second appui, tes quêtes)
        local opening = key == "dungeon" and (not QP.Shown() or GetTime() - openedAt < OPEN_QUIET)
        if opening or (QP.Shown() and listOpen and view == "list") then
            listOpen = false
        else
            listOpen = true
        end
    end
    QP.Show()
    if OwnPanel(key) and QP.Shown() then QP.ShowBody() end
    if ns.PadUI() then QP.Focus() end
end

-- (la croix droite du jeu, curseur sur la carte, ouvre OU ferme son journal,
-- caché sous notre panneau : un appui sur deux le ferme. Dans les deux cas, à
-- la manette, elle mène dans notre panneau, quel que soit l'objectif)
local function AfterSidePanel()
    if not (ns.FullMap() and ns.MapShown()) then return end
    if SidePanelShown() or ns.PadUI() then ShowFromGame() end
end

local function OnLogShow()
    if not (ns.FullMap() and ns.MapShown()) then return end
    -- (rouvert avec la carte, d'après l'état gardé du jeu, sans geste du joueur : rien)
    if GetTime() - openedAt < OPEN_QUIET and GetTime() - userAt > OPEN_QUIET then return end
    ShowFromGame()
end

local function Hook()
    local map = Map()
    if not map or QP.hooked then return end
    QP.hooked = true
    map:HookScript("OnShow", function() openedAt = GetTime() end)
    if type(_G.ToggleQuestLog) == "function" then
        hooksecurefunc("ToggleQuestLog", function() userAt = GetTime() end)
    end
    if type(map.HandleUserActionToggleSidePanel) == "function" then
        hooksecurefunc(map, "HandleUserActionToggleSidePanel", function()
            userAt = GetTime()
            C_Timer.After(0, AfterSidePanel)
        end)
    end
    local log = map.QuestLog or _G.QuestMapFrame
    if log and log.HookScript then
        log:HookScript("OnShow", function() C_Timer.After(0, OnLogShow) end)
    end
end

-- La carte plein écran s'ouvre sans le journal du jeu. Le jeu ouvre sa carte
-- comme le dit son réglage questLogOpen (Map/Window.lua) ; journal ouvert, il
-- y met la manette, cachée sous la carte plein écran, et la carte n'a pas son
-- curseur avant un appui sur la croix. Nos quêtes le remplacent : le réglage
-- est remis à « fermé » (seulement lui : rien d'écrit dans les cadres du jeu),
-- carte fermée et hors combat.
local function KeepGameLogClosed()
    if not ns.FullMap() or InCombatLockdown() or ns.MapShown() then return end
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    local set = (C_CVar and C_CVar.SetCVar) or SetCVar
    if not (get and set) then return end
    local ok, now = pcall(get, "questLogOpen")
    if ok and now ~= nil and now ~= "0" then pcall(set, "questLogOpen", "0") end
end

ns.On("READY", function()
    spare.Make()
    if _G.WorldMapFrame then
        Hook()
    elseif EventUtil and EventUtil.ContinueOnAddOnLoaded then
        EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", Hook)
    end
    C_Timer.After(1, KeepGameLogClosed)
    -- (les anciennes mémoires des quêtes affichées ou non : la liste est
    -- désormais toujours là)
    if ns.db and ns.db.options then
        ns.db.options.questsOpen = nil
        ns.db.options.questsShown = nil
    end
end)
-- La manette n'est jamais donnée à la carte par l'addon. Appeler la fonction
-- FocusMap de la carte du jeu (à son ouverture, à la sortie de notre liste)
-- faisait écrire à l'interface manette son état de focus depuis le code de
-- l'addon : ensuite, le jeu se croyait contaminé chaque fois qu'il le
-- relisait (l'ouverture de la carte, un changement de focus) et bloquait
-- SetPreferredGamepadInteractTarget, jusqu'au /reload (taint.log). Le curseur
-- vient de la croix gauche du jeu (« Carte »), comme dans le jeu.

ns.On("MAP_CHROME", Build)
ns.On("MAP_HIDE", function()
    QP.Hide()
    C_Timer.After(0, KeepGameLogClosed)
end)
ns.On("MAP_SHOW", function()
    userHidden = false
    C_Timer.After(0.1, ns.Timing("QP.Show", QP.Show))
end)
-- (plein écran ou réduite : la liste change de place)
ns.On("MAP_SIZE", function()
    if not (panel and ns.MapShown()) then return end
    QP.Place()
    if userHidden then return end
    QP.Show()
end)

-- (le journal change : la liste suit, un peu plus tard)
local events = CreateFrame("Frame")
events:RegisterEvent("QUEST_LOG_UPDATE")
events:RegisterEvent("QUEST_WATCH_LIST_CHANGED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
local pending = false
events:SetScript("OnEvent", function(_, event)
    -- (la carte fermée pendant un combat : le journal du jeu remis à « fermé » après)
    if event == "PLAYER_REGEN_ENABLED" then
        KeepGameLogClosed()
        return
    end
    if pending or not QP.Shown() then return end
    pending = true
    C_Timer.After(0.3, function()
        pending = false
        QP.Refresh()
    end)
end)

---------------------------------------------------------------------------
-- La manette dans la liste : la croix (la carte glisse jusqu'à la quête), A
-- sa fiche, Y le menu de la quête, R3 l'itinéraire tout de suite, View au
-- chemin (X : la taille de la carte), LT le tri ; B, RT ou la croix gauche
-- reviennent à la carte
---------------------------------------------------------------------------
local function Current()
    local f = F.Current and F.Current()
    if f and f.item and f.item.quest then return f.item.quest end
end

-- La croix (ou le stick) haut / bas dans la liste : de quête en quête, en
-- sautant les en-têtes de zone. La quête voisine hors de vue, la liste défile
-- jusqu'à elle, au lieu que la croix saute à la recherche ou aux boutons du
-- dessus (les plus proches à l'écran). Seulement depuis la toute première
-- quête, elle sort de la liste vers le haut.
local function ListStep(dy)
    local cur = F.Current and F.Current()
    local at
    if cur and cur.item and list and cur:GetParent() == list then
        for i, row in ipairs(list.rows) do
            if row == cur then at = list.offset + i end
        end
    end
    if not at then return F.Move(0, dy) end
    local k = at - dy
    while items[k] and not items[k].quest do k = k - dy end
    if not items[k] then
        -- (au bout de la liste : vers le haut, la recherche ; vers le bas, rien)
        if dy > 0 then F.Move(0, dy) end
        return
    end
    -- (la quête arrive avec ses objectifs : vers le bas, la liste défile
    -- jusqu'au dernier, sans que la quête sorte par le haut)
    local last = k
    while items[last + 1] and items[last + 1].obj do last = last + 1 end
    if k - list.offset < 1 then
        list:SetOffset(k - 1)
    elseif last - list.offset > (list.shown or #list.rows) then
        list:SetOffset(math.min(OffsetEnding(last), k - 1))
    end
    local row = list.rows[k - list.offset]
    if not (row and row:IsShown()) then return end
    if row == cur then
        -- (la même ligne, une autre quête dedans : elle se choisit de nouveau)
        local onEnter = row:GetScript("OnEnter")
        if onEnter then pcall(onEnter, row) end
    else
        F.SetCurrent(row)
    end
end

-- (pas le contexte des fenêtres comme base : B y a son propre sens, revenir à la carte)
P.DefineContext("quests", 52.5, function() return QP.Focused() and F.Top() == panel and view == "list" end)
P.SetAction("quests", "PADDUP", function() ListStep(1) end)
P.SetAction("quests", "PADDDOWN", function() ListStep(-1) end)
-- (la liste est à droite de la carte, plein écran ou réduite : la croix gauche
-- n'est pas prise, elle reste au jeu, qui donne d'un seul appui son curseur à
-- la carte ; la liste le voit et rend la manette, plus bas : logWatch)
P.SetAction("quests", "PADDRIGHT", function() F.Move(1, 0) end, "HINT_MOVE")
P.SetAction("quests", "PAD1", function()
    local q = Current()
    if q then OpenQuest(q) else F.Activate("LeftButton") end
end, "HINT_QUESTS_OPEN")
-- (Y : le menu de la quête, à gauche de sa ligne)
P.SetAction("quests", "PAD4", function()
    local q = Current()
    if not q then return end
    Select(q, false)
    ShowQuestMenu(q, F.Current())
end, "HINT_QUESTS_MENU")
-- (LB / RB : les tris, Proches, Suivies, Par zone, Tout. Suivre une quête : son menu, Y)
P.SetAction("quests", "PADLSHOULDER", function() CycleSort(-1) end)
P.SetAction("quests", "PADRSHOULDER", function() CycleSort(1) end, "HINT_QUESTS_SORT")
-- (R3 : l'itinéraire tout de suite, sans aperçu, comme R3 sur la carte et
-- Maj+clic ; R3 sur la quête du trajet en cours l'annule)
P.SetAction("quests", "PADRSTICK", function()
    local q = Current()
    if not q then return end
    Select(q, false)
    if T() then T().AtQuest(q.questID) end
end, function()
    if not (ns.db and ns.db.options.travel) then return nil end
    local q = Current()
    if not q then return nil end
    local goal = T() and T().Goal()
    if goal and goal.questID == q.questID then return "HINT_TRAVEL_CANCEL" end
    return "HINT_TRAVEL_QUEST"
end)
-- (View : la quête au chemin ; X : la taille de la carte, rien d'autre)
P.SetAction("quests", "PADBACK", function()
    local q = Current()
    if q then Select(q, false) end
    Queue()
end, "ACT_QUEUE")
P.SetAction("quests", "PAD3", ns.PadMapSize, ns.PadMapSizeHint)
-- (Menu : ton chemin, dans le panneau)
P.SetAction("quests", "PADFORWARD", function() QP.ShowPath(true) end, function()
    return PathSteps() > 0 and "PATH_HINT_OPEN" or nil
end)
-- (LT : ⇄ Objectif, la fenêtre Tes objectifs ; RT : revenir à la carte, comme
-- B ; la liste reste)
P.SetAction("quests", "PADLTRIGGER", function() if ns.GoalPicker then ns.GoalPicker.Open() end end, "HINT_GOAL")
P.SetAction("quests", "PADRTRIGGER", function() QP.PadMenu() end, "HINT_BACK_MAP")
-- (B : tes quêtes ouvertes par-dessus le panneau de l'objectif y reviennent ;
-- sinon, la carte)
P.SetAction("quests", "PAD2", function()
    if QP.ListOver() then QP.CloseList(true) else QP.Blur() end
end, function()
    if QP.ListOver() and ns.Goals then return L.HINT_BACK .. ns.SEP .. ns.Goals.Name() end
    return "HINT_BACK_MAP"
end)
F.WINDOW_CONTEXTS.quests = true

-- La croix gauche au bord gauche du panneau, quel que soit l'objectif (le
-- Guide, Ta route, Donjon, Équipement, Métiers, Raid) : rien à gauche sur la
-- même ligne, elle est rendue au jeu, qui donne son curseur à la carte (comme
-- dans la liste des quêtes, où elle n'est jamais prise) ; logWatch, plus bas,
-- rend alors la manette. Sinon, elle va à l'élément de gauche, comme dans une
-- fenêtre. (Gardé par élément choisi : relu au plus toutes les EDGE_EVERY s.)
local EDGE_EVERY = 0.5       -- s
local edgeFor, edgeAt, edgeWas = nil, 0, true
local function InPanel(f)
    for _ = 1, 15 do
        if not f then return false end
        if f == panel then return true end
        f = f.GetParent and f:GetParent()
    end
    return false
end
local function AtLeftEdge()
    local cur = F.Current and F.Current()
    if not (cur and cur:IsVisible() and InPanel(cur)) then return true end
    -- (un réglage à curseur : la croix gauche change sa valeur)
    if cur:GetObjectType() == "Slider" then return false end
    local x, y = cur:GetCenter()
    if not x then return true end
    local es = cur:GetEffectiveScale()
    x, y = x * es, y * es
    local half = math.max(4, (cur:GetHeight() or 0) * es / 2)
    for _, f in ipairs(F.Elements()) do
        if f ~= cur then
            local fx, fy = f:GetCenter()
            if fx then
                local fes = f:GetEffectiveScale()
                if fx * fes < x - 2 and math.abs(fy * fes - y) <= half then return false end
            end
        end
    end
    return true
end
function QP.LeftToMap()
    if not (QP.Focused() and F.Top() == panel) or view == "list" or view == "quest" then return false end
    -- (le plan d'un donjon : la croix y change d'étage)
    if view == "dungeon" and ns.DungeonPanel.WantsSides() then return false end
    local cur = F.Current and F.Current()
    local now = GetTime()
    if cur ~= edgeFor or now - edgeAt > EDGE_EVERY then
        edgeFor, edgeAt, edgeWas = cur, now, AtLeftEdge()
    end
    return edgeWas
end
for _, name in ipairs({ "guide", "route", "dungeonpanel", "gearpanel", "craftpanel", "raidpanel" }) do
    P.GiveBack(name, "PADDLEFT", QP.LeftToMap)
end

-- Le menu d'une quête ouvert : la croix et A, ceux des fenêtres ; B ou Y le
-- ferment (la manette revient sur la quête, Pad/Focus.lua s'en souvient)
P.DefineContext("questmenu", 52.7, function()
    return menuQuest ~= nil and menuFrame ~= nil and UI.MenuShown() and F.Top() == menuFrame
end, "window")
P.SetAction("questmenu", "PAD2", function() CloseQuestMenu() end, "HINT_MENU_CLOSE")
P.SetAction("questmenu", "PAD4", function() CloseQuestMenu() end)
-- (pas de clic droit dans un menu ; X : le menu fermé, la taille de la carte)
P.SetAction("questmenu", "PAD3", function()
    CloseQuestMenu()
    ns.PadMapSize()
end, ns.PadMapSizeHint)
F.WINDOW_CONTEXTS.questmenu = true

---------------------------------------------------------------------------
-- La manette dans la fiche : la croix haut / bas fait défiler, gauche /
-- droite va de récompense en récompense ; A suivre, Y l'itinéraire, View au
-- chemin, X la taille de la carte, LT l'objectif, Menu abandonner (deux fois,
-- 3.2.0), RT revient à la carte ; B revient à la liste
---------------------------------------------------------------------------
local function Act(fn)
    return function()
        local q = Selected()
        if q then fn(q) end
    end
end

P.DefineContext("questpage", 52.6, function() return QP.Focused() and F.Top() == panel and view == "quest" end)
P.SetAction("questpage", "PADDUP", function() PageScroll(-1) end)
P.SetAction("questpage", "PADDDOWN", function() PageScroll(1) end, "HINT_SCROLL")
P.SetAction("questpage", "PADDLEFT", function() PageReward(-1) end)
P.SetAction("questpage", "PADDRIGHT", function() PageReward(1) end, function()
    return (page and #ShownRewards() > 0) and "HINT_REWARDS" or nil
end)
P.SetAction("questpage", "PAD1", Act(function(q)
    ToggleWatch(q)
    FillPage(false)
end), function()
    local q = Selected()
    return (q and Watched(q)) and "QUESTS_UNTRACK" or "QUESTS_TRACK"
end)
P.SetAction("questpage", "PAD4", function() Route() end, "FICHE_ROUTE")
P.SetAction("questpage", "PAD3", ns.PadMapSize, ns.PadMapSizeHint)
-- (LT : Objectif, comme dans les autres panneaux ; partager est dans le menu
-- de la quête, Y dans la liste : décision du joueur du 6 décembre. Abandonner
-- revient sur Menu en 3.2.0, à la demande du joueur : deux appuis)
P.SetAction("questpage", "PADLTRIGGER", function() if ns.GoalPicker then ns.GoalPicker.Open() end end, "HINT_GOAL")
P.SetAction("questpage", "PADFORWARD", function() AbandonPress() end, function()
    local q = Selected()
    return (q and armed == q.questID) and "QUESTS_ABANDON_SURE" or "QUESTS_ABANDON"
end)
P.SetAction("questpage", "PADBACK", function() Queue() end, "ACT_QUEUE")
P.SetAction("questpage", "PADRTRIGGER", function() QP.PadMenu() end, "HINT_BACK_MAP")
P.SetAction("questpage", "PAD2", function() BackToList() end, "HINT_QUESTS_LIST")
F.WINDOW_CONTEXTS.questpage = true

---------------------------------------------------------------------------
-- La carte plein écran sans son curseur : le personnage ne bouge pas
--
-- Depuis que l'addon ne donne plus la manette à la carte du jeu (plus haut),
-- la carte plein écran s'ouvre sans curseur : le jeu met la manette dans son
-- journal, caché sous la nôtre, et le stick gauche faisait marcher le
-- personnage derrière la carte. Sur la carte plein écran, le joueur a donc
-- toujours l'un des deux :
-- - le curseur de la carte (la croix gauche du jeu, « Carte ») ;
-- - sinon, notre liste des quêtes : la manette y entre à l'ouverture, et le
--   stick gauche y va de quête en quête comme la croix (dans la fiche, il la
--   fait défiler).
-- Sorti de la liste (B, RT, la croix gauche) sans le curseur, le stick y
-- ramène, RT aussi, et la croix gauche du jeu donne le curseur.
-- Le stick est gardé par un cadre de l'addon (EnableGamePadStick, comme la
-- roue des actions : UI/ActionBar.lua) : il ne va plus au jeu, et il est lu
-- sur la manette (ns.Map.Cursor.Stick). Jamais les boutons. Seulement hors
-- combat : en combat, le stick revient au personnage. La carte réduite le
-- laisse au personnage, comme la carte en fenêtre du jeu.
---------------------------------------------------------------------------
local STICK_ON = 0.5         -- l'inclinaison du stick qui compte comme un appui
local STICK_OFF = 0.3        -- ... et sous laquelle il est relâché
local STICK_DELAY = 0.35     -- s : le stick tenu se répète après...
local STICK_EVERY = 0.12     -- s : ... puis à ce rythme (plus vite tout incliné)
local FOCUS_AT = { 0.15, 0.45 }  -- s après l'ouverture : la manette dans la liste, si la carte n'a pas son curseur

local function FullScreen()
    return ns.FullMap() and ns.MapShown() and not ns.MapSmall()
end

-- La carte du jeu a-t-elle la manette (son curseur) ? Ce que le jeu en dit
-- (IsCanvasGamepadFocus), sans attendre que le curseur s'affiche : le stick
-- doit lui revenir aussitôt, c'est lui qui fait paraître le curseur
local function CanvasHasPad()
    local map = Map()
    if map and map.IsCanvasGamepadFocus then
        local ok, on = pcall(map.IsCanvasGamepadFocus, map)
        return ok and on and true or false
    end
    return ns.MapNav and ns.MapNav.CursorOnMap() or false
end

-- La liste peut-elle prendre la manette : aucune autre fenêtre de l'addon ne
-- l'a (seulement la carte seule, le journal du jeu caché, ou rien)
local function Free()
    local current = P.current
    if current and current ~= "map" and current ~= "questlog" and current ~= "mapidle" then return false end
    return F.Top() == nil
end

local keeper = CreateFrame("Frame", nil, UIParent)
keeper:SetSize(1, 1)
keeper:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
keeper:SetFrameStrata("FULLSCREEN_DIALOG")
-- (les sticks reçus : rien à en faire, ils ne vont simplement pas au jeu)
pcall(keeper.SetScript, keeper, "OnGamePadStick", function() end)
keeper:Hide()
local keeping = false

local function Keep(on)
    on = on and true or false
    if on == keeping or not keeper.EnableGamePadStick then return end
    if on and InCombatLockdown() then return end
    keeping = on
    if on then keeper:Show() end
    pcall(keeper.EnableGamePadStick, keeper, on)
    if not on then keeper:Hide() end
end

local function WantKeep()
    if not (ns.db and ns.db.options.enabled) or InCombatLockdown() then return false end
    if not (FullScreen() and ns.PadUI()) then return false end
    return not CanvasHasPad()
end

-- Le stick gauche lu : -1 (bas), 0, 1 (haut), et son inclinaison
local stickDir, stickWait = 0, 0
local function StickY()
    local _, y = ns.Map.Cursor.Stick()
    if type(y) ~= "number" then return 0, 0 end
    local a = math.abs(y)
    local limit = stickDir ~= 0 and STICK_OFF or STICK_ON
    if a < limit then return 0, a end
    return y > 0 and 1 or -1, a
end

-- Un « appui » du stick : dans la liste, la quête d'au-dessus ou d'en
-- dessous ; dans le menu d'une quête, la ligne d'au-dessus ou d'en dessous ;
-- dans la fiche, elle défile ; hors de la liste, il y ramène
local function StickStep(dir)
    if QP.Focused() then
        if menuQuest and menuFrame and F.Top() == menuFrame then
            F.Move(0, dir)
            P.Dirty()
            return
        end
        if F.Top() ~= panel then return end
        if view == "list" then
            ListStep(dir)
        elseif view == "guide" or view == "route" or view == "dungeon" or view == "gear" or view == "craft" or view == "raid" then
            F.Move(0, dir)
        else
            PageScroll(-dir)
        end
        P.Dirty()
    elseif QP.Shown() and Free() then
        QP.Focus()
    end
end

local stickDriver = CreateFrame("Frame")
stickDriver:Hide()
stickDriver:SetScript("OnUpdate", function(_, elapsed)
    local want = WantKeep()
    Keep(want)
    if not want then
        stickDir = 0
        return
    end
    local dir, tilt = StickY()
    if dir == 0 then
        stickDir = 0
        return
    end
    if dir ~= stickDir then
        stickDir, stickWait = dir, STICK_DELAY
        StickStep(dir)
        return
    end
    stickWait = stickWait - elapsed
    if stickWait <= 0 then
        -- (tout incliné, deux fois plus vite)
        stickWait = STICK_EVERY * (1.5 - math.min(1, tilt) * 0.75)
        StickStep(dir)
    end
end)

-- La manette dans la liste à l'ouverture de la carte plein écran, si le jeu
-- n'a pas donné le curseur à la carte (deux essais : le jeu place sa manette
-- pendant l'ouverture, parfois un peu après)
local function FocusAtOpen()
    if focused or not (FullScreen() and ns.PadUI()) or InCombatLockdown() then return end
    if not QP.Shown() then QP.Show() end
    if not QP.Shown() or CanvasHasPad() or not Free() then return end
    QP.Focus()
end

-- La navigation de l'interface manette du jeu (SmartNavigation) peut entrer
-- dans nos lignes (elles sont sur la carte du jeu) ou dans son journal, caché
-- sous notre liste : surtout sur la carte réduite, qui laisse la manette au
-- jeu. Elle ne sait pas faire défiler notre liste et s'arrête à sa dernière
-- ligne visible. Dès que son focus y arrive, la manette passe dans notre
-- liste, qui défile. Sortie de la liste (B, la croix gauche), elle n'y est
-- reprise que si le jeu y déplace de nouveau son focus.
-- La croix gauche reste au jeu, mais il ne donne pas toujours son curseur à
-- la carte : parfois son focus part vers un bouton à gauche (une icône, un
-- bouton de la carte). La liste rend alors la manette aussi, sinon la croix
-- droite, restée à la liste, ne ramènerait jamais ce focus.
local FOCUS_SETTLE = 0.5     -- s après l'entrée dans la liste où le focus du jeu peut encore bouger seul
local CANVAS_SETTLE = 0.3    -- s après l'entrée dans le panneau où la carte peut encore se dire focus
local function Within(f, frame)
    for _ = 1, 15 do
        if not f then return false end
        if f == frame then return true end
        f = f.GetParent and f:GetParent()
    end
    return false
end
local gameButton, watchWait = nil, 0
local logWatch = CreateFrame("Frame")
logWatch:Hide()
logWatch:SetScript("OnUpdate", function(_, elapsed)
    watchWait = watchWait - elapsed
    if watchWait > 0 then return end
    watchWait = 0.2
    -- (le curseur donné à la carte, la croix gauche du jeu : le panneau rend la
    -- manette, quel que soit l'objectif ; pas juste après y être entré, le
    -- temps que nos raccourcis ôtent à la carte son focus)
    if focused and view ~= "quest" and GetTime() - focusedAt > CANVAS_SETTLE and CanvasHasPad() then
        QP.Blur()
        return
    end
    local nav = _G.SmartNavigation
    if not (nav and type(nav.GetCurrentButton) == "function") then return end
    local ok, button = pcall(nav.GetCurrentButton, nav)
    if not ok or type(button) ~= "table" or type(button.GetParent) ~= "function" then button = nil end
    if button == gameButton then return end
    gameButton = button
    -- (le focus du jeu parti hors de la liste et de son journal, par sa croix
    -- gauche : la manette lui revient, toute la croix avec. Pas juste après
    -- l'entrée dans la liste : le jeu y range parfois son focus)
    if focused and view ~= "quest" and button and GetTime() - focusedAt > FOCUS_SETTLE
        and not Within(button, panel) and not Within(button, _G.QuestMapFrame) then
        QP.Blur()
        return
    end
    if not button or focused or InCombatLockdown() or not ns.PadUI() then return end
    if not (panel and QP.Shown() and view ~= "quest" and Free()) then return end
    local inPanel = Within(button, panel)
    if not (inPanel or Within(button, _G.QuestMapFrame)) then return end
    QP.Focus()
    -- (sur l'une de nos lignes, ou un bouton du panneau d'un autre objectif :
    -- la manette reste sur celui-là)
    if inPanel and F.SetCurrent and (button.item
        or (view ~= "list" and button.IsObjectType and button:IsObjectType("Button"))) then
        F.SetCurrent(button)
    end
end)

ns.On("MAP_SHOW", function()
    stickDir = 0
    stickDriver:Show()
    gameButton, watchWait = nil, 0
    logWatch:Show()
    for _, t in ipairs(FOCUS_AT) do C_Timer.After(t, ns.Timing("QP.Focus", FocusAtOpen)) end
end)
ns.On("MAP_HIDE", function()
    stickDriver:Hide()
    logWatch:Hide()
    Keep(false)
end)
-- (passée en plein écran : comme à l'ouverture)
ns.On("MAP_SIZE", function()
    if ns.MapShown() and not ns.MapSmall() then C_Timer.After(0.15, FocusAtOpen) end
end)

local keepEvents = CreateFrame("Frame")
keepEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
keepEvents:SetScript("OnEvent", function()
    -- (le combat commence : le stick rendu au personnage tant qu'on le peut encore)
    Keep(false)
end)

-- Sorti de la liste, sans le curseur de la carte : la barre d'aide dit
-- comment revenir à l'une ou à l'autre. Aucun raccourci posé (la croix
-- gauche et B restent au jeu) ; RT est lu sur la manette, comme sur la carte
-- seule (Pad/MapNav.lua)
P.DefineContext("mapidle", 15, function()
    if not (FullScreen() and QP.Shown()) or focused then return false end
    return not (ns.MapNav and ns.MapNav.CanvasFocus())
end, nil, "read")
P.SetPassive("mapidle", "PADDLEFT", "HINT_BACK_MAP")
P.SetAction("mapidle", "PADRTRIGGER", function() QP.Focus() end, "HINT_QUESTS")
P.SetPassive("mapidle", "PAD2", "HINT_CLOSE_MAP")
P.SetAction("mapidle", "PAD3", ns.PadMapSize, ns.PadMapSizeHint)

-- (/mmir sonde processeur : son temps, pendant une mesure seulement ; Core.lua)
ns.MeterScript(stickDriver, "OnUpdate", "UI/QuestPanel stickDriver")
ns.MeterScript(logWatch, "OnUpdate", "UI/QuestPanel logWatch")
