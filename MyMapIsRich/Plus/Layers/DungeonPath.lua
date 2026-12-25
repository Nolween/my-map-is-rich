-- Les boss d'un donjon et le chemin jusqu'à eux (3.6.0) : dans quel ordre on les
-- croise, où ils sont sur le plan, et le tracé d'un boss à l'autre. Les chemins
-- viennent de Plus/Data/DungeonRoutes.lua (Forever Dungeon Routes, de Checkov23).
--   DP.Bosses(mapID)      les noms (anglais, les clés des données) dans l'ordre du
--                         chemin, chacun une fois ; ceux dont on ne sait pas la
--                         place à la fin
--   DP.Canon(mapID, name) le nom sous lequel ce boss est dans la liste (un combat
--                         à deux n'y est qu'une fois)
--   DP.Place(mapID, name, key)  sa place { étage, x, y } (x, y de 0 à 1) et vrai si c'est
--                         toi qui l'as posée ; ta place d'abord, puis celle du
--                         chemin, puis Data/Map/DungeonBosses.lua
--   DP.Trace(mapID, name, from, key)  le tracé jusqu'à ce boss, depuis le boss « from » s'il est
--                         sur le même chemin, sinon depuis l'entrée :
--                         { { floor, x, y, x, y... }, ..., from = le boss ou nil,
--                         rough = un chemin à peu près } ; nil : pas de chemin
--   DP.Start(mapID, name, key) l'entrée de l'aile de ce boss : étage, x, y
-- Le jeu ne dit pas où tu es dans un donjon : le tracé part donc du dernier boss
-- tué (MyMapIsRich_Dungeons/Kills.lua), jamais de toi.
local _, root = ...
local ns = root.Plus

local DP = {}
ns.DungeonPath = DP

local PIC_W, PIC_H = 1002, 668   -- px : l'image d'un étage (les distances se comptent dessus)
local NEAR = 45                  -- px : deux bouts de chemin si près se touchent
local STAIRS = 60                -- px : ce que coûte un escalier
local JUMP = 400                 -- px : ce que coûte un trou dans le chemin (jamais dessiné)

-- Un même combat sous deux noms dans les données : celui qu'on garde
local SAME = {
    [48] = { ["Geilhast"] = "Gelihast" },
    [109] = {
        ["Dreamscythe"] = "Dreamscythe and Weaver", ["Weaver"] = "Dreamscythe and Weaver",
        ["Jammal'an the Prophet"] = "Jammal'an and Ogom",
        ["Morphaz"] = "Morphaz and Hazzas", ["Hazzas"] = "Morphaz and Hazzas",
    },
}

local function Routes(mapID) return ns.DungeonRoutes and ns.DungeonRoutes[mapID] end

-- Le plan montré (sa clé, comme DP.Place) est-il celui du chemin ? Les chemins sont
-- sur la carte du jeu quand le donjon en a une, sinon sur celle de la minicarte
local function OnPlan(mapID, key)
    if key == nil or key == mapID then return true end
    local maps = ns.Map.Data.DungeonMaps and ns.Map.Data.DungeonMaps()
    return not (maps and maps[mapID])
end

function DP.Canon(mapID, name)
    return SAME[mapID] and SAME[mapID][name] or name
end

