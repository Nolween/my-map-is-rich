-- Les boss tués et leur butin (demandé par le joueur : « comme ça, on a une
-- petite trace ») : ce que ton groupe a tué dans un donjon, ce que chaque boss
-- a donné, et qui l'a eu. Ce fichier note, il ne montre rien.
--   KL.Current(mapID)   ton passage en cours dans ce donjon, ou nil
--   KL.Runs(mapID)      ses passages gardés, le plus récent d'abord (MAX_RUNS)
--   KL.Bosses(mapID)    ses boss dans l'ordre du jeu, chacun avec sa mort (kill)
--                       ou nil, et combien sont tués
--   KL.NewRun(mapID)    repartir à zéro : le passage en cours est rangé
--   ns.On("DUNGEON_KILLS", fn(mapID))  un boss tué, un objet, un gagnant de plus
-- Un passage s'ouvre à ton entrée (at) et reprend si tu ressors moins de AWAY ;
-- il se range quand un boss déjà tué meurt de nouveau, ou quand l'instance est
-- réinitialisée. Un passage : { at, last, name, closed, kills = { { id, boss, name, at,
-- loot = { { item, link, n, who, class, me, passed } } } } }, dans ns.char.dungeonRuns.
--   boss    son nom anglais (Data/Map/Places.lua), nil pour un boss inconnu
--   name    son nom dans ta langue, celui que dit le jeu
--   who     qui l'a eu ; nil : pas encore, ou le jeu ne l'a pas dit
--
-- Ce que le jeu laisse savoir (Forever) : le journal de combat est fermé aux
-- addons, et dans un donjon le nom des monstres leur est caché : les monstres
-- ordinaires ne se comptent pas. Un boss, oui : ENCOUNTER_END et BOSS_KILL, par
-- son numéro (Data/Encounters.lua). Son butin vient de quatre endroits, réunis
-- par Add :
--   e   ENCOUNTER_LOOT_RECEIVED : l'objet, le boss et le joueur
--   h   les jets de butin (C_LootHistory) : le gagnant, dès qu'il est connu
--   c   la discussion (« X reçoit le butin ») : le jeu peut la cacher
--   w   la fenêtre de butin que tu ouvres : ce qu'il y a, sans le nom
-- La discussion et la fenêtre ne disent pas quel boss : l'objet n'est retenu
-- que si un boss tué depuis peu le lâche (Plus/Data/Loot.lua).
-- Noté dans tous les donjons, quel que soit l'objectif : choisi en route,
-- l'objectif Donjon montre aussi les boss d'avant. Pas les raids.
local _, root = ...
local ns = root.Plus
local L = ns.L

local KL = {}
ns.DungeonKills = KL

local MAX_RUNS = 10                      -- passages gardés, par donjon
local MAX_LOOT = 40                      -- objets gardés, par boss
local AWAY = 2 * 3600                    -- s : dehors depuis plus longtemps, c'est un autre passage
local SAME_KILL = 60                     -- s : ENCOUNTER_END et BOSS_KILL disent la même mort
local FRESH = 600                        -- s : la discussion et la fenêtre de butin, après une mort
local OLD_ROLL = 6 * 3600                -- s : un jet déjà noté dans un passage d'avant
local READ_AFTER = 2                     -- s : les jets, relus un peu après la mort

local here, hereName                     -- le donjon où tu es (le mapID de son instance), ou nil
local heard = { kills = 0, received = 0, rolls = 0, chat = 0, hidden = 0 }  -- (pour /mmir sonde boss)

-- Une valeur que le jeu cache aux addons : nil
local function Plain(v)
    if issecretvalue and issecretvalue(v) then
        heard.hidden = heard.hidden + 1
        return nil
    end
    return v
end

local function Text(v)
    v = Plain(v)
    return type(v) == "string" and v ~= "" and v or nil
end

local function Number(v)
    v = Plain(v)
    return type(v) == "number" and v or nil
end

