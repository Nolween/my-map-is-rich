-- Le suivi des quêtes : sous la minimap, à la place de celui du jeu, une
-- colonne de 276 px qui suit ton objectif (1.12.0, maquettes « Suivi »,
-- « Suivi-Objectifs », « Jeu-Ecran ») :
--   l'en-tête    l'étiquette de l'objectif (à sa couleur), « ⇄ Objectif » en
--                rouge (la fenêtre Tes objectifs) ; dessous, en gris, « étape
--                3 / 7 » ou « 8 au journal · 4 suivies », puis le titre ; on le
--                glisse par l'en-tête (sauf « Verrouiller »)
--   la Boussole  la bande « maintenant » (UI/Compass.lua) se loge sous le titre
--   montée guidée, un circuit lancé : la barre d'XP (« Niveau 15 · 62 % ·
--                niveau 16 à l'étape 5 »), la Boussole et son pourquoi, puis
--                (2.6.2, demandé par le joueur) les quêtes du circuit dans
--                l'ordre du Guide, comme les quêtes libres : la barre d'or sur
--                celle de l'étape en cours, celles à prendre pâles avec « Prendre
--                chez… » (un clic : l'itinéraire jusqu'au donneur) ; celles du
--                journal que le circuit ne fait pas n'y sont pas ; « Ensuite » ;
--                le pied ouvre la carte. (Sans la liste du Guide : « La suite »)
--   montée guidée sans circuit : le Guide propose quoi faire (400 px)
--   Donjon (1.15.1, maquette « Suivi », mode Donjon) : « 2 / 6 prêts », le
--                titre « Préparer Les Mortemines », la barre des prêts à la
--                couleur de l'objectif (« Avant d'entrer · ≈ 40 min encore »),
--                la Boussole ; « AVANT D'ENTRER » : la coche verte pour ce qui
--                est prêt, › pour l'étape en cours ; le pied « Dedans : 6 boss »
--                déplie « DEDANS », les boss dans l'ordre du jeu
--   quêtes libres : les tris Proches (les 7 plus proches) · Suivies (À rendre,
--                puis par zone) · Par zone · Tout (À rendre, En cours par
--                niveau), tous avec les objectifs des quêtes (2.3.3, demandé
--                par le joueur) ; dans un donjon, Donjon s'ajoute
--                et se choisit tout seul ; le ◆ : une quête de ton chemin ; le
--                pied « Toutes tes quêtes, sur la carte »
--   une quête    « [14] Le titre » dans la couleur de son niveau (vert : à
--                rendre), Élite (en rose vif), Donjon..., à droite sa distance
--                ou son avancée ; ses objectifs (un objectif qui avance
--                s'allume d'or), le temps qu'il reste à une quête minutée, et
--                l'avancée de ceux du groupe qui l'ont aussi (Quests/Party.lua).
--                La barre d'or : la quête de l'itinéraire en cours ; le fond
--                doré : celle que le jeu suit en priorité
--   en bas       « 3 quêtes masquées » : un clic les montre (pâles)
--   en combat    il reste tel quel (le défaut depuis la 2.7.2, demandé par le
--                joueur) ; « Replié » : à 60 %, l'en-tête, le titre et la
--                Boussole, le reste s'efface (sans rien déplacer s'il y a des
--                objets de quête) ; « Caché »
--   « Aucun · suivi du jeu » (l'objectif) : le nôtre s'efface, celui du jeu revient
-- À la souris : un clic, l'itinéraire jusqu'au plus proche (encore : annulé) ;
-- Maj+clic, le lien dans la discussion ; un clic droit, le menu de la quête.
-- La liste ne se réordonne pas sous la souris, et un écart de moins de 30 yd
-- ne change pas l'ordre.
-- En jeu et avec la carte réduite ; caché sous la carte plein écran (sa liste
-- des quêtes, UI/QuestPanel.lua, fait le même travail, et à la manette).
-- Hors de la carte, il ne prend aucun bouton de la manette. Il ne crée aucun
-- cadre protégé : il reste là en combat (réglage « Masquer en combat »).
-- Les objets de quête en face des quêtes sont des boutons protégés posés à
-- côté de lui, sans ancre vers lui (UI/TrackerItems.lua) : il leur dit où sont
-- les quêtes (TR.Shown, le message TRACKER_LAYOUT) et, en combat, tant qu'il y
-- en a, il garde l'ordre de sa liste (ils ne peuvent pas la suivre).
--
-- LE SUIVI DU JEU (une exception à « rien n'est écrit dans les cadres de
-- Blizzard », voulue, comme celle de Map/View.lua) : tant que le nôtre est
-- actif, ObjectiveTrackerFrame est mis à l'alpha 0 (un SetAlpha du jeu est
-- repris par hooksecurefunc), et rien d'autre. Le réglage coupé, il est rendu
-- (alpha 1). Jamais de Hide() ni de Show() depuis l'addon : ses scripts
-- OnHide / OnShow tournaient alors au nom de l'addon, l'interface manette du
-- jeu en prenait son état, et le jeu bloquait ensuite
-- SetPreferredGamepadInteractTarget jusqu'au /reload (1.3.0 : après chaque
-- combat, à chaque quête acceptée). Le revers : invisible, le suivi du jeu
-- garde ses boutons cliquables à la souris, à son emplacement. L'alpha
-- n'appelle aucun script et n'est pas protégé : il se change en combat. Rien
-- n'est touché en veille (ns.Conflict), ni quand un autre suivi est là.
-- Les autres suivis (TR.Rival) : celui d'EllesmereUI (EllesmereUIQuestTracker
-- chargé) ou celui de Questie (son réglage « Activer le suivi ») : le nôtre
-- s'efface, ne cache rien, et Réglages › Le suivi des quêtes de /mmir le dit.
local _, root = ...
local ns = root.Plus
local GetItemInfo = ns.Item.Info
local L = ns.L
local UI = ns.UI

local TR = {}
ns.Tracker = TR

local Log = ns.Quests.Log
local Db = ns.Quests.Db
local Where = ns.Quests.Where
local Party = ns.Quests.Party

