-- vanta-crafting client: draws the benches, opens a bench's menu, runs the skill check and the progress bar.
-- Everything it shows comes from the server, and every choice is just a request the server checks again.

local benches = {}       -- [id] = { data, object }
local busy, menuOpen = false, false
local skillPromise = nil

local function ui(action, data) SendNUIMessage({ action = action, data = data }) end

-- ── Bench props ────────────────────────────────────────────────────────────

local function removeBench(id)
    local b = benches[id]
    if not b then return end
    if b.object and DoesEntityExist(b.object) then
        if Config.UseTarget then exports['vanta-target']:RemoveTargetEntity(b.object) end
        DeleteEntity(b.object)
    end
    benches[id] = nil
end

local openMenu, pickup

local function addBench(data)
    local entry = { data = data }
    benches[data.id] = entry
    if not data.prop then return end
    local def = Config.Benches[data.bench]
    local model = def and Util.LoadModel(def.object)
    if not model then return end
    -- a local prop (not networked): nobody can move or delete another player's bench
    local obj = CreateObject(model, data.coords.x, data.coords.y, data.coords.z, false, false, false)
    SetEntityHeading(obj, data.heading or 0.0)
    PlaceObjectOnGroundProperly(obj)
    FreezeEntityPosition(obj, true)
    SetModelAsNoLongerNeeded(model)
    entry.object = obj
    if Config.UseTarget then
        exports['vanta-target']:AddTargetEntity(obj, {
            options = {
                { icon = 'fas fa-tools', label = Lang:t('menu.open'), action = function() openMenu(data.id) end },
                { icon = 'fas fa-hand-rock', label = Lang:t('menu.pickup'), action = function() pickup(data.id) end,
                    canInteract = function() return benches[data.id] and benches[data.id].data.mine == true end },
            },
            distance = 2.5,
        })
    end
end

local function refresh()
    local list = Core.Functions.TriggerCallback('vanta-crafting:server:Benches') or {}
    local seen = {}
    for _, data in ipairs(list) do
        seen[data.id] = true
        local old = benches[data.id]
        if old and old.data.bench == data.bench and #(vector3(old.data.coords.x, old.data.coords.y, old.data.coords.z) - vector3(data.coords.x, data.coords.y, data.coords.z)) < 0.01 then
            old.data = data
        else
            removeBench(data.id)
            addBench(data)
        end
    end
    for id in pairs(benches) do if not seen[id] then removeBench(id) end end
end

local function clearAll() for id in pairs(benches) do removeBench(id) end end

local function start()
    if Config.UseTarget then while GetResourceState('vanta-target') ~= 'started' do Wait(100) end end
    refresh()
end

RegisterNetEvent('Vanta:Client:OnPlayerLoaded', function() CreateThread(start) end)
RegisterNetEvent('Vanta:Client:OnPlayerUnload', clearAll)
RegisterNetEvent('vanta-crafting:client:Changed', function()
    if LocalPlayer.state.isLoggedIn then refresh() end
end)
CreateThread(function()
    if LocalPlayer.state.isLoggedIn then start() end -- resource restarted while playing
end)

-- ── Skill check ────────────────────────────────────────────────────────────

local function skillCheck(difficulty)
    skillPromise = promise.new()
    SetNuiFocus(true, false)
    ui('skill', { difficulty = difficulty })
    local ok = Citizen.Await(skillPromise)
    SetNuiFocus(false, false)
    skillPromise = nil
    return ok
end

RegisterNUICallback('skillDone', function(data, cb)
    cb('ok')
    if skillPromise then skillPromise:resolve(type(data) == 'table' and data.success == true) end
end)

-- ── Crafting ───────────────────────────────────────────────────────────────

local function craft(id, index, amount)
    if busy then return Core.Functions.Notify(Lang:t('error.busy'), 'error') end
    local job = Core.Functions.TriggerCallback('vanta-crafting:server:Start', id, index, amount)
    if not job then return end -- the server said why
    busy = true
    local started = GetGameTimer()
    if job.skill and not skillCheck(job.skill) then
        TriggerServerEvent('vanta-crafting:server:Finish', false)
        busy = false
        return
    end
    -- the bar runs for whatever is left of the server's time (plus a little, so we never finish early)
    local left = math.max(0, job.duration - (GetGameTimer() - started)) + 150
    Util.Progress({
        name = 'vanta_crafting',
        label = Lang:t('progress.crafting', { amount = job.amount, item = job.label }),
        duration = left,
        disableMovement = true,
        disableCarMovement = true,
        anim = { dict = 'mini@repair', clip = 'fixing_a_player', flags = 16 },
    }, function()
        TriggerServerEvent('vanta-crafting:server:Finish', true)
        busy = false
    end, function()
        TriggerServerEvent('vanta-crafting:server:Cancel')
        Core.Functions.Notify(Lang:t('error.cancelled'), 'error')
        busy = false
    end)
end

local function closeMenu()
    menuOpen = false
    SetNuiFocus(false, false)
    ui('close')
end

openMenu = function(id)
    if menuOpen or busy then return end
    local data = Core.Functions.TriggerCallback('vanta-crafting:server:Menu', id)
    if not data then return end
    menuOpen = true
    SetNuiFocus(true, true)
    ui('open', data)
end

pickup = function(id)
    if busy then return end
    TriggerServerEvent('vanta-crafting:server:Pickup', id)
end

RegisterNUICallback('craft', function(data, cb)
    cb('ok')
    if not menuOpen or type(data) ~= 'table' then return end
    closeMenu()
    CreateThread(function() craft(data.id, tonumber(data.index), tonumber(data.amount)) end)
end)

RegisterNUICallback('close', function(_, cb) closeMenu() cb('ok') end)
RegisterNUICallback('vantaAccent', function(_, cb) cb({ accent = exports['vanta-core']:GetUIAccent() }) end)

-- ── [E] prompt (when vanta-target is off) ──────────────────────────────────

if not Config.UseTarget then
    CreateThread(function()
        local shown = nil
        while true do
            local wait = 500
            local here = GetEntityCoords(PlayerPedId())
            local near, nearDist = nil, 2.0
            for _, b in pairs(benches) do
                local d = #(here - vector3(b.data.coords.x, b.data.coords.y, b.data.coords.z))
                if d < nearDist then near, nearDist = b, d end
            end
            if busy then
                shown = nil -- the progress bar uses the same text slot
            elseif near and not menuOpen then
                wait = 0
                local text = Lang:t('prompt.open') .. (near.data.mine and Lang:t('prompt.pickup') or '')
                if shown ~= text then
                    shown = text
                    exports['vanta-core']:DrawText(text, 'left')
                end
                if IsControlJustPressed(0, 38) then openMenu(near.data.id) end                     -- E
                if near.data.mine and IsControlJustPressed(0, 47) then pickup(near.data.id) end    -- G
            elseif shown then
                shown = nil
                exports['vanta-core']:HideText()
            end
            Wait(wait)
        end
    end)
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    clearAll()
    if menuOpen or skillPromise then SetNuiFocus(false, false) end
end)