---------------------------------------------------------------------------
-- Les passages
---------------------------------------------------------------------------
function KL.Runs(mapID)
    local all = ns.char and ns.char.dungeonRuns
    return type(all) == "table" and type(all[mapID]) == "table" and all[mapID] or {}
end

function KL.Current(mapID)
    local run = KL.Runs(mapID)[1]
    return run and not run.closed and run or nil
end

-- Un passage fini ; sans boss tué, il ne laisse pas de trace
local function Close(mapID)
    local run = KL.Current(mapID)
    if not run then return end
    run.closed = true
    if #run.kills == 0 then table.remove(KL.Runs(mapID), 1) end
end

local function OpenRun(mapID)
    local run = KL.Current(mapID)
    if run then return run end
    ns.char.dungeonRuns = ns.Table(ns.char.dungeonRuns)
    local runs = ns.Table(ns.char.dungeonRuns[mapID])
    ns.char.dungeonRuns[mapID] = runs
    run = { at = time(), last = time(), name = hereName, kills = {} }
    table.insert(runs, 1, run)
    for i = #runs, MAX_RUNS + 1, -1 do runs[i] = nil end
    return run
end

function KL.NewRun(mapID)
    if not KL.Current(mapID) then return end
    Close(mapID)
    if here == mapID then OpenRun(mapID) end
    ns.Fire("DUNGEON_KILLS", mapID)
end

local function KillOf(run, id)
    for _, kill in ipairs(run and run.kills or {}) do
        if kill.id == id then return kill end
    end
end