-- Tous les noms de ce boss dans les données, le sien d'abord
function DP.Names(mapID, name)
    local out = { name }
    for other, canon in pairs(SAME[mapID] or {}) do
        if canon == name then out[#out + 1] = other end
    end
    table.sort(out, function(a, b)
        if (a == name) ~= (b == name) then return a == name end
        return a < b
    end)
    return out
end

---------------------------------------------------------------------------
-- L'ordre
---------------------------------------------------------------------------
local lists = {}

function DP.Bosses(mapID)
    if lists[mapID] then return lists[mapID] end
    local out, seen = {}, {}
    local function Add(name)
        name = DP.Canon(mapID, name)
        if not seen[name] then out[#out + 1], seen[name] = name, true end
    end
    local r = Routes(mapID)
    for _, name in ipairs(r and r.order or {}) do Add(name) end
    local places = ns.Map.Data.Places and ns.Map.Data.Places()
    for _, name in ipairs(places and places.bosses and places.bosses[mapID] or {}) do Add(name) end
    lists[mapID] = out
    return out
end

---------------------------------------------------------------------------
-- Les places
---------------------------------------------------------------------------
-- key : la clé des places posées à la main et de Data/Map/DungeonBosses.lua
-- (« minimap: » devant pour un plan tiré de la minicarte)
function DP.Place(mapID, name, key)
    key = key or mapID
    local names = DP.Names(mapID, name)
    local db = ns.Map.DB()
    local mine = db and db.bossPlaced and db.bossPlaced[key]
    for _, n in ipairs(names) do
        if mine and mine[n] then return mine[n], true end
    end
    local r = OnPlan(mapID, key) and Routes(mapID) or nil
    for _, n in ipairs(names) do
        local p = r and r.at and r.at[n]
        if p then return { p[1], p[2] / 1e4, p[3] / 1e4 } end
    end
    local shipped = ns.Map.Data.DungeonBosses()
    for _, n in ipairs(names) do
        if shipped and shipped[key] and shipped[key][n] then return shipped[key][n] end
    end
end

---------------------------------------------------------------------------
-- Le chemin : chaque aile est un réseau de points (ses bouts de chemin, ses
-- détours) ; le tracé est le plus court de l'un à l'autre
---------------------------------------------------------------------------
local graphs = {}                -- mapID -> { réseau de chaque aile }

local function Dist(a, b)
    return math.sqrt(((a.x - b.x) * PIC_W) ^ 2 + ((a.y - b.y) * PIC_H) ^ 2)
end

-- Le point du réseau le plus proche, sur cet étage : son numéro, la distance
local function Nearest(g, floor, x, y, skip)
    local at = { x = x, y = y }
    local best, bestD
    for i, n in ipairs(g.nodes) do
        if n.floor == floor and i ~= skip then
            local d = Dist(n, at)
            if not bestD or d < bestD then best, bestD = i, d end
        end
    end
    return best, bestD
end

local function Graph(wing)
    local g = { nodes = {}, links = {} }
    local byKey = {}
    local function Node(floor, x, y)
        local key = floor .. ":" .. x .. ":" .. y
        local i = byKey[key]
        if i then return i, true end
        i = #g.nodes + 1
        g.nodes[i], g.links[i], byKey[key] = { floor = floor, x = x / 1e4, y = y / 1e4 }, {}, i
        return i, false
    end
    -- (jump : un escalier ou un trou, qu'on passe sans le dessiner ; « lost » : le
    -- tracé ne commence qu'après)
    local function Link(a, b, cost, jump)
        if a == b then return end
        g.links[a][#g.links[a] + 1] = { b, cost, jump }
        g.links[b][#g.links[b] + 1] = { a, cost, jump }
    end
    -- (un bout de chemin ; rend son premier point, s'il était connu, son dernier)
    local function Walk(seg)
        local first, known, last
        for k = 2, #seg - 1, 2 do
            local i, old = Node(seg[1], seg[k], seg[k + 1])
            if last then Link(last, i, Dist(g.nodes[last], g.nodes[i])) else first, known = i, old end
            last = i
        end
        return first, known, last
    end
    -- (le raccorder au point le plus proche déjà là ; assez près, c'est dessiné)
    local function Join(first, count, from)
        local n = g.nodes[first]
        local best, bestD
        for i = 1, count do
            if g.nodes[i].floor == n.floor then
                local d = Dist(g.nodes[i], n)
                if not bestD or d < bestD then best, bestD = i, d end
            end
        end
        if best and bestD <= NEAR then Link(best, first, bestD) return end
        if from then
            Link(from, first, g.nodes[from].floor ~= n.floor and STAIRS or JUMP, true)
        elseif best then
            Link(best, first, bestD, bestD > NEAR * 3)
        else
            -- (un étage que le chemin ne traverse pas : on ne sait pas par où l'on y vient)
            Link(1, first, JUMP, "lost")
        end
    end
    local last
    for _, seg in ipairs(wing) do
        local count = #g.nodes
        local first, known, stop = Walk(seg)
        if last and first then
            -- (un autre étage : l'escalier d'où l'on vient, même déjà passé)
            if g.nodes[last].floor ~= g.nodes[first].floor then
                Link(last, first, STAIRS, true)
            elseif not known then
                Join(first, count, last)
            end
        end
        last = stop or last
    end
    for _, seg in ipairs(wing.side or {}) do
        local count = #g.nodes
        local first, known = Walk(seg)
        if first and not known then Join(first, count) end
    end
    return g
end

local function Graphs(mapID)
    if graphs[mapID] then return graphs[mapID] end
    local out = {}
    for _, wing in ipairs(Routes(mapID) or {}) do out[#out + 1] = Graph(wing) end
    graphs[mapID] = out
    return out
end

-- L'aile de cette place, et le point de son réseau le plus proche
local function WingOf(mapID, p)
    local best, node, bestD
    for _, g in ipairs(Graphs(mapID)) do
        local i, d = Nearest(g, p[1], p[2], p[3])
        if i and (not bestD or d < bestD) then best, node, bestD = g, i, d end
    end
    return best, node
end

-- Le plus court dans un réseau : la suite des points de a à b, et les liens passés
local function Shortest(g, a, b)
    local cost, prev, via, done = { [a] = 0 }, {}, {}, {}
    for _ = 1, #g.nodes do
        local at, c
        for i, v in pairs(cost) do
            if not done[i] and (not c or v < c) then at, c = i, v end
        end
        if not at then return nil end
        if at == b then break end
        done[at] = true
        for _, l in ipairs(g.links[at]) do
            local v = c + l[2]
            if not cost[l[1]] or v < cost[l[1]] then cost[l[1]], prev[l[1]], via[l[1]] = v, at, l[3] end
        end
    end
    if not cost[b] then return nil end
    local path, at = {}, b
    while at do
        table.insert(path, 1, { at, via[at] })
        at = prev[at]
    end
    return path
end

local traces = {}                -- « mapID:boss:départ » -> le tracé (faux : aucun)

function DP.Trace(mapID, name, from, plan)
    if not OnPlan(mapID, plan) then return nil end
    local key = mapID .. ":" .. name .. ":" .. (from or "")
    if traces[key] ~= nil then return traces[key] or nil end
    traces[key] = false
    local r = Routes(mapID)
    local p = DP.Place(mapID, name, plan)
    if not (r and r[1] and p) then return nil end
    local g, goal = WingOf(mapID, p)
    if not g then return nil end
    -- (le dernier boss tué, sur la même aile ; sinon la porte de l'aile)
    local start, at = 1, nil
    local q = from and from ~= name and DP.Place(mapID, from, plan)
    if q then
        local other, i = WingOf(mapID, q)
        if other == g then start, at = i, q end
    end
    local path = Shortest(g, start, goal)
    if not path then return nil end
    local out, line = {}, nil
    local function Point(floor, x, y, cut)
        if cut or not line or line[1] ~= floor then
            line = { floor }
            out[#out + 1] = line
        end
        line[#line + 1], line[#line + 2] = x, y
    end
    if at then Point(at[1], at[2], at[3]) end
    for _, step in ipairs(path) do
        local n = g.nodes[step[1]]
        if step[2] == "lost" then
            wipe(out)
            line = nil
        end
        Point(n.floor, n.x, n.y, step[2])
    end
    Point(p[1], p[2], p[3])
    out.rough, out.from = r.rough, at and from or nil
    for _, step in ipairs(path) do
        if step[2] == "lost" then out.from = nil end
    end
    -- (un point seul ne se dessine pas)
    for i = #out, 1, -1 do
        if #out[i] < 5 then table.remove(out, i) end
    end
    traces[key] = out
    return out
end

-- L'entrée de l'aile de ce boss (ou la première) : étage, x, y
function DP.Start(mapID, name, plan)
    if not OnPlan(mapID, plan) then return nil end
    local p = name and DP.Place(mapID, name, plan)
    local g = p and WingOf(mapID, p) or Graphs(mapID)[1]
    local n = g and g.nodes[1]
    if n then return n.floor, n.x, n.y end
end
