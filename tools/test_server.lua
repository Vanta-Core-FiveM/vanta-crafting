-- Tests for vanta-crafting's server, run with stock Lua 5.4 against fake natives and a fake Vanta Core.
-- Usage (from the repo root): lua tools/test_server.lua
local failures, passes = 0, 0
local realPrint = print
local function check(name, cond, detail)
    if cond then passes = passes + 1 else
        failures = failures + 1
        realPrint('FAIL ' .. name .. (detail ~= nil and (': ' .. tostring(detail)) or ''))
    end
end
print = function() end

local function loadFile(path)
    local f = assert(io.open(path, 'rb'))
    local src = f:read('a'):gsub('`([^`\n]*)`', "joaat('%1')"):gsub('([%w_%.%[%]\'"]+)%s*([%+%-%*/])=%s*', '%1 = %1 %2 ')
    f:close()
    assert(load(src, '@' .. path, 't', _G))()
end

-- ── natives ──
local V = {}
V.__sub = function(a, b) return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }, V) end
V.__len = function(v) return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
function vector4(x, y, z, w) return setmetatable({ x = x, y = y, z = z, w = w }, V) end
function joaat(s) local h = 0 for i = 1, #s do h = (h * 31 + s:lower():byte(i)) % 4294967296 end return h end
local now = 0
function GetGameTimer() return now end
function GetConvar(_, d) return d end
function GetResourceState() return 'started' end
local rolls = {}
math.random = function(a, b)
    if a and b then return a end                       -- times and amounts: the minimum
    if a then return table.remove(rolls, 1) or 1 end   -- which material: the first unless told
    return 0.0
end

local peds = {}  -- [src] = { coords, heading, vehicle }
function GetPlayerPed(src) return peds[src] and src + 1000 or 0 end
function GetEntityCoords(ped) return peds[ped - 1000].coords end
function GetEntityHeading(ped) return peds[ped - 1000].heading or 0.0 end
function GetVehiclePedIsIn(ped) return peds[ped - 1000].vehicle or 0 end