-- Les boss de ce donjon : { { boss, name, kill } }, puis ceux que la carte ne
-- connaît pas ; et combien sont tués
function KL.Bosses(mapID)
    local out, seen, killed = {}, {}, 0
    local PA = ns.DungeonPath
    local run = KL.Current(mapID)
    local byBoss = {}
    for _, kill in ipairs(run and run.kills or {}) do
        local boss = kill.boss and PA.Canon(mapID, kill.boss)
        -- (un combat à deux noms : une seule mort)
        if not (boss and byBoss[boss]) then killed = killed + 1 end
        if boss then byBoss[boss] = kill end
    end
    for _, boss in ipairs(PA.Bosses(mapID)) do
        seen[boss] = true
        local kill = byBoss[boss]
        out[#out + 1] = { boss = boss, name = kill and kill.name or boss, kill = kill }
    end
    for _, kill in ipairs(run and run.kills or {}) do
        local boss = kill.boss and PA.Canon(mapID, kill.boss)
        if not (boss and seen[boss]) then
            out[#out + 1] = { boss = boss, name = kill.name or boss or "?", kill = kill }
            if boss then seen[boss] = true end
        end
    end
    return out, killed
end

-- Le dernier boss tué dans ce passage (son nom dans les données), ou nil
function KL.Last(mapID)
    local run = KL.Current(mapID)
    local last
    for _, kill in ipairs(run and run.kills or {}) do
        if kill.boss and (not last or kill.at >= last.at) then last = kill end
    end
    return last and ns.DungeonPath.Canon(mapID, last.boss) or nil
end

---------------------------------------------------------------------------
-- Le butin d'un boss
---------------------------------------------------------------------------
local function SameWho(a, b) return ns.ShortName(a) == ns.ShortName(b) end

-- La classe d'un joueur de ton groupe (sa couleur), ou nil
local function ClassOf(who)
    for i = 0, 4 do
        local unit = i == 0 and "player" or ("party" .. i)
        if UnitExists(unit) then
            local ok, name = pcall(UnitName, unit)
            if ok and ns.ShortName(name) ~= "" and SameWho(name, who) then
                local _, class = UnitClass(unit)
                return Text(class)
            end
        end
    end
end

local function SetWho(e, who, class)
    if not who then return end
    e.who, e.class = who, class or ClassOf(who)
    e.me = ns.IsMe(who) or nil
end

-- Un objet de plus : x = { item, link, n, who, class, roll (son jet), passed },
-- src la lettre de sa source. Le même objet dit par deux sources ne fait qu'une
-- ligne ; dit deux fois par la même, ce sont deux objets. Vrai : quelque chose a changé
local function Add(kill, x, src)
    local found
    for _, e in ipairs(kill.loot) do
        if x.roll and e.roll == x.roll and e.item == x.item then found = e break end
    end
    -- (d'abord celui qu'a déjà ce joueur, sinon un sans nom)
    for pass = 1, found and 0 or 2 do
        for _, e in ipairs(kill.loot) do
            if e.item == x.item and not e.src:find(src, 1, true) and not (e.roll and x.roll) then
                local same = e.who and x.who and SameWho(e.who, x.who)
                if same or (pass == 2 and not (e.who and x.who)) then found = e break end
            end
        end
        if found then break end
    end
    if not found then
        if #kill.loot >= MAX_LOOT then return false end
        local e = { item = x.item, link = x.link, n = x.n or 1, roll = x.roll, passed = x.passed or nil, src = src }
        SetWho(e, x.who, x.class)
        kill.loot[#kill.loot + 1] = e
        return true
    end
    local e = found
    local who, n, passed = e.who, e.n, e.passed
    if not e.src:find(src, 1, true) then e.src = e.src .. src end
    e.roll = e.roll or x.roll
    if (x.n or 1) > e.n then e.n = x.n end
    if x.who then SetWho(e, x.who, x.class) end
    -- (tout le monde a passé : l'objet est resté à qui l'a ramassé)
    if x.roll then e.passed = x.passed or nil end
    return e.who ~= who or e.n ~= n or e.passed ~= passed
end

local function ItemOf(link)
    return link and tonumber(link:match("item:(%d+)"))
end

-- Ce jet est déjà dans un passage rangé : le jeu garde ses jets d'un passage à l'autre
local function OldRoll(mapID, run, roll, link)
    for _, r in ipairs(KL.Runs(mapID)) do
        if r ~= run and time() - (r.last or 0) < OLD_ROLL then
            for _, kill in ipairs(r.kills) do
                for _, e in ipairs(kill.loot) do
                    if e.roll == roll and e.link == link then return true end
                end
            end
        end
    end
    return false
end

-- Les jets de butin de ce boss : ses objets, et leur gagnant quand il est connu
local function ReadRolls(mapID, id)
    local run = KL.Current(mapID)
    local kill = KillOf(run, id)
    if not (kill and C_LootHistory and C_LootHistory.GetSortedDropsForEncounter) then return end
    local ok, drops = pcall(C_LootHistory.GetSortedDropsForEncounter, id)
    drops = ok and Plain(drops)
    if type(drops) ~= "table" then return end
    local changed = false
    for _, d in ipairs(drops) do
        local link, roll = Text(d.itemHyperlink), Number(d.lootListKey) or Number(d.lootListID)
        local item = ItemOf(link)
        if item and roll and not OldRoll(mapID, run, roll, link) then
            local winner = Plain(d.winner)
            winner = type(winner) == "table" and winner or nil
            local x = { item = item, link = link, roll = roll, passed = Plain(d.allPassed) == true,
                who = winner and Text(winner.playerName), class = winner and Text(winner.playerClass) }
            changed = Add(kill, x, "h") or changed
        end
    end
    if changed then ns.Fire("DUNGEON_KILLS", mapID) end
end

---------------------------------------------------------------------------
-- La mort d'un boss
---------------------------------------------------------------------------
local function Kill(id, name)
    local mapID = here
    if not (mapID and id and ns.char) then return end
    local run = KL.Current(mapID)
    local kill = KillOf(run, id)
    if kill then
        if time() - kill.at <= SAME_KILL then
            kill.name = kill.name or name
            return kill
        end
        -- (déjà mort dans ce passage : l'instance est neuve)
        Close(mapID)
    end
    run = OpenRun(mapID)
    local data = ns.EncounterData and ns.EncounterData[mapID]
    kill = { id = id, boss = data and data[id] or nil, name = name, at = time(), loot = {} }
    run.kills[#run.kills + 1] = kill
    run.last = time()
    ns.Fire("DUNGEON_KILLS", mapID)
    -- (ses jets ont pu commencer avant)
    C_Timer.After(READ_AFTER, function() ReadRolls(mapID, id) end)
    return kill
end

-- Le dernier boss tué depuis peu qui lâche cet objet
local function KillFor(item)
    local run = here and KL.Current(here)
    local data = ns.LootData and ns.LootData[here]
    if not (run and data) then return end
    for i = #run.kills, 1, -1 do
        local kill = run.kills[i]
        if time() - kill.at > FRESH then return end
        local drops = kill.boss and data[kill.boss]
        if drops and ("," .. drops .. ","):find("," .. item .. ",", 1, true) then return kill end
    end
end

---------------------------------------------------------------------------
-- La discussion : « X reçoit le butin : [objet]. », dans la langue du jeu (ses
-- propres phrases). Un jet, un objet fabriqué n'en sont pas
---------------------------------------------------------------------------
-- Une phrase du jeu en motif ; who : garder le premier nom
local function Pattern(text, who)
    if type(text) ~= "string" then return end
    local first = true
    -- (%1$s : le jeu numérote ses mots dans certaines langues)
    text = text:gsub("%%(%d?)%$?([sd])", function(n, kind)
        local mine = who and kind == "s" and (n == "1" or (n == "" and first))
        if kind == "s" then first = false end
        return mine and "\1" or kind == "d" and "\2" or "\3"
    end)
    text = text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
    text = text:gsub("\1", "(.-)"):gsub("\2", "%%d+"):gsub("\3", ".-")
    return "^" .. text .. "$"
end

local mine, others
local function Patterns()
    if mine then return end
    mine, others = {}, {}
    for _, key in ipairs({ "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF" }) do
        mine[#mine + 1] = Pattern(_G[key])
    end
    for _, key in ipairs({ "LOOT_ITEM_MULTIPLE", "LOOT_ITEM", "LOOT_ITEM_PUSHED_MULTIPLE", "LOOT_ITEM_PUSHED" }) do
        others[#others + 1] = Pattern(_G[key], true)
    end
end

local function Chat(text)
    text = Text(text)
    if not text then return end
    local link = text:match("|c.-|Hitem:.-|h%[.-%]|h|r") or text:match("|Hitem:.-|h%[.-%]|h")
    local item = ItemOf(link)
    local kill = item and KillFor(item)
    if not kill then return end
    Patterns()
    local who
    for _, p in ipairs(mine) do
        if text:find(p) then who = Text((UnitName("player"))) break end
    end
    for _, p in ipairs(who and {} or others) do
        who = text:match(p)
        if who then break end
    end
    if not who or who == "" then return end
    local _, last = text:find(link, 1, true)
    if Add(kill, { item = item, link = link, n = tonumber(text:match("^x(%d+)", last + 1)), who = who }, "c") then
        ns.Fire("DUNGEON_KILLS", here)
    end
end

-- La fenêtre de butin : autant de lignes que d'exemplaires dedans (la rouvrir
-- n'en ajoute pas)
local function Window()
    if not (here and KL.Current(here) and GetNumLootItems and GetLootSlotLink) then return end
    local count, changed = {}, false
    for slot = 1, Number(GetNumLootItems()) or 0 do
        local link = Text(GetLootSlotLink(slot))
        local item = ItemOf(link)
        local kill = item and KillFor(item)
        if kill then
            count[item] = (count[item] or 0) + 1
            local have = 0
            for _, e in ipairs(kill.loot) do if e.item == item then have = have + 1 end end
            if have < count[item] then
                local n = GetLootSlotInfo and Number((select(3, GetLootSlotInfo(slot))))
                kill.loot[#kill.loot + 1] = { item = item, link = link, n = n and n > 0 and n or 1, src = "w" }
                changed = true
            end
        end
    end
    if changed then ns.Fire("DUNGEON_KILLS", here) end
end

---------------------------------------------------------------------------
-- Ce que dit le jeu
---------------------------------------------------------------------------
local function Enter()
    here, hereName = nil, nil
    if not (IsInInstance and GetInstanceInfo) then return end
    local inside, kind = IsInInstance()
    if not Plain(inside) or Plain(kind) ~= "party" then return end
    local name, _, _, _, _, _, _, id = GetInstanceInfo()
    here, hereName = Number(id), Text(name)
    if not here then return end
    local run = KL.Current(here)
    if run and time() - (run.last or 0) > AWAY then Close(here) end
    OpenRun(here).last = time()
    ns.Fire("DUNGEON_KILLS", here)
end

local handlers = {
    PLAYER_ENTERING_WORLD = Enter,
    PLAYER_LEAVING_WORLD = function()
        local run = here and KL.Current(here)
        if run then run.last = time() end
    end,
    ENCOUNTER_END = function(id, name, _, _, success)
        if Plain(success) ~= 1 then return end
        heard.kills = heard.kills + 1
        Kill(Number(id), Text(name))
    end,
    BOSS_KILL = function(id, name)
        heard.kills = heard.kills + 1
        Kill(Number(id), Text(name))
    end,
    ENCOUNTER_LOOT_RECEIVED = function(id, item, link, n, who, class)
        id, item, link = Number(id), Number(item), Text(link)
        if not (here and id and link) then return end
        heard.received = heard.received + 1
        -- (du butin : ce boss est mort, même si sa mort n'a pas été dite)
        local kill = KillOf(KL.Current(here), id) or Kill(id)
        if kill and Add(kill, { item = item or ItemOf(link), link = link, n = Number(n), who = Text(who), class = Text(class) }, "e") then
            ns.Fire("DUNGEON_KILLS", here)
        end
    end,
    LOOT_HISTORY_UPDATE_ENCOUNTER = function(id)
        heard.rolls = heard.rolls + 1
        id = Number(id)
        if here and id then ReadRolls(here, id) end
    end,
    CHAT_MSG_LOOT = function(text)
        if not here then return end
        heard.chat = heard.chat + 1
        Chat(text)
    end,
    -- (« X a été réinitialisé. » : le prochain passage est neuf)
    CHAT_MSG_SYSTEM = function(text)
        text = Text(text)
        local all = ns.char and ns.char.dungeonRuns
        if not text or here or type(all) ~= "table" or type(INSTANCE_RESET_SUCCESS) ~= "string" then return end
        for mapID in pairs(all) do
            local run = KL.Current(mapID)
            if run and run.name and text == INSTANCE_RESET_SUCCESS:format(run.name) then KL.NewRun(mapID) end
        end
    end,
    LOOT_READY = Window,
    LOOT_OPENED = Window,
}
handlers.LOOT_HISTORY_UPDATE_DROP = handlers.LOOT_HISTORY_UPDATE_ENCOUNTER

local events = CreateFrame("Frame")
-- (un événement que ce client n'a pas : ignoré)
for event in pairs(handlers) do pcall(events.RegisterEvent, events, event) end
events:SetScript("OnEvent", function(_, event, ...)
    if not ns.char or ns.Conflict() then return end
    handlers[event](...)
end)

---------------------------------------------------------------------------
-- /mmir sonde boss : le dernier passage noté, et ce que le jeu a dit
---------------------------------------------------------------------------
function KL.Probe()
    local mapID, run = here, here and KL.Current(here)
    if not here then
        for id in pairs(ns.char and ns.char.dungeonRuns or {}) do
            local r = KL.Runs(id)[1]
            if r and (not run or r.last > run.last) then mapID, run = id, r end
        end
    end
    ns.Print(L.DG_PROBE_HEARD, heard.kills, heard.received, heard.rolls, heard.chat, heard.hidden)
    if not run then return ns.Print(L.DG_PROBE_NONE) end
    ns.Print(L.DG_PROBE_RUN, run.name or tostring(mapID), #run.kills)
    for _, kill in ipairs(run.kills) do
        ns.Print("  %s (%d) %s", kill.name or kill.boss or "?", kill.id, date("%H:%M", kill.at))
        for _, e in ipairs(kill.loot) do
            ns.Print("    %s x%d : %s [%s]", e.link, e.n, e.who or "?", e.src)
        end
    end
end
