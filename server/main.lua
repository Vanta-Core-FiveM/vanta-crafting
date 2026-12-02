-- vanta-crafting server. Recipes, benches, timing and reputation all live here. A client can only ask to see
-- a bench's recipes, start one (by its number, with an amount) and say when its progress bar is done; the
-- server checks the bench is next to the player, the reputation and the materials, picks how long it takes,
-- and only then takes the materials and gives the item.

Core = exports['vanta-core']:GetCoreObject()

local Crafting = {}
VantaCrafting = Crafting -- for the tests

local placed = {}     -- [id] = { id, bench, coords, heading, owner = citizenid }
local nextId = 1
local pending = {}    -- [src] = { id, bench, index, amount, startedAt, duration, skill }
local lastStart = {}  -- [src] = ms
local KVP = 'vanta-crafting:benches'

local function now() return GetGameTimer() end

local function notify(src, key, kind, subs)
    Core.Functions.Notify(src, Lang:t(key, subs), kind or 'primary')
end

local function inventory()
    return Core.Config.Integrations and Core.Config.Integrations.Inventory or 'vanta-inventory'
end

local function itemLabel(name)
    local item = Core.Shared.Items[name]
    return item and item.label or name
end

-- How many of an item the player has, over all their slots
local function count(src, item)
    local ok, n = pcall(function() return exports[inventory()]:GetItemCount(src, item) end)
    return ok and tonumber(n) or 0
end

local function removeItem(src, item, amount)
    local ok, done = pcall(function() return exports[inventory()]:RemoveItem(src, item, amount, false, 'vanta-crafting') end)
    if ok and done then TriggerClientEvent('vanta-inventory:client:ItemBox', src, Core.Shared.Items[item], 'remove') end
    return ok and done == true
end

local function addItem(src, item, amount)
    local ok, done = pcall(function() return exports[inventory()]:AddItem(src, item, amount, false, false, 'vanta-crafting') end)
    if ok and done then TriggerClientEvent('vanta-inventory:client:ItemBox', src, Core.Shared.Items[item], 'add') end
    return ok and done == true
end

local function citizenid(src)
    local Player = Core.Functions.GetPlayer(src)
    return Player and Player.PlayerData.citizenid, Player
end

local function jobAllowed(Player, job)
    if not job then return true end
    local mine = Player.PlayerData.job and Player.PlayerData.job.name
    if type(job) == 'string' then return mine == job end
    for _, name in ipairs(job) do if name == mine then return true end end
    return false
end

-- ── Benches ────────────────────────────────────────────────────────────────

