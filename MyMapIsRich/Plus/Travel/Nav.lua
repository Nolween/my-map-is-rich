-- Les chemins à pied précis : une recherche A* sur la grille de marche
-- (Data/Nav0.lua, Nav1.lua, faits par tools/nav/build_nav.py d'après le
-- maillage de Shortest Path Forever). Chaque case (environ 8 yards) a une
-- surface de base et parfois des étages : un pont, la rue d'une ville bâtie
-- sur ses caves, les étages d'un bâtiment, les anneaux de Fossoyeuse. Chaque
-- surface dit les pas permis vers ses voisines : les falaises, les murs, les
-- montées trop raides et les pentes qui ne se prennent qu'en descendant sont
-- contournés, et un pas d'un étage nomme la surface où il arrive. Les
-- ascenseurs relient le haut et le bas d'un même endroit.
-- Le choix du chemin suit le style de marche (réglage « Chemin à pied »,
-- Nav.STYLES, d'après les styles de Polestar) : un pas coûte sa longueur
-- fois le prix du terrain où il entre (la route, une pente douce ou raide,
-- l'intérieur d'un bâtiment ou d'une grotte, celui d'une capitale), selon
-- que le style va au plus court, équilibre, ou suit les routes. Il évite l'eau
-- (on y nage, plus lentement : c'est compté plusieurs fois), les villes de
-- l'autre faction et les zones trop hautes pour toi (Data/Hazards.lua), sauf
-- celles du départ ou de l'arrivée.
-- Le temps annoncé reste le temps réel.
-- La recherche se fait en deux temps : un A* pondéré, rapide, puis un A*
-- exact dans un couloir autour de son chemin, qui retire ses grands tours.
-- Une longue marche (plus de LONG yards à vol d'oiseau) passe d'abord par le
-- graphe des passages entre tuiles (portals, tools/nav/portals.py) : de la
-- tuile du départ à celle de l'arrivée, par les passages d'un bord à l'autre
-- et leurs coûts dans chaque tuile ; ses tuiles et leurs huit voisines font
-- le couloir de l'A* exact. Sans cela, une marche de plusieurs milliers de
-- yards dépassait MAX_CELLS et retombait sur une ligne droite.
-- Le tracé est ensuite lissé : un raccourci en ligne droite est pris s'il est
-- praticable, ne coûte pas plus que le chemin qu'il remplace et ne passe sur
-- aucun terrain plus cher que le plus cher de ce chemin (il ne quitte pas la
-- route pour couper un virage, il ne coupe pas par l'eau ni par la colline),
-- puis les points presque alignés sont retirés.
--   Nav.Available()                    la grille peut-elle servir ?
--   Nav.Style(name)                    le style (Nav.STYLES) d'un nom, « balanced » sinon
--   Nav.Terrain(cont, x, y)            le terrain d'un point (pour /mmir sonde terrain)
--   Nav.Find(cont, from, to, speed, done, style)
--       cherche en tâche de fond (quelques milliers de nœuds par image), puis
--       appelle done({ points = { {x, y}, ... }, secs, length, cells, floors,
--       lifts, alt, unreachable }) ou done(nil, raison) ; rend une fonction
--       qui l'annule. unreachable : l'arrivée n'est pas atteinte, le tracé
--       s'arrête au point atteint le plus proche (sans ligne droite par-dessus
--       le relief).
--       from, to : { cont, x, y, layer?, map?, depth?, spawn?, indoors? }. La
--       surface d'un bout : sa couche si elle est donnée, sinon la plus basse
--       dans une ville sous terre (sa carte), sinon la sorte demandée (depth :
--       « under », une surface recouverte, « over », une à ciel ouvert), sinon
--       le sol. Une apparition (spawn : un monstre, un PNJ, un objet de quête,
--       dont on ne sait pas la hauteur) vise le dessous quand sa case a les deux
--       sortes : c'est juste dans 85 % des cas (tools/nav/check_depth.py). On ne
--       connaît pas la hauteur du joueur : le départ part aussi des autres
--       surfaces de sa case, un peu plus cher ; à l'intérieur (indoors : une
--       grotte, un bâtiment), il part des surfaces recouvertes.
--       Le chemin rendu : chaque point dit s'il est sous une autre surface
--       (under) ; entrance, le point où il entre sous terre pour de bon ; depth,
--       la sorte visée ; stack, l'arrivée a les deux sortes (le choix est possible).
--   Nav.Stack(cont, x, y)              la case d'un point a-t-elle une surface
--                                      recouverte et une à ciel ouvert ?
-- Un nœud : (gx * GY + gy) * 64 + couche (0 la base, i le i-ème étage depuis
-- le bas). Les tuiles sont décodées à la demande (C_EncodingUtil : base64 puis
-- zlib) et gardées.
local _, root = ...
local ns = root.Plus
local G = ns.TravelGraph

local Nav = {}
ns.TravelNav = Nav

local TILE = 1600 / 3
local SQRT2 = math.sqrt(2)
local SWIM = 4.72            -- yd/s à la nage
local WATER_PREF = 3         -- un yard nagé compte (en plus de la lenteur) 3 fois : on contourne l'eau
local CLOSED = 1000          -- un yard dans une ville, une capitale ou un camp de l'autre faction : fermé
                             -- en pratique (une destination enfermée dedans reste atteignable)...
local TOWN = 20              -- ... et dans ses abords (RING yards autour : ses gardes qui patrouillent)
local RING = 30              -- yd
local WEIGHT = 1.15          -- A* pondéré (le premier temps) : un peu moins court, bien plus rapide ;
                             -- sur le prix normal, quel que soit le style (le second temps, exact,
                             -- garde le plus petit prix du style)
local LONG = 900             -- yd à vol d'oiseau : au-delà, la marche passe par le graphe des passages
local PORTAL_YIELD = 300     -- nœuds du graphe des passages examinés entre deux pauses
local BLOCK = 4              -- cases : les blocs du couloir du second temps...
local CORRIDOR = 3           -- ... gardés jusqu'à autant de blocs autour du premier chemin
local FRAME_MS = 5           -- ms de recherche par image au plus (1.7.0 : 2 500 nœuds en prenaient ~26 en jeu)...
local FRAME_MS_COMBAT = 1.5  -- ... et en combat
local CHECK = 100            -- nœuds entre deux regards à l'horloge
local MAX_CELLS = 400000     -- au-delà, on abandonne (l'estimation reste)
local NEAR_GOAL = 200        -- yd : l'arrivée hors d'atteinte (un plateau, une corniche) ; un chemin
                             -- jusqu'à la case atteinte la plus proche, s'il en est à moins de ça
local END_GAP = 20           -- yd : ... le tracé ne va jusqu'à l'arrivée que si elle en est aussi près
local SNAP = 8               -- cases : un départ ou une arrivée sur une case bloquée glisse jusque-là
local LOOK = 96              -- cases : la portée du lissage
local SLACK = 1              -- yd : un raccourci peut coûter autant que le chemin, à ça près
local STRAIGHT = 3           -- yd : un point du tracé aussi près de la ligne de ses voisins est retiré
local EASE = 6               -- cases (48 yd) : autour du départ et de l'arrivée, une pente compte comme le sol
local START_SLACK = 1.1      -- le départ en ligne droite peut coûter 10 % de plus que le chemin...
local START_YARDS = 15       -- ... et autant de yards...
local START_REACH = 250      -- ... jusqu'à un point du tracé à ce coût du départ au plus
-- Les villes de l'autre faction (Data/Hazards.lua) : un maître de vol de
-- l'autre faction sans aucun des tiens à moins de SHARED ; son terrain, ou un
-- cercle de TOWN_RADIUS autour de lui
local TOWN_RADIUS, SHARED = 150, 400
local TOWN_CELL = 100 / 3    -- yd : les morceaux de terrain d'une ville
local CAP_CELL = 64          -- yd : les carrés d'une capitale
local BUCKET = 256           -- yd : l'index des villes
local OTHER_START = 60       -- yd : partir d'une autre surface que celle supposée coûte autant...
local OTHER_FAR = 2000       -- ... ou bien plus, quand on sait où est le bout (une couche donnée, sous terre)
local ALT_EXTRA = 60000      -- nœuds : l'arrivée atteinte sur une autre surface que la voulue, on
                             -- cherche encore la bonne jusque-là
local CAVE_MIN = 40          -- yd : le chemin entre sous terre (l'entrée d'une grotte) s'il y reste au moins ça
local COVERED = 128          -- le bit d'une base recouverte dans son terrain (tools/nav/build_nav.py)...
local FLOOR_COVERED = 16     -- ... et celui d'un étage dans le sien
-- Les villes sous terre (cartes du jeu) : un bout y est sur la surface la plus basse
local UNDERGROUND = { [1458] = true }   -- Fossoyeuse

local floor, byte, sqrt, abs = math.floor, string.byte, math.sqrt, math.abs
local maps, jobs = {}, {}
local Clock = debugprofilestop
local Count                  -- (plus bas : les recherches comptées par qui les lance)

-- (qui lance une recherche : « Guide.lua:620 »)
local function Caller()
    local stack = debugstack and debugstack(2, 4, 0)
    if type(stack) ~= "string" then return "?" end
    for file, line in stack:gmatch("([%w_]+%.lua)[\"%]]*:(%d+)") do
        if file ~= "Nav.lua" then return file .. ":" .. line end
    end
    return "?"
end

-- (le temps de cette image est-il écoulé pour cette recherche ? job.t0 : sa
-- reprise, posée par le pilote ; sans horloge, on cède à chaque regard)
local function Spent(job)
    if not (Clock and job.t0) then return true end
    return Clock() - job.t0 >= (InCombatLockdown() and FRAME_MS_COMBAT or FRAME_MS)
end

-- (1.7.0) La grille de chaque continent est un addon chargé à la demande, à
-- côté du cœur : son premier usage le charge (Map), et celle du continent où
-- tu es est préchargée hors combat peu après ton arrivée (Preload, plus bas).
-- Décochée ou absente : pas de grille, les marches suivent les routes et la
-- ligne droite. Ce qui est décodé est gardé, mais après chaque recherche, au-
-- delà de *_KEPT tuiles, seules celles que la dernière a touchées restent.
local NAV_ADDONS = { [0] = "MyMapIsRich_Nav0", [1] = "MyMapIsRich_Nav1" }
local FLOORS_KEPT = 64       -- tuiles d'étages décodées (environ 50 Ko chacune)
local TILES_KEPT = 200       -- tuiles de base et de terrain décompressées (4,5 Ko chacune)
local PRELOAD_AFTER = 5      -- s après l'arrivée sur un continent
local tried = {}             -- continent -> son addon a été demandé

---------------------------------------------------------------------------
-- Les styles de marche (les chiffres de Polestar, Routing/Costs.lua) : le
-- prix d'un yard selon le terrain où l'on entre (les terrains de
-- tools/nav/build_nav.py : 0 normal, 1 route, 2 pente douce, 3 pente raide,
-- 4 intérieur, 5 intérieur de cité), et le plus petit d'entre eux (le poids
-- de l'heuristique de l'A*, pour qu'elle ne surestime jamais ce qui reste).
--   fastest  : le plus court, par les collines et à travers champs ;
--   balanced : des routes à peine plus longues, en contournant les collines ;
--   roads    : sur les routes même plus longues, le plus sûr.
---------------------------------------------------------------------------
local ROAD, INDOOR = 1, 4
Nav.STYLES = {
    fastest = { mult = { [0] = 1.0, 1.0, 1.0, 1.2, 2.0, 1.0 }, min = 1.0 },
    balanced = { mult = { [0] = 1.0, 0.8, 1.3, 2.5, 2.0, 1.0 }, min = 0.8 },
    roads = { mult = { [0] = 1.0, 0.5, 1.6, 4.0, 2.0, 1.0 }, min = 0.5 },
}
Nav.STYLE_ORDER = { "fastest", "balanced", "roads" }

function Nav.Style(name)
    if Nav.STYLES[name] then return Nav.STYLES[name], name end
    return Nav.STYLES.balanced, "balanced"
end

-- Les huit directions (dans l'ordre des bits des étages), leurs opposées, et
-- la direction d'un pas (dx, dy) : DIR[(dx + 1) * 3 + dy + 2]
local DX = { 1, -1, 0, 0, 1, 1, -1, -1 }
local DY = { 0, 0, 1, -1, 1, -1, 1, -1 }
local OPP = { 2, 1, 4, 3, 8, 7, 6, 5 }
local DIR = {}
for d = 1, 8 do DIR[(DX[d] + 1) * 3 + DY[d] + 2] = d end
-- HAS[masque * 8 + d] : le bit de la direction d est-il dans le masque ?
local HAS = {}
for mask = 0, 255 do
    for d = 1, 8 do
        if floor(mask / 2 ^ (d - 1)) % 2 == 1 then HAS[mask * 8 + d] = true end
    end
end

function Nav.Available()
    return C_EncodingUtil and C_EncodingUtil.DecodeBase64 and C_EncodingUtil.DecompressString
        and Enum and Enum.CompressionMethod and Enum.CompressionMethod.Zlib and true or false
end

-- Les données d'un continent : déjà là, sinon son addon chargé (une fois)
local function Data(cont)
    local d = ns.Nav and ns.Nav[cont]
    if d or tried[cont] or not NAV_ADDONS[cont] then return d end
    tried[cont] = true
    local load = C_AddOns and C_AddOns.LoadAddOn or _G.LoadAddOn
    -- (chronométré sous « Nav.Load » : le jeu lit tout le fichier d'un coup, /mmir carte temps)
    if load then pcall(ns.Timed, "Nav.Load", load, NAV_ADDONS[cont]) end
    return ns.Nav and ns.Nav[cont]
end

-- Le nom de l'addon de la grille d'un continent, et s'il est chargé (/mmir etat)
function Nav.Loaded(cont) return ns.Nav ~= nil and ns.Nav[cont] ~= nil, NAV_ADDONS[cont] end

local function Map(cont)
    local m = maps[cont]
    if m == nil then
        local d = Nav.Available() and Data(cont)
        m = false
        if type(d) == "table" and Nav.Available() then
            local C = d.cells
            m = { d = d, C = C, nx = d.nx, ny = d.ny, GX = d.nx * C, GY = d.ny * C,
                x0 = d.cx0 * TILE, y0 = d.cy0 * TILE, cs = TILE / C, tiles = {}, terrain = {}, floors = {}, lift = {},
                hasTerrain = type(d.terrain) == "table", portals = {}, hasPortals = type(d.portals) == "table",
                drops = {}, hasDrops = type(d.drops) == "table",
                -- (la recherche en cours, et quand chaque tuile gardée a servi : Trim)
                gen = 0, usedF = {}, usedT = {}, usedR = {} }
            -- (les ascenseurs : un saut dans les deux sens)
            for _, row in ipairs(d.lifts or {}) do
                local a = (row[1] * m.GY + row[2]) * 64 + row[3]
                local b = (row[4] * m.GY + row[5]) * 64 + row[6]
                m.lift[a] = m.lift[a] or {}
                m.lift[b] = m.lift[b] or {}
                table.insert(m.lift[a], b)
                table.insert(m.lift[a], row[7])
                table.insert(m.lift[b], a)
                table.insert(m.lift[b], row[7])
            end
        end
        maps[cont] = m
    end
    return m or nil
end

local function Unpack(s)
    local ok, raw = pcall(function()
        local packed = C_EncodingUtil.DecodeBase64(s)
        return packed and C_EncodingUtil.DecompressString(packed, Enum.CompressionMethod.Zlib)
    end)
    if ok and type(raw) == "string" then return raw end
end

-- (1.7.0 : la dernière tuile lue est gardée à part, tK / tV : la plupart des
-- cases voisines sont dans la même ; remise à zéro à chaque recherche, Nav.Find)
local function Tile(m, k)
    if k == m.tK then return m.tV end
    local t = m.tiles[k]
    m.usedT[k] = m.gen
    if t == nil then
        t = false
        local s = m.d.tiles[k + 1]
        local raw = s and Unpack(s)
        if raw and #raw == m.C * m.C then t = raw end
        m.tiles[k] = t
    end
    m.tK, m.tV = k, t
    return t
end

-- Le terrain et les diagonales à inverser d'une tuile (un octet par case),
-- false s'il n'y en a pas
local function TerrainTile(m, k)
    if k == m.rK then return m.rV end
    local t = m.terrain[k]
    m.usedR[k] = m.gen
    if t == nil then
        t = false
        local s = m.hasTerrain and m.d.terrain[k + 1]
        local raw = s and Unpack(s)
        if raw and #raw == m.C * m.C then t = raw end
        m.terrain[k] = t
    end
    m.rK, m.rV = k, t
    return t
end

-- Les chutes depuis la base d'une tuile : { [case] = { dx, dy, couche, yd, ... } },
-- false s'il n'y en a pas
local function DropTile(m, k)
    local t = m.drops[k]
    if t == nil then
        t = false
        local s = m.hasDrops and m.d.drops[k + 1]
        local raw = s and Unpack(s)
        if raw and #raw >= 2 then
            local ok, parsed = pcall(function()
                local out = {}
                local n = byte(raw, 1) * 256 + byte(raw, 2)
                for i = 0, n - 1 do
                    local p = 3 + i * 7
                    local lc = byte(raw, p) * 256 + byte(raw, p + 1)
                    local list = out[lc] or {}
                    out[lc] = list
                    list[#list + 1] = byte(raw, p + 2) - 64
                    list[#list + 1] = byte(raw, p + 3) - 64
                    list[#list + 1] = byte(raw, p + 4)
                    list[#list + 1] = byte(raw, p + 5) * 256 + byte(raw, p + 6)
                end
                return out
            end)
            if ok then t = parsed end
        end
        m.drops[k] = t
    end
    return t
end

-- Les étages d'une tuile (le format est décrit dans tools/nav/build_nav.py).
-- (1.7.0) Ses octets décompressés sont gardés tels quels (raw) et chaque champ
-- d'un étage y est lu à la demande : 7 fois moins de mémoire que des tables.
--   cell[case] = un nombre : first + count * CELL_COUNT + g * CELL_G + low * CELL_LOW
--                (first : son premier étage, count : combien, g : la couche du
--                sol, 255 inconnue, low : la plus basse ; CellFirst, CellG...)
--   pour l'étage i : FLay(f, i) (sa couche), FWat (de l'eau), FRoad (une route),
--                byte(raw, pBase + i) (ses pas vers la base), pSame (vers la même
--                couche), pIn (entrants depuis la base), FCls (son terrain), FCov
--                (recouvert) ; ex[i] (les autres pas : dx, dy, couche, ...)
--   idx[case * 64 + couche] = i
-- withClass : la colonne du terrain est là (les données qui ont un terrain)
local CELL_COUNT, CELL_G, CELL_LOW = 2 ^ 20, 2 ^ 28, 2 ^ 36

local function CellFirst(c) return c % CELL_COUNT end
local function CellCount(c) return floor(c / CELL_COUNT) % 256 end
local function CellLow(c) return floor(c / CELL_LOW) % 256 end
local function CellG(c)
    local g = floor(c / CELL_G) % 256
    if g ~= 255 then return g end
end

local function FLay(f, i) return byte(f.raw, f.pLay + i) % 64 end
local function FWat(f, i) return floor(byte(f.raw, f.pLay + i) / 64) % 2 == 1 end
local function FRoad(f, i) return byte(f.raw, f.pLay + i) >= 128 end
local function FCls(f, i)
    local p = f.pCls
    return p and byte(f.raw, p + i) % FLOOR_COVERED or 0
end
local function FCov(f, i)
    local p = f.pCls
    return p and byte(f.raw, p + i) >= FLOOR_COVERED or false
end

local function ParseFloors(raw, withClass)
    local n = byte(raw, 1) * 256 + byte(raw, 2)
    local pos = 3
    local f = { raw = raw, cell = {}, idx = {}, ex = {} }
    local cells, lc = {}, -1
    for i = 1, n do
        local d = byte(raw, pos)
        pos = pos + 1
        if d == 255 then
            d = byte(raw, pos) * 256 + byte(raw, pos + 1)
            pos = pos + 2
        end
        lc = lc + d
        cells[i] = lc
    end
    local total = 0
    for i = 1, n do
        local g = byte(raw, pos + i - 1)
        local count = byte(raw, pos + 2 * n + i - 1)
        f.cell[cells[i]] = (total + 1) + count * CELL_COUNT + g * CELL_G + byte(raw, pos + n + i - 1) * CELL_LOW
        total = total + count
    end
    if total >= CELL_COUNT then error("floors") end
    pos = pos + 3 * n
    local pLay, pEx = pos, pos + 4 * total
    -- (byte(raw, f.pX + i) : le champ X de l'étage i)
    f.pLay, f.pBase, f.pSame, f.pIn = pos - 1, pos + total - 1, pos + 2 * total - 1, pos + 3 * total - 1
    f.pCls = withClass and pos + 5 * total - 1 or nil
    local pExtra = pos + (withClass and 6 or 5) * total
    local i = 0
    for c = 1, n do
        for _ = 1, CellCount(f.cell[cells[c]]) do
            i = i + 1
            local layer = byte(raw, pLay + i - 1) % 64
            local ne = byte(raw, pEx + i - 1)
            if ne > 0 then
                local ex = {}
                for _ = 1, ne do
                    local a, bb, t = byte(raw, pExtra, pExtra + 2)
                    ex[#ex + 1], ex[#ex + 2], ex[#ex + 3] = a - 64, bb - 64, t
                    pExtra = pExtra + 3
                end
                f.ex[i] = ex
            end
            f.idx[cells[c] * 64 + layer] = i
        end
    end
    return f
end

local function Floors(m, k)
    if k == m.fK then return m.fV end
    local f = m.floors[k]
    m.usedF[k] = m.gen
    if f == nil then
        f = false
        local s = m.d.floors and m.d.floors[k + 1]
        local raw = s and Unpack(s)
        if raw then
            local ok, parsed = pcall(ParseFloors, raw, m.hasTerrain)
            if ok then f = parsed end
        end
        m.floors[k] = f
    end
    m.fK, m.fV = k, f
    return f
end

-- Les étages de la tuile d'une case, et la case dans la tuile (nil hors des données)
local function FloorsAt(m, gx, gy)
    if gx < 0 or gy < 0 or gx >= m.GX or gy >= m.GY then return end
    local C = m.C
    local f = Floors(m, floor(gx / C) * m.ny + floor(gy / C))
    if f then return f, (gx % C) * C + gy % C end
end

-- Le code de la base d'une case : 0 pour une case bloquée ou hors des données ;
-- sinon type (1 sol, 2 eau) + 4 * pas permis (1 +x, 2 -x, 4 +y, 8 -y) + 64 * route
local function Code(m, gx, gy)
    if gx < 0 or gy < 0 or gx >= m.GX or gy >= m.GY then return 0 end
    local C = m.C
    local t = Tile(m, floor(gx / C) * m.ny + floor(gy / C))
    if not t then return 0 end
    return byte(t, (gx % C) * C + gy % C + 1) - 48
end

-- Le terrain de la base d'une case : terrain (0 normal, 2 pente douce, 3 pente
-- raide, 4 intérieur, 5 intérieur de cité) + 8 * diagonales à inverser
-- (+ COVERED, recouverte) ; 0 sans données
local function Cls(m, gx, gy)
    if not m.hasTerrain or gx < 0 or gy < 0 or gx >= m.GX or gy >= m.GY then return 0 end
    local C = m.C
    local t = TerrainTile(m, floor(gx / C) * m.ny + floor(gy / C))
    if not t then return 0 end
    return byte(t, (gx % C) * C + gy % C + 1)
end

local function Kind(c) return c % 4 end
local function Can(c, bit) return floor(c / 4) % (bit * 2) >= bit end   -- (bit : 1, 2, 4, 8)

local BITX = { [1] = 1, [-1] = 2 }
local BITY = { [1] = 4, [-1] = 8 }
-- (le bit d'une diagonale dans le terrain : 1 +x+y, 2 +x-y, 4 -x+y, 8 -x-y)
local DIAG = { [1] = { [1] = 1, [-1] = 2 }, [-1] = { [1] = 4, [-1] = 8 } }

-- Un pas de base à base ; en diagonale, il passe si l'un des deux chemins en
-- L passe, sauf là où le maillage de marche dit l'inverse (le terrain)
-- (cls : le terrain de la case, s'il est déjà lu)
local function Step(m, gx, gy, c, dx, dy, cls)
    if dx == 0 or dy == 0 then
        return Can(c, dx ~= 0 and BITX[dx] or BITY[dy])
    end
    local bx, by = BITX[dx], BITY[dy]
    local ok = (Can(c, bx) and Can(Code(m, gx + dx, gy), by)) or (Can(c, by) and Can(Code(m, gx, gy + dy), bx))
    if m.hasTerrain then
        local bit = DIAG[dx][dy]
        if floor((cls or Cls(m, gx, gy)) / 8) % (bit * 2) >= bit then ok = not ok end
    end
    return ok and true or false
end

-- Le type d'un nœud (0 aucun, 1 sol, 2 eau), s'il est sur une route, et son
-- terrain (0 normal, 2 pente douce, 3 pente raide, 4 intérieur, 5 intérieur de cité)
local function Info(m, id)
    local layer = id % 64
    local cell = (id - layer) / 64
    local gx, gy = floor(cell / m.GY), cell % m.GY
    if layer == 0 then
        local c = Code(m, gx, gy)
        return Kind(c), c >= 64, Cls(m, gx, gy) % 8
    end
    local f, lc = FloorsAt(m, gx, gy)
    local i = f and f.idx[lc * 64 + layer]
    if not i then return 0, false, 0 end
    return FWat(f, i) and 2 or 1, FRoad(f, i), FCls(f, i)
end

-- Un nœud est-il recouvert (une autre surface de sa case au moins 10 yd plus
-- haut : une grotte sous la montagne, le dessous d'un pont) ?
local function Covered(m, id)
    local layer = id % 64
    local cell = (id - layer) / 64
    local gx, gy = floor(cell / m.GY), cell % m.GY
    if layer == 0 then return Cls(m, gx, gy) >= COVERED end
    local f, lc = FloorsAt(m, gx, gy)
    local i = f and f.idx[lc * 64 + layer]
    return i and FCov(f, i) or false
end

-- Les nœuds de la case voisine (direction d) qu'un pas depuis ce nœud atteint :
-- ajoutés à out à partir de n + 1 ; rend le nouveau n
-- (code, cls : ceux de la case du nœud, s'ils sont déjà lus : Expand)
local function StepTo(m, gx, gy, layer, d, out, n, code, cls)
    local dx, dy = DX[d], DY[d]
    local nx, ny = gx + dx, gy + dy
    if nx < 0 or ny < 0 or nx >= m.GX or ny >= m.GY then return n end
    local base = (nx * m.GY + ny) * 64
    if layer == 0 then
        if Step(m, gx, gy, code or Code(m, gx, gy), dx, dy, cls) then
            n = n + 1
            out[n] = base
        end
        -- (les étages de la case voisine qui acceptent un pas depuis cette base)
        local f, lc = FloorsAt(m, nx, ny)
        local cell = f and f.cell[lc]
        if cell then
            local od = OPP[d]
            local raw, pIn, pLay = f.raw, f.pIn, f.pLay
            local first = CellFirst(cell)
            for i = first, first + CellCount(cell) - 1 do
                if HAS[byte(raw, pIn + i) * 8 + od] then
                    n = n + 1
                    out[n] = base + byte(raw, pLay + i) % 64
                end
            end
        end
        return n
    end
    local f, lc = FloorsAt(m, gx, gy)
    local i = f and f.idx[lc * 64 + layer]
    if not i then return n end
    if HAS[byte(f.raw, f.pBase + i) * 8 + d] then
        n = n + 1
        out[n] = base
    end
    if HAS[byte(f.raw, f.pSame + i) * 8 + d] then
        n = n + 1
        out[n] = base + layer
    end
    local ex = f.ex[i]
    if ex then
        for j = 1, #ex, 3 do
            if ex[j] == dx and ex[j + 1] == dy then
                n = n + 1
                out[n] = base + ex[j + 2]
            end
        end
    end
    return n
end

-- Tous les voisins d'un nœud : NB (les nœuds), ND (la distance, yd), NL (les
-- secondes d'un ascenseur, sinon false), NJ (une chute depuis la base : un
-- saut, pas un pas) ; rend leur nombre
local NB, ND, NL, NJ = {}, {}, {}, {}
local function Expand(m, id)
    local layer = id % 64
    local cell = (id - layer) / 64
    local gx, gy = floor(cell / m.GY), cell % m.GY
    local cs, n = m.cs, 0
    -- (le code et le terrain de la base : lus une fois pour les huit directions)
    local code, cls
    if layer == 0 then code, cls = Code(m, gx, gy), Cls(m, gx, gy) end
    for d = 1, 8 do
        local n0 = n
        n = StepTo(m, gx, gy, layer, d, NB, n, code, cls)
        local dist = d > 4 and cs * SQRT2 or cs
        for j = n0 + 1, n do ND[j], NL[j], NJ[j] = dist, false, false end
    end
    if layer == 0 and m.hasDrops then
        -- (les chutes depuis la base : sauter d'un rebord, dans une fosse ; leur
        -- coût, celui du maillage de SPF)
        local C = m.C
        local t = DropTile(m, floor(gx / C) * m.ny + floor(gy / C))
        local list = t and t[(gx % C) * C + gy % C]
        if list then
            for j = 1, #list, 4 do
                local nx, ny = gx + list[j], gy + list[j + 1]
                if nx >= 0 and ny >= 0 and nx < m.GX and ny < m.GY then
                    n = n + 1
                    NB[n], ND[n], NL[n], NJ[n] = (nx * m.GY + ny) * 64 + list[j + 2], math.max(0.5 * cs, list[j + 3]), false, true
                end
            end
        end
    end
    if layer > 0 then
        -- (les sauts de plus d'une case, ou sur place : une chute)
        local f, lc = FloorsAt(m, gx, gy)
        local i = f and f.idx[lc * 64 + layer]
        local ex = i and f.ex[i]
        if ex then
            for j = 1, #ex, 3 do
                local dx, dy = ex[j], ex[j + 1]
                if abs(dx) > 1 or abs(dy) > 1 or (dx == 0 and dy == 0) then
                    local nx, ny = gx + dx, gy + dy
                    if nx >= 0 and ny >= 0 and nx < m.GX and ny < m.GY then
                        n = n + 1
                        NB[n], ND[n], NL[n], NJ[n] = (nx * m.GY + ny) * 64 + ex[j + 2], cs * math.max(0.5, sqrt(dx * dx + dy * dy)), false, true
                    end
                end
            end
        end
    end
    local lift = m.lift[id]
    if lift then
        for j = 1, #lift, 2 do
            n = n + 1
            NB[n], ND[n], NL[n], NJ[n] = lift[j], 0, lift[j + 1], false
        end
    end
    return n
end

local function CellOf(m, x, y)
    return floor((x - m.x0) / m.cs), floor((y - m.y0) / m.cs)
end
local function Center(m, gx, gy)
    return m.x0 + (gx + 0.5) * m.cs, m.y0 + (gy + 0.5) * m.cs
end

---------------------------------------------------------------------------
-- Les villes de l'autre faction (Data/Hazards.lua, et les maîtres de vol
-- d'OpenMap pour savoir lesquelles sont hostiles). Danger(job) rend une
-- fonction case -> facteur (1 hors des villes), ou nil s'il n'y a rien à
-- éviter ; la ville du départ ou de l'arrivée ne l'est pas.
---------------------------------------------------------------------------
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

-- Les morceaux d'une ville : l'ensemble de leurs numéros (x d'abord depuis son coin)
local function TownCells(s)
    local set, cell = {}, 0
    for symbol in s:gmatch(".") do
        local value = (B64:find(symbol, 1, true) or 1) - 1
        for b = 5, 0, -1 do
            local p = 2 ^ b
            if value >= p then
                set[cell] = true
                value = value - p
            end
            cell = cell + 1
        end
    end
    return set
end

local function Key(i, j) return (i + 4096) * 8192 + j + 4096 end

-- Les terrains à éviter d'un continent : { x0, y0, x1, y1 (leur boîte), In(x, y) }
local function HostileAreas(cont, faction)
    local data = ns.HazardData
    local list = {}
    if type(data) ~= "table" then return list end
    local mine = faction == "Horde" and 2 or 1
    local theirs = 3 - mine
    -- (les capitales)
    local capitals = {}
    for _, c in pairs(data.capitals or {}) do
        if c[2] == cont and c[1] ~= faction then
            local set, x0, y0, x1, y1 = {}, math.huge, math.huge, -math.huge, -math.huge
            for i, j, n in c[3]:gmatch("(%-?%d+) (%-?%d+) (%d+)") do
                i, j, n = tonumber(i), tonumber(j), tonumber(n)
                for k = 0, n - 1 do set[Key(i, j + k)] = true end
                x0, x1 = math.min(x0, i * CAP_CELL), math.max(x1, (i + 1) * CAP_CELL)
                y0, y1 = math.min(y0, j * CAP_CELL), math.max(y1, (j + n) * CAP_CELL)
            end
            local area = { x0 = x0, y0 = y0, x1 = x1, y1 = y1, faction = c[1] }
            function area.In(x, y) return set[Key(floor(x / CAP_CELL), floor(y / CAP_CELL))] == true end
            list[#list + 1] = area
            capitals[#capitals + 1] = area
        end
    end
    -- (les camps : les PNJ d'une seule faction, Data/Camps.lua ; en morceaux de TOWN_CELL, comme les villes)
    local other = faction == "Horde" and "Alliance" or "Horde"
    for _, c in ipairs(type(ns.CampData) == "table" and ns.CampData or {}) do
        if c[1] == other and c[2] == cont and type(c[7]) == "string" then
            local i0, j0, w, h, cells = c[3], c[4], c[5], c[6], TownCells(c[7])
            local area = { x0 = i0 * TOWN_CELL, y0 = j0 * TOWN_CELL, x1 = (i0 + w) * TOWN_CELL, y1 = (j0 + h) * TOWN_CELL,
                faction = other }
            function area.In(x, y)
                local i, j = floor(x / TOWN_CELL) - i0, floor(y / TOWN_CELL) - j0
                return i >= 0 and j >= 0 and i < w and j < h and cells[i * h + j] == true
            end
            list[#list + 1] = area
        end
    end
    -- (les villes : un maître de vol de l'autre faction, aucun des tiens à
    -- moins de SHARED, pas dans une capitale déjà comptée)
    local F = ns.Map.Data.Flights()
    local nodes = type(F) == "table" and type(F.nodes) == "table" and F.nodes
    if not (nodes and bit and bit.band) then return list end
    local function Side(n, b)
        return type(n) == "table" and n[2] == cont and type(n[3]) == "number" and type(n[4]) == "number"
            and type(n[5]) == "number" and bit.band(n[5], b) ~= 0
    end
    for id, n in pairs(nodes) do
        if Side(n, theirs) and not Side(n, mine) and not n[6] then
            local skip = false
            for _, o in pairs(nodes) do
                if Side(o, mine) and (o[3] - n[3]) ^ 2 + (o[4] - n[4]) ^ 2 <= SHARED * SHARED then
                    skip = true
                    break
                end
            end
            for _, c in ipairs(capitals) do
                if skip then break end
                skip = c.In(n[3], n[4])
            end
            if not skip then
                local t = data.towns and data.towns[id]
                local area
                if type(t) == "table" and t[1] == cont and type(t[6]) == "string" then
                    local i0, j0, w, h, cells = t[2], t[3], t[4], t[5], TownCells(t[6])
                    area = { x0 = i0 * TOWN_CELL, y0 = j0 * TOWN_CELL, x1 = (i0 + w) * TOWN_CELL, y1 = (j0 + h) * TOWN_CELL,
                        faction = other }
                    function area.In(x, y)
                        local i, j = floor(x / TOWN_CELL) - i0, floor(y / TOWN_CELL) - j0
                        return i >= 0 and j >= 0 and i < w and j < h and cells[i * h + j] == true
                    end
                else
                    local cx, cy = n[3], n[4]
                    area = { x0 = cx - TOWN_RADIUS, y0 = cy - TOWN_RADIUS, x1 = cx + TOWN_RADIUS, y1 = cy + TOWN_RADIUS,
                        faction = other }
                    function area.In(x, y) return (x - cx) ^ 2 + (y - cy) ^ 2 <= TOWN_RADIUS * TOWN_RADIUS end
                end
                list[#list + 1] = area
            end
        end
    end
    return list
end

---------------------------------------------------------------------------
-- Les zones trop hautes pour toi (Data/Hazards.lua : zones, zoneCells ; les
-- règles de Polestar) : un yard dans une zone dont le plus bas niveau a au
-- moins ZONE_HIGH niveaux de plus que toi compte ZONE_HIGH_X fois ; plus de
-- ZONE_FAR niveaux, ZONE_FAR_X fois, sauf sur une route qui la traverse
-- quand l'écart ne passe pas ZONE_ROAD (elle compte alors ZONE_HIGH_X fois).
-- Une zone sans niveaux connus (une capitale, les mers) ne compte pas, ni
-- celle du départ ou de l'arrivée.
--   Nav.ZoneAt(cont, x, y)               la zone (carte du jeu) d'un point, ou nil
--   Nav.ZoneFactor(zone, level, onRoad)  ce qu'y compte un yard (1 : rien à éviter)
---------------------------------------------------------------------------
local ZONE_SQUARE = 64       -- yd : les carrés de zoneCells
local ZONE_HIGH, ZONE_HIGH_X = 4, 3
local ZONE_FAR, ZONE_FAR_X = 10, 20
local ZONE_ROAD = 20
local zoneCols = {}

local function ZoneColumns(cont)
    local z = zoneCols[cont]
    if z == nil then
        z = false
        local data = ns.HazardData and ns.HazardData.zoneCells and ns.HazardData.zoneCells[cont]
        if type(data) == "table" and type(data[3]) == "table" then
            z = { i0 = data[1], j0 = data[2], raw = data[3], cols = {} }
        end
        zoneCols[cont] = z
    end
    return z or nil
end

-- (une colonne décodée à la demande : la ligne où finit chaque suite, et sa zone)
local function Column(z, k)
    local c = z.cols[k]
    if c == nil then
        c = false
        local s = z.raw[k]
        if type(s) == "string" then
            c = {}
            local at, zone = 0, nil
            for v in s:gmatch("%d+") do
                if zone == nil then
                    zone = tonumber(v)
                else
                    at = at + tonumber(v)
                    c[#c + 1], c[#c + 2] = at, zone
                    zone = nil
                end
            end
        end
        z.cols[k] = c
    end
    return c or nil
end

function Nav.ZoneAt(cont, x, y)
    local z = ZoneColumns(cont)
    if not (z and x and y) then return end
    local c = Column(z, floor(x / ZONE_SQUARE) - z.i0 + 1)
    if not c then return end
    local row = floor(y / ZONE_SQUARE) - z.j0
    if row < 0 then return end
    for i = 1, #c, 2 do
        if row < c[i] then
            local zone = c[i + 1]
            return zone ~= 0 and zone or nil
        end
    end
end

function Nav.ZoneFactor(zone, level, onRoad)
    local zones = ns.HazardData and ns.HazardData.zones
    local info = zone and zones and zones[zone]
    if not (info and level) then return 1 end
    local gap = info[1] - level
    if gap > ZONE_FAR then
        if onRoad and gap <= ZONE_ROAD then return ZONE_HIGH_X end
        return ZONE_FAR_X
    end
    if gap >= ZONE_HIGH then return ZONE_HIGH_X end
    return 1
end

-- Le terrain de l'autre faction (ses capitales, ses villes, ses camps) pour
-- un trajet de `from` à `to` sur un continent : une fonction (x, y) ->
-- facteur (1 hors de lui, TOWN dans ses abords, CLOSED dedans) et sa
-- faction ; nil s'il n'y en a pas. Celui qui contient le départ ou
-- l'arrivée ne compte pas, abords compris. (La grille, Danger ; l'estimation,
-- Travel/Planner.lua.)
function Nav.Hostile(cont, from, to)
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    if faction ~= "Alliance" and faction ~= "Horde" then return end
    local function Near(a, x, y)
        return a.In(x, y) or a.In(x + RING, y) or a.In(x - RING, y) or a.In(x, y + RING) or a.In(x, y - RING)
    end
    -- (celui du départ ou de l'arrivée, et ceux qui le touchent : une capitale
    -- et le camp de ses abords ne font qu'un lieu)
    local areas, open = HostileAreas(cont, faction), {}
    for _, a in ipairs(areas) do
        if Near(a, from.x, from.y) or Near(a, to.x, to.y) then open[a] = true end
    end
    local grown = true
    while grown do
        grown = false
        for _, a in ipairs(areas) do
            if not open[a] then
                for b in pairs(open) do
                    if a.x0 < b.x1 + RING and b.x0 < a.x1 + RING and a.y0 < b.y1 + RING and b.y0 < a.y1 + RING then
                        open[a], grown = true, true
                        break
                    end
                end
            end
        end
    end
    local buckets, any = {}, false
    for _, a in ipairs(areas) do
        if not open[a] then
            any = true
            for bx = floor((a.x0 - RING) / BUCKET), floor((a.x1 + RING) / BUCKET) do
                for by = floor((a.y0 - RING) / BUCKET), floor((a.y1 + RING) / BUCKET) do
                    local k = Key(bx, by)
                    buckets[k] = buckets[k] or {}
                    table.insert(buckets[k], a)
                end
            end
        end
    end
    if not any then return end
    return function(x, y)
        local list = buckets[Key(floor(x / BUCKET), floor(y / BUCKET))]
        if not list then return 1 end
        local f, who = 1, nil
        for _, a in ipairs(list) do
            if x >= a.x0 - RING and x < a.x1 + RING and y >= a.y0 - RING and y < a.y1 + RING then
                if a.In(x, y) then return CLOSED, a.faction end
                if f < TOWN and Near(a, x, y) then f, who = TOWN, a.faction end
            end
        end
        return f, who
    end
end
Nav.CLOSED = CLOSED

-- Ce qui est à éviter sur le chemin : une fonction (case, sur une route ?) ->
-- facteur (1 : rien), qui compte le terrain de l'autre faction et les zones
-- trop hautes ; nil s'il n'y a rien à éviter
local function Danger(job)
    local m, from, to = job.m, job.from, job.to
    local hostile = Nav.Hostile(job.cont, from, to)
    job.hostile = hostile
    local towns = hostile ~= nil
    -- (les zones : la tienne au départ et celle de l'arrivée ne comptent pas)
    local level = UnitLevel and UnitLevel("player")
    if issecretvalue and issecretvalue(level) then level = nil end
    local zones = type(level) == "number" and ZoneColumns(job.cont) and ns.HazardData.zones and true or false
    if not (towns or zones) then return end
    local exempt = {}
    if zones then
        local a, b = Nav.ZoneAt(job.cont, from.x, from.y), Nav.ZoneAt(job.cont, to.x, to.y)
        if a then exempt[a] = true end
        if b then exempt[b] = true end
    end
    local memo = {}              -- (le facteur de zone d'un carré, sur une route ou non)
    local GY, cont = m.GY, job.cont
    return function(cell, onRoad)
        local x, y = Center(m, floor(cell / GY), cell % GY)
        local f = 1
        if towns then f = hostile(x, y) end
        if zones then
            local key = Key(floor(x / ZONE_SQUARE), floor(y / ZONE_SQUARE)) * 2 + (onRoad and 1 or 0)
            local z = memo[key]
            if not z then
                local zone = Nav.ZoneAt(cont, x, y)
                z = (zone and not exempt[zone]) and Nav.ZoneFactor(zone, level, onRoad) or 1
                memo[key] = z
            end
            f = f * z
        end
        return f
    end
end

-- Le coût d'un pas de d yards jusqu'au nœud nid, pour choisir le chemin : d
-- fois le prix du terrain où il entre (l'eau, l'intérieur, la route, la pente),
-- fois celui d'une ville de l'autre faction. Près du départ et de l'arrivée
-- (EASE cases), une pente compte comme le sol : déjà sur la pente, le chemin
-- ne la fuit pas à angle droit avant de tourner (une équerre au départ)
local function Cost(job, nid, d)
    local kind, onRoad, class = Info(job.m, nid)
    local mult = job.mult
    if kind == 2 then
        d = d * job.water
    elseif class >= INDOOR then
        d = d * mult[class]
    elseif onRoad then
        d = d * mult[ROAD]
    else
        local ease = job.ease
        if ease and class > ROAD then
            local cell = floor(nid / 64)
            local gx, gy = floor(cell / job.m.GY), cell % job.m.GY
            if (abs(gx - ease[1]) <= EASE and abs(gy - ease[2]) <= EASE)
                or (abs(gx - ease[3]) <= EASE and abs(gy - ease[4]) <= EASE) then
                class = 0
            end
        end
        d = d * (mult[class] or 1)
    end
    local danger = job.danger
    if danger then d = d * danger(floor(nid / 64), onRoad) end
    return d
end

-- Les surfaces praticables d'une case (leurs couches), et ses données d'étages
local function Surfaces(m, gx, gy)
    local list = {}
    local c = Code(m, gx, gy)
    -- (une base avec un pas, droit ou en diagonale ; le bit « recouverte » n'en est pas un)
    if Kind(c) ~= 0 and (floor(c / 4) % 16 ~= 0 or floor(Cls(m, gx, gy) / 8) % 16 ~= 0) then list[1] = 0 end
    local f, lc = FloorsAt(m, gx, gy)
    local cell = f and f.cell[lc]
    if cell then
        local first = CellFirst(cell)
        for i = first, first + CellCount(cell) - 1 do list[#list + 1] = FLay(f, i) end
    end
    return list, cell
end

local function Has(list, layer)
    for _, l in ipairs(list) do
        if l == layer then return true end
    end
    return false
end

-- Les surfaces d'une case de la sorte voulue (« under » : recouvertes ;
-- « over » : à ciel ouvert) : { [couche] = true } et leur nombre
local function OfSort(m, gx, gy, list, sort)
    local set, n, base = {}, 0, (gx * m.GY + gy) * 64
    for _, layer in ipairs(list) do
        if Covered(m, base + layer) == (sort == "under") then
            set[layer], n = true, n + 1
        end
    end
    return set, n
end

-- La case a-t-elle les deux sortes de surfaces (une recouverte, une à ciel ouvert) ?
local function Stacked(m, gx, gy, list)
    local _, under = OfSort(m, gx, gy, list, "under")
    return under > 0 and under < #list
end

-- La surface voulue d'un bout : sa couche donnée, la plus basse (une ville
-- sous terre), la sorte demandée (« under », « over »), le dessous si c'est
-- une apparition sur deux sortes de surfaces (« spawn », décidé au Snap), ou le sol
local function Want(point)
    if type(point.layer) == "number" then return point.layer end
    if point.map and UNDERGROUND[point.map] then return "lowest" end
    if point.depth == "under" or point.depth == "over" then return point.depth end
    if point.spawn then return "spawn" end
    return "ground"
end

local function Pick(m, gx, gy, list, cell, want)
    if type(want) == "number" and Has(list, want) then return want end
    if want == "lowest" and cell and Has(list, CellLow(cell)) then return CellLow(cell) end
    if want == "under" or want == "over" then
        -- (le sol s'il est de la sorte voulue, sinon la première)
        local set = OfSort(m, gx, gy, list, want)
        local g = cell and CellG(cell)
        if g and set[g] then return g end
        if set[0] then return 0 end
        for _, layer in ipairs(list) do
            if set[layer] then return layer end
        end
    end
    local g = cell and CellG(cell)
    if g and Has(list, g) then return g end
    if Has(list, 0) then return 0 end
    return list[1]
end

-- La case praticable la plus proche (au plus SNAP cases) : gx, gy, la couche
-- voulue, et toutes ses surfaces ; une couche donnée, ou une surface de la
-- sorte voulue, est cherchée d'abord
local function Snap(m, gx, gy, want)
    local strict = type(want) == "number" or want == "under" or want == "over"
    for pass = 1, 2 do
        for r = 0, SNAP do
            local best, bestD, bestList, bestCell
            for dx = -r, r do
                for dy = -r, r do
                    if math.max(abs(dx), abs(dy)) == r then
                        local list, cell = Surfaces(m, gx + dx, gy + dy)
                        local ok = #list > 0
                        if ok and pass == 1 and strict then
                            if type(want) == "number" then
                                ok = Has(list, want)
                            else
                                local _, n = OfSort(m, gx + dx, gy + dy, list, want)
                                ok = n > 0
                            end
                        end
                        if ok then
                            local d = dx * dx + dy * dy
                            if not bestD or d < bestD then
                                best, bestD, bestList, bestCell = { gx + dx, gy + dy }, d, list, cell
                            end
                        end
                    end
                end
            end
            if best then
                return best[1], best[2], Pick(m, best[1], best[2], bestList, bestCell, want), bestList, bestCell
            end
        end
        if not strict then return end
    end
end

-- Une ligne droite d'un nœud à l'autre est-elle praticable, sans coûter plus
-- que `limit`, et sans entrer sur un terrain dont le yard coûte plus que `cap`
-- (le plus cher du chemin qu'elle remplace) ? Case après case, les surfaces où
-- l'on peut être (sans eau, sauf si l'un des bouts en est), chacune avec le
-- coût pour y arriver (Cost) ; le nœud d'arrivée doit en être. Rend vrai et le
-- coût, ou faux.
local CUR, NEXT, CUR_C, NEXT_C = {}, {}, {}, {}
local function Clear(job, a, b, limit, cap)
    if a == b then return true, 0 end
    local m = job.m
    local GY, cs = m.GY, m.cs
    local ca, cb = floor(a / 64), floor(b / 64)
    local ax, ay, bx, by = floor(ca / GY), ca % GY, floor(cb / GY), cb % GY
    local n = math.max(abs(bx - ax), abs(by - ay))
    if n == 0 then return false end
    local wet = Info(m, a) == 2 or Info(m, b) == 2
    local cur, nxt, cc, nc_ = CUR, NEXT, CUR_C, NEXT_C
    cur[1], cc[1] = a, 0
    local count = 1
    local px, py = ax, ay
    -- (une marge pour l'arrondi des nombres)
    cap = cap and cap * 1.0001
    for i = 1, n do
        local x = floor(ax + (bx - ax) * i / n + 0.5)
        local y = floor(ay + (by - ay) * i / n + 0.5)
        local d = DIR[(x - px + 1) * 3 + y - py + 2]
        local len = (x ~= px and y ~= py) and cs * SQRT2 or cs
        local nn = 0
        for j = 1, count do
            local id = cur[j]
            local c0 = cc[j]
            local layer = id % 64
            local cell = (id - layer) / 64
            local before = nn
            nn = StepTo(m, floor(cell / GY), cell % GY, layer, d, nxt, nn)
            -- (sans eau, pas trop cher, et sans doublon : le moins cher gardé)
            local k = before + 1
            while k <= nn do
                local v = nxt[k]
                local drop = not wet and Info(m, v) == 2
                local c
                if not drop then
                    local step = Cost(job, v, len)
                    c = c0 + step
                    drop = c > limit or (cap and step > cap * len)
                end
                if not drop then
                    for q = 1, k - 1 do
                        if nxt[q] == v then
                            if c < nc_[q] then nc_[q] = c end
                            drop = true
                            break
                        end
                    end
                end
                if drop then
                    nxt[k] = nxt[nn]
                    nn = nn - 1
                else
                    nc_[k] = c
                    k = k + 1
                end
            end
        end
        if nn == 0 then return false end
        cur, nxt, cc, nc_, count = nxt, cur, nc_, cc, nn
        px, py = x, y
    end
    for j = 1, count do
        if cur[j] == b then return true, cc[j] end
    end
    return false
end

local Widen, PortalCorridor     -- (plus bas : le graphe des passages)

-- Une recherche A* (un des deux temps de Search). S : ce que Search a
-- préparé (le départ, l'arrivée) ; p : { hw (le poids de l'heuristique),
-- inside, per (les blocs du couloir permis), tiles (les tuiles permises : le
-- couloir d'une longue marche), goal (le nœud d'arrivée imposé) }.
-- Rend goal (le nœud atteint), came, lifted, count, jumped (les nœuds où l'on
-- arrive par un saut : leur longueur) ; ou nil, la raison.
local function Run(job, S, p)
    local m = job.m
    local GY, cs = m.GY, m.cs
    local tx, ty = S.tx, S.ty
    local hk = cs * p.hw
    local function H(gx, gy)
        local dx, dy = abs(gx - tx), abs(gy - ty)
        local lo, hi = math.min(dx, dy), math.max(dx, dy)
        return (hi - lo + lo * SQRT2) * hk
    end
    local goal = p.goal or S.goal
    local goalCell = floor(goal / 64)
    local anyGoal = not p.goal and S.anyGoal
    local goalSet = not p.goal and S.goalSet
    local inside, per = p.inside, p.per
    local tiles, C, ny = p.tiles, m.C, m.ny
    local gcost, came, lifted, closed, jumped = {}, {}, {}, {}, {}
    local heap = G.Heap()
    -- (le départ : la surface supposée, et les autres de la case un peu plus cher)
    local h0 = H(S.sx, S.sy)
    for _, layer in ipairs(S.sList) do
        local id = (S.sx * GY + S.sy) * 64 + layer
        local g = S.sCost[layer]
        gcost[id] = g
        heap.Push(g + h0, id)
    end
    local count, budget = 0, 0
    -- (la case atteinte la plus proche de l'arrivée, en cas d'arrivée hors
    -- d'atteinte ; l'arrivée atteinte sur une autre surface)
    local nearest, nearestD = nil, math.huge
    local alt, altAt
    local function Give()
        if p.goal then return false end
        if alt then
            goal = alt
            return true
        end
        if not nearest or nearestD * cs > NEAR_GOAL then return false end
        goal = nearest
        return true
    end
    while true do
        local _, id = heap.Pop()
        if not id then
            if Give() then break end
            return nil, "noway"
        end
        if id == goal then break end
        -- (une arrivée au sol : la première surface de sa case ; une sorte
        -- voulue : la première de cette sorte)
        if (anyGoal or (goalSet and goalSet[id % 64])) and floor(id / 64) == goalCell then
            goal = id
            break
        end
        if not closed[id] then
            closed[id] = true
            count, budget = count + 1, budget + 1
            if count > (job.limit or MAX_CELLS) or (altAt and count > altAt) then
                if Give() then break end
                return nil, "toofar"
            end
            local layer = id % 64
            local cell = (id - layer) / 64
            if not p.goal then
                local gx, gy = floor(cell / GY), cell % GY
                local dx, dy = gx - tx, gy - ty
                local d = sqrt(dx * dx + dy * dy)
                if d < nearestD then nearest, nearestD = id, d end
                if cell == goalCell and not alt then alt, altAt = id, count + ALT_EXTRA end
            end
            if budget >= CHECK then
                budget = 0
                job.nodes = job.nodes + CHECK
                if Spent(job) then
                    coroutine.yield()
                    if job.cancelled then return nil, "cancelled" end
                end
            end
            local g0 = gcost[id]
            local n = Expand(m, id)
            for j = 1, n do
                local nid = NB[j]
                if not closed[nid] then
                    local c = floor(nid / 64)
                    local ngx, ngy = floor(c / GY), c % GY
                    if (not inside or inside[floor(ngx / BLOCK) * per + floor(ngy / BLOCK)])
                        and (not tiles or tiles[floor(ngx / C) * ny + floor(ngy / C)]) then
                        local secs = NL[j]
                        local d
                        if secs then
                            d = secs * job.speed
                        else
                            d = Cost(job, nid, ND[j])
                        end
                        local g = g0 + d
                        local old = gcost[nid]
                        if not old or g < old then
                            gcost[nid], came[nid], lifted[nid] = g, id, secs
                            jumped[nid] = NJ[j] and ND[j] or nil
                            heap.Push(g + H(ngx, ngy), nid)
                        end
                    end
                end
            end
        end
    end
    return goal, came, lifted, count, jumped
end

-- Les nœuds d'un chemin, du départ à l'arrivée
local function PathNodes(goal, came)
    local back, id = {}, goal
    while id do
        back[#back + 1] = id
        id = came[id]
    end
    local nodes = {}
    for i = #back, 1, -1 do nodes[#nodes + 1] = back[i] end
    return nodes
end

-- Le couloir d'un chemin : les blocs de BLOCK cases jusqu'à CORRIDOR blocs
-- autour de ses nœuds ; et le nombre de blocs par colonne
local function Corridor(m, nodes)
    local per = floor(m.GY / BLOCK) + 1
    local inside, last = {}, nil
    for _, id in ipairs(nodes) do
        local c = floor(id / 64)
        local bx, by = floor(floor(c / m.GY) / BLOCK), floor(c % m.GY / BLOCK)
        local b = bx * per + by
        if b ~= last then
            last = b
            for dx = -CORRIDOR, CORRIDOR do
                for dy = -CORRIDOR, CORRIDOR do
                    inside[(bx + dx) * per + by + dy] = true
                end
            end
        end
    end
    return inside, per
end

-- La distance d'un point à un segment
local function ToSegment(p, a, b)
    local dx, dy = b.x - a.x, b.y - a.y
    local len2 = dx * dx + dy * dy
    local t = len2 > 0 and ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2 or 0
    if t < 0 then t = 0 elseif t > 1 then t = 1 end
    local qx, qy = a.x + t * dx - p.x, a.y + t * dy - p.y
    return sqrt(qx * qx + qy * qy)
end

---------------------------------------------------------------------------
-- Le graphe des passages entre tuiles (portals, tools/nav/portals.py ; son
-- format y est décrit) : par tuile, ses nœuds de passage (des nœuds de la
-- grille), leurs pas vers les tuiles voisines et leurs liaisons dans la tuile,
-- chacun avec son coût au style Équilibré. Décodé à la demande et gardé.
---------------------------------------------------------------------------
local function ParsePortals(m, k, raw)
    local pos = 1
    local function U8()
        pos = pos + 1
        return byte(raw, pos - 1)
    end
    local function U16()
        local a, b = byte(raw, pos, pos + 1)
        pos = pos + 2
        return a * 256 + b
    end
    local C, GY = m.C, m.GY
    local kx, ky = floor(k / m.ny), k % m.ny
    local function Global(tkx, tky, lc, layer)
        return ((tkx * C + floor(lc / C)) * GY + tky * C + lc % C) * 64 + layer
    end
    local nodes, index, out = {}, {}, {}
    for i = 1, U16() do
        local lc = U16()
        nodes[i] = Global(kx, ky, lc, U8())
        index[nodes[i]] = i
        out[i] = {}
    end
    for _ = 1, U16() do
        local from, dir = U8() + 1, U8()
        local lc = U16()
        local layer = U8()
        local o = out[from]
        o[#o + 1] = Global(kx + floor(dir / 3) - 1, ky + dir % 3 - 1, lc, layer)
        o[#o + 1] = U16()
    end
    for _ = 1, U16() do
        local a, b = U8() + 1, U8() + 1
        local o = out[a]
        o[#o + 1] = nodes[b]
        o[#o + 1] = U16()
    end
    return { nodes = nodes, index = index, out = out }
end

local function PortalTile(m, k)
    local t = m.portals[k]
    if t == nil then
        t = false
        local s = m.hasPortals and m.d.portals[k + 1]
        local raw = s and Unpack(s)
        if raw then
            local ok, parsed = pcall(ParsePortals, m, k, raw)
            if ok then t = parsed end
        end
        m.portals[k] = t
    end
    return t
end

local function TileOf(m, id)
    local cell = floor(id / 64)
    return floor(floor(cell / m.GY) / m.C) * m.ny + floor(cell % m.GY / m.C)
end

-- Des tuiles et leurs voisines : les quatre côtés, ou aussi les coins (all)
function Widen(m, tiles, all)
    local out, nx, ny = {}, m.nx, m.ny
    for k in pairs(tiles) do
        local kx, ky = floor(k / ny), k % ny
        for dx = -1, 1 do
            for dy = -1, 1 do
                if (all or dx == 0 or dy == 0) and kx + dx >= 0 and kx + dx < nx and ky + dy >= 0 and ky + dy < ny then
                    out[(kx + dx) * ny + ky + dy] = true
                end
            end
        end
    end
    return out
end

-- Du départ aux nœuds de passage de sa tuile : leur coût (un Dijkstra limité
-- à la tuile, au style et au danger de la marche)
local function ReachPortals(job, S, k, wanted)
    local m = job.m
    local GY = m.GY
    local gcost, closed, found = {}, {}, {}
    local heap = G.Heap()
    for _, layer in ipairs(S.sList) do
        local id = (S.sx * GY + S.sy) * 64 + layer
        local g = S.sCost[layer]
        gcost[id] = g
        heap.Push(g, id)
    end
    local left, budget = 0, 0
    for _ in pairs(wanted) do left = left + 1 end
    while left > 0 do
        local g0, id = heap.Pop()
        if not id then break end
        if not closed[id] then
            closed[id] = true
            if wanted[id] and not found[id] then
                found[id] = g0
                left = left - 1
            end
            budget = budget + 1
            if budget >= CHECK then
                budget = 0
                job.nodes = job.nodes + CHECK
                if Spent(job) then
                    coroutine.yield()
                    if job.cancelled then return found end
                end
            end
            local n = Expand(m, id)
            for j = 1, n do
                local nid = NB[j]
                if not closed[nid] and TileOf(m, nid) == k then
                    local d = NL[j] and NL[j] * job.speed or Cost(job, nid, ND[j])
                    local g = g0 + d
                    if not gcost[nid] or g < gcost[nid] then
                        gcost[nid] = g
                        heap.Push(g, nid)
                    end
                end
            end
        end
    end
    return found
end

-- Le couloir d'une longue marche : un A* sur le graphe des passages, de la
-- tuile du départ à celle de l'arrivée (rejointe à vol d'oiseau, au prix
-- normal : l'A* exact du couloir la précise) ; une arête coûte selon le
-- danger le plus fort de ses deux bouts. Rend les tuiles du chemin et leurs
-- huit voisines (nil si le graphe ne relie pas les deux), et le nombre de
-- nœuds de passage examinés. (Hors du jeu, sur les longues marches : le chemin
-- exact dans ce couloir est celui de toute la grille.)
function PortalCorridor(job, S)
    local m = job.m
    local GY, C, cs = m.GY, m.C, m.cs
    local ks = floor(S.sx / C) * m.ny + floor(S.sy / C)
    local kg = floor(S.tx / C) * m.ny + floor(S.ty / C)
    local first = PortalTile(m, ks)
    if not first then return end
    local tx, ty, min = S.tx, S.ty, job.min
    local function Octile(id)
        local cell = floor(id / 64)
        local dx, dy = abs(floor(cell / GY) - tx), abs(cell % GY - ty)
        local lo, hi = math.min(dx, dy), math.max(dx, dy)
        return (hi - lo + lo * SQRT2) * cs
    end
    local danger = job.danger
    local function Risk(id) return danger and danger(floor(id / 64), false) or 1 end
    local wanted = {}
    for _, id in ipairs(first.nodes) do wanted[id] = true end
    local start = ReachPortals(job, S, ks, wanted)
    local GOAL = -1
    local gcost, came, closed = {}, {}, {}
    local heap = G.Heap()
    for id, g in pairs(start) do
        gcost[id] = g
        heap.Push(g + Octile(id) * min, id)
    end
    local seen = 0
    while true do
        local _, id = heap.Pop()
        if not id or id == GOAL then break end
        if not closed[id] then
            closed[id] = true
            seen = seen + 1
            if seen % PORTAL_YIELD == 0 then
                coroutine.yield()
                if job.cancelled then return end
            end
            local g0, k = gcost[id], TileOf(m, id)
            -- (dans la tuile de l'arrivée : vers elle, à vol d'oiseau)
            if k == kg then
                local g = g0 + Octile(id)
                if not gcost[GOAL] or g < gcost[GOAL] then
                    gcost[GOAL], came[GOAL] = g, id
                    heap.Push(g, GOAL)
                end
            end
            local t = PortalTile(m, k)
            local i = t and t.index[id]
            if i then
                local o, r0 = t.out[i], Risk(id)
                for j = 1, #o, 2 do
                    local nid = o[j]
                    if not closed[nid] then
                        local g = g0 + o[j + 1] * math.max(r0, Risk(nid))
                        if not gcost[nid] or g < gcost[nid] then
                            gcost[nid], came[nid] = g, id
                            heap.Push(g + Octile(nid) * min, nid)
                        end
                    end
                end
            end
        end
    end
    if not came[GOAL] then return nil, seen end
    local tiles, id = { [ks] = true, [kg] = true }, came[GOAL]
    while id do
        tiles[TileOf(m, id)] = true
        id = came[id]
    end
    return Widen(m, tiles, true), seen
end

-- Le chemin passe-t-il par le terrain fermé de l'autre faction (quand il n'y
-- a pas d'autre chemin) ? Sa faction, sinon nil
local function Through(job, nodes)
    local hostile, m = job.hostile, job.m
    if not hostile then return end
    for i = 1, #nodes, 3 do
        local cell = floor(nodes[i] / 64)
        local x, y = Center(m, floor(cell / m.GY), cell % m.GY)
        local f, who = hostile(x, y)
        if f >= CLOSED then return who end
    end
end

-- La recherche (une coroutine, reprise à chaque image)
local function Search(job)
    local m = job.m
    local GY, cs = m.GY, m.cs
    local fx, fy = CellOf(m, job.from.x, job.from.y)
    local gx0, gy0 = CellOf(m, job.to.x, job.to.y)
    local wantFrom = Want(job.from)
    local sx, sy, sLayer, sList = Snap(m, fx, fy, wantFrom)
    local wantGoal = Want(job.to)
    local tx, ty, tLayer, tList, tCell = Snap(m, gx0, gy0, wantGoal == "spawn" and "ground" or wantGoal)
    if not (sx and tx) then return nil, "nocell" end
    job.danger = Danger(job)
    job.ease = { sx, sy, tx, ty }
    -- (l'arrivée : une apparition sur une case aux deux sortes de surfaces vise
    -- le dessous ; une sorte voulue, la première surface atteinte de cette
    -- sorte ; au sol, la première surface atteinte de sa case ; une couche
    -- donnée ou la plus basse est cherchée)
    local stack = Stacked(m, tx, ty, tList)
    if wantGoal == "spawn" then wantGoal = stack and "under" or "ground" end
    local goalSet, depth
    if wantGoal == "under" or wantGoal == "over" then
        local set, n = OfSort(m, tx, ty, tList, wantGoal)
        if n > 0 then
            goalSet, depth = set, wantGoal
            tLayer = Pick(m, tx, ty, tList, tCell, wantGoal)
        else
            wantGoal = "ground"
        end
    end
    -- (le départ : les autres surfaces de sa case un peu plus cher, ou bien
    -- plus quand on sait où il est ; à l'intérieur, une grotte, un bâtiment,
    -- les surfaces recouvertes d'abord)
    local other = wantFrom == "ground" and OTHER_START or OTHER_FAR
    local sCost = {}
    local inside = job.from.indoors and wantFrom == "ground" and OfSort(m, sx, sy, sList, "under")
    if inside and next(inside) then
        for _, layer in ipairs(sList) do sCost[layer] = inside[layer] and 0 or OTHER_FAR end
        sLayer = Pick(m, sx, sy, sList, nil, "under")
    else
        for _, layer in ipairs(sList) do sCost[layer] = layer == sLayer and 0 or other end
    end
    local S = { sx = sx, sy = sy, sLayer = sLayer, sList = sList, sCost = sCost, tx = tx, ty = ty, tLayer = tLayer,
        goal = (tx * GY + ty) * 64 + tLayer, goalCell = tx * GY + ty, anyGoal = wantGoal == "ground",
        goalSet = goalSet, depth = depth, stack = stack, other = other }

    local goal, came, lifted, count, nodes, jumped
    -- (une longue marche : le graphe des passages donne son couloir de tuiles,
    -- où l'A* est exact ; s'il n'y trouve rien, le couloir s'élargit une fois)
    local far = sqrt((tx - sx) ^ 2 + (ty - sy) ^ 2) * cs
    if far > LONG and m.hasPortals then
        local tiles, seen = PortalCorridor(job, S)
        if job.cancelled then return nil, "cancelled" end
        job.portalNodes = seen
        for wide = 1, 2 do
            if not tiles then break end
            local why
            goal, why, lifted, count, jumped = Run(job, S, { hw = job.min, tiles = tiles })
            if job.cancelled then return nil, "cancelled" end
            if goal then
                came = why
                job.viaPortals = true
                break
            end
            job.portalFail = why
            tiles = wide == 1 and Widen(m, tiles, true) or nil
        end
    end
    if goal then
        nodes = PathNodes(goal, came)
    else
        -- (une marche courte, ou sans graphe des passages : le premier temps,
        -- pondéré ; le second, exact, au plus petit prix du style)
        goal, came, lifted, count, jumped = Run(job, S, { hw = WEIGHT })
        if not goal then return nil, came end
        nodes = PathNodes(goal, came)
        -- (le second temps : exact, dans le couloir du premier chemin ; il en
        -- retire les grands tours. S'il échoue, le premier chemin reste)
        local blocks, per = Corridor(m, nodes)
        local goal2, came2, lifted2, count2, jumped2 = Run(job, S, { hw = job.min, inside = blocks, per = per, goal = goal })
        if job.cancelled then return nil, "cancelled" end
        if goal2 then
            came, lifted, count, jumped = came2, lifted2, count + count2, jumped2
            nodes = PathNodes(goal2, came2)
        end
    end

    -- (le coût cumulé du chemin, comme la recherche le compte, et le prix du
    -- yard de chaque nœud : un raccourci n'entre pas sur plus cher)
    local N = #nodes
    jumped = jumped or {}
    -- (la longueur d'un pas jusqu'au i-ème nœud : celle d'un saut, ou de case à case)
    local function StepLength(i)
        local id = nodes[i]
        if jumped[id] then return jumped[id] end
        local a, b = floor(nodes[i - 1] / 64), floor(id / 64)
        local dx, dy = floor(b / GY) - floor(a / GY), b % GY - a % GY
        return cs * math.max(0.5, sqrt(dx * dx + dy * dy))
    end
    local cum, unit = { 0 }, { 0 }
    for i = 2, N do
        local id = nodes[i]
        if lifted[id] then
            cum[i], unit[i] = cum[i - 1] + lifted[id] * job.speed, 0
        else
            cum[i] = cum[i - 1] + Cost(job, id, StepLength(i))
            unit[i] = Cost(job, id, 1)
        end
    end

    -- (l'entrée sous terre : là où le chemin passe d'une surface à ciel ouvert
    -- à une recouverte pour ne plus en sortir jusqu'à l'arrivée, au moins
    -- CAVE_MIN yards ; un pont, une passerelle en chemin n'en sont pas)
    local under = {}
    for i = 1, N do under[i] = Covered(m, nodes[i]) end
    local entrance
    do
        local runStart, runLength = nil, 0
        for i = 2, N do
            if under[i] and not under[i - 1] then
                runStart, runLength = i, 0
            elseif under[i] and runStart then
                runLength = runLength + StepLength(i)
            elseif not under[i] then
                runStart = nil
            end
        end
        if runStart and runLength >= CAVE_MIN then entrance = runStart end
    end
    -- (le plus cher des nœuds de i + 1 à j)
    local function Dearest(i, j)
        local top = 0
        for q = i + 1, j do
            if unit[q] > top then top = unit[q] end
        end
        return top
    end

    -- (le temps réel, la longueur, les étages, les ascenseurs)
    local secs, length, lifts, floors = 0, 0, 0, 0
    for i = 1, N do
        if nodes[i] % 64 > 0 then floors = floors + 1 end
        if i > 1 then
            if lifted[nodes[i]] then
                secs = secs + lifted[nodes[i]]
                lifts = lifts + 1
            else
                local d = StepLength(i)
                length = length + d
                secs = secs + d / (Info(m, nodes[i]) == 2 and SWIM or job.speed)
            end
        end
    end

    -- (lissé : d'un nœud, aussi loin que la ligne droite reste praticable sans
    -- coûter plus que le chemin ; un ascenseur, un saut, l'entrée sous terre
    -- sont des points du tracé)
    local keep, i, steps = { 1 }, 1, 0
    while i < N do
        local j = math.min(N, i + LOOK)
        -- (pas au-delà d'un ascenseur, d'un saut ; jusqu'à l'entrée)
        for q = i + 1, j do
            if lifted[nodes[q]] or jumped[nodes[q]] then
                j = q == i + 1 and q or q - 1
                break
            end
            if q == entrance then
                j = q
                break
            end
        end
        while j > i + 1 do
            steps = steps + 1
            if steps % 32 == 0 then
                coroutine.yield()
                if job.cancelled then return nil, "cancelled" end
            end
            if Clear(job, nodes[i], nodes[j], cum[j] - cum[i] + SLACK, Dearest(i, j)) then break end
            j = j - 1
        end
        keep[#keep + 1] = j
        i = j
    end
    -- (une seconde passe : un point est retiré si ses deux voisins se
    -- rejoignent en ligne droite, sans coûter plus ; jamais un ascenseur, un
    -- saut ni l'entrée)
    local k = 2
    while k < #keep do
        local a, b = keep[k - 1], keep[k + 1]
        steps = steps + 1
        if steps % 32 == 0 then
            coroutine.yield()
            if job.cancelled then return nil, "cancelled" end
        end
        if not lifted[nodes[keep[k]]] and not lifted[nodes[b]] and not jumped[nodes[keep[k]]] and not jumped[nodes[b]]
            and keep[k] ~= entrance and Clear(job, nodes[a], nodes[b], cum[b] - cum[a] + SLACK, Dearest(a, b)) then
            table.remove(keep, k)
        else
            k = k + 1
        end
    end
    -- (le départ : le chemin sort de sa case par le côté le moins cher, une
    -- pente, un coin, puis tourne ; vu du joueur, une équerre. Une ligne
    -- droite du départ au point le plus loin qu'elle atteint la remplace si
    -- elle ne coûte qu'un peu plus ; le terrain du départ compte dans le
    -- plus cher permis, et jamais au-delà d'un ascenseur, d'un saut ou de l'entrée)
    local startUnit = Cost(job, nodes[1], 1)
    local upto = 2
    while upto < #keep and keep[upto] ~= entrance and not lifted[nodes[keep[upto]]] and not jumped[nodes[keep[upto]]]
        and cum[keep[upto]] <= START_REACH do
        upto = upto + 1
    end
    for q = upto, 3, -1 do
        local b = keep[q]
        steps = steps + 1
        if steps % 32 == 0 then
            coroutine.yield()
            if job.cancelled then return nil, "cancelled" end
        end
        if not lifted[nodes[b]] and not jumped[nodes[b]]
            and Clear(job, nodes[1], nodes[b], cum[b] * START_SLACK + START_YARDS, math.max(startUnit, Dearest(1, b))) then
            for _ = 2, q - 1 do table.remove(keep, 2) end
            break
        end
    end

    -- (chaque point dit s'il est sous une autre surface : le tracé y est en
    -- pointillés, Travel/Route.lua)
    local points = { { x = job.from.x, y = job.from.y, under = under[1] } }
    local entrancePoint
    for q = 2, #keep do
        local c = floor(nodes[keep[q]] / 64)
        local x, y = Center(m, floor(c / GY), c % GY)
        points[#points + 1] = { x = x, y = y, under = under[keep[q]], entrance = keep[q] == entrance or nil }
        if keep[q] == entrance then entrancePoint = { x = x, y = y } end
    end
    -- (l'arrivée : le tracé y va si sa case est atteinte, ou presque ; sinon il
    -- s'arrête à la case atteinte la plus proche, sans ligne droite par-dessus
    -- le relief)
    local last = floor(nodes[N] / 64)
    local gapX, gapY = floor(last / GY) - tx, last % GY - ty
    local unreachable = sqrt(gapX * gapX + gapY * gapY) * cs > END_GAP
    if #points < 2 then
        local x, y = Center(m, floor(last / GY), last % GY)
        points[2] = { x = x, y = y, under = under[N] }
    end
    if not unreachable and not points[#points].entrance then
        points[#points] = { x = job.to.x, y = job.to.y, under = under[N] }
    elseif not unreachable then
        points[#points + 1] = { x = job.to.x, y = job.to.y, under = under[N] }
    end
    -- (les points presque alignés sont retirés, sauf l'entrée et là où le
    -- tracé passe dessous ou en ressort)
    local q = 2
    while q < #points do
        local p = points[q]
        if not p.entrance and p.under == points[q - 1].under and p.under == points[q + 1].under
            and ToSegment(p, points[q - 1], points[q + 1]) < STRAIGHT then
            table.remove(points, q)
        else
            q = q + 1
        end
    end
    return { points = points, secs = secs, length = length, cells = count, floors = floors, lifts = lifts,
        portals = job.viaPortals or false, portalNodes = job.portalNodes, hostile = Through(job, nodes),
        alt = last ~= S.goalCell or (S.goalSet and not S.goalSet[nodes[N] % 64])
            or (not S.anyGoal and not S.goalSet and nodes[N] % 64 ~= tLayer) or false,
        unreachable = unreachable, startLayer = sLayer, goalLayer = nodes[N] % 64,
        depth = S.depth, stack = S.stack, entrance = entrancePoint }
end

-- Après les recherches : au-delà de *_KEPT tuiles décodées, seules celles que
-- la dernière recherche a touchées restent (les autres seront redécodées si
-- un trajet repasse par là)
local function TrimOne(cache, used, gen, keep)
    local n = 0
    for _, v in pairs(cache) do if v then n = n + 1 end end
    if n <= keep then return end
    for k, v in pairs(cache) do
        if v and used[k] ~= gen then
            cache[k], used[k] = nil, nil
        end
    end
end

local function Trim()
    for _, m in pairs(maps) do
        if m then
            TrimOne(m.floors, m.usedF, m.gen, FLOORS_KEPT)
            TrimOne(m.tiles, m.usedT, m.gen, TILES_KEPT)
            TrimOne(m.terrain, m.usedR, m.gen, TILES_KEPT)
        end
    end
end

-- (1.7.0, /mmir sonde processeur) Les recherches, par qui les a lancées
-- (« Guide.lua:620 ») : combien, leur temps (ms), leurs nœuds, comment elles
-- ont fini (ok, toofar, cancelled...)
Nav.searches = {}
Count = function(job, how)
    local s = Nav.searches[job.who]
    if not s then
        s = { n = 0, ms = 0, nodes = 0, ends = {} }
        Nav.searches[job.who] = s
    end
    s.n, s.ms, s.nodes = s.n + 1, s.ms + job.ms, s.nodes + job.nodes
    s.ends[how] = (s.ends[how] or 0) + 1
end

local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function()
    -- (une recherche finie en lance souvent une autre : la liste est copiée
    -- avant d'être parcourue)
    local list = {}
    for job in pairs(jobs) do list[#list + 1] = job end
    for _, job in ipairs(list) do
        job.t0 = Clock and Clock()
        local ok, result, reason = coroutine.resume(job.co, job)
        if job.t0 then job.ms = job.ms + Clock() - job.t0 end
        if not ok then
            jobs[job] = nil
            Count(job, "error")
            if geterrorhandler then geterrorhandler()(result) end
            job.done(nil, "error")
        elseif coroutine.status(job.co) == "dead" then
            jobs[job] = nil
            Count(job, result and "ok" or (reason or "fail"))
            if not job.cancelled then job.done(result, reason) end
        end
    end
    if not next(jobs) then
        driver:Hide()
        Trim()
    end
end)

-- style : le nom d'un style de marche (nil : celui du réglage, Planner.Style)
-- limit (1.7.0) : les nœuds examinés au plus (MAX_CELLS sinon) ; au-delà, done(nil, "toofar")
function Nav.Find(cont, from, to, speed, done, style, limit)
    local m = Map(cont)
    if not (m and from.cont == cont and to.cont == cont) then
        done(nil, "nodata")
        return function() end
    end
    local Pl = ns.TravelPlanner
    if not style and Pl and Pl.Style then style = Pl.Style() end
    local st = Nav.Style(style)
    speed = speed or 7
    m.gen = m.gen + 1
    m.tK, m.tV, m.rK, m.rV, m.fK, m.fV = nil, nil, nil, nil, nil, nil
    local job = { m = m, cont = cont, from = from, to = to, speed = speed, done = done,
        mult = st.mult, min = st.min, water = math.max(1, speed / SWIM) * WATER_PREF,
        limit = limit, nodes = 0, ms = 0, who = Caller() }
    job.co = coroutine.create(Search)
    jobs[job] = true
    driver:Show()
    return function()
        if jobs[job] then Count(job, "cancelled") end
        job.cancelled = true
        jobs[job] = nil
    end
end

-- (pour /mmir trajet : y a-t-il une grille pour ce continent ?)
function Nav.Has(cont) return Map(cont) ~= nil end

-- /mmir sonde memoire : ce qui est gardé de la grille, par continent :
-- « 0 : étages / tuiles / terrains décodés » ; « 1 : - » sa grille pas chargée
function Nav.Stats()
    local parts = {}
    for cont = 0, 1 do
        local m = maps[cont]
        if m then
            local f, t, r = 0, 0, 0
            for _, v in pairs(m.floors) do if v then f = f + 1 end end
            for _, v in pairs(m.tiles) do if v then t = t + 1 end end
            for _, v in pairs(m.terrain) do if v then r = r + 1 end end
            parts[#parts + 1] = ("%d : %d / %d / %d"):format(cont, f, t, r)
        else
            parts[#parts + 1] = ("%d : %s"):format(cont, Nav.Loaded(cont) and "0" or "-")
        end
    end
    return table.concat(parts, ", ")
end

-- La grille du continent où tu es, préchargée hors combat un instant après ton
-- arrivée (le premier itinéraire ne l'attend pas) ; seulement si les
-- itinéraires et leur terrain sont allumés. (2.7.1) Jamais sur la carte
-- ouverte : le jeu lit le fichier d'un coup, l'image s'arrêterait ; elle
-- attend que la carte se ferme. Un itinéraire demandé entre-temps la charge
-- tout de suite, comme avant : le chemin d'abord.
local preloadToken = 0
local preloadWaits = false      -- (la carte était ouverte : à sa fermeture)
local function Preload(token)
    if token ~= preloadToken then return end
    if InCombatLockdown() then
        C_Timer.After(PRELOAD_AFTER, function() Preload(token) end)
        return
    end
    if ns.MapShown and ns.MapShown() then
        preloadWaits = true
        return
    end
    local o = ns.db and ns.db.options
    if not (o and o.travel) then return end
    local Pl = ns.TravelPlanner
    local here = Pl and Pl.PlayerPoint and Pl.PlayerPoint()
    if here and NAV_ADDONS[here.cont] then Map(here.cont) end
end

local preloader = CreateFrame("Frame")
preloader:RegisterEvent("PLAYER_ENTERING_WORLD")
preloader:RegisterEvent("ZONE_CHANGED_NEW_AREA")
preloader:SetScript("OnEvent", function()
    if ns.Conflict and ns.Conflict() then return end
    preloadToken = preloadToken + 1
    local token = preloadToken
    preloadWaits = false
    C_Timer.After(PRELOAD_AFTER, function() Preload(token) end)
end)
ns.On("MAP_HIDE", function()
    if not preloadWaits then return end
    preloadWaits = false
    local token = preloadToken
    C_Timer.After(1, function() Preload(token) end)
end)

-- La case d'un point (ou la plus proche qui soit praticable) a-t-elle une
-- surface recouverte et une à ciel ouvert ? (une apparition y est visée
-- dessous ; le joueur peut choisir l'autre)
function Nav.Stack(cont, x, y)
    local m = Map(cont)
    if not (m and m.hasTerrain) then return false end
    local gx, gy = CellOf(m, x, y)
    local tx, ty, _, list = Snap(m, gx, gy, "ground")
    return tx and Stacked(m, tx, ty, list) or false
end

-- Le terrain d'un point (pour /mmir sonde terrain) : la case, et pour chacune
-- de ses surfaces { layer, kind (1 sol, 2 eau), road, class (0 normal, 2 pente
-- douce, 3 pente raide, 4 intérieur, 5 intérieur de cité), covered (une autre
-- surface de la case est au moins 10 yd plus haut) } ; nil hors des données
function Nav.Terrain(cont, x, y)
    local m = Map(cont)
    if not m then return end
    local gx, gy = CellOf(m, x, y)
    if gx < 0 or gy < 0 or gx >= m.GX or gy >= m.GY then return end
    local out = { gx = gx, gy = gy }
    local id = (gx * m.GY + gy) * 64
    local base = Code(m, gx, gy)
    if Kind(base) ~= 0 then
        local _, road, class = Info(m, id)
        out[#out + 1] = { layer = 0, kind = Kind(base), road = road, class = class, covered = Covered(m, id) }
    end
    local f, lc = FloorsAt(m, gx, gy)
    local cell = f and f.cell[lc]
    if cell then
        local first = CellFirst(cell)
        for i = first, first + CellCount(cell) - 1 do
            out[#out + 1] = { layer = FLay(f, i), kind = FWat(f, i) and 2 or 1, road = FRoad(f, i), class = FCls(f, i),
                covered = FCov(f, i) }
        end
    end
    return out
end

-- (/mmir sonde processeur : son temps, pendant une mesure seulement ; Core.lua)
ns.MeterScript(driver, "OnUpdate", "Travel/Nav")
