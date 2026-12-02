-- Run with Lua 5.1 from the repository root: Loot Rolls under Master Loot.
-- A group-loot drop shows the window at once; a master-looted drop no one rolls on never shows it,
-- and one someone in it picks Need, Greed or Pass on still does.
local NOTHING = function() end
local frames = {}
local method = 3
local history = {}

local function Frame()
    local f = { scripts = {}, events = {} }
    function f:SetScript(name, fn) self.scripts[name] = fn end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterAllEvents() self.events = {} end
    frames[#frames + 1] = f
    return f
end

local panel
local function TrackerPanel()
    panel = { shown = false, rows = {}, mover = { SetShown = NOTHING } }
    function panel:Show() self.shown = true end
    function panel:Hide() self.shown = false end
    function panel:IsShown() return self.shown end
    function panel:SetRows(rows) self.rows = rows return #rows end
    function panel:Fit() return false end
    panel.SetScale, panel.Place, panel.Paint, panel.SetTrackerWidth = NOTHING, NOTHING, NOTHING, NOTHING
    return panel
end

local settings = { enabled = true, lootRolls = true, lootRollsScale = 1 }
local S = { Get = function(k) return settings[k] end, Set = NOTHING }
local applied = {}
local ns = {
    THEME = { muted = {} },
    QoLSettings = S,
    UI = { AttachMover = NOTHING },
    L = function(s) return s end,
    OnApply = function(fn) applied[#applied + 1] = fn end,
    ShowUnlockMode = NOTHING,
    HideUnlockMode = NOTHING,
    Shared = {
        Parts = { TrackerPanel = TrackerPanel },
        Style = { TRACKER_W = 200, SCALE_RANGE = {}, PERCENT_SCALE = 1 },
        Settings = { Page = function() return { Card = NOTHING } end },
    },
}
local STATE = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 }
local env = setmetatable({
    NaowhForever = ns,
    CreateFrame = Frame,
    Enum = { EncounterLootDropRollState = STATE, LootMethod = { Masterlooter = 2, Group = 3 } },
    C_PartyInfo = { GetLootMethod = function() return method end },
    C_LootHistory = { GetSortedInfoForDrop = function(e, k) return history[e .. ":" .. k] end },
    C_Timer = { After = NOTHING },
    GetTime = function() return 0 end,
    issecretvalue = function() return false end,
    hooksecurefunc = NOTHING,
    CreateAtlasMarkup = function() return "" end,
    RAID_CLASS_COLORS = {},
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
}, { __index = _G })
env._G = env
local chunk = assert(loadfile("NaowhForever_QoL/Loot/LootRolls.lua"))
setfenv(chunk, env)
chunk()
for _, fn in ipairs(applied) do fn() end
local events
for _, f in ipairs(frames) do
    if f.events.LOOT_HISTORY_UPDATE_DROP then events = f end
end
assert(events, "Loot Rolls listens to the loot history while on")

local function Drop(key, ...)
    local rolls = {}
    for i, state in ipairs({ ... }) do rolls[i] = { playerName = "P" .. i, playerClass = "WARRIOR", state = state } end
    history["1:" .. key] = { itemHyperlink = "|Hitem:" .. key .. "|h[Item]|h", rollInfos = rolls, allPassed = false }
    events.scripts.OnEvent(events, "LOOT_HISTORY_UPDATE_DROP", 1, key)
end

local function Clear()
    events.scripts.OnEvent(events, "LOOT_HISTORY_CLEAR_HISTORY")
end

local count = 0
local function Case(name, fn) fn(); count = count + 1; print("PASS " .. name) end

Case("group loot: a new drop shows the window before anyone picks", function()
    method = 3
    Drop(1, STATE.NoRoll, STATE.NoRoll)
    assert(panel and panel.shown)
    Clear()
    assert(not panel.shown)
end)

Case("master loot: a drop no one rolls on never shows the window", function()
    method = 2
    Drop(2, STATE.NoRoll, STATE.NoRoll)
    Drop(2, STATE.NoRoll, STATE.NoRoll)
    Drop(3, STATE.NoRoll, STATE.NoRoll)
    assert(not (panel and panel.shown), "a master-looted drop kept the window open")
end)

Case("master loot: a drop someone picks on still shows", function()
    method = 2
    Drop(4, STATE.Greed, STATE.NoRoll)
    assert(panel and panel.shown)
    assert(#panel.rows == 1, "only the rolled drop is listed")
    Clear()
end)

print(count .. " loot-rolls checks passed")