local WIDTH = 276            -- px : la colonne de la maquette « Suivi » (la largeur d'origine)
local WIDTH_MIN = 200        -- px : la plus étroite (3.3.4, réglage trackerWidth)
local WIDTH_MAX = 700        -- px : la plus large (2.7.1, réglage trackerWidth ; 500 jusqu'à la 3.3.3)
local HEIGHT_MIN = 160       -- px : la plus basse (3.3.4, réglage trackerHeight, en unités de l'écran)
local GUIDE_W = 400          -- px : la largeur avec le Guide (celle de la liste des quêtes de la carte)
local GUIDE_H = 500          -- px : la hauteur du Guide au plus (moins s'il n'y a pas la place jusqu'au bas de l'écran)
local SIDE = 2               -- px : la marge de la colonne
local LIST_PAD = 8           -- px : la marge dans la liste
local BAR_W = 14             -- px : à droite, la place de la barre de défilement
local MARK_W = 16            -- px : la colonne du ◆ et des numéros
local HEAD_H = 22            -- px : l'en-tête (« ⇄ Objectif »)
local TRI_H = 20
local FOOT_H = 24
local GAP = 4                -- px : entre deux pièces de la colonne
local LINE_GAP = 1
local BLOCK_GAP = 2
local INDENT = 20            -- px : les objectifs, sous le titre
local NEAR_MAX = 7           -- « Proches » : les 7 plus proches
local MAX_NEXT = 6           -- « La suite » : ses étapes au plus
local COMBAT_ALPHA = 0.6
local STEP = 30              -- yd : un écart plus petit ne change pas l'ordre
local FLASH = 1.5            -- s : un objectif qui avance, en or
local TICK = 1               -- s : les distances relues
local TICK_STILL = 3         -- yd : moins que ça depuis la dernière fois, rien à relire (1.6.1)
local MAX_SHARE = 0.6        -- la hauteur au plus, en part de l'écran
local DEFAULT_POS = { "TOPRIGHT", -14, -210 }   -- (sous la minimap, maquette « Jeu-Ecran »)
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t "   -- (la coche : la police du jeu n'a pas « ✓ »)
local FILTERS = { "near", "watched", "zone", "all" }
local MARK_OK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:11:11|t"   -- (la coche, dans la colonne des numéros)
local MAX_BOSSES = 8         -- « Dedans » : les boss au plus
local FILTER_KEYS = {
    all = "TRACKER_FILTER_ALL", watched = "TRACKER_FILTER_WATCHED", zone = "TRACKER_FILTER_ZONE",
    near = "TRACKER_FILTER_NEAR", dungeon = "TRACKER_FILTER_DUNGEON",
}

local frame, scroll, child, emptyText
local heads, blocks, filterButtons, steps = {}, {}, {}, {}
local shownQuests = {}       -- les quêtes affichées : { q, block }
local rank = {}              -- questID -> sa place dans la dernière liste (l'ordre gardé)
local lastObj, flashUntil = {}, {}
local timerEnd = {}          -- questID -> GetTime() de sa fin
local showHidden = false
local instance               -- le mapID du donjon où tu es, ou nil
local dungeonPick = false    -- le filtre Donjon choisi (tout seul en entrant)
local pending = false        -- une liste à remettre dans l'ordre quand la souris part
local lastTick = {}          -- (ta place à la dernière lecture des distances)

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

local function QP() return ns.QuestPanel end
local function Opt() return ns.db and ns.db.options or {} end

local function Hidden()
    if not ns.char then return {} end
    ns.char.trackerHidden = ns.char.trackerHidden or {}
    return ns.char.trackerHidden
end

local function FoldedZones()
    if not ns.char then return {} end
    ns.char.trackerZones = ns.char.trackerZones or {}
    return ns.char.trackerZones
end

---------------------------------------------------------------------------
-- Les autres suivis, et celui du jeu
---------------------------------------------------------------------------
local function Loaded(name)
    local fn = C_AddOns and C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
    if not fn then return false end
    local ok, on = pcall(fn, name)
    return ok and on and true or false
end

-- Un autre suivi des quêtes à l'écran : "ellesmere", "questie", ou nil
function TR.Rival()
    if Loaded("EllesmereUIQuestTracker") then return "ellesmere" end
    if Loaded("Questie") then
        local ok, on = pcall(function() return _G.Questie.db.profile.trackerEnabled end)
        if ok and on then return "questie" end
    end
end

local muted, hooked = false, false

local function GameTracker() return _G.ObjectiveTrackerFrame end

local function HideGame()
    local otf = GameTracker()
    if not otf then return end
    if not hooked then
        hooked = true
        -- (le jeu remet son alpha, son cadre réaffiché : repris tant qu'on le cache)
        hooksecurefunc(otf, "SetAlpha", function(self, a)
            if muted and a ~= 0 then self:SetAlpha(0) end
        end)
        otf:HookScript("OnShow", function(self)
            if muted then self:SetAlpha(0) end
        end)
    end
    -- (déjà invisible : rien à refaire à chaque relecture du suivi)
    if muted and otf:GetAlpha() == 0 then return end
    muted = true
    otf:SetAlpha(0)
end

local function ShowGame()
    if not muted then return end
    muted = false
    local otf = GameTracker()
    if not otf then return end
    otf:SetAlpha(1)
end

-- Le nôtre actif (le réglage, ni veille ni autre suivi) : celui du jeu caché
local function Active()
    return ns.db ~= nil and Opt().tracker ~= false and not ns.Conflict() and TR.Rival() == nil
        and not (ns.Goals ~= nil and ns.Goals.Active() == "none")
end
TR.Active = Active

local function Mute()
    if ns.Conflict() then return end
    if Active() then HideGame() else ShowGame() end
end

---------------------------------------------------------------------------
-- Les quêtes
---------------------------------------------------------------------------
local function LevelColor(level)
    if type(level) == "number" and GetQuestDifficultyColor then
        local c = GetQuestDifficultyColor(level)
        if type(c) == "table" and c.r then return c.r, c.g, c.b end
    end
    return 1, 0.82, 0
end

-- « [42+] » : comme le suivi de Forever l'écrit (QuestUtilsOverrides), sinon le niveau
local function Prefix(q)
    local QUO = _G.QuestUtilsOverrides
    local text
    if QUO and QUO.GetQuestTitlePrefix then
        local diff = C_QuestLog and C_QuestLog.GetQuestDifficultyLevel and Plain(Call(C_QuestLog.GetQuestDifficultyLevel, q.id))
        -- (3.3.1 : 0, une quête que le jeu ne connaît pas encore : le niveau de la base, pas « [0] »)
        if not (type(diff) == "number" and diff > 0) then diff = nil end
        text = Plain(Call(QUO.GetQuestTitlePrefix, { questID = q.id, difficultyLevel = diff or q.level }))
    end
    if type(text) == "string" and text:find("%[0%D") then text = nil end
    if type(text) ~= "string" or text == "" then
        if not (type(q.level) == "number" and q.level > 0) then return "" end
        text = "[" .. q.level .. "]"
    end
    text = strtrim(text)
    local r, g, b = LevelColor(q.level)
    return ("|cff%02x%02x%02x%s|r "):format(r * 255, g * 255, b * 255, text)
end

-- « (Donjon) », « (JcJ) » : le texte du jeu (une quête élite a le sien : Db.EliteTag)
local function Tag(q)
    local QUO = _G.QuestUtilsOverrides
    if QUO and QUO.GetQuestTagText then
        local t = Plain(Call(QUO.GetQuestTagText, q.id))
        if type(t) == "string" and t ~= "" then return t end
    end
    if C_QuestLog and C_QuestLog.GetQuestTagInfo then
        local info = Call(C_QuestLog.GetQuestTagInfo, q.id)
        local name = type(info) == "table" and Plain(info.tagName)
        if type(name) == "string" and name ~= "" then return "(" .. name .. ")" end
    end
end

local function ReadTimers()
    wipe(timerEnd)
    if not (C_QuestLog and C_QuestLog.GetQuestTimers) then return end
    local list = Call(C_QuestLog.GetQuestTimers)
    if type(list) ~= "table" then return end
    local now = GetTime()
    for _, t in ipairs(list) do
        if type(t) == "table" then
            local id, secs = Plain(t.questID), Plain(t.questTimer)
            if type(id) == "number" and type(secs) == "number" then timerEnd[id] = now + secs end
        end
    end
end

-- Le donjon où tu es : le mapID de son instance et son nom, sinon nil
local function Instance()
    if not (IsInInstance and GetInstanceInfo) then return end
    local inside, kind = IsInInstance()
    if not inside or (kind ~= "party" and kind ~= "raid") then return end
    local name, _, _, _, _, _, _, instanceID = GetInstanceInfo()
    return Plain(instanceID), Plain(name)
end

local function Filter()
    if instance and dungeonPick then return "dungeon" end
    local f = Opt().trackerFilter
    if f == "watched" or f == "zone" or f == "near" then return f end
    return "all"
end

-- Les quêtes du journal, avec la zone de leur rubrique et leur distance
local function Collect(here)
    local list = {}
    local log = Log.Quests()
    local zone
    for i = 1, Log.NumEntries() do
        local info = Log.InfoAt(i)
        if info and info.title then
            if info.isHeader then
                zone = info.title
            elseif info.questID and log[info.questID] then
                local lq = log[info.questID]
                local q = { id = info.questID, index = i, title = lq.title or info.title, level = lq.level,
                    complete = lq.complete, zone = zone or "" }
                q.where = Where.Of(q.id, here or false)
                q.dist = q.where and q.where.dist or nil
                list[#list + 1] = q
            end
        end
    end
    return list
end

-- Les quêtes de ton chemin (le ◆ de la maquette) : celles de tes étapes et
-- celles des étapes de ton objectif
local function PathQuests()
    local set = {}
    for _, s in ipairs(ns.Path and ns.Path.Steps() or {}) do
        local id = s.point and s.point.questID
        if id then set[id] = true end
        for _, qid in ipairs(s.quests or {}) do set[qid] = true end
    end
    return set
end

-- L'ordre : par distance, en pas de 30 yd (dans un même pas, l'ordre d'avant),
-- puis l'ordre du journal ; la souris sur le panneau, l'ordre d'avant
local function Sorter(byDist, frozen)
    local function Rank(q) return rank[q.id] or (10000 + q.index) end
    return function(a, b)
        if frozen then
            local ra, rb = Rank(a), Rank(b)
            if ra ~= rb then return ra < rb end
            return a.index < b.index
        end
        if byDist then
            local da = a.dist and math.floor(a.dist / STEP) or math.huge
            local db = b.dist and math.floor(b.dist / STEP) or math.huge
            if da ~= db then return da < db end
            local ra, rb = Rank(a), Rank(b)
            if ra ~= rb then return ra < rb end
        end
        return a.index < b.index
    end
end

-- (par niveau, puis l'ordre du journal : le tri Tout)
local function ByLevel(frozen)
    local journal = Sorter(false, frozen)
    return function(a, b)
        if not frozen and (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return journal(a, b)
    end
end

-- (des quêtes rangées par zone : celle où tu es d'abord, puis la plus proche)
local function ByZone(quests, zoneA, zoneB, frozen)
    local zones, byZone = {}, {}
    for _, q in ipairs(quests) do
        local z = q.zone
        if not byZone[z] then
            byZone[z] = { name = z, quests = {}, first = q.index }
            zones[#zones + 1] = byZone[z]
        end
        local g = byZone[z]
        table.insert(g.quests, q)
        if q.dist and (not g.dist or q.dist < g.dist) then g.dist = q.dist end
    end
    table.sort(zones, function(a, b)
        local ha, hb = a.name == zoneA or a.name == zoneB, b.name == zoneA or b.name == zoneB
        if ha ~= hb then return ha end
        if not frozen and (a.dist or b.dist) and a.dist ~= b.dist then
            if not a.dist then return false end
            if not b.dist then return true end
            return a.dist < b.dist
        end
        return a.first < b.first
    end)
    return zones
end

-- Ce que la liste montre (maquette « Suivi », quêtes libres) :
--   { head, count, zone, folded } une rubrique (« À RENDRE · 1 », une zone)
--   { quest = q, right = "dist"|"prog", path } une quête (avec ses objectifs)
--   { note = texte } une ligne grise (« + 1 autre, plus loin »)
-- Proches : les 7 plus proches. Suivies : À rendre, puis par zone. Par zone :
-- toutes, par zone, leur avancée. Tout : À rendre, puis En cours par niveau.
-- Dans tous, chaque quête a ses objectifs (2.3.3). Rend aussi le nombre de quêtes
-- masquées, le tri, et le nombre de quêtes gardées.
local function Rows(list, frozen)
    local filter = Filter()
    local zoneA = GetRealZoneText and GetRealZoneText() or ""
    local zoneB = GetZoneText and GetZoneText() or ""
    local dungeonSet, dungeonName
    if filter == "dungeon" then
        local id, name = Instance()
        dungeonName = name
        dungeonSet = {}
        for _, qid in ipairs(Db.DungeonQuests(id)) do dungeonSet[qid] = true end
    end
    local hidden = Hidden()
    local onPath = PathQuests()
    local turnin, active, nHidden = {}, {}, 0
    for _, q in ipairs(list) do
        if hidden[q.id] then nHidden = nHidden + 1 end
        local keep = true
        if filter == "watched" then
            keep = Log.IsWatched(q.id, q.index) and true or false
        elseif filter == "dungeon" then
            keep = (dungeonSet[q.id] or (dungeonName ~= nil and q.zone == dungeonName)) and true or false
        end
        if (not hidden[q.id] or showHidden) and keep then
            q.hidden = hidden[q.id] and true or false
            table.insert(q.complete and turnin or active, q)
        end
    end
    local rows = {}
    local function Head(text, count, zone)
        rows[#rows + 1] = { head = text, count = count, zone = zone, folded = zone ~= nil and FoldedZones()[zone] or false }
    end
    local function Quest(q, right)
        rows[#rows + 1] = { quest = q, right = right, path = onPath[q.id] or false }
    end
    local nKept = #turnin + #active
    if filter == "near" then
        local all = {}
        for _, q in ipairs(turnin) do all[#all + 1] = q end
        for _, q in ipairs(active) do all[#all + 1] = q end
        table.sort(all, Sorter(true, frozen))
        local n = 0
        for _, q in ipairs(all) do
            if q.dist and n < NEAR_MAX then
                n = n + 1
                Quest(q, "dist")
            end
        end
        local rest = #all - n
        if rest > 0 then
            rows[#rows + 1] = { note = rest == 1 and L.TRACKER_MORE_ONE or L.TRACKER_MORE_N:format(rest) }
        end
    elseif filter == "watched" or filter == "dungeon" then
        table.sort(turnin, Sorter(true, frozen))
        if #turnin > 0 then
            Head(L.TRACKER_TURNIN_HEAD, #turnin)
            for _, q in ipairs(turnin) do Quest(q, "dist") end
        end
        for _, g in ipairs(ByZone(active, zoneA, zoneB, frozen)) do
            Head(g.name ~= "" and g.name or L.TRACKER_OTHER, #g.quests)
            table.sort(g.quests, Sorter(true, frozen))
            for _, q in ipairs(g.quests) do Quest(q, "dist") end
        end
    elseif filter == "zone" then
        local all = {}
        for _, q in ipairs(turnin) do all[#all + 1] = q end
        for _, q in ipairs(active) do all[#all + 1] = q end
        local folded = FoldedZones()
        for _, g in ipairs(ByZone(all, zoneA, zoneB, frozen)) do
            Head(g.name ~= "" and g.name or L.TRACKER_OTHER, #g.quests, g.name)
            if not folded[g.name] then
                table.sort(g.quests, Sorter(false, frozen))
                for _, q in ipairs(g.quests) do Quest(q, "prog") end
            end
        end
    else
        table.sort(turnin, ByLevel(frozen))
        table.sort(active, ByLevel(frozen))
        if #turnin > 0 then
            Head(L.TRACKER_TURNIN_HEAD, #turnin)
            for _, q in ipairs(turnin) do Quest(q, "prog") end
        end
        if #active > 0 then
            Head(L.TRACKER_ACTIVE_HEAD, #active)
            for _, q in ipairs(active) do Quest(q, "prog") end
        end
    end
    return rows, nHidden, filter, nKept
end

---------------------------------------------------------------------------
-- Les lignes d'une quête
---------------------------------------------------------------------------
local function Yards(d) return ns.RouteHud.Yards(d) end
local function Duration(s) return ns.RouteHud.Duration(s) end

-- (une quête à prendre, montée guidée : la distance jusqu'à son donneur)
local function TakeDist(here, p)
    if not (here and p and p.x and here.cont == p.cont) then return end
    return math.sqrt((here.x - p.x) ^ 2 + (here.y - p.y) ^ 2)
end

-- La distance, à droite du titre (un autre continent : la zone)
local function DistText(q)
    if q.take then return q.dist and Yards(q.dist) or (q.take.zone or "") end
    local w = q.where
    if not w then return "" end
    if q.dist then return Yards(q.dist) end
    if w.far then return Where.Zone(w) or "" end
    return ""
end

-- (2.7.2, demandé par le joueur) Sous la quête de l'étape en cours, montée
-- guidée : le résumé du jeu (ce qu'elle demande, QP.Summary), puis à qui la
-- rendre (la base des quêtes). Elle était la moins décrite de la liste : ses
-- objectifs seuls, quand celles à prendre disent chez qui et où
local function CurrentLines(q, out)
    local QP = ns.QuestPanel
    local summary = QP and QP.Summary and QP.Summary(q.id, q.index)
    if summary then out[#out + 1] = UI.Hex("textDim") .. summary .. "|r" end
    local d = Db.Quest(q.id)
    local ref = d and d.ends[1]
    local name = ref and Db.Name(ref)
    if name then out[#out + 1] = UI.Hex("textDim") .. L.TRACKER_THEN_TURNIN:format(name) .. "|r" end
end

-- Les lignes sous le titre : { texte, police } ; current : la quête de
-- l'étape en cours, montée guidée (CurrentLines)
local function Lines(q, now, current)
    local out = {}
    -- (2.6.2 : une quête à prendre, montée guidée : chez qui, où)
    if q.take then
        local t = q.take
        if t.name then
            local text = t.zone and L.TRACKER_TAKE_AT:format(t.name, t.zone) or L.TRACKER_TAKE:format(t.name)
            out[#out + 1] = UI.Hex("textDim") .. text .. "|r"
        end
        return out
    end
    if q.complete then
        local w = q.where
        local name = w and w.kind == "turnin" and w.name
        local zone = w and Where.Zone(w)
        local text
        if name and zone then
            text = L.TRACKER_TURNIN_AT:format(name, zone)
        elseif name then
            text = L.TRACKER_TURNIN:format(name)
        else
            text = L.TRACKER_TURNIN_ANY
        end
        out[#out + 1] = "|cff40ff40" .. text .. "|r"
    else
        for j, o in ipairs(Log.Objectives(q.id, q.index)) do
            local key = q.id .. ":" .. j
            local have = tonumber(o.have) or (o.finished and 1 or 0)
            if lastObj[key] and have > lastObj[key] then
                flashUntil[key] = now + FLASH
                -- (l'or éteint, le délai passé)
                C_Timer.After(FLASH + 0.1, function() TR.Dirty() end)
            end
            lastObj[key] = have
            if o.finished then
                out[#out + 1] = "|cff40ff40" .. o.text .. "|r"
            elseif (flashUntil[key] or 0) > now then
                out[#out + 1] = "|cffffd100" .. o.text .. "|r"
            else
                out[#out + 1] = "|cffc8c0b0" .. o.text .. "|r"
            end
        end
        if current then CurrentLines(q, out) end
    end
    local ends = timerEnd[q.id]
    if ends then out[#out + 1] = { timer = true, text = "|cffffd100" .. L.TRACKER_TIME_LEFT:format(Duration(ends - now)) .. "|r" } end
    if Opt().trackerParty ~= false and Party then
        for _, m in ipairs(Party.Of(q.id)) do
            local what
            if m.done then
                what = UI.Hex("good") .. L.TRACKER_PARTY_DONE .. "|r"
            else
                local parts = {}
                for _, p in ipairs(m.parts) do parts[#parts + 1] = p[1] .. "/" .. p[2] end
                what = table.concat(parts, ns.SEP)
            end
            out[#out + 1] = { party = true, text = L.TRACKER_PARTY_LINE:format(m.colored, what) }
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Le cadre
---------------------------------------------------------------------------
-- Sa largeur (2.7.1) : 276 px d'origine, jusqu'à 500 (la poignée du bord
-- gauche, Réglages › Suivi des quêtes)
local function TrackW()
    local w = tonumber(Opt().trackerWidth) or WIDTH
    return math.floor(math.max(WIDTH_MIN, math.min(WIDTH_MAX, w)) + 0.5)
end
TR.WIDTH, TR.WIDTH_MIN, TR.WIDTH_MAX = WIDTH, WIDTH_MIN, WIDTH_MAX
TR.Width = TrackW

-- Sa hauteur au plus (3.3.4) : nil = automatique (une part de l'écran, MAX_SHARE) ;
-- sinon celle que le joueur a tirée (poignée du bord bas), en unités de l'écran
local function ScreenH() return math.floor((UIParent:GetHeight() or 768) + 0.5) end
local function TrackH()
    local h = tonumber(Opt().trackerHeight)
    if not h then return nil end
    return math.floor(math.max(HEIGHT_MIN, math.min(ScreenH(), h)) + 0.5)
end
TR.HEIGHT_MIN, TR.Height, TR.ScreenHeight = HEIGHT_MIN, TrackH, ScreenH

-- (la colonne : sa largeur moins ses marges ; la liste, moins sa marge et sa barre)
local function BoxWidth() return frame and (frame:GetWidth() - 2 * SIDE) or (TrackW() - 2 * SIDE) end
local function ContentWidth() return BoxWidth() - 2 * LIST_PAD - BAR_W end

local function MapCovers() return ns.MapShown() and not ns.MapSmall() end

-- Le Guide (le module MyMapIsRich_Guide, s'il est là : Plus/Modules.lua)
local function Guide()
    local G = ns.Modules and ns.Modules.Get("guide")
    return G and G.Body and G or nil
end

-- La montée guidée avec un circuit lancé : la maquette « Suivi » (en-tête,
-- barre d'XP, la Boussole, « La suite »)
local function DungeonMode()
    local G = ns.Goals
    return G ~= nil and G.Active() == "dungeon" and ns.DungeonGoal ~= nil and ns.DungeonGoal.Chosen() ~= nil
end

-- L'Équipement (2.1.1, maquette « Suivi », mode Équipement) : ta prochaine
-- amélioration, ta liste, « Aussi pour toi »
local function GearMode()
    local G = ns.Goals
    return G ~= nil and G.Active() == "gear" and ns.GearGoal ~= nil
end

-- Les Métiers (2.2.1, maquette « Suivi », mode Métiers) : ce qui manque, la
-- récolte autour de toi, le plan
local function CraftMode()
    local G = ns.Goals
    return G ~= nil and G.Active() == "craft" and ns.CraftGoal ~= nil
end

-- Le Raid (2.3.1, maquette « Suivi », mode Raid) : ce qui manque, ce qui est prêt
local function RaidMode()
    local G = ns.Goals
    return G ~= nil and G.Active() == "raid" and ns.RaidGoal ~= nil
end

local function Circuit()
    local G = ns.Goals
    local key = G and G.Active()
    return key ~= nil and key ~= "free" and key ~= "none" and (G.Call("Current") ~= nil or DungeonMode())
end

-- Le Guide à la place des quêtes, ici : la montée guidée sans circuit (il
-- propose quoi faire : UI/QuestPanel.lua, QP.GuideOn), et pas le panneau de
-- la carte (la carte réduite l'y montre ; le suivi garde alors ses quêtes)
local function GuideHere()
    local QP = ns.QuestPanel
    return Guide() ~= nil and QP ~= nil and QP.GuideOn() and not QP.Shown() and not Circuit()
end

-- Son échelle (2.7.1) : celle de la fenêtre /mmir à 100 % (UI.WindowScale(1)).
-- (le joueur, 29 décembre 2026) Le suivi garde sa taille à l'écran quelle que
-- soit la taille du texte : son texte grossit seul (la famille réglée de
-- UI.Font, ses lignes par UI.LineH), et passe à la ligne au lieu d'être coupé
-- (wrap, dans Draw). Jusqu'à la 3.6.7, il grossissait d'un bloc. Le
-- cadre est à cette échelle : ses coordonnées (GetRight, GetTop...) sont en
-- unités du suivi, celles de l'écran (UIParent) valent k fois plus. Sa place
-- gardée reste en unités de l'écran (la même à toutes les tailles)
local function Scale()
    local s = UI.WindowScale and UI.WindowScale(1) or 1
    if type(s) ~= "number" or s <= 0 then return 1 end
    return s
end
TR.Scale = Scale

local function SavePos()
    if not (frame and ns.db) then return end
    local right, top = frame:GetRight(), frame:GetTop()
    if not (right and top) then return end
    local k = frame:GetScale()
    Opt().trackerPos = { "TOPRIGHT", math.floor(right * k - UIParent:GetRight() + 0.5), math.floor(top * k - UIParent:GetTop() + 0.5) }
    frame:ClearAllPoints()
    frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", Opt().trackerPos[2] / k, Opt().trackerPos[3] / k)
    ns.Fire("TRACKER_LAYOUT")
end

local function Place()
    if not frame then return end
    frame:ClearAllPoints()
    local pos = Opt().trackerPos
    if type(pos) ~= "table" then pos = DEFAULT_POS end
    local k = frame:GetScale()
    frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", (pos[2] or DEFAULT_POS[2]) / k, (pos[3] or DEFAULT_POS[3]) / k)
    ns.Fire("TRACKER_LAYOUT")
end

-- (« Remettre le suivi en place » : sa place et sa largeur d'origine)
function TR.ResetPosition()
    if ns.db then
        Opt().trackerPos = nil
        Opt().trackerWidth = nil
        Opt().trackerHeight = nil
    end
    Place()
    if TR.Dirty then TR.Dirty() end
end

-- (le fond de la liste : un dégradé sombre vers la droite, comme la maquette ;
-- celui de la maquette ; son opacité n'est plus réglable depuis la 2.4.0)
local function PaintBackground()
    if not frame then return end
    UI.Gradient(frame.box.bg, "HORIZONTAL", 0, 0, 0, 0.25, 0, 0, 0, 0.62)
end
TR.Repaint = PaintBackground

local Dirty                  -- (plus bas)

local function OnRight()
    local x = frame and frame:GetCenter()
    return x and x * frame:GetScale() > UIParent:GetWidth() / 2
end
TR.OnRight = OnRight

-- (un menu du suivi posé à côté de sa ligne, du côté de l'écran où il y a la place)
local function Beside(m, b)
    if not m then return end
    m:ClearAllPoints()
    if OnRight() then m:SetPoint("TOPRIGHT", b, "TOPLEFT", -6, 0) else m:SetPoint("TOPLEFT", b, "TOPRIGHT", 6, 0) end
end

-- (3.2.0) Confirmer : Annuler d'abord (deux clics de suite n'abandonnent
-- rien), puis la question en rouge, qui agit
local function Confirm(b, title, sure, run)
    local x, y = GetCursorPosition()
    Beside(UI.ShowMenu({
        { (type(_G.CANCEL) == "string" and _G.CANCEL) or L.HINT_BACK, function() end },
        { UI.Hex("bad") .. sure .. "|r", run, sep = true },
    }, x, y, title), b)
end

-- Le menu d'une quête (un clic droit)
local function Menu(b, q)
    local id = q.id
    local qp = QP()
    local items = {}
    -- (sa fiche dans la liste des quêtes de la carte : le texte, les
    -- objectifs, les récompenses ; la carte s'ouvre par le jeu, hors combat :
    -- map, le voile de UI/MapOpener.lua sur la ligne du menu)
    if qp then
        items[#items + 1] = { L.TRACKER_SHOW_LOG, function() qp.OpenID(id) end, map = true }
    end
    if Opt().travel then
        items[#items + 1] = { Where.Routed(id) and L.HINT_TRAVEL_CANCEL or L.FICHE_ROUTE, function() Where.Route(id) end, sep = true }
        items[#items + 1] = { L.ACT_QUEUE, function() Where.Enqueue(id) end }
    end
    if qp then
        items[#items + 1] = { qp.IsWatched(id) and L.QUESTS_UNTRACK or L.QUESTS_TRACK, function()
            qp.ToggleWatch(id)
            Dirty()
        end, sep = true }
    end
    items[#items + 1] = { TR.IsHidden(id) and L.TRACKER_UNHIDE or L.TRACKER_HIDE, function() TR.ToggleHidden(id) end, sep = qp == nil }
    if qp then
        items[#items + 1] = { L.QUESTS_SHARE, function() qp.Share(id) end }
        if qp.HasLink(id) then items[#items + 1] = { L.QUESTS_LINK, function() qp.Link(id) end } end
    end
    -- (3.2.0, demandé par le joueur : abandonner d'ici, la quête ou toutes les
    -- grises ; confirmé dans un second menu, Annuler d'abord, comme sur la carte.
    -- Une quête à prendre (montée guidée) n'est pas au journal : rien)
    if qp and qp.Abandon and Log.Quests()[id] then
        items[#items + 1] = { L.QUESTS_ABANDON .. "…", function()
            Confirm(b, q.title, L.QUESTS_ABANDON_SURE, function()
                if qp.Abandon(id) then Dirty() end
            end)
        end, sep = true }
        local grey = qp.GreyQuests and qp.GreyQuests() or {}
        if #grey > 0 then
            items[#items + 1] = { L.QUESTS_ABANDON_GREY:format(#grey) .. "…", function()
                Confirm(b, L.QUESTS_ABANDON_GREY:format(#grey), L.QUESTS_ABANDON_GREY_SURE:format(#grey), qp.AbandonGrey)
            end }
        end
    end
    local x, y = GetCursorPosition()
    local m = UI.ShowMenu(items, x, y, q.title)
    Beside(m, b)
end

local function QuestTip(self)
    local q = self.q
    if not q then return end
    GameTooltip:SetOwner(self, OnRight() and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    GameTooltip:SetText(q.title or "", 1, 0.82, 0, 1, true)
    -- (2.6.2 : une quête à prendre, montée guidée)
    if q.take then
        if Db.IsElite(q.id) then GameTooltip:AddLine(L.QUESTS_ELITE_TIP, 1, 0.35, 0.78, true) end
        if q.take.name then GameTooltip:AddLine(L.TRACKER_TAKE:format(q.take.name), 1, 1, 1, true) end
        if q.take.zone then GameTooltip:AddLine(q.take.zone, UI.RGB("textDim")) end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.TRACKER_TAKE_TIP, 0.75, 0.75, 0.75, true)
        GameTooltip:Show()
        return
    end
    if Db.IsElite(q.id) then GameTooltip:AddLine(L.QUESTS_ELITE_TIP, 1, 0.35, 0.78, true) end
    local w = q.where
    if w and w.name and w.kind == "goal" then GameTooltip:AddLine(L.TRACKER_NEAREST:format(w.name), 1, 1, 1, true) end
    local zone = w and Where.Zone(w)
    if zone then GameTooltip:AddLine(zone, UI.RGB("textDim")) end
    GameTooltip:AddLine(" ")
    if Opt().travel then GameTooltip:AddLine(L.TRACKER_TIP_CLICK, 0.75, 0.75, 0.75, true) end
    GameTooltip:AddLine(L.TRACKER_TIP_SHIFT, 0.75, 0.75, 0.75, true)
    GameTooltip:AddLine(L.TRACKER_TIP_RIGHT, 0.75, 0.75, 0.75, true)
    GameTooltip:Show()
end

-- Une quête (maquette « Suivi ») : à gauche, le ◆ si elle est dans ton chemin ;
-- « [14] Le titre » dans la couleur de son niveau (vert : à rendre) ; à droite,
-- sa distance ou son avancée ; dessous, ses objectifs (tous les tris)
local function QuestBlock(i)
    local b = blocks[i]
    if b then return b end
    b = CreateFrame("Button", nil, child)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    UI.RowBackground(b)
    b.stripe:Hide()
    b.mark = UI.MarkBar(b)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.07)
    -- (le ◆ : un carré d'or tourné ; la police n'a pas le signe)
    b.diamond = b:CreateTexture(nil, "ARTWORK")
    b.diamond:SetSize(6, 6)
    b.diamond:SetPoint("TOPLEFT", 4, -6)
    b.diamond:SetColorTexture(1, 0.82, 0, 1)
    if b.diamond.SetRotation then b.diamond:SetRotation(math.pi / 4) end
    b.title = UI.Text(b, "GameFontNormal")
    b.title:SetJustifyH("LEFT")
    b.title:SetWordWrap(false)
    b.title:SetPoint("TOPLEFT", MARK_W, -2)
    b.dist = UI.DimText(b, "")
    b.dist:SetJustifyH("RIGHT")
    b.dist:SetWordWrap(false)
    b.dist:SetPoint("TOPRIGHT", -2, -3)
    b.lines = {}
    b:SetScript("OnClick", function(self, button)
        local q = self.q
        if not q then return end
        -- (2.6.2 : une quête à prendre : l'itinéraire jusqu'à son donneur)
        if q.take then
            local T = ns.Travel
            if Opt().travel and T and q.take.point then
                local g = T.Copy(q.take.point)
                g.name = q.take.name or g.name
                T.Go(g)
            end
            return
        end
        if button == "RightButton" then
            Menu(self, q)
        elseif IsShiftKeyDown() then
            if QP() then QP().Link(q.id) end
        elseif Opt().travel then
            Where.Route(q.id)
        end
    end)
    b:SetScript("OnEnter", QuestTip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    blocks[i] = b
    return b
end

local function Line(b, k)
    local fs = b.lines[k]
    if fs then return fs end
    fs = UI.Text(b, "GameFontHighlightSmall")
    fs:SetJustifyH("LEFT")
    b.lines[k] = fs
    return fs
end

-- L'avancée d'une quête, à droite (tris Par zone et Tout) : « 4/30 », ou la coche
local function Progress(q)
    if q.complete then return CHECK end
    local have, need = 0, 0
    for _, o in ipairs(Log.Objectives(q.id, q.index)) do
        local h, n = tonumber(o.have), tonumber(o.need)
        if h and n then have, need = have + h, need + n end
    end
    if need > 0 then return have .. "/" .. need end
    return ""
end

-- Une quête dans son bloc ; rend sa hauteur (wrap : le titre passe à la ligne)
local function FillQuest(b, q, now, row, wrap)
    local cw = ContentWidth()
    b.q = q
    b.right = row.right
    b:SetWidth(cw)
    b.selected:SetShown(q.superTracked)
    -- (la barre d'or : la quête de l'itinéraire ; montée guidée, celle de l'étape en cours)
    b.mark:SetShown((row.current or Where.Routed(q.id)) and true or false)
    b.diamond:SetShown(row.path and true or false)
    -- (pâle : masquée, ou pas encore prise, montée guidée)
    b:SetAlpha((q.hidden and 0.5) or (q.take and 0.6) or 1)
    b.dist:SetText(row.right == "prog" and Progress(q) or DistText(q))
    local dw = math.min(110, math.max(0, math.ceil(b.dist:GetStringWidth())))
    -- (wrap : la colonne de droite, si elle a un texte, garde la largeur de la
    -- plus large distance ; le titre ne change pas de lignes en marchant ni
    -- quand un compte avance, et en combat les objets de quête restent en
    -- face de leur quête)
    if wrap and dw > 0 then dw = math.max(dw, ns.RouteHud.YardsColumn(b.dist)) end
    b.dist:SetWidth(dw + 2)
    -- (élite : le mot en rose vif, à la place de « (Élite) » en gris du jeu)
    local elite = Db.EliteTag(q.id)
    local tag = not elite and Tag(q)
    tag = elite or (tag and (UI.Hex("textDim") .. tag .. "|r"))
    if q.complete then
        b.title:SetTextColor(0.25, 1, 0.25)
    else
        b.title:SetTextColor(LevelColor(q.level))
    end
    b.title:SetWidth(cw - MARK_W - dw - (dw > 0 and 8 or 2))
    b.title:SetWordWrap(wrap)
    b.title:SetText(Prefix(q) .. (q.title or "") .. (tag and (" " .. tag) or ""))
    local h = 2 + math.max(13, b.title:GetStringHeight() or 13)
    local k = 0
    b.timer = nil
    -- (ses objectifs, dans tous les tris depuis la 2.3.3 : les choses à tuer
    -- ou à ramasser, « À rendre à… », la minuterie, le groupe)
    for _, line in ipairs(Lines(q, now, row.current)) do
        k = k + 1
        local fs = Line(b, k)
        local text, indent = line, INDENT
        if type(line) == "table" then
            text = line.text
            if line.party then indent = INDENT + 10 end
            if line.timer then b.timer = fs end
        end
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", indent, -(h + LINE_GAP))
        fs:SetWidth(cw - indent - 6)
        fs:SetText(text)
        fs:Show()
        h = h + LINE_GAP + (fs:GetStringHeight() or 12)
    end
    for j = k + 1, #b.lines do b.lines[j]:Hide() end
    h = h + 3
    b:SetHeight(h)
    return h
end

-- Une rubrique (maquette : en or, petite, « À RENDRE · 1 ») ; une zone du tri
-- Par zone se replie d'un clic. À droite, une précision (« ≈ 34 min »)
local function HeadBlock(i)
    local h = heads[i]
    if h then return h end
    h = CreateFrame("Button", nil, child)
    h:SetHeight(18)
    h.text = UI.Text(h, "GameFontNormalSmall")
    h.text:SetPoint("BOTTOMLEFT", 2, 2)
    h.text:SetJustifyH("LEFT")
    h.text:SetWordWrap(false)
    h.count = UI.DimText(h, "")
    h.count:SetPoint("BOTTOMRIGHT", -2, 2)
    h.arrow = h:CreateTexture(nil, "ARTWORK")
    h.arrow:SetSize(9, 8)
    h.arrow:SetPoint("BOTTOMRIGHT", -2, 4)
    h.arrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
    h.hl = h:CreateTexture(nil, "HIGHLIGHT")
    h.hl:SetAllPoints()
    h.hl:SetColorTexture(1, 0.82, 0, 0.07)
    h:SetScript("OnClick", function(self)
        if self.zone == nil then return end
        local folded = FoldedZones()
        folded[self.zone] = not folded[self.zone] or nil
        Dirty()
    end)
    h:SetScript("OnEnter", function(self)
        if self.zone == nil then return end
        GameTooltip:SetOwner(self, OnRight() and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
        GameTooltip:SetText(self.text:GetText() or "", 1, 0.82, 0)
        GameTooltip:AddLine(L.TRACKER_ZONE_TIP, 0.75, 0.75, 0.75, true)
        GameTooltip:Show()
    end)
    h:SetScript("OnLeave", function() GameTooltip:Hide() end)
    heads[i] = h
    return h
end

local function FillHead(h, row)
    h:SetWidth(ContentWidth())
    h.zone = row.zone
    -- (en capitales, les zones aussi, accents compris : UI.Upper, 1.13.0)
    local text = UI.Upper(row.head)
    if row.count then text = text .. ns.SEP .. row.count end
    h.text:SetText(text)
    h.count:SetText(row.side or "")
    h:EnableMouse(row.zone ~= nil)
    h.arrow:SetShown(row.zone ~= nil)
    if row.folded then h.arrow:SetTexCoord(0, 0.5625, 0, 1) else h.arrow:SetTexCoord(0, 0.5625, 1, 0) end
    local right = row.zone ~= nil and 15 or (row.side and (h.count:GetStringWidth() + 8) or 2)
    h.text:SetPoint("RIGHT", h, "RIGHT", -right, 0)
end

-- Une étape de « La suite » (maquette : son numéro en or, l'étape, à droite
-- « ~ 9 min » ou « niveau 16 ») ; ou une ligne grise (« + 1 autre, plus loin »)
-- (un composant d'une recette, mode Métiers, 2.3.3 : un clic lance le chemin
-- vers le plus proche endroit où l'avoir ; la souris dessus, l'objet du jeu)
local function StepTip(self)
    -- (une ligne d'« Avant d'entrer », le Donjon : son texte entier, quoi
    -- faire, chez qui et où ; MyMapIsRich_Dungeons/Dungeon.lua)
    if self.prep and ns.DungeonGoal then
        local what, where, click = ns.DungeonGoal.Tip(self.prep)
        GameTooltip:SetOwner(self, OnRight() and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
        GameTooltip:SetText(self.prep.show or self.prep.text or "", 1, 0.82, 0, 1, true)
        if what then GameTooltip:AddLine(what, 1, 1, 1, true) end
        if where then GameTooltip:AddLine(where, 0.75, 0.75, 0.75, true) end
        GameTooltip:AddLine(click, 0.75, 0.75, 0.75, true)
        GameTooltip:Show()
        return
    end
    -- (2.6.1 : une étape de la montée guidée : la phrase, qui et où, ses quêtes)
    if self.tip then
        GameTooltip:SetOwner(self, OnRight() and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
        GameTooltip:SetText(self.tip.label or "", 1, 0.82, 0, 1, true)
        if self.tip.where and self.tip.where ~= "" then GameTooltip:AddLine(self.tip.where, 0.75, 0.75, 0.75, true) end
        for _, id in ipairs(self.tip.quests or {}) do GameTooltip:AddLine(Db.Title(id), 1, 1, 1, true) end
        GameTooltip:Show()
        return
    end
    -- (2.3.4 : un arrêt de la tournée : ce qu'on y prend)
    if self.stop then
        GameTooltip:SetOwner(self, OnRight() and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
        GameTooltip:SetText(self.stop.where or self.text:GetText() or "", 1, 0.82, 0)
        for _, x in ipairs(self.stop.items or {}) do
            GameTooltip:AddDoubleLine(GetItemInfo(x.item) or ("#" .. x.item), "× " .. x.missing, 1, 1, 1, 1, 1, 1)
        end
        GameTooltip:AddLine(L.CRAFT_GO_TIP, 0.75, 0.75, 0.75, true)
        GameTooltip:Show()
        return
    end
    if not self.item then return end
    GameTooltip:SetOwner(self, OnRight() and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.item) else GameTooltip:SetText(self.text:GetText() or "") end
    GameTooltip:AddLine(L.CRAFT_GO_TIP, 0.75, 0.75, 0.75, true)
    GameTooltip:Show()
end

local function StepRow(i)
    local r = steps[i]
    if r then return r end
    r = CreateFrame("Button", nil, child)
    r:SetHeight(16)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    r.hl:SetColorTexture(1, 0.82, 0, 0.07)
    r:SetScript("OnClick", function(self)
        -- (le Donjon : le chemin vers cette ligne)
        if self.prep then
            if ns.DungeonGoal then ns.DungeonGoal.Go(self.prep) end
            return
        end
        if not ns.CraftGoal then return end
        if self.stop then ns.CraftGoal.GoStop(self.stop) elseif self.item then ns.CraftGoal.GoGet(self.item) end
    end)
    r:SetScript("OnEnter", StepTip)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.num = UI.Text(r, "GameFontNormalSmall")
    r.num:SetPoint("LEFT", 0, 0)
    r.num:SetWidth(MARK_W - 2)
    r.num:SetJustifyH("CENTER")
    r.text = UI.Text(r, "GameFontHighlightSmall")
    r.text:SetPoint("LEFT", MARK_W, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r.side = UI.DimText(r, "")
    r.side:SetPoint("RIGHT", -2, 0)
    steps[i] = r
    return r
end

-- (wrap : un indice du Donjon, sur plusieurs lignes ; rend alors sa hauteur.
-- grow, le texte grossi : une étape plus haute que lineH passe à la ligne,
-- et rend sa hauteur)
local function FillStep(r, row, grow, lineH)
    -- (la colonne des numéros suit la taille du texte : « 12 » y tient)
    local mark = UI.LineH(MARK_W)
    r:SetWidth(ContentWidth())
    r.num:SetWidth(mark - 2)
    r.text:ClearAllPoints()
    r.text:SetWordWrap(row.wrap and true or false)
    r.text:SetWidth(row.wrap and ContentWidth() - INDENT - 8 or 0)
    r.item = row.item
    r.stop = row.stop
    r.prep = row.prep
    r.tip = row.tip
    r:EnableMouse(row.item ~= nil or row.stop ~= nil or row.tip ~= nil or row.prep ~= nil)
    r.num:SetText((row.ok and not row.sub) and MARK_OK or row.num or "")
    if row.dim then r.num:SetTextColor(UI.RGB("textDim"))
    elseif row.numColor then r.num:SetTextColor(row.numColor[1], row.numColor[2], row.numColor[3])
    else r.num:SetTextColor(1, 0.82, 0) end
    r.text:SetText(row.text or row.note or "")
    if row.note then
        r.text:SetTextColor(UI.RGB("textDim"))
        r.text:SetPoint("LEFT", INDENT, 0)
    elseif row.sub then
        -- (un composant, sous sa recette : en retrait ; ce que tu as déjà, pâle)
        if row.ok then r.text:SetTextColor(UI.RGB("textFaint")) else r.text:SetTextColor(1, 1, 1) end
        r.text:SetPoint("LEFT", INDENT, 0)
    else
        -- (ce qui est prêt : pâle, comme la maquette)
        if row.ok then r.text:SetTextColor(UI.RGB("textFaint")) else r.text:SetTextColor(1, 1, 1) end
        r.text:SetPoint("LEFT", mark, 0)
    end
    r.side:SetText(row.right or "")
    if row.wrap then return math.ceil(r.text:GetStringHeight()) + 4 end
    if row.ok or row.good then r.side:SetTextColor(0.25, 1, 0.25) else r.side:SetTextColor(UI.RGB("textDim")) end
    local right = math.ceil(r.side:GetStringWidth()) + 8
    if grow then
        r.text:SetWordWrap(true)
        r.text:SetWidth(ContentWidth() - ((row.note or row.sub) and INDENT or mark) - right)
        local h = math.ceil(r.text:GetStringHeight()) + 4
        return h > lineH and h or nil
    end
    r.text:SetPoint("RIGHT", r, "RIGHT", -right, 0)
end

-- « La suite » de la montée guidée (maquette « Suivi », dépliée) : les étapes
-- du circuit après celle en cours, puis « Ensuite » (la zone d'après) ; rend
-- les lignes, et le nombre d'étapes qui restent après celle en cours
-- (2.6.1 : un temps du Guide, à la minute : « ~ 12 min », pas « 11 min 58 » ;
-- c'est une estimation)
local function Minutes(secs)
    secs = secs or 0
    if secs < 60 then return L.TIME_SEC:format(math.floor(secs + 0.5)) end
    if secs >= 3600 then return Duration(secs) end
    return L.TIME_MIN:format(math.floor(secs / 60 + 0.5))
end

local function NextRows()
    local G = ns.Goals
    local rows = {}
    local at, total = G.Call("Place")
    local left = (at and total) and math.max(0, total - at) or 0
    local secs = G.Call("Remaining")
    rows[1] = { head = L.TRACKER_NEXT_HEAD, side = (secs and secs > 0) and (ns.ABOUT .. Minutes(secs)) or nil }
    local cur = G.Call("Current")
    local lvl, lvlAt = G.Call("LevelAt")
    local n = 0
    for _, s in ipairs(ns.Path and ns.Path.Steps() or {}) do
        if s.source ~= "hand" and s.source ~= "travel" and not s.current and s.index then
            if n >= MAX_NEXT then break end
            n = n + 1
            local right
            if lvlAt and s.index == lvlAt then
                right = L.TRACKER_LEVEL_N:format(lvl)
            elseif cur and cur.point and s.point and cur.point.x == s.point.x and cur.point.y == s.point.y then
                right = L.TRACKER_HERE_TOO
            elseif s.secs and s.secs > 0 then
                right = "~ " .. Minutes(s.secs)
            end
            -- (la souris dessus : qui, où, et ses quêtes)
            local zone = s.point and ns.TravelPlanner and ns.TravelPlanner.ZoneName(s.point)
            local where = s.who and (zone and (s.who .. ns.SEP .. zone) or s.who) or zone
            rows[#rows + 1] = { step = true, num = tostring(s.index), text = s.label, right = right,
                tip = { label = s.label, where = where, quests = s.quests } }
        end
    end
    local zone = G.Call("NextZone")
    if zone then
        rows[#rows + 1] = { head = L.TRACKER_THEN_HEAD }
        rows[#rows + 1] = { step = true, num = ns.DOT, dim = true, text = zone }
    end
    return rows, left
end

-- (2.6.2, demandé par le joueur) La montée guidée en quêtes : celles du
-- circuit dans l'ordre du Guide (Goal.Quests, MyMapIsRich_Guide/Module.lua),
-- comme les quêtes libres (le titre à la couleur de son niveau, ses
-- objectifs, « Rendre à… ») ; la barre d'or sur celle de l'étape en cours ;
-- celles à prendre à leur place, pâles, « Prendre chez… ». Les quêtes du
-- journal que le circuit ne fait pas n'y sont pas. Puis « Ensuite ».
-- nil : l'objectif ne donne pas ses quêtes (alors les étapes, NextRows)
local function GuidedRows(list, here)
    local G = ns.Goals
    local quests = G and G.Call("Quests")
    if type(quests) ~= "table" then return nil end
    local byId = {}
    for _, q in ipairs(list) do byId[q.id] = q end
    local Pl = ns.TravelPlanner
    local rows = {}
    for _, e in ipairs(quests) do
        local q = byId[e.id]
        if e.state == "take" then
            local d = Db.Quest(e.id)
            local level = d and ((d.level or 0) > 0 and d.level or d.minLevel) or nil
            local point = e.point
            q = { id = e.id, title = Db.Title(e.id), level = level, take = {
                name = e.ref and Db.Name(e.ref) or nil, point = point,
                zone = point and Pl and Pl.ZoneName(point) or nil } }
            q.dist = TakeDist(here, point)
        end
        if q then rows[#rows + 1] = { quest = q, right = "dist", current = e.current } end
    end
    local zone = G.Call("NextZone")
    if zone then
        rows[#rows + 1] = { head = L.TRACKER_THEN_HEAD }
        rows[#rows + 1] = { step = true, num = ns.DOT, dim = true, text = zone }
    end
    return rows
end

-- Le Donjon (maquette « Suivi », mode Donjon) : « AVANT D'ENTRER », puis une
-- rubrique par zone, dans l'ordre du chemin (› l'étape en cours, puis les
-- numéros ; · ce qui n'y est pas), et celles de ton journal, cochées, repliées
-- d'abord. Un clic sur une ligne : le chemin vers elle ; sur une rubrique : la
-- replier ou la déplier. Puis, dépliée, « DEDANS » (les boss dans l'ordre du
-- jeu). Un clic sous « Passées » reprend l'étape. Rend les lignes, le nombre de boss et de
-- quêtes du donjon pour toi
local function DungeonRows(open)
    local DG = ns.DungeonGoal
    local d = DG.Chosen()
    local rows = {}
    local list = DG.Ready(d, true)
    local cur = ns.Goals.Call("Current")
    local marked = false
    local foldedZones = FoldedZones()
    for _, g in ipairs(DG.Groups(list)) do
        local zone = g.key ~= "before" and ("dungeon:" .. g.key) or nil
        local folded = zone ~= nil and foldedZones[zone] or false
        -- (celles de ton journal : repliées d'abord, un clic les montre)
        if g.taken then folded = not folded end
        rows[#rows + 1] = { head = g.title, count = zone and #g.rows or nil, zone = zone, folded = folded }
        for _, p in ipairs(g.rows) do
            local num = p.n and tostring(p.n) or ns.DOT
            -- (l'étape en cours : sa ligne, ou celle de sa chaîne)
            if not p.ok and not marked and cur and p.step == cur then
                num, marked = "›", true
            end
            if not folded then
                rows[#rows + 1] = { step = true, ok = p.ok, num = num, text = p.show, right = p.state,
                    prep = DG.CanGo(p) and p or nil }
                -- (3.5.0 : ses indices dessous : quoi faire, sur qui, à qui la rendre)
                for _, text in ipairs(DG.Hints(p)) do rows[#rows + 1] = { step = true, note = text, wrap = true, prep = p } end
            end
        end
    end
    local DN = ns.Dungeons
    local bosses = DN and DN.Places and d.inst and ((DN.Places().bosses or {})[d.inst[1]]) or {}
    if open and #bosses > 0 then
        rows[#rows + 1] = { head = L.DG_INSIDE_N:format(#bosses) }
        for i, name in ipairs(bosses) do
            if i > MAX_BOSSES then break end
            rows[#rows + 1] = { step = true, num = tostring(i), text = name }
        end
    end
    return rows, #bosses, ns.DungeonPlan.Counts(d).mine
end

-- L'Équipement : « TA LISTE » (les objets d'après celui en cours, leur gain,
-- dessous où les avoir), puis, dépliée, « AUSSI POUR TOI » (les meilleures
-- améliorations hors de ta liste). Rend les lignes et le nombre d'« aussi »
local function GearRows(open)
    local GG = ns.GearGoal
    local rows = {}
    local steps = GG.Steps()
    if #GG.Wish() == 0 then
        rows[1] = { note = L.GEAR_TRACKER_EMPTY }
    elseif #steps == 0 then
        -- (une liste vide dit pourquoi : la phrase du panneau de la carte)
        rows[1] = { note = L.GEAR_PANEL_ALL_OWNED }
    elseif #steps > 1 then
        rows[1] = { head = L.GEAR_LIST_HEAD }
        for i = 2, #steps do
            local st = steps[i]
            local slot = GG.SlotOf(st.item)
            local gain = slot and GG.Gain(st.item, slot)
            rows[#rows + 1] = { step = true, num = tostring(st.index or i), text = GG.Info(st.item) or "…",
                right = gain and GG.Pct(gain) or "", good = gain ~= nil and gain > GG.SMALL }
            rows[#rows + 1] = { note = st.where or "" }
        end
    end
    local also, nAlso = GG.Upgrades(3)
    if open and #also > 0 then
        rows[#rows + 1] = { head = L.GEAR_ALSO }
        for _, u in ipairs(also) do
            rows[#rows + 1] = { step = true, num = "+", text = GG.Info(u.id) or "…", right = GG.Pct(u.gain), good = true }
            rows[#rows + 1] = { note = u.source and u.source.where or "" }
        end
    end
    return rows, nAlso
end

-- Les Métiers : « LE PLAN », toutes les recettes qui te font monter jusqu'à
-- ton but (2.3.3, demandé par le joueur), chacune avec ses composants dessous
-- (ce que tu as / ce qu'il faut ; tes sacs servent d'abord aux premières
-- recettes) ; un clic sur un composant lance le chemin vers le plus proche
-- endroit où le ramasser (MyMapIsRich_Crafts/Crafts.lua, CG.GoGet). En récolte, « AUTOUR DE
-- TOI ». Rend les lignes et le nombre de recettes du plan.
-- 2.3.4 (le joueur : « une véritable aide ») : d'abord « Ensuite : … » (la
-- Boussole dit quoi faire maintenant), puis TA TOURNÉE jusqu'au prochain maître,
-- un arrêt par ligne (un clic : le chemin vers lui), puis le plan, chaque
-- tranche avec sa plage « 245 › 260 » et sa couleur
local DIFF_COLORS = { [0] = { 1, 0.5, 0.25 }, [1] = { 1, 1, 0 }, [2] = { 0.25, 0.75, 0.25 } }
local STOP_SIGN = { vendor = "$", ah = "$", object = "◆", skin = "◆", drop = "×", none = "?" }
local function CraftRows()
    local CG = ns.CraftGoal
    local rows = {}
    local id, p = CG.Chosen()
    if not p then
        rows[1] = { note = L.CRAFT_EMPTY_PROFS }
        return rows, 0
    end
    local _, _, after = CG.NowText()
    if after then rows[#rows + 1] = { note = after } end
    if CG.Gathering(id) then
        local mine = ns.Gathering and ns.Gathering.Nearby(6, id) or {}
        if #mine > 0 then
            rows[#rows + 1] = { head = L.CRAFT_AROUND:format(#mine) }
            for i, x in ipairs(mine) do
                rows[#rows + 1] = { step = true, num = tostring(i), text = x.name or "?",
                    stop = x.point and { point = x.point, where = x.name, items = {} } or nil }
            end
        end
        return rows, 0
    end
    local plan = CG.Plan()
    if #plan == 0 then
        -- (une liste vide dit pourquoi : la phrase du panneau de la carte)
        if #rows == 0 then rows[1] = { note = L.CRAFT_NO_RECIPE } end
        return rows, 0
    end
    -- (la tournée : un arrêt par ligne, ses composants dessous)
    local stops = CG.Courses().stops
    if #stops > 0 then
        rows[#rows + 1] = { head = L.CRAFT_COURSES }
        for _, s in ipairs(stops) do
            local right = ""
            if s.cost > 0 then right = UI.Coins(s.cost) end
            local where = s.kind == "ah" and L.GEAR_KIND_AH or s.kind == "none" and L.CRAFT_STOP_UNKNOWN or s.where or "?"
            rows[#rows + 1] = { step = true, num = STOP_SIGN[s.kind] or ns.DOT, text = where, right = right,
                stop = s.point and s or nil, dim = s.kind == "none" }
            for _, x in ipairs(s.items) do
                rows[#rows + 1] = { step = true, sub = true, item = x.item, text = GetItemInfo(x.item) or "…",
                    right = "× " .. x.missing }
            end
        end
    end
    local head = { head = L.CRAFT_PLAN }
    rows[#rows + 1] = head
    local left = {}          -- (ce qui reste dans tes sacs, de recette en recette)
    local nRec = 0
    for i, x in ipairs(plan) do
        local text, right = CG.RowText(x)
        if x.rec and x.from and x.to then right = ("%d › %d" .. ns.SEP .. "%s"):format(x.from, x.to, right) end
        rows[#rows + 1] = { step = true, num = tostring(i), text = text, right = right, dim = x.rec == nil,
            numColor = x.rec and DIFF_COLORS[x.color] or nil }
        if x.rec then
            nRec = nRec + 1
            for _, r in ipairs(x.rec.r or {}) do
                local item = r[1]
                if left[item] == nil then left[item] = CG.Have(item) end
                local need = r[2] * (x.crafts or 1)
                local have = math.min(left[item], need)
                left[item] = left[item] - have
                rows[#rows + 1] = { step = true, sub = true, item = item, text = GetItemInfo(item) or "…",
                    right = ("%d / %d"):format(have, need), ok = have >= need }
            end
        end
    end
    head.count = nRec
    return rows, nRec
end

-- Le Raid : « IL TE MANQUE » (ce que tu as / ce qu'il faut) ; dépliée, « C'EST
-- PRÊT ». Rend les lignes et le nombre d'objets prêts
local function RaidRows(open)
    local RG = ns.RaidGoal
    local rows, ready = {}, {}
    for _, n in ipairs(RG.Needs()) do
        if n.have >= n.need then
            ready[#ready + 1] = n
        else
            if #rows == 0 then rows[1] = { head = L.CRAFT_MISSING } end
            rows[#rows + 1] = { step = true, num = ns.DOT, text = GetItemInfo(n.item) or "…", right = ("%d / %d"):format(n.have, n.need) }
        end
    end
    if #rows == 0 and #ready == 0 then rows[1] = { note = L.RAID_EMPTY_ELSEWHERE } end
    if open and #ready > 0 then
        rows[#rows + 1] = { head = L.RAID_READY_HEAD }
        for _, n in ipairs(ready) do
            rows[#rows + 1] = { step = true, ok = true, text = GetItemInfo(n.item) or "…", right = ("%d / %d"):format(n.have, n.need) }
        end
    end
    return rows, #ready
end

-- (les modes Équipement, Métiers et Raid d'un seul tenant : la fonction qui
-- dessine le suivi touche déjà près de 60 valeurs du dehors, la limite de Lua 5.1)
-- (guided : la montée guidée montre ses quêtes, GuidedRows ; Draw le pose, Tick et le pied le lisent)
local Modes = { Gear = GearMode, Craft = CraftMode, Raid = RaidMode, GearRows = GearRows, CraftRows = CraftRows,
    RaidRows = RaidRows, Minutes = Minutes, GuidedRows = GuidedRows, guided = false }   -- (et Detail, plus bas)

-- (2.7.2 : le chemin de l'objectif vidé, Path/Path.lua ; le suivi le dit, et
-- son pied « Reprendre le chemin » remet ses étapes)
function Modes.Emptied()
    return ns.Path ~= nil and ns.Path.Emptied ~= nil and ns.Path.Emptied()
end

-- Les tris (maquette : quatre boutons de 20 px sur toute la largeur ; le choisi
-- en or, les autres sombres au texte d'or ; Donjon s'ajoute dans un donjon)
local function LayoutTris(y, alpha)
    local list = {}
    for _, key in ipairs(FILTERS) do list[#list + 1] = key end
    if instance then list[#list + 1] = "dungeon" end
    local n = #list
    local inner = BoxWidth()
    local w = math.floor((inner - (n - 1) * 3) / n)
    local current = Filter()
    for i, key in ipairs(list) do
        local b = filterButtons[key]
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDE + (i - 1) * (w + 3), -y)
        b:SetWidth(i == n and (inner - (n - 1) * (w + 3)) or w)
        b:SetSelected(key == current)
        b:SetAlpha(alpha)
        b:EnableMouse(alpha > 0)
        b:Show()
    end
    if not instance then filterButtons.dungeon:Hide() end
end

local function ChooseFilter(key)
    if key == "dungeon" then
        dungeonPick = true
    else
        dungeonPick = false
        Opt().trackerFilter = key
    end
    if scroll then scroll:ToTop() end
    Dirty()
end

local function FilterTip(self)
    local key = self.key
    GameTooltip:SetOwner(self, OnRight() and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    GameTooltip:SetText(L[FILTER_KEYS[key]], 1, 0.82, 0)
    GameTooltip:AddLine(L[FILTER_KEYS[key] .. "_TIP"], 1, 1, 1, true)
    GameTooltip:Show()
end

local function TriButton(key)
    local b = CreateFrame("Button", nil, frame)
    b:SetHeight(TRI_H)
    b.key = key
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.edge = UI.Border(b, 1, 1, 1, 0.18)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.1)
    b.text = UI.Text(b, "GameFontNormalSmall", L[FILTER_KEYS[key]])
    b.text:SetPoint("LEFT", 2, 0)
    b.text:SetPoint("RIGHT", -2, 0)
    b.text:SetJustifyH("CENTER")
    b.text:SetWordWrap(false)
    function b:SetSelected(on)
        if on then
            self.bg:SetColorTexture(1, 0.82, 0, 0.18)
            self.edge:SetColor(1, 0.82, 0, 0.9)
            self.text:SetTextColor(1, 1, 1)
        else
            self.bg:SetColorTexture(0, 0, 0, 0.55)
            self.edge:SetColor(1, 1, 1, 0.18)
            self.text:SetTextColor(1, 0.82, 0)
        end
    end
    b:SetScript("OnClick", function() ChooseFilter(key) end)
    b:SetScript("OnEnter", FilterTip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

-- Le pied (maquette : 24 px, liseré d'or pâle) : en montée guidée, « La suite :
-- 4 étapes » qui déplie la liste (« Replier ») ; en quêtes libres, « Toutes tes
-- quêtes, sur la carte », qui ouvre la carte (sa liste des quêtes)
-- (2.6.2 : la montée guidée en quêtes n'a plus rien à déplier : la carte s'ouvre)
local function FootFolds()
    return (Circuit() and not Modes.guided) or GearMode() or RaidMode()
end

-- Le clic du pied ouvre-t-il la carte ? (son voile, UI/MapOpener.lua : c'est
-- le jeu qui l'ouvre, jamais l'addon ; en Métiers, à la manette seulement,
-- Goals.OpenSettings)
local function FootOpensMap()
    if Modes.Emptied() then return false end
    if CraftMode() then return ns.PadUI and ns.PadUI() or false end
    return not FootFolds()
end

local function FootClick()
    if Modes.Emptied() then
        ns.Path.Resume()
        return
    end
    if CraftMode() then
        if ns.Goals then ns.Goals.OpenSettings("craft") end
        return
    end
    if FootFolds() then
        Opt().trackerNextOpen = not Opt().trackerNextOpen
        Dirty()
        return
    end
    -- (la carte ouverte par le clic, ou attendue ; Donjon sans donjon choisi :
    -- la carte montre tes quêtes, pas le panneau vide)
    local QP = ns.QuestPanel
    if QP and QP.WantList and ns.MapOpener then ns.MapOpener.After(QP.WantList) end
end

---------------------------------------------------------------------------
-- Le bouton « Objectif » (2.7.0) : la fenêtre de l'addon sur Tes objectifs
-- (UI/GoalsHome.lua), ou refermée si elle y est déjà ; plus de menu dans le
-- suivi. La touche MYMAPISRICH_GOAL fait de même, et depuis la 2.8.0 aussi
-- carte ouverte (UI/GoalPicker.lua).
---------------------------------------------------------------------------
local function OpenGoals()
    if ns.GoalsHome and ns.GoalsHome.Toggle then ns.GoalsHome.Toggle() end
end

local function Build()
    if frame then return end
    local f = CreateFrame("Frame", "MyMapIsRichPlusTracker", UIParent)
    frame = f
    -- (à l'échelle de la fenêtre /mmir à 100 % ; sans mmirZoom : ses textes
    -- prennent la taille réglée, Scale)
    f:SetScale(Scale())
    f:SetWidth(TrackW())
    f:SetHeight(HEAD_H)
    f:SetFrameStrata("MEDIUM")
    f:SetFrameLevel(20)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(false)

    -- (l'en-tête : l'étiquette de l'objectif à gauche, « ⇄ Objectif » à
    -- droite ; on le glisse par là, sauf « Verrouiller »)
    local head = CreateFrame("Button", nil, f)
    head:SetPoint("TOPLEFT", SIDE, 0)
    head:SetPoint("TOPRIGHT", -SIDE, 0)
    head:SetHeight(HEAD_H)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function()
        f:StartMoving()
    end)
    head:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        SavePos()
    end)
    UI.Tip(head, L.TRACKER_TITLE, L.TRACKER_TIP_DRAG)
    f.head = head
    local chip = CreateFrame("Frame", nil, head)
    chip:SetHeight(16)
    chip:SetPoint("LEFT", 0, 0)
    chip.bg = chip:CreateTexture(nil, "BACKGROUND")
    chip.bg:SetAllPoints()
    chip.bg:SetColorTexture(0, 0, 0, 0.45)
    chip.edge = UI.Border(chip, 1, 0.82, 0, 1)
    chip.text = UI.Text(chip, "GameFontNormalSmall")
    chip.text:SetPoint("CENTER", 0, 0)
    chip.text:SetWordWrap(false)
    f.chip = chip
    -- (le bouton rouge : la fenêtre de l'addon sur Tes objectifs, 2.7.0 ; la
    -- police n'a pas « ⇄ » : une icône à sa place)
    local goal = UI.Button(head, L.TRACKER_GOAL_BUTTON, 90, HEAD_H, "red")
    goal:SetPoint("RIGHT", 0, 0)
    goal.icon = goal:CreateTexture(nil, "ARTWORK")
    goal.icon:SetSize(12, 12)
    goal.icon:SetPoint("LEFT", 6, 0)
    goal.icon:SetTexture("Interface\\Buttons\\UI-RefreshButton")
    goal:GetFontString():ClearAllPoints()
    goal:GetFontString():SetPoint("LEFT", 21, 0)
    goal:SetWidth(21 + math.ceil(goal:GetFontString():GetStringWidth()) + 8)
    goal:SetScript("OnClick", OpenGoals)
    UI.Tip(goal, L.GOAL_CHANGE, L.GOAL_CHANGE_TIP)
    f.goal = goal
    -- (dessous, à droite, en gris : « étape 3 / 7 », « 8 au journal · 4 suivies » ;
    -- puis le titre, à la couleur de l'objectif)
    -- (2.6.0 : le bandeau « Ton chemin a été vidé · Annuler », 10 s ; DrawUndo)
    local undo = CreateFrame("Frame", nil, f)
    undo.bg = undo:CreateTexture(nil, "BACKGROUND")
    undo.bg:SetAllPoints()
    undo.bg:SetColorTexture(0, 0, 0, 0.6)
    UI.Border(undo, 1, 0.82, 0, 0.45)
    undo.button = UI.Button(undo, L.PATH_UNDO, 70, 20, "grey")
    undo.button:SetPoint("TOPRIGHT", -6, -6)
    undo.button:SetWidth(math.max(64, math.ceil(undo.button:GetFontString():GetStringWidth()) + 16))
    undo.button:SetScript("OnClick", function() if ns.Path then ns.Path.Undo() end end)
    undo.text = UI.Text(undo, "GameFontHighlightSmall")
    undo.text:SetPoint("TOPLEFT", 8, -7)
    undo.text:SetPoint("RIGHT", undo.button, "LEFT", -6, 0)
    undo.text:SetJustifyH("LEFT")
    undo.drain = undo:CreateTexture(nil, "ARTWORK")
    undo.drain:SetHeight(2)
    undo.drain:SetPoint("BOTTOMLEFT", 1, 1)
    undo.drain:SetColorTexture(1, 0.82, 0, 1)
    undo:SetScript("OnUpdate", function(self)
        local c = ns.Path and ns.Path.Cleared()
        if not c then return end
        self.drain:SetWidth(math.max(1, ((self:GetWidth() or 100) - 2) * c.left / c.secs))
    end)
    undo:Hide()
    f.undo = undo
    f.side = UI.DimText(f, "")
    f.side:SetPoint("TOPRIGHT", f, "TOPRIGHT", -SIDE - 2, -(HEAD_H + 2))
    f.side:SetJustifyH("RIGHT")
    f.title = UI.Text(f, "GameFontNormal")
    f.title:SetJustifyH("LEFT")
    f.title:SetWordWrap(false)

    -- (les tris des quêtes libres)
    for _, key in ipairs({ "near", "watched", "zone", "all", "dungeon" }) do
        filterButtons[key] = TriButton(key)
        filterButtons[key]:Hide()
    end

    -- (la barre d'XP de la montée guidée : 4 px, liseré clair, à la couleur de
    -- l'objectif ; dessous, « Niveau 15 · 62 % · niveau 16 à l'étape 5 »)
    local bar = CreateFrame("Frame", nil, f)
    bar:SetHeight(6)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    bar.bg:SetColorTexture(0, 0, 0, 0.6)
    UI.Border(bar, 1, 1, 1, 0.12)
    bar.fill = bar:CreateTexture(nil, "ARTWORK")
    bar.fill:SetPoint("TOPLEFT", 1, -1)
    bar.fill:SetPoint("BOTTOMLEFT", 1, 1)
    bar.text = UI.DimText(f, "")
    bar.text:SetJustifyH("LEFT")
    bar.text:SetWordWrap(false)
    bar:Hide()
    bar.text:Hide()
    f.bar = bar

    -- (sans la Boussole, en montée guidée : la carte « où aller » de la 1.11.1)
    local card = CreateFrame("Frame", nil, f)
    card:SetHeight(10)
    card.bg = card:CreateTexture(nil, "BACKGROUND")
    card.bg:SetPoint("TOPLEFT", -6, 6)
    card.bg:SetPoint("BOTTOMRIGHT", 6, -6)
    card.bg:SetColorTexture(0, 0, 0, 0.72)
    card.label = UI.Label(card, L.TRACKER_NEXT_STEP)
    card.label:SetPoint("TOPLEFT", 0, 0)
    card.title = UI.Text(card, "GameFontNormal")
    card.title:SetPoint("TOPLEFT", card.label, "BOTTOMLEFT", 0, -4)
    card.title:SetPoint("RIGHT", card, "RIGHT", 0, 0)
    card.title:SetJustifyH("LEFT")
    card.where = UI.DimText(card, nil, "GameFontHighlightSmall")
    card.where:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -3)
    card.where:SetPoint("RIGHT", card, "RIGHT", 0, 0)
    card.where:SetJustifyH("LEFT")
    card.lines = {}
    card:Hide()
    f.card = card

    -- (2.6.1, montée guidée, sous la Boussole : pourquoi cette étape, et ce
    -- qu'il y a à y faire, coché à mesure : la maquette « Suivi », sa ligne
    -- « pourquoi » ; sans elle, on ne savait pas quelles quêtes prendre)
    local detail = CreateFrame("Frame", nil, f)
    detail:SetHeight(10)
    detail.why = UI.DimText(detail, "")
    detail.why:SetPoint("TOPLEFT", 0, 0)
    detail.why:SetJustifyH("LEFT")
    detail.lines = {}
    detail:Hide()
    f.detail = detail

    -- (la liste : un dégradé sombre ; le Guide s'y loge aussi, sans circuit)
    local box = CreateFrame("Frame", nil, f)
    box.bg = box:CreateTexture(nil, "BACKGROUND")
    box.bg:SetAllPoints()
    f.box = box
    f.guideHost = CreateFrame("Frame", nil, box)
    f.guideHost:SetPoint("TOPLEFT", box, "TOPLEFT", LIST_PAD, -6)
    f.guideHost:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -LIST_PAD, 6)
    scroll = UI.Scroll(box, nil, 36)
    scroll:SetPoint("TOPLEFT", box, "TOPLEFT", LIST_PAD, -6)
    scroll:SetWidth(ContentWidth())
    scroll:SetHeight(40)
    child = scroll.child
    child:SetWidth(ContentWidth())
    emptyText = UI.Text(child, "GameFontDisableSmall")
    emptyText:SetPoint("TOPLEFT", 2, -4)
    emptyText:SetWidth(ContentWidth() - 4)
    emptyText:SetJustifyH("LEFT")
    f.more = CreateFrame("Button", nil, child)
    f.more:SetHeight(18)
    f.more.text = UI.Text(f.more, "GameFontDisableSmall")
    f.more.text:SetPoint("LEFT", INDENT, 0)
    f.more.text:SetPoint("RIGHT", -6, 0)
    f.more.text:SetJustifyH("LEFT")
    local hl = f.more:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.07)
    f.more:SetScript("OnClick", function()
        showHidden = not showHidden
        Dirty()
    end)

    -- (le pied)
    local foot = CreateFrame("Button", nil, f)
    foot:SetHeight(FOOT_H)
    foot.bg = foot:CreateTexture(nil, "BACKGROUND")
    foot.bg:SetAllPoints()
    foot.bg:SetColorTexture(0, 0, 0, 0.6)
    UI.Border(foot, 1, 0.82, 0, 0.35)
    local fhl = foot:CreateTexture(nil, "HIGHLIGHT")
    fhl:SetAllPoints()
    fhl:SetColorTexture(1, 0.82, 0, 0.08)
    foot.arrow = foot:CreateTexture(nil, "ARTWORK")
    foot.arrow:SetSize(9, 8)
    foot.arrow:SetPoint("LEFT", 8, 0)
    foot.arrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
    foot.side = UI.DimText(foot, "")
    foot.side:SetPoint("RIGHT", -8, 0)
    foot.text = UI.Text(foot, "GameFontNormalSmall")
    foot.text:SetPoint("LEFT", 22, 0)
    foot.text:SetPoint("RIGHT", foot.side, "LEFT", -6, 0)
    foot.text:SetJustifyH("LEFT")
    foot.text:SetWordWrap(false)
    foot:SetScript("OnClick", FootClick)
    if ns.MapOpener then ns.MapOpener.Attach(foot, FootOpensMap) end
    foot:Hide()
    f.foot = foot

    -- (2.7.1 : la poignée du bord gauche, à la souris : on la tire, le suivi
    -- s'élargit vers la gauche, collé par son coin haut-droit ; à la manette,
    -- Réglages › Suivi des quêtes. Hors combat)
    local grip = CreateFrame("Button", nil, f)
    grip:SetWidth(6)
    grip:SetPoint("TOPLEFT", f, "TOPLEFT", -2, -HEAD_H)
    grip:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", -2, 0)
    grip:SetFrameLevel(f:GetFrameLevel() + 30)
    grip:EnableMouse(true)
    grip.line = grip:CreateTexture(nil, "OVERLAY")
    grip.line:SetWidth(1)
    grip.line:SetPoint("TOP", 0, 0)
    grip.line:SetPoint("BOTTOM", 0, 0)
    grip.line:SetColorTexture(1, 0.82, 0, 0.8)
    grip.line:Hide()
    local function GripTick(self)
        local x = GetCursorPosition() / f:GetEffectiveScale()
        local w = math.floor(math.max(WIDTH_MIN, math.min(WIDTH_MAX, self.w0 + (self.x0 - x))) + 0.5)
        if w ~= TrackW() then
            Opt().trackerWidth = w
            f:SetWidth(w)
            Dirty()
        end
    end
    local function GripStop(self)
        if not self.x0 then return end
        self.x0 = nil
        self:SetScript("OnUpdate", nil)
        self.line:SetShown(self:IsMouseOver())
        Dirty()
    end
    grip:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" or InCombatLockdown() then return end
        self.x0 = GetCursorPosition() / f:GetEffectiveScale()
        self.w0 = f:GetWidth() or TrackW()
        self.line:Show()
        self:SetScript("OnUpdate", GripTick)
    end)
    grip:SetScript("OnMouseUp", GripStop)
    grip:SetScript("OnHide", GripStop)
    UI.Tip(grip, L.TRACKER_TITLE, L.TRACKER_TIP_RESIZE)
    grip:HookScript("OnEnter", function(self) self.line:Show() end)
    grip:HookScript("OnLeave", function(self) if not self.x0 then self.line:Hide() end end)
    f.grip = grip

    -- (3.3.4 : la poignée du bord bas et celle du coin bas-gauche : le bas du suivi
    -- suit la souris, c'est la hauteur au plus de la liste, qui défile au-delà ;
    -- le coin tire aussi la largeur. Hors combat)
    local function HeightFromCursor()
        local _, cy = GetCursorPosition()
        local ftop = f:GetTop()
        if not ftop then return end
        local h = ftop * f:GetScale() - cy / UIParent:GetEffectiveScale()
        h = math.floor(math.max(HEIGHT_MIN, math.min(ScreenH(), h)) + 0.5)
        if h ~= TrackH() then
            Opt().trackerHeight = h
            return true
        end
    end
    local function EdgeStop(self)
        if not self.drag then return end
        self.drag = nil
        self:SetScript("OnUpdate", nil)
        self.line:SetShown(self:IsMouseOver())
        Dirty()
    end
    local function MakeEdge(corner)
        local g = CreateFrame("Button", nil, f)
        g:SetFrameLevel(f:GetFrameLevel() + 30)
        g:EnableMouse(true)
        if corner then
            g:SetSize(10, 10)
            g:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", -2, -2)
        else
            g:SetHeight(6)
            g:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 8, -2)
            g:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, -2)
        end
        g.line = g:CreateTexture(nil, "OVERLAY")
        g.line:SetColorTexture(1, 0.82, 0, 0.8)
        if corner then
            g.line:SetAllPoints()
        else
            g.line:SetHeight(1)
            g.line:SetPoint("LEFT", 0, 0)
            g.line:SetPoint("RIGHT", 0, 0)
        end
        g.line:Hide()
        local function Tick(self)
            local changed = HeightFromCursor()
            if corner then
                local x = GetCursorPosition() / f:GetEffectiveScale()
                local w = math.floor(math.max(WIDTH_MIN, math.min(WIDTH_MAX, self.w0 + (self.x0 - x))) + 0.5)
                if w ~= TrackW() then
                    Opt().trackerWidth = w
                    f:SetWidth(w)
                    changed = true
                end
            end
            if changed then Dirty() end
        end
        g:SetScript("OnMouseDown", function(self, button)
            if button ~= "LeftButton" or InCombatLockdown() then return end
            self.drag = true
            self.x0 = GetCursorPosition() / f:GetEffectiveScale()
            self.w0 = f:GetWidth() or TrackW()
            self.line:Show()
            self:SetScript("OnUpdate", Tick)
        end)
        g:SetScript("OnMouseUp", EdgeStop)
        g:SetScript("OnHide", EdgeStop)
        UI.Tip(g, L.TRACKER_TITLE, L.TRACKER_TIP_RESIZE)
        g:HookScript("OnEnter", function(self) self.line:Show() end)
        g:HookScript("OnLeave", function(self) if not self.drag then self.line:Hide() end end)
        return g
    end
    f.gripBottom = MakeEdge(false)
    f.gripCorner = MakeEdge(true)

    PaintBackground()
    f:Hide()
    Place()
end

---------------------------------------------------------------------------
-- Ce qu'il montre
---------------------------------------------------------------------------
local function Wanted()
    if not Active() then return false end
    if MapCovers() then return false end
    if Opt().trackerCombat and InCombatLockdown() then return false end
    -- (le Guide et le circuit se montrent aussi sans quête dans le journal ; 2.3.4 :
    -- Métiers, Équipement et Raid aussi, ils ne parlent pas de quêtes)
    return next(Log.Quests()) ~= nil or GuideHere() or Circuit() or CraftMode() or GearMode() or RaidMode()
        or Modes.Emptied()
end

local EMPTY = {
    all = "TRACKER_EMPTY_HIDDEN", watched = "TRACKER_EMPTY_WATCHED", zone = "TRACKER_EMPTY_HIDDEN",
    near = "TRACKER_EMPTY_NEAR", dungeon = "TRACKER_EMPTY_DUNGEON",
}

-- (l'ordre gardé : la souris sur le panneau ; en combat, tant que des objets
-- de quête sont en face de leurs quêtes, UI/TrackerItems.lua)
local function Held()
    if frame:IsMouseOver() then return true end
    return InCombatLockdown() and ns.TrackerItems ~= nil and ns.TrackerItems.Any()
end

-- Ce que montre le suivi, pour les objets de quête (UI/TrackerItems.lua) : le
-- cadre (s'il est là), sa liste, et les quêtes montrées { q, block }
function TR.Shown()
    return frame and frame:IsShown() and frame or nil, scroll, shownQuests
end

local Draw                   -- (juste dessous)

local MAX_LINES = 5

-- La carte « où aller » (montée guidée, la Boussole coupée) : rend sa hauteur,
-- ou nil s'il n'y a pas d'étape
local function DrawCard(here)
    local G = ns.Goals
    local step = G and G.Active() ~= "free" and G.Active() ~= "none" and G.Call("Current")
    local card = frame.card
    -- (2.3.4 : ce qui se fait sur place, comme la Boussole : « Fais 13 × … »)
    local hereNow = G and G.Active() ~= "free" and G.Active() ~= "none" and G.Call("Here")
    if type(hereNow) == "table" then
        card.title:SetText(hereNow.line or "")
        card.where:SetText(hereNow.sub or "")
        for i = 1, #card.lines do card.lines[i]:Hide() end
        local h = card.label:GetStringHeight() + 4 + card.title:GetStringHeight() + 3 + card.where:GetStringHeight()
        card:SetHeight(h)
        card:Show()
        return h
    end
    if not (type(step) == "table" and step.point) then
        card:Hide()
        return nil
    end
    card.title:SetText(step.label or "")
    local parts = {}
    if here and step.point.cont == here.cont and ns.RouteHud then
        local d = math.sqrt((here.x - step.point.x) ^ 2 + (here.y - step.point.y) ^ 2)
        parts[#parts + 1] = ns.RouteHud.Yards(d)
    end
    -- (2.6.1 : qui l'on va voir, et pourquoi, dessous)
    if step.who then parts[#parts + 1] = step.who end
    local zone = ns.TravelPlanner and ns.TravelPlanner.ZoneName(step.point)
    if zone then parts[#parts + 1] = zone end
    local why = G.Call("Why")
    card.where:SetText(table.concat(parts, ns.SEP) .. ((type(why) == "string" and why ~= "") and ("\n" .. why) or ""))
    local h = card.label:GetStringHeight() + 4 + card.title:GetStringHeight() + 3 + card.where:GetStringHeight()
    local progress = G.Call("Progress")
    local n = 0
    if type(progress) == "table" then
        for _, line in ipairs(progress) do
            if n >= MAX_LINES then break end
            n = n + 1
            local fs = card.lines[n]
            if not fs then
                fs = UI.Text(card, "GameFontHighlightSmall")
                fs:SetJustifyH("LEFT")
                card.lines[n] = fs
            end
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -(h + 4))
            fs:SetPoint("RIGHT", card, "RIGHT", 0, 0)
            if line.done or line.ready then
                fs:SetText(CHECK .. (line.text or ""))
                fs:SetTextColor(0.25, 1, 0.25)
            else
                fs:SetText(line.text or "")
                fs:SetTextColor(0.78, 0.75, 0.69)
            end
            fs:Show()
            h = h + 4 + fs:GetStringHeight()
        end
    end
    for i = n + 1, #card.lines do card.lines[i]:Hide() end
    card:SetHeight(h)
    card:Show()
    return h
end

-- (2.6.1) Sous la Boussole, en montée guidée : pourquoi l'étape (« Pour
-- Maraudon : à prendre avant d'entrer. »), puis ce qu'il y a à y faire, coché
-- à mesure (les quêtes à prendre ou à rendre chez ce PNJ, les objectifs du
-- jeu). Une seule quête à prendre ou à rendre : la phrase de l'étape la dit
-- déjà. En combat, sa place reste, vide (rien ne bouge dessous). Rend sa hauteur
local function DrawDetail(y, alpha)
    local d = frame.detail
    local G = ns.Goals
    local w = BoxWidth() - 12
    local why = G and G.Call("Why")
    local step = G and G.Call("Current")
    local progress = G and G.Call("Progress")
    d:ClearAllPoints()
    d:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDE + 6, -y)
    d:SetWidth(w)
    local h = 0
    if type(why) == "string" and why ~= "" then
        d.why:SetWidth(w)
        d.why:SetText(why)
        d.why:Show()
        h = math.ceil(d.why:GetStringHeight())
    else
        d.why:SetText("")
        d.why:Hide()
    end
    local n = 0
    local single = type(step) == "table" and (step.kind == "take" or step.kind == "turnin") and #(step.quests or {}) <= 1
    -- (2.6.2 : la liste des quêtes dit déjà leurs objectifs ; ici, le pourquoi seul)
    if type(progress) == "table" and not single and not Modes.guided then
        for _, line in ipairs(progress) do
            if n >= MAX_LINES then break end
            n = n + 1
            local fs = d.lines[n]
            if not fs then
                fs = UI.Text(d, "GameFontHighlightSmall")
                fs:SetJustifyH("LEFT")
                d.lines[n] = fs
            end
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", d, "TOPLEFT", 0, -(h + (h > 0 and 3 or 0)))
            fs:SetWidth(w)
            if line.done or line.ready then
                fs:SetText(CHECK .. (line.text or ""))
                fs:SetTextColor(0.25, 1, 0.25)
            else
                fs:SetText(ns.DOT .. " " .. (line.text or ""))
                fs:SetTextColor(1, 1, 1)
            end
            fs:Show()
            h = h + (h > 0 and 3 or 0) + math.ceil(fs:GetStringHeight())
        end
    end
    for i = n + 1, #d.lines do d.lines[i]:Hide() end
    if h == 0 then
        d:Hide()
        return 0
    end
    d:SetHeight(h)
    d:SetAlpha(alpha)
    d:Show()
    return h
end
Modes.Detail = DrawDetail

function TR.Refresh()
    Draw()
    ns.Fire("TRACKER_LAYOUT")
end

-- (la place de la liste jusqu'au bas de l'écran, et la part de l'écran permise)
local function Room(top, below)
    local f = frame
    local k = f:GetScale()
    local ftop = f:GetTop() or UIParent:GetTop() / k
    return math.min((TrackH() or UIParent:GetHeight() * MAX_SHARE) / k, ftop - (UIParent:GetBottom() or 0) / k - 20) - top - below
end

-- Les hauteurs de l'en-tête, des tris, du pied et des lignes (2.3.6, à la
-- taille du texte : UI.LineH) ; aucun de ces cadres n'est protégé : aussi en
-- combat
local function SizeChrome(headH, triH, footH, lineH)
    local f = frame
    f.head:SetHeight(headH)
    f.chip:SetHeight(UI.LineH(16, f))
    f.goal:SetHeight(headH)
    f.goal:SetWidth(21 + math.ceil(f.goal:GetFontString():GetStringWidth()) + 8)
    f.side:SetPoint("TOPRIGHT", f, "TOPRIGHT", -SIDE - 2, -(headH + 2))
    for _, btn in pairs(filterButtons) do btn:SetHeight(triH) end
    f.foot:SetHeight(footH)
    f.more:SetHeight(lineH)
end

Draw = function()
    Mute()
    local G = Guide()
    local CO = ns.Compass
    if not Wanted() then
        if frame then
            if G then G.Body.Detach(frame.guideHost) end
            frame:Hide()
        end
        if CO then CO.Host(nil) end
        return
    end
    Build()
    local f = frame
    -- (2.3.6 : les hauteurs à la taille du texte)
    local HEAD_H, TRI_H, FOOT_H = UI.LineH(HEAD_H, f), UI.LineH(TRI_H, f), UI.LineH(FOOT_H, f)
    local LINE_H, STEP_H = UI.LineH(18, f), UI.LineH(16, f)
    SizeChrome(HEAD_H, TRI_H, FOOT_H, LINE_H)
    -- (le joueur, 29 décembre 2026) Le texte grossi, le suivi garde sa largeur :
    -- une ligne trop longue (le titre, la barre, une quête, une étape, le pied)
    -- passe à la ligne au lieu d'être coupée, et la liste en montre moins.
    -- Jusqu'à 100 %, rien ne change
    local wrap = UI.TextScale() > 1
    local now = GetTime()
    local combat = InCombatLockdown()
    local items = ns.TrackerItems ~= nil and ns.TrackerItems.Any()
    -- (en combat, « Replié » (la maquette « Suivi » ; plus le défaut depuis
    -- la 2.7.2, le suivi reste) : à 60 %, l'en-tête, le titre et la
    -- Boussole ; les tris, la barre, la liste et le pied s'effacent. Avec des
    -- objets de quête (protégés, ils ne peuvent pas bouger), la liste reste à
    -- sa place et le reste s'efface sans rien déplacer)
    local fight = combat and Opt().trackerCombatMode ~= "show"
    local ghost = fight and items
    local folded = (Opt().trackerFolded or (fight and not items)) and true or false
    local fade = ghost and 0 or 1
    local mode = (Modes.Emptied() and "emptied")
        or (Modes.Gear() and "gear") or (Modes.Craft() and "craft") or (Modes.Raid() and "raid")
        or (Circuit() and (DungeonMode() and "dungeon" or "circuit"))
        or (GuideHere() and "guide") or "free"
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    local list = Collect(here)
    -- (2.6.2 : la montée guidée en quêtes, su dès ici : le pourquoi sous la Boussole en dépend)
    local guidedRows = mode == "circuit" and Modes.GuidedRows(list, here) or nil
    Modes.guided = guidedRows ~= nil
    local Gl = ns.Goals
    local r, g, b = 1, 0.82, 0
    if Gl then r, g, b = Gl.Color() end
    f:SetAlpha(fight and COMBAT_ALPHA or 1)
    f:SetWidth((mode == "guide" and not folded) and math.max(GUIDE_W, TrackW()) or TrackW())
    f:Show()

    -- (l'en-tête : l'étiquette de l'objectif, à sa couleur)
    f.chip.text:SetText(Gl and Gl.Name() or L.TRACKER_TITLE)
    f.chip.text:SetTextColor(r, g, b)
    f.chip.edge:SetColor(r, g, b, 1)
    -- (2.6.1 : l'étiquette s'arrête avant « Objectif » : « Niveau · montée
    -- guidée » passait dessous, en grand texte)
    f.chip.text:SetWidth(0)
    local chipW = math.min(math.ceil(f.chip.text:GetStringWidth()), BoxWidth() - f.goal:GetWidth() - 6 - 12)
    f.chip.text:SetWidth(chipW)
    f.chip:SetWidth(chipW + 12)
    local side, title
    local ready, nReady
    if mode == "emptied" then
        side, title = "", L.PATH_EMPTY_TITLE
    elseif mode == "dungeon" then
        local _
        _, ready, nReady = ns.DungeonGoal.Ready(nil, true)
        side = L.DG_SIDE:format(ready, nReady)
        title = Gl.Call("Title") or ""
    elseif mode == "gear" then
        side, title = L.GEAR_SIDE:format(#ns.GearGoal.Wish()), L.GEAR_NEXT
    elseif mode == "raid" then
        local d = ns.RaidGoal.Chosen()
        side, title = "", d and d.name or L.GOAL_RAID
    elseif mode == "craft" then
        local _, p = ns.CraftGoal.Chosen()
        side = p and p.name or ""
        title = p and L.CRAFT_ST:format(p.name or "?", p.skill or 0, ns.CraftGoal.Target() or 0) or L.GOAL_CRAFT
    elseif mode == "circuit" then
        local at, total = Gl.Call("Place")
        side = (at and total) and L.TRACKER_STEP_OF:format(at, total) or ""
        title = Gl.Call("Title") or ""
    elseif mode == "guide" then
        side, title = "", L.TRACKER_WHAT_NOW
    else
        local watched = 0
        for _, q in ipairs(list) do
            if Log.IsWatched(q.id, q.index) then watched = watched + 1 end
        end
        side, title = L.TRACKER_SIDE_FREE:format(Log.CountText(), watched), L.TRACKER_TITLE
    end
    -- (3.2.0 : le compte de ton journal sur son maximum, quel que soit l'objectif)
    if mode ~= "free" then
        local logText = L.TRACKER_SIDE_LOG:format(Log.CountText())
        side = side ~= "" and (side .. ns.SEP .. logText) or logText
    end
    f.side:SetText(side)
    local y = HEAD_H + 2
    if side ~= "" then y = y + math.ceil(f.side:GetStringHeight()) + 2 end
    -- (2.6.0 : ton chemin vient d'être vidé, 10 s pour annuler ; pas en combat)
    local cleared = not combat and ns.Path and ns.Path.Cleared and ns.Path.Cleared()
    if cleared and cleared.n > 0 then
        local u = f.undo
        u:ClearAllPoints()
        u:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE, -y)
        u:SetWidth(BoxWidth())
        u.text:SetText(cleared.from and L.PATH_CLEARED_GOAL:format(cleared.n) or L.PATH_CLEARED:format(cleared.n))
        local uh = math.max(32, math.ceil(u.text:GetStringHeight()) + 16)
        u:SetHeight(uh)
        u:Show()
        y = y + uh + GAP
    else
        f.undo:Hide()
    end
    f.title:SetText(title)
    f.title:SetTextColor(r, g, b)
    f.title:ClearAllPoints()
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE + 2, -y)
    f.title:SetWidth(BoxWidth() - 4)
    f.title:SetWordWrap(wrap)
    y = y + math.ceil(f.title:GetStringHeight()) + GAP

    -- (les tris : quêtes libres)
    if mode == "free" and not folded then
        LayoutTris(y, fade)
        y = y + TRI_H + GAP
    else
        for _, btn in pairs(filterButtons) do btn:Hide() end
    end

    -- (la barre d'XP : montée guidée ; les prêts : Donjon)
    local bar = f.bar
    bar.text:SetWordWrap(wrap)
    if mode == "dungeon" and not folded then
        local pct = (nReady and nReady > 0) and ready / nReady or 0
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE + 2, -y)
        bar:SetWidth(BoxWidth() - 4)
        bar.fill:SetWidth(math.max(1, (BoxWidth() - 6) * pct))
        bar.fill:SetColorTexture(r, g, b, 1)
        local secs = Gl.Call("Remaining")
        bar.text:SetText((secs and secs > 0) and L.DG_BAR_TIME:format(Duration(secs)) or L.DG_BEFORE)
        bar.text:ClearAllPoints()
        bar.text:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -3)
        bar.text:SetWidth(BoxWidth() - 4)
        bar:SetAlpha(fade)
        bar.text:SetAlpha(fade)
        bar:Show()
        bar.text:Show()
        y = y + 6 + 3 + math.ceil(bar.text:GetStringHeight()) + GAP
    elseif mode == "raid" and not folded and ns.RaidGoal.Chosen() then
        local ok, total = ns.RaidGoal.Ready()
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE + 2, -y)
        bar:SetWidth(BoxWidth() - 4)
        bar.fill:SetWidth(math.max(1, (BoxWidth() - 6) * (total > 0 and ok / total or 0)))
        bar.fill:SetColorTexture(r, g, b, 1)
        local copper = ns.RaidGoal.Shopping()
        bar.text:SetText(L.RAID_BAR:format(ok, total) .. ((copper > 0 and ns.Prices) and (ns.SEP .. ns.Prices.Money(copper)) or ""))
        bar.text:ClearAllPoints()
        bar.text:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -3)
        bar.text:SetWidth(BoxWidth() - 4)
        bar:SetAlpha(fade)
        bar.text:SetAlpha(fade)
        bar:Show()
        bar.text:Show()
        y = y + 6 + 3 + math.ceil(bar.text:GetStringHeight()) + GAP
    elseif mode == "craft" and not folded and ns.CraftGoal.Chosen() then
        local _, p = ns.CraftGoal.Chosen()
        local target = ns.CraftGoal.Target() or 1
        local pct = math.min(1, (p.skill or 0) / math.max(1, target))
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE + 2, -y)
        bar:SetWidth(BoxWidth() - 4)
        bar.fill:SetWidth(math.max(1, (BoxWidth() - 6) * pct))
        bar.fill:SetColorTexture(r, g, b, 1)
        bar.text:SetText(L.CRAFT_BAR:format(p.skill or 0, target))   -- (2.3.4 : ton but, pas le plafond du rang)
        bar.text:ClearAllPoints()
        bar.text:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -3)
        bar.text:SetWidth(BoxWidth() - 4)
        bar:SetAlpha(fade)
        bar.text:SetAlpha(fade)
        bar:Show()
        bar.text:Show()
        y = y + 6 + 3 + math.ceil(bar.text:GetStringHeight()) + GAP
    elseif mode == "circuit" and not folded and UnitXP and UnitXPMax then
        local xp, max = UnitXP("player") or 0, UnitXPMax("player") or 0
        local pct = max > 0 and xp / max or 0
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE + 2, -y)
        bar:SetWidth(BoxWidth() - 4)
        bar.fill:SetWidth(math.max(1, (BoxWidth() - 6) * pct))
        bar.fill:SetColorTexture(r, g, b, 1)
        local level = UnitLevel and UnitLevel("player") or 1
        local text = L.TRACKER_XP:format(level, math.floor(pct * 100))
        local lvl, lvlAt = Gl.Call("LevelAt")
        if lvl and lvlAt then text = text .. ns.SEP .. L.TRACKER_XP_AT:format(lvl, lvlAt) end
        bar.text:SetText(text)
        bar.text:ClearAllPoints()
        bar.text:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -3)
        bar.text:SetWidth(BoxWidth() - 4)
        bar:SetAlpha(fade)
        bar.text:SetAlpha(fade)
        bar:Show()
        bar.text:Show()
        y = y + 6 + 3 + math.ceil(bar.text:GetStringHeight()) + GAP
    else
        bar:Hide()
        bar.text:Hide()
    end

    -- (la Boussole, logée ici : UI/Compass.lua ; elle dit sa hauteur)
    local bandH = 0
    if CO then
        CO.Host(f, SIDE, y, BoxWidth())
        bandH = CO.Height()
    end
    if bandH > 0 then y = y + bandH + GAP end
    -- (2.6.1 : sous elle, en montée guidée, pourquoi l'étape et ce qu'il y a à y faire)
    if mode == "circuit" and bandH > 0 and not (fight and not ghost) then
        local dh = Modes.Detail(y + 2, fade)
        if dh > 0 then y = y + 2 + dh + GAP + 2 end
    else
        f.detail:Hide()
    end
    -- (la Boussole coupée, en montée guidée : la carte « où aller »)
    f.card:Hide()
    if (mode == "circuit" or mode == "dungeon" or mode == "gear" or mode == "craft" or mode == "raid") and bandH == 0 then
        f.card:ClearAllPoints()
        f.card:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE + 8, -(y + 6))
        f.card:SetWidth(BoxWidth() - 16)
        local h = DrawCard(here)
        if h then y = y + h + 12 + GAP end
    end

    -- (3.3.4 : replié, il n'y a pas de bas à tirer)
    if f.gripBottom then f.gripBottom:SetShown(not folded); f.gripCorner:SetShown(not folded) end
    if folded then
        if G then G.Body.Detach(f.guideHost) end
        f.box:Hide()
        f.foot:Hide()
        wipe(shownQuests)
        f:SetHeight(math.max(HEAD_H, y - GAP))
        return
    end

    -- (le Guide, sans circuit : il propose quoi faire, dans la liste)
    if mode == "guide" then
        scroll:Hide()
        f.foot:Hide()
        local h = TrackH() and math.max(120, Room(y, 0)) or math.max(240, math.min(GUIDE_H, Room(y, 0)))
        f.box:ClearAllPoints()
        f.box:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE, -y)
        f.box:SetSize(BoxWidth(), h)
        f.box:Show()
        wipe(shownQuests)
        G.Body.Attach(f.guideHost)
        f:SetHeight(y + h)
        return
    end
    if G then G.Body.Detach(f.guideHost) end

    -- (la liste : les quêtes, ou « La suite » de la montée guidée dépliée)
    local frozen = Held() and next(rank) ~= nil
    pending = false
    ReadTimers()
    local rows, nHidden, filter, nShown, left
    local nBosses, nDungeonQuests, nAlso, nPlan, nReady = 0, 0, 0, 0, 0
    if mode == "emptied" then
        rows, nHidden, filter, nShown = {}, 0, nil, 0
    elseif mode == "raid" then
        rows, nReady = Modes.RaidRows(Opt().trackerNextOpen)
        nHidden, filter, nShown = 0, nil, #rows
    elseif mode == "craft" then
        rows, nPlan = Modes.CraftRows()
        nHidden, filter, nShown = 0, nil, #rows
    elseif mode == "gear" then
        rows, nAlso = Modes.GearRows(Opt().trackerNextOpen)
        nHidden, filter, nShown = 0, nil, #rows
    elseif mode == "dungeon" then
        rows, nBosses, nDungeonQuests = DungeonRows(Opt().trackerNextOpen)
        nHidden, filter, nShown = 0, nil, #rows
    elseif mode == "circuit" then
        left = 0
        local all
        all, left = NextRows()
        -- (2.6.2 : ses quêtes, toujours montrées ; sinon « La suite », à déplier)
        rows = guidedRows or (Opt().trackerNextOpen and all or {})
        nHidden, filter, nShown = 0, nil, #rows
    else
        rows, nHidden, filter, nShown = Rows(list, frozen)
    end
    local super = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and Plain(Call(C_SuperTrack.GetSuperTrackedQuestID))
    local ly, nHead, nQuest, nStep = 0, 0, 0, 0
    wipe(shownQuests)
    local newRank = {}
    for _, row in ipairs(rows) do
        if row.head then
            nHead = nHead + 1
            local h = HeadBlock(nHead)
            FillHead(h, row)
            h:SetHeight(LINE_H)
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -ly)
            h:Show()
            ly = ly + LINE_H
        elseif row.quest then
            nQuest = nQuest + 1
            local q = row.quest
            q.superTracked = super ~= nil and super == q.id
            local blk = QuestBlock(nQuest)
            local bh = FillQuest(blk, q, now, row, wrap)
            blk:ClearAllPoints()
            blk:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -ly)
            blk:Show()
            ly = ly + bh + BLOCK_GAP
            shownQuests[#shownQuests + 1] = { q = q, block = blk }
            newRank[q.id] = #shownQuests
        else
            nStep = nStep + 1
            local s = StepRow(nStep)
            local tall = FillStep(s, row, wrap, LINE_H)
            s:SetHeight(tall or STEP_H)
            s:ClearAllPoints()
            s:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -(ly + 1))
            s:Show()
            ly = ly + (tall or LINE_H)
        end
    end
    for i = nHead + 1, #heads do heads[i]:Hide() end
    for i = nQuest + 1, #blocks do
        blocks[i].q = nil
        blocks[i]:Hide()
    end
    for i = nStep + 1, #steps do steps[i]:Hide() end
    -- (l'ordre gardé : la souris dessus, les quêtes nouvelles se mettent au bout)
    if frozen then
        local n = 0
        for _, rk in pairs(rank) do n = math.max(n, rk) end
        for id, rk in pairs(newRank) do if not rank[id] then n = n + 1 rank[id] = n end end
    else
        rank = newRank
    end

    -- (une liste vide dit pourquoi)
    if (mode == "free" and nShown == 0) or mode == "emptied" then
        emptyText:SetText(mode == "emptied" and L.PATH_EMPTY_NOTE or L[EMPTY[filter] or "TRACKER_EMPTY_HIDDEN"])
        emptyText:Show()
        ly = ly + 4 + (emptyText:GetStringHeight() or 12) + 6
    else
        emptyText:Hide()
    end
    -- (en bas : les quêtes masquées)
    if nHidden > 0 then
        f.more:ClearAllPoints()
        f.more:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -(ly + 2))
        f.more:SetWidth(ContentWidth())
        local text = nHidden == 1 and L.TRACKER_HIDDEN_ONE or L.TRACKER_HIDDEN_N:format(nHidden)
        if showHidden then text = L.TRACKER_HIDDEN_HIDE end
        f.more.text:SetText(text)
        f.more:Show()
        ly = ly + 2 + LINE_H
    else
        f.more:Hide()
        showHidden = false
    end

    -- (le pied)
    local foot = f.foot
    if mode == "emptied" then
        foot.text:SetText(L.LEVEL_GO_RESUME)
        foot.side:SetText("")
        foot.arrow:SetTexCoord(0, 0.5625, 0, 1)
        foot.arrow:SetRotation(math.pi / 2)
    elseif mode == "raid" then
        local open = Opt().trackerNextOpen and true or false
        foot.text:SetText(open and L.TRACKER_FOLD_NEXT or L.RAID_READY_N:format(nReady))
        foot.side:SetText("")
        if open then foot.arrow:SetTexCoord(0, 0.5625, 1, 0) else foot.arrow:SetTexCoord(0, 0.5625, 0, 1) end
        foot.arrow:SetRotation(open and 0 or (math.pi / 2))
    elseif mode == "craft" then
        -- (le plan est toujours entier, 2.3.3 : le pied ouvre l'écran Métiers)
        foot.text:SetText(L.CRAFT_OPEN_SCREEN)
        foot.side:SetText("")
        foot.arrow:SetTexCoord(0, 0.5625, 0, 1)
        foot.arrow:SetRotation(math.pi / 2)
    elseif mode == "gear" then
        local open = Opt().trackerNextOpen and true or false
        foot.text:SetText(open and L.TRACKER_FOLD_NEXT or L.GEAR_ALSO)
        foot.side:SetText((not open and nAlso > 0) and L.GEAR_ALSO_N:format(nAlso) or "")
        if open then foot.arrow:SetTexCoord(0, 0.5625, 1, 0) else foot.arrow:SetTexCoord(0, 0.5625, 0, 1) end
        foot.arrow:SetRotation(open and 0 or (math.pi / 2))
    elseif mode == "dungeon" then
        local open = Opt().trackerNextOpen and true or false
        foot.text:SetText(open and L.TRACKER_FOLD_NEXT or L.DG_INSIDE_N:format(nBosses))
        foot.side:SetText((not open and nDungeonQuests > 0) and L.DG_N_QUESTS:format(nDungeonQuests) or "")
        if open then foot.arrow:SetTexCoord(0, 0.5625, 1, 0) else foot.arrow:SetTexCoord(0, 0.5625, 0, 1) end
        foot.arrow:SetRotation(open and 0 or (math.pi / 2))
    elseif mode == "circuit" and guidedRows then
        -- (2.6.2 : tout est déplié ; le pied ouvre la carte, « Ta route » y montre la même liste)
        foot.text:SetText(L.TRACKER_ALL_ON_MAP)
        local secs = Gl.Call("Remaining")
        foot.side:SetText((secs and secs > 0) and (ns.ABOUT .. Modes.Minutes(secs)) or "")
        foot.arrow:SetTexCoord(0, 0.5625, 0, 1)
        foot.arrow:SetRotation(math.pi / 2)
    elseif mode == "circuit" then
        local open = Opt().trackerNextOpen and true or false
        foot.text:SetText(open and L.TRACKER_FOLD_NEXT or L.TRACKER_NEXT_N:format(left))
        local secs = Gl.Call("Remaining")
        foot.side:SetText((not open and secs and secs > 0) and (ns.ABOUT .. Modes.Minutes(secs)) or "")
        if open then foot.arrow:SetTexCoord(0, 0.5625, 1, 0) else foot.arrow:SetTexCoord(0, 0.5625, 0, 1) end
        foot.arrow:SetRotation(open and 0 or (math.pi / 2))
    else
        foot.text:SetText(L.TRACKER_ALL_ON_MAP)
        foot.side:SetText("")
        foot.arrow:SetTexCoord(0, 0.5625, 0, 1)
        foot.arrow:SetRotation(math.pi / 2)
    end
    foot:SetAlpha(fade)
    foot:EnableMouse(fade > 0)
    -- (le texte grossi : le pied grandit pour son texte, qui passe à la ligne)
    foot.text:SetWordWrap(wrap)
    if wrap then
        -- (posé avant d'être mesuré : au premier dessin, il n'a pas encore de
        -- place ; sa vraie place, sous la liste, plus bas)
        foot:ClearAllPoints()
        foot:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE, -y)
        foot:SetWidth(BoxWidth())
        FOOT_H = math.max(FOOT_H, math.ceil(foot.text:GetStringHeight()) + 8)
        foot:SetHeight(FOOT_H)
    end

    -- (les hauteurs : la liste jusqu'à la part de l'écran permise, puis le pied)
    local hasList = ly > 0
    local listH = 0
    if hasList then
        child:SetWidth(ContentWidth())
        scroll:SetWidth(ContentWidth())
        child:SetHeight(math.max(1, ly))
        local view = math.max(30, math.min(ly, Room(y, 12 + FOOT_H + GAP)))
        scroll:SetHeight(view)
        scroll:Show()
        listH = view + 12
        f.box:ClearAllPoints()
        f.box:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE, -y)
        f.box:SetSize(BoxWidth(), listH)
        f.box:Show()
        y = y + listH + GAP
    else
        f.box:Hide()
    end
    foot:ClearAllPoints()
    foot:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE, -y)
    foot:SetWidth(BoxWidth())
    foot:Show()
    f:SetHeight(y + FOOT_H)
end

-- (plusieurs changements de suite : une seule relecture)
local dirtyWait = false
function Dirty()
    if dirtyWait then return end
    dirtyWait = true
    C_Timer.After(0.1, function()
        dirtyWait = false
        ns.Timed("Tracker.Refresh", TR.Refresh)
    end)
end
TR.Dirty = Dirty
-- (la taille du texte a changé : Rescale, plus bas)

-- Les distances relues chaque seconde : le texte change sur place ; l'ordre
-- changé (de plus d'un pas), la liste refaite, pas sous la souris. (1.6.1)
-- Pas bougé de TICK_STILL yards : rien à relire, seulement les minuteries
local function Tick()
    if not (frame and frame:IsShown()) or #shownQuests == 0 then return end
    local here = ns.TravelPlanner and ns.TravelPlanner.PlayerPoint()
    local still = here ~= nil and lastTick.cont == here.cont
        and (lastTick.x - here.x) ^ 2 + (lastTick.y - here.y) ^ 2 < TICK_STILL * TICK_STILL
    if here and not still then lastTick.cont, lastTick.x, lastTick.y = here.cont, here.x, here.y end
    local now = GetTime()
    local filter = Filter()
    -- (2.6.2 : la montée guidée garde l'ordre du Guide, pas celui des distances)
    local byDist = not Modes.guided and (filter == "near" or filter == "watched" or filter == "dungeon")
    local moved = false
    for _, s in ipairs(shownQuests) do
        local q = s.q
        if not still then
            if q.take then
                q.dist = TakeDist(here, q.take.point)
            else
                q.where = Where.Of(q.id, here or false)
                q.dist = q.where and q.where.dist or nil
            end
        end
        if s.block.q == q then
            if not still and s.block.right ~= "prog" then
                local text = DistText(q)
                if text ~= s.block.dist:GetText() then
                    s.block.dist:SetText(text)
                    moved = moved or byDist
                end
            end
            local ends = timerEnd[q.id]
            if ends and s.block.timer then
                s.block.timer:SetText("|cffffd100" .. L.TRACKER_TIME_LEFT:format(Duration(ends - now)) .. "|r")
            end
        end
    end
    if not moved and not pending then return end
    -- (l'ordre a-t-il changé, d'un pas entier ?)
    local changed = pending
    if byDist and not changed then
        local prev
        for _, s in ipairs(shownQuests) do
            local q = s.q
            local step = q.dist and math.floor(q.dist / STEP) or math.huge
            if prev and not prev.complete == not q.complete and step < prev.step then changed = true break end
            prev = { step = step, complete = q.complete }
        end
    end
    if not changed then return end
    if Held() then
        pending = true
        return
    end
    TR.Refresh()
end

local ticker = CreateFrame("Frame")
local tickWait = 0
ticker:SetScript("OnUpdate", function(_, elapsed)
    tickWait = tickWait - elapsed
    if tickWait > 0 then return end
    tickWait = TICK
    local ok, err = pcall(Tick)
    if not ok and geterrorhandler then geterrorhandler()(err) end
end)

---------------------------------------------------------------------------
-- Les gestes (le menu de la carte, L'essentiel, /mmir suivi)
---------------------------------------------------------------------------
function TR.IsHidden(questID) return Hidden()[questID] and true or false end

function TR.ToggleHidden(questID)
    local hidden = Hidden()
    hidden[questID] = not hidden[questID] or nil
    ns.Fire("TRACKER")
    Dirty()
end

-- Les quêtes masquées encore dans le journal (les autres sont oubliées)
function TR.NumHidden()
    local hidden, log, n = Hidden(), Log.Quests(), 0
    for id in pairs(hidden) do
        if log[id] then n = n + 1 end
    end
    return n
end

function TR.UnhideAll()
    wipe(Hidden())
    ns.Fire("TRACKER")
    Dirty()
end

function TR.ToggleFold()
    if not ns.db then return end
    Opt().trackerFolded = not Opt().trackerFolded
    TR.Refresh()
    return Opt().trackerFolded
end

-- /mmir suivi : le montrer ou le couper
function TR.Toggle()
    if not ns.db then return end
    Opt().tracker = Opt().tracker == false
    ns.Fire("OPTIONS")
    TR.Refresh()
    return Opt().tracker
end

-- « Utiliser celui de My Map Is Rich » (Réglages › Le suivi des quêtes) : EllesmereUI coupé
-- pour ce personnage (rend "reload" : il reste chargé jusqu'au rechargement) ;
-- Questie, son suivi coupé par son propre réglage (il recharge l'interface)
function TR.UseOurs()
    local rival = TR.Rival()
    if rival == "ellesmere" then
        -- (sans nom de personnage : celui-ci. Sur Forever, le jeu range les
        -- addons sous le nom complet, « Prénom Nom », que UnitName ne donne
        -- pas : un nom passé désignait un personnage qui n'existe pas, et le
        -- jeu l'ignorait sans rien dire)
        local addon = "EllesmereUIQuestTracker"
        local disable = C_AddOns and C_AddOns.DisableAddOn or _G.DisableAddOn
        local ok = disable and pcall(disable, addon)
        -- (le jeu l'a-t-il vraiment coupé ? 0 : coupé pour ce personnage)
        local state = C_AddOns and C_AddOns.GetAddOnEnableState and Plain(Call(C_AddOns.GetAddOnEnableState, addon))
        if ok and (type(state) ~= "number" or state == 0) then
            TR.reload = true
            ns.Print(L.TRACKER_RIVAL_DISABLED)
            return "reload"
        end
        ns.Print(L.TRACKER_RIVAL_FAILED)
    elseif rival == "questie" then
        local ok = pcall(function()
            local tracker = _G.QuestieLoader:ImportModule("QuestieTracker")
            tracker:Disable()
        end)
        if not ok then ns.Print(L.TRACKER_RIVAL_QUESTIE_HOW) end
    end
end

---------------------------------------------------------------------------
-- Les événements
---------------------------------------------------------------------------
local function EnterZone()
    local id = Instance()
    if id ~= instance then
        instance = id
        -- (entré dans un donjon : le filtre Donjon, s'il y a de ses quêtes ; sorti : celui d'avant)
        dungeonPick = id ~= nil
        if scroll then scroll:ToTop() end
    end
    Dirty()
end

ns.On("QUESTS_CHANGED", Dirty)
ns.On("QUESTS_GUIDE", Dirty)
ns.On("GOAL", Dirty)
ns.On("GOAL_STEPS", Dirty)
-- (2.6.1 : la route de zones du Guide refaite, « Ensuite » la dit)
ns.On("GUIDE_ROUTE", Dirty)
-- (l'Équipement : ta liste, tes objets, ceux que le serveur envoie)
ns.On("GEAR", function() if GearMode() then Dirty() end end)
ns.On("GEAR_ITEMS", function() if GearMode() then Dirty() end end)
ns.On("CRAFTS", function() if CraftMode() then Dirty() end end)
ns.On("RAID", function() if RaidMode() then Dirty() end end)
ns.On("MODULES", Dirty)
ns.On("QUESTS_PARTY", Dirty)
ns.On("TRAVEL", Dirty)
ns.On("PATH", Dirty)
ns.On("PATH_CLEARED", Dirty)
ns.On("COMPASS_LAYOUT", Dirty)
-- (son échelle, celle de la fenêtre /mmir à 100 %, a changé : l'échelle de
-- l'interface du jeu, la taille de l'écran ; 2.7.1. La taille du texte : la
-- liste refaite)
local function Rescale()
    if frame and math.abs(frame:GetScale() - Scale()) > 0.001 then
        frame:SetScale(Scale())
        Place()
    end
    Dirty()
end
ns.On("OPTIONS", function()
    PaintBackground()
    Rescale()
end)
ns.On("TEXT_SIZE", Rescale)
ns.On("THEME", Dirty)
ns.On("MAP_SHOW", Dirty)
ns.On("MAP_HIDE", Dirty)
ns.On("MAP_SIZE", Dirty)

local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED",
    "SUPER_TRACKING_CHANGED", "QUEST_WATCH_LIST_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, arg)
    if ns.Conflict() then return end
    if event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
        -- (2.7.1 : la fenêtre /mmir change d'échelle, le suivi aussi ; UIParent
        -- a sa nouvelle taille une image plus tard)
        C_Timer.After(0, Rescale)
    elseif event == "PLAYER_LOGIN" then
        -- (les autres addons et leurs réglages lus : Questie, EllesmereUI)
        C_Timer.After(2, TR.Refresh)
    elseif event == "ADDON_LOADED" then
        if arg == "Blizzard_ObjectiveTracker" and ns.db then C_Timer.After(0, Mute) end
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        EnterZone()
    elseif event == "ZONE_CHANGED" then
        -- (une sous-zone : seul le filtre « cette zone » la regarde, 1.6.1)
        if Filter() == "zone" then Dirty() end
    else
        Dirty()
    end
end)

-- (/mmir sonde processeur : son temps, pendant une mesure seulement ; Core.lua)
ns.MeterScript(ticker, "OnUpdate", "UI/Tracker ticker")
ns.MeterScript(events, "OnEvent", "UI/Tracker events")