local kvp = {}
function SetResourceKvp(k, v) kvp[k] = v end
function GetResourceKvpString(k) return kvp[k] end
local stored = {}
json = {
    encode = function(t) stored[#stored + 1] = t return 'J' .. #stored end,
    decode = function(s) return stored[tonumber(s:sub(2))] end,
}

local sent = {}
function TriggerClientEvent(name, target, ...) sent[#sent + 1] = { name = name, target = target, args = { ... } } end
local net = {}
function RegisterNetEvent(name, fn) net[name] = fn end
function AddEventHandler() end

-- ── fake core and inventory ──
local players, callbacks, notes, useable, aces = {}, {}, {}, {}, {}
local items, full = {}, {}
local inventory = {
    GetItemCount = function(_, src, name) return (items[src] or {})[name] or 0 end,
    RemoveItem = function(_, src, name, n)
        if ((items[src] or {})[name] or 0) < n then return false end
        items[src][name] = items[src][name] - n
        return true
    end,
    AddItem = function(_, src, name, n)
        if full[src] == name then return false end
        items[src][name] = (items[src][name] or 0) + n
        return true
    end,
}
local Core = {
    Functions = {}, Config = { Integrations = { Inventory = 'vanta-inventory' } },
    Shared = { Items = setmetatable({}, { __index = function(_, k) return { name = k, label = 'L_' .. k, image = k .. '.png' } end }) },
}
function Core.Functions.GetPlayer(id) return players[id] end
function Core.Functions.Notify(id, text, kind) notes[#notes + 1] = { id = id, text = text, kind = kind } end
function Core.Functions.CreateCallback(name, fn) callbacks[name] = fn end
function Core.Functions.CreateUseableItem(name, fn) useable[name] = fn end
function Core.Functions.HasPermission(id, perm)
    for _, p in ipairs(type(perm) == 'table' and perm or { perm }) do if aces[id] and aces[id][p] then return true end end
    return false
end
exports = setmetatable({}, {
    __call = function() end,
    __index = function(_, name)
        if name == 'vanta-core' then return { GetCoreObject = function() return Core end } end
        if name == 'vanta-inventory' then return inventory end
    end,
})

local function join(id, pos, job)
    peds[id] = { coords = pos, heading = 0.0 }
    local p = { PlayerData = { citizenid = 'C' .. id, metadata = { rep = {} }, job = { name = job or 'unemployed' } }, Functions = {} }
    function p.Functions.GetRep(k) return p.PlayerData.metadata.rep[k] or 0 end
    function p.Functions.AddRep(k, n) p.PlayerData.metadata.rep[k] = (p.PlayerData.metadata.rep[k] or 0) + n end
    players[id] = p
    items[id] = {}
    return p
end

local function cb(name, src, ...)
    local r
    callbacks[name](src, function(v) r = v end, ...)
    return r
end
local function from(src, name, ...) _G.source = src net[name](...) _G.source = nil end
local function lastNote(id) for i = #notes, 1, -1 do if notes[i].id == id then return notes[i] end end end
local function noted(id, key, subs) local n = lastNote(id) return n ~= nil and n.text == Lang:t(key, subs) end

loadFile('../vanta-core/shared/locale.lua')
loadFile('locales/en.lua')
loadFile('config.lua')
Config.Locations = { { bench = 'item_bench', coords = vector4(100, 0, 0, 90.0), job = 'mechanic' } }
Config.SkillCheck = 'easy'
loadFile('server/main.lua')
local C = VantaCrafting

local A = join(1, vector3(0, 0, 1))
A.PlayerData.metadata.rep.craftingrep = 5
local B = join(2, vector3(0.5, 0, 1))
local M = join(3, vector3(100, 1, 1), 'mechanic')
join(4, vector3(101, 0, 1))

-- ── the old holes ──
check('no event hands out free workbenches (qb\'s addCraftingTable gave one to anyone who asked)',
    net['qb-crafting:server:addCraftingTable'] == nil and net['qb-crafting:server:receiveItem'] == nil and net['qb-crafting:server:removeMaterials'] == nil)
check('crafting needs a bench next to you (qb crafted anywhere)', cb('vanta-crafting:server:Start', 1, 999, 1, 1) == nil and noted(1, 'error.too_far'))

-- ── placing a bench ──
useable.item_bench(1)
check('you need the bench item to put one down', #C.List(1) == 1)
items[1].item_bench = 1
peds[1].vehicle = 5
useable.item_bench(1)
check('not from a vehicle', items[1].item_bench == 1 and noted(1, 'error.in_vehicle'))
peds[1].vehicle = nil
useable.item_bench(1)
local list = C.List(1)
local mine
for _, b in ipairs(list) do if b.mine then mine = b end end
check('using the item places a bench in front of you and takes the item', mine and items[1].item_bench == 0)
check('the server works out where (a metre in front, on the ground)', mine and math.abs(mine.coords.y - 1) < 0.01 and math.abs(mine.coords.z) < 0.01)
check('other players see it but not as theirs', (function() for _, b in ipairs(C.List(2)) do if b.id == mine.id then return not b.mine end end end)())
items[1].item_bench = 1
useable.item_bench(1)
check('one bench out at a time', items[1].item_bench == 1 and noted(1, 'error.bench_limit'))
local id = mine.id

-- ── the menu ──
local menu = cb('vanta-crafting:server:Menu', 1, id)
check('the menu lists the bench\'s recipes from server config', menu and #menu.recipes == #Config.Benches.item_bench.recipes)
check('with what you have', menu.recipes[1].ingredients[1].have == 0 and menu.recipes[1].can == false)
check('and which ones need more reputation', menu.recipes[5].locked == true and menu.recipes[1].locked == false)
check('no menu from far away', cb('vanta-crafting:server:Menu', 4, id) == nil)

-- ── crafting ──
local r1 = Config.Benches.item_bench.recipes[1] -- lockpick: 22 metalscrap, 32 plastic
now = now + 2000
check('no materials, no crafting', cb('vanta-crafting:server:Start', 1, id, 1, 1) == nil and noted(1, 'error.not_enough'))
items[1].metalscrap, items[1].plastic = 100, 100
for _, bad in ipairs({ 0, -1, 1.5, 1000, 'x' }) do
    now = now + 2000
    check('amount ' .. tostring(bad) .. ' is refused', cb('vanta-crafting:server:Start', 1, id, 1, bad) == nil)
end
now = now + 2000
check('a recipe that doesn\'t exist is refused', cb('vanta-crafting:server:Start', 1, id, 99, 1) == nil)
now = now + 2000
check('materials for 2 but asking for 5 is refused', cb('vanta-crafting:server:Start', 1, id, 1, 5) == nil)
now = now + 2000
local job = cb('vanta-crafting:server:Start', 1, id, 1, 2)
check('the server picks the time', job and job.duration == 2 * Config.CraftTime.min and job.skill == 'easy')
check('one craft at a time', cb('vanta-crafting:server:Start', 1, id, 1, 1) == nil)
now = now + 1000
from(1, 'vanta-crafting:server:Finish', true)
check('finishing early gives nothing (qb trusted the client\'s progress bar)', (items[1].lockpick or 0) == 0 and items[1].metalscrap == 100)
now = now + 2000
cb('vanta-crafting:server:Start', 1, id, 1, 2)
now = now + job.duration
from(1, 'vanta-crafting:server:Finish', true)
check('after the time: materials taken', items[1].metalscrap == 100 - 2 * r1.requiredItems[1].amount and items[1].plastic == 100 - 2 * r1.requiredItems[2].amount)
check('and the item given', items[1].lockpick == 2)
check('reputation goes up by exactly xpGain x amount (qb added the whole total again)', A.PlayerData.metadata.rep.craftingrep == 5 + 2 * r1.xpGain)
from(1, 'vanta-crafting:server:Finish', true)
check('a second finish gives nothing more', items[1].lockpick == 2)

-- walking away
now = now + 2000
cb('vanta-crafting:server:Start', 1, id, 1, 1)
peds[1].coords = vector3(30, 0, 1)
now = now + 10000
from(1, 'vanta-crafting:server:Finish', true)
check('walking away from the bench before it\'s done gives nothing', items[1].lockpick == 2 and noted(1, 'error.too_far'))
peds[1].coords = vector3(0, 0, 1)

-- materials gone by the time it finishes
now = now + 2000
cb('vanta-crafting:server:Start', 1, id, 1, 1)
local plastic = items[1].plastic
items[1].plastic = 5
now = now + 10000
from(1, 'vanta-crafting:server:Finish', true)
check('materials dropped meanwhile: nothing taken, nothing given', items[1].lockpick == 2 and items[1].plastic == 5 and items[1].metalscrap == 56)
items[1].plastic = plastic

-- full pockets
now = now + 2000
cb('vanta-crafting:server:Start', 1, id, 1, 1)
full[1] = 'lockpick'
now = now + 10000
from(1, 'vanta-crafting:server:Finish', true)
full[1] = nil
check('no room for the result: the materials come back', items[1].lockpick == 2 and items[1].metalscrap == 56 and items[1].plastic == plastic)

-- reputation
now = now + 2000
items[1].iron, items[1].aluminum, items[1].electronickit = 100, 100, 10
check('a recipe above your reputation is refused (qb read the wrong metadata)', cb('vanta-crafting:server:Start', 1, id, 5, 1) == nil and noted(1, 'error.locked', { xp = 110 }))
A.PlayerData.metadata.rep.craftingrep = 500
now = now + 2000
items[1].plastic = 100
check('and allowed once you have it', cb('vanta-crafting:server:Start', 1, id, 5, 1) ~= nil)
items[1].plastic = plastic
from(1, 'vanta-crafting:server:Cancel')

-- the skill check
now = now + 2000
cb('vanta-crafting:server:Start', 1, id, 1, 1)
rolls = { 2 } -- the second material
from(1, 'vanta-crafting:server:Finish', false)
check('a failed skill check loses some of one material, picked by the server', items[1].plastic == plastic - 1 and items[1].metalscrap == 56)
now = now + 2000
cb('vanta-crafting:server:Start', 1, id, 1, 1)
from(1, 'vanta-crafting:server:Cancel')
check('cancelling loses nothing', items[1].plastic == plastic - 1)

-- someone else's bench
now = now + 2000
items[2].metalscrap, items[2].plastic = 22, 32
local j2 = cb('vanta-crafting:server:Start', 2, id, 1, 1)
now = now + j2.duration
from(2, 'vanta-crafting:server:Finish', true)
check('anyone next to a bench can craft at it', items[2].lockpick == 1)
from(2, 'vanta-crafting:server:Pickup', id)
check('but only the owner can pick it up', (items[2].item_bench or 0) == 0 and noted(2, 'error.not_yours'))

-- ── picking up ──
full[1] = 'item_bench'
from(1, 'vanta-crafting:server:Pickup', id)
full[1] = nil
check('pockets full: the bench stays', #C.List(1) == 2 and items[1].item_bench == 1)
from(1, 'vanta-crafting:server:Pickup', id)
from(1, 'vanta-crafting:server:Pickup', id)
check('picking up gives the item back once', items[1].item_bench == 2 and #C.List(1) == 1)
check('clients are told to redraw', (function() for _, s in ipairs(sent) do if s.name == 'vanta-crafting:client:Changed' and s.target == -1 then return true end end end)())

-- ── fixed benches ──
items[4].metalscrap, items[4].plastic, items[3].metalscrap, items[3].plastic = 22, 32, 22, 32
check('a job bench refuses other jobs', cb('vanta-crafting:server:Menu', 4, 'loc:1') == nil and noted(4, 'error.wrong_job'))
now = now + 2000
check('even when asked to craft directly', cb('vanta-crafting:server:Start', 4, 'loc:1', 1, 1) == nil)
now = now + 2000
local j3 = cb('vanta-crafting:server:Start', 3, 'loc:1', 1, 1)
now = now + j3.duration
from(3, 'vanta-crafting:server:Finish', true)
check('and works for that job', items[3].lockpick == 1)
from(3, 'vanta-crafting:server:Pickup', 'loc:1')
check('fixed benches can\'t be picked up', (items[3].item_bench or 0) == 0)

-- ── benches survive a restart ──
items[1].item_bench = 1
useable.item_bench(1)
loadFile('server/main.lua')
local found = 0
for _, b in ipairs(VantaCrafting.List(1)) do if b.mine then found = found + 1 end end
check('placed benches come back after a restart', found == 1)

-- ── the client files at least compile ──
for _, file in ipairs({ 'client/main.lua', 'lib/client.lua' }) do
    local f = assert(io.open(file, 'rb'))
    local src = f:read('a'):gsub('`([^`\n]*)`', "joaat('%1')")
    f:close()
    local fn, err = load(src, '@' .. file)
    check(file .. ' compiles', fn ~= nil, err)
end

-- ── every text key exists ──
for _, file in ipairs({ 'server/main.lua', 'client/main.lua' }) do
    local f = assert(io.open(file, 'rb'))
    local src = f:read('a')
    f:close()
    for key in src:gmatch("Lang:t%('([%w_%.]+)'") do
        check('English has ' .. key, Lang:t(key) ~= key)
    end
end

realPrint(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
