-- Run with Lua 5.1 from the repository root: Auto Greed Green Items (NaowhForever_QoL/Loot/AutoGreed.lua) rolls Greed on
-- the green items a dungeon drops, a frame after the roll starts so the game's popup is up to be closed. Every other
-- roll is left to the player, and while off it builds no frame and hears no event.
local settings = { enabled = true, autoGreed = false, lootBindConfirm = false }
local listeners, frames, pending, rolled = {}, {}, {}, {}
local items, bis = {}, {}
local zone = "party"
local applyHook

local S = {}
function S.Get(key) return settings[key] end
function S.Set(key, value)
    settings[key] = value
    for _, fn in ipairs(listeners) do fn(key, value) end
end
function S.OnChange(fn) listeners[#listeners + 1] = fn end

local ns = {
    QoLSettings = S,
    OnApply = function(fn) applyHook = fn end,
    OnBisLists = function(id) return bis[id] == true end,
    Shared = { Items = { IDFrom = function(link) return tonumber(link:match("item:(%d+)")) end } },
}

local env = setmetatable({
    NaowhForever = ns,
    Enum = { ItemQuality = { Uncommon = 2 } },
    CreateFrame = function()
        local f = { events = {} }
        function f:RegisterEvent(event) self.events[event] = true end
        function f:UnregisterAllEvents() self.events = {} end
        function f:SetScript(_, fn) self.handler = fn end
        frames[#frames + 1] = f
        return f
    end,
    C_Timer = { After = function(_, fn) pending[#pending + 1] = fn end },
    IsInInstance = function() return zone ~= "none", zone end,
    GetLootRollItemInfo = function(rollID)
        local item = items[rollID]
        if not item then return nil end
        return 1, "Item", 1, item.quality, item.bop or false, true, item.greed ~= false
    end,
    GetLootRollItemLink = function(rollID) return items[rollID] and "|Hitem:" .. items[rollID].id .. "|h[Item]|h" end,
    RollOnLoot = function(rollID, rollType) rolled[#rolled + 1] = rollID .. ":" .. rollType end,
}, { __index = _G })
env._G = env
local chunk = assert(loadfile("NaowhForever_QoL/Loot/AutoGreed.lua"))
setfenv(chunk, env)
chunk()

local function NextFrame()
    local due = pending
    pending = {}
    for _, fn in ipairs(due) do fn() end
end

local function Start(rollID, item)
    items[rollID] = item
    local events = frames[1]
    if events and events.events.START_LOOT_ROLL then events.handler(events, "START_LOOT_ROLL", rollID, 60000) end
end

local count = 0
local function Case(name, fn)
    rolled, pending, items, bis, zone = {}, {}, {}, {}, "party"
    fn()
    count = count + 1
    print("PASS " .. name)
end

local GREEN, BLUE = 2, 3

Case("off by default: no frame and no event", function()
    applyHook()
    assert(#frames == 0)
end)
S.Set("autoGreed", true)
Case("a green item in a dungeon gets Greed, a frame after its roll starts", function()
    Start(1, { id = 100, quality = GREEN })
    assert(#rolled == 0, "the popup opens first")
    NextFrame()
    assert(#rolled == 1 and rolled[1] == "1:2", rolled[1])
end)
Case("every green item dropping at once is rolled, in order", function()
    for rollID = 1, 6 do Start(rollID, { id = 100 + rollID, quality = GREEN }) end
    NextFrame()
    assert(table.concat(rolled, " ") == "1:2 2:2 3:2 4:2 5:2 6:2", table.concat(rolled, " "))
end)
Case("other qualities, and a green item you cannot Greed, are left to you", function()
    Start(1, { id = 100, quality = BLUE })
    Start(2, { id = 101, quality = 1 })
    Start(3, { id = 102, quality = GREEN, greed = false })
    NextFrame()
    assert(#rolled == 0)
end)
Case("raids and the open world are left to you", function()
    for _, where in ipairs({ "raid", "none", "pvp" }) do
        zone = where
        Start(1, { id = 100, quality = GREEN })
    end
    NextFrame()
    assert(#rolled == 0)
end)
Case("an item on your BiS lists is left to you, also with BiS missing", function()
    bis[100] = true
    Start(1, { id = 100, quality = GREEN })
    NextFrame()
    assert(#rolled == 0)
    local OnBisLists = ns.OnBisLists
    ns.OnBisLists = nil
    Start(2, { id = 101, quality = GREEN })
    NextFrame()
    ns.OnBisLists = OnBisLists
    assert(#rolled == 1 and rolled[1] == "2:2")
end)
Case("a Bind on Pickup item asks to confirm, so it needs that prompt skipped", function()
    Start(1, { id = 100, quality = GREEN, bop = true })
    NextFrame()
    assert(#rolled == 0)
    S.Set("lootBindConfirm", true)
    Start(2, { id = 100, quality = GREEN, bop = true })
    NextFrame()
    S.Set("lootBindConfirm", false)
    assert(#rolled == 1 and rolled[1] == "2:2")
end)
Case("a roll gone by the next frame is not rolled on", function()
    Start(1, { id = 100, quality = GREEN })
    items[1] = nil
    NextFrame()
    assert(#rolled == 0)
end)
Case("off again, or the module off, drops the event", function()
    S.Set("autoGreed", false)
    assert(next(frames[1].events) == nil)
    S.Set("autoGreed", true)
    assert(frames[1].events.START_LOOT_ROLL and #frames == 1)
    S.Set("enabled", false)
    assert(next(frames[1].events) == nil)
end)
print(count .. " auto greed regressions passed")