local function save()
    if not Config.SaveBenches then return end
    local list = {}
    for _, b in pairs(placed) do
        list[#list + 1] = { bench = b.bench, x = b.coords.x, y = b.coords.y, z = b.coords.z, heading = b.heading, owner = b.owner }
    end
    SetResourceKvp(KVP, json.encode(list))
end

local function load()
    if not Config.SaveBenches then return end
    local raw = GetResourceKvpString(KVP)
    if not raw then return end
    local ok, list = pcall(json.decode, raw)
    if not ok or type(list) ~= 'table' then return end
    for _, b in ipairs(list) do
        if Config.Benches[b.bench] then
            placed[nextId] = { id = nextId, bench = b.bench, coords = vector3(b.x, b.y, b.z), heading = b.heading, owner = b.owner }
            nextId = nextId + 1
        end
    end
end

--- A bench by id ('loc:N' for a fixed one, a number for a placed one), if src is close enough to use it.
function Crafting.Bench(src, id)
    local bench
    if type(id) == 'string' and id:sub(1, 4) == 'loc:' then
        local loc = Config.Locations[tonumber(id:sub(5))]
        if loc then bench = { id = id, bench = loc.bench, coords = vector3(loc.coords.x, loc.coords.y, loc.coords.z), job = loc.job } end
    else
        bench = placed[tonumber(id)]
    end
    if not bench or not Config.Benches[bench.bench] then return nil end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or #(GetEntityCoords(ped) - bench.coords) > Config.UseDistance then return nil end
    return bench
end

--- Every bench, for the client to draw. `mine` says which ones this player can pick up.
function Crafting.List(src)
    local cid = citizenid(src)
    local list = {}
    for i, loc in ipairs(Config.Locations) do
        list[#list + 1] = { id = 'loc:' .. i, bench = loc.bench, coords = loc.coords, heading = loc.coords.w or 0.0, prop = loc.prop ~= false }
    end
    for _, b in pairs(placed) do
        list[#list + 1] = { id = b.id, bench = b.bench, coords = b.coords, heading = b.heading, prop = true, mine = cid ~= nil and b.owner == cid }
    end
    return list
end

local function changed() TriggerClientEvent('vanta-crafting:client:Changed', -1) end

--- Using a bench item puts it down in front of the player (the server works out where).
function Crafting.Place(src, bench)
    local def = Config.Benches[bench]
    local cid = citizenid(src)
    if not def or not cid then return false end
    local mine = 0
    for _, b in pairs(placed) do if b.owner == cid then mine = mine + 1 end end
    if mine >= Config.MaxPlacedBenches then notify(src, 'error.bench_limit', 'error') return false end
    local ped = GetPlayerPed(src)
    if GetVehiclePedIsIn(ped, false) ~= 0 then notify(src, 'error.in_vehicle', 'error') return false end
    if count(src, bench) < 1 or not removeItem(src, bench, 1) then return false end
    local pos, heading = GetEntityCoords(ped), GetEntityHeading(ped)
    local r = math.rad(heading)
    local id = nextId
    nextId = nextId + 1
    -- one metre in front of the player, on the ground (the ped's position is about a metre up)
    placed[id] = { id = id, bench = bench, coords = vector3(pos.x - math.sin(r), pos.y + math.cos(r), pos.z - 1.0), heading = (heading - 90.0) % 360.0, owner = cid }
    save()
    changed()
    notify(src, 'success.placed', 'success')
    return id
end

--- The owner (or an admin) picks a placed bench back up.
function Crafting.Pickup(src, id)
    local bench = Crafting.Bench(src, id)
    if not bench or not bench.owner then return false end
    if bench.owner ~= citizenid(src) and not Core.Functions.HasPermission(src, { 'god', 'admin' }) then
        notify(src, 'error.not_yours', 'error')
        return false
    end
    placed[bench.id] = nil -- removed first, so two pickups at once can't both give the item
    if not addItem(src, bench.bench, 1) then
        placed[bench.id] = bench
        notify(src, 'error.no_space', 'error')
        return false
    end
    save()
    changed()
    notify(src, 'success.picked_up', 'success')
    return true
end

-- ── Recipes ────────────────────────────────────────────────────────────────

-- Materials for `amount` crafts, with repeated lines added together
local function needs(recipe, amount)
    local list = {}
    for _, ing in ipairs(recipe.requiredItems or {}) do
        list[ing.item] = (list[ing.item] or 0) + ing.amount * amount
    end
    return list
end

local function rep(Player, def)
    return Player.Functions.GetRep(def.xpType or 'craftingrep') or 0
end

--- What the bench's menu shows: every recipe, what it needs, what the player has and whether it's unlocked.
function Crafting.Menu(src, id)
    local bench = Crafting.Bench(src, id)
    if not bench then notify(src, 'error.too_far', 'error') return nil end
    local Player = Core.Functions.GetPlayer(src)
    if not Player then return nil end
    if not jobAllowed(Player, bench.job) then notify(src, 'error.wrong_job', 'error') return nil end
    local def = Config.Benches[bench.bench]
    local have = rep(Player, def)
    local recipes = {}
    for i, recipe in ipairs(def.recipes) do
        local item = Core.Shared.Items[recipe.item] or {}
        local ingredients, can = {}, have >= (recipe.xpRequired or 0)
        for _, ing in ipairs(recipe.requiredItems or {}) do
            local n = count(src, ing.item)
            ingredients[#ingredients + 1] = { label = itemLabel(ing.item), amount = ing.amount, have = n }
            if n < ing.amount then can = false end
        end
        recipes[#recipes + 1] = {
            index = i, label = item.label or recipe.item, image = item.image, makes = recipe.amount or 1,
            xpRequired = recipe.xpRequired or 0, locked = have < (recipe.xpRequired or 0), can = can, ingredients = ingredients,
        }
    end
    return { id = bench.id, title = def.label or Lang:t('menu.header'), rep = have, maxAmount = Config.MaxAmount, imagePath = Config.ImageBasePath, recipes = recipes }
end

--- Starts crafting. Returns { duration, skill, label, amount } or nil (with a notification saying why).
function Crafting.Start(src, id, index, amount)
    if pending[src] then notify(src, 'error.busy', 'error') return nil end
    local t = now()
    if lastStart[src] and t - lastStart[src] < 1000 then return nil end
    lastStart[src] = t
    local bench = Crafting.Bench(src, id)
    if not bench then notify(src, 'error.too_far', 'error') return nil end
    local Player = Core.Functions.GetPlayer(src)
    if not Player or not jobAllowed(Player, bench.job) then return nil end
    local def = Config.Benches[bench.bench]
    local recipe = def.recipes[tonumber(index) or 0]
    if not recipe then return nil end
    amount = tonumber(amount)
    if not amount or amount ~= math.floor(amount) or amount < 1 or amount > Config.MaxAmount then
        notify(src, 'error.invalid_amount', 'error', { max = Config.MaxAmount })
        return nil
    end
    if rep(Player, def) < (recipe.xpRequired or 0) then
        notify(src, 'error.locked', 'error', { xp = recipe.xpRequired })
        return nil
    end
    for item, total in pairs(needs(recipe, amount)) do
        if count(src, item) < total then notify(src, 'error.not_enough', 'error') return nil end
    end
    local duration = 0
    for _ = 1, amount do duration = duration + math.random(Config.CraftTime.min, Config.CraftTime.max) end
    pending[src] = { id = bench.id, bench = bench.bench, index = tonumber(index), amount = amount, startedAt = t, duration = duration, skill = Config.SkillCheck and true or false }
    return { duration = duration, skill = Config.SkillCheck or false, label = itemLabel(recipe.item), amount = amount }
end

-- A failed skill check: the server picks one material and how much of it is lost
local function loseSome(src, recipe)
    local list = recipe.requiredItems or {}
    if not Config.FailLoss or #list == 0 then return end
    local ing = list[math.random(#list)]
    local lost = math.min(math.random(1, ing.amount), count(src, ing.item))
    if lost > 0 and removeItem(src, ing.item, lost) then
        notify(src, 'error.failed', 'error', { amount = lost, item = itemLabel(ing.item) })
    end
end

local function craft(src, def, recipe, amount)
    local list = needs(recipe, amount)
    for item, total in pairs(list) do
        if count(src, item) < total then notify(src, 'error.not_enough', 'error') return false end
    end
    local taken = {}
    for item, total in pairs(list) do
        if not removeItem(src, item, total) then
            for back, n in pairs(taken) do addItem(src, back, n) end -- put back what was already taken
            notify(src, 'error.not_enough', 'error')
            return false
        end
        taken[item] = total
    end
    local made = (recipe.amount or 1) * amount
    if not addItem(src, recipe.item, made) then
        for back, n in pairs(taken) do addItem(src, back, n) end -- no room: give the materials back
        notify(src, 'error.no_space', 'error')
        return false
    end
    notify(src, 'success.crafted', 'success', { amount = made, item = itemLabel(recipe.item) })
    local gain = (recipe.xpGain or 0) * amount
    if gain > 0 then
        local Player = Core.Functions.GetPlayer(src)
        Player.Functions.AddRep(def.xpType or 'craftingrep', gain)
        notify(src, 'success.xp', 'success', { amount = gain, type = def.label or def.xpType })
    end
    return true
end

--- Finishes crafting: only after the server's time has passed, still at the bench.
function Crafting.Finish(src, success)
    local p = pending[src]
    pending[src] = nil
    if not p then return false end
    local def = Config.Benches[p.bench]
    local recipe = def.recipes[p.index]
    if success ~= true then
        if p.skill then loseSome(src, recipe) end
        return false
    end
    if now() - p.startedAt < p.duration - 300 then return false end -- too soon: the client skipped the wait
    if not Crafting.Bench(src, p.id) then notify(src, 'error.too_far', 'error') return false end
    return craft(src, def, recipe, p.amount)
end

function Crafting.Cancel(src) pending[src] = nil end

-- ── Events ─────────────────────────────────────────────────────────────────

Core.Functions.CreateCallback('vanta-crafting:server:Benches', function(source, cb) cb(Crafting.List(source)) end)
Core.Functions.CreateCallback('vanta-crafting:server:Menu', function(source, cb, id) cb(Crafting.Menu(source, id)) end)
Core.Functions.CreateCallback('vanta-crafting:server:Start', function(source, cb, id, index, amount)
    cb(Crafting.Start(source, id, index, amount))
end)
RegisterNetEvent('vanta-crafting:server:Finish', function(success) Crafting.Finish(source, success) end)
RegisterNetEvent('vanta-crafting:server:Cancel', function() Crafting.Cancel(source) end)
RegisterNetEvent('vanta-crafting:server:Pickup', function(id) Crafting.Pickup(source, id) end)

for bench in pairs(Config.Benches) do
    Core.Functions.CreateUseableItem(bench, function(source) Crafting.Place(source, bench) end)
end

AddEventHandler('playerDropped', function()
    pending[source], lastStart[source] = nil, nil
end)

load()
