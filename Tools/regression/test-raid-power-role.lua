-- Run with Lua 5.1 from the repository root: Raid Tools' Encounter Power Bar and Raid Role Check. Off, neither
-- listens to anything; the bar shows on UNIT_POWER_BAR_SHOW in a raid, follows the power and hides on
-- UNIT_POWER_BAR_HIDE; the role check speaks once per zone-in to a raid and warns when the role is NONE.

local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local none = function() end

local function Fixture(settings)
    local saved, frames, printed, shown, sounds = {}, {}, {}, {}, {}
    for k, v in pairs(settings or {}) do saved[k] = v end
    local world = { instanceType = "raid", role = "DAMAGER", power = 40, max = 100 }
    local env = setmetatable({}, { __index = _G })
    env.C_AddOns = { DoesAddOnExist = function() return false end, GetAddOnEnableState = function() return 0 end }
    env.CreateFrame = function()
        local frame = { events = {} }
        function frame:RegisterEvent(event) self.events[event] = true end
        function frame:RegisterUnitEvent(event, unit) self.events[event] = unit end
        function frame:UnregisterEvent(event) self.events[event] = nil end
        function frame:UnregisterAllEvents() self.events = {} end
        function frame:SetScript(_, fn) self.script = fn end
        frames[#frames + 1] = frame
        return frame
    end
    env.Enum = { PowerType = { Alternate = 10 } }
    env.GetInstanceInfo = function() return "Hyjal Summit", world.instanceType end
    env.IsInInstance = function() return world.instanceType ~= "none", world.instanceType end
    env.IsInGroup = function() return true end
    env.GetUnitPowerBarInfo = function(unit) assert(unit == "player"); return world.bar end
    env.GetUnitPowerBarStrings = function() return "Corruption" end
    env.UnitPower = function(unit, kind) assert(unit == "player" and kind == 10); return world.power end
    env.UnitPowerMax = function(unit, kind) assert(unit == "player" and kind == 10); return world.max end
    env.UnitGroupRolesAssigned = function() return world.role end
    env.SOUNDKIT = { RAID_WARNING = 8959 }
    env.PlaySound = function(id) sounds[#sounds + 1] = id end
    local ns = { Print = function(msg) printed[#printed + 1] = msg end, OnApply = none,
        AccountSettings = function() return {} end }
    function ns.L(key, ...)
        if select("#", ...) > 0 then return key:format(...) end
        return key
    end
    ns.UI = { ModuleSettings = function(_, defaults)
        for k, v in pairs(defaults) do
            if saved[k] == nil then saved[k] = v end
        end
        return { Get = function(k) return saved[k] end, Set = function(k, v) saved[k] = v end }
    end }
    env.hooksecurefunc = function(t, key, hook)
        local original = t[key]
        t[key] = function(...)
            original(...)
            hook(...)
        end
    end
    env.NaowhForever = ns
    env._G = env
    Load({ "Core/Features.lua", "NaowhForever_RaidTools/RaidTools.lua" }, env)
    local RT = ns.RaidTools
    local bar = { shown = false }
    function bar:Style() end
    function bar:Show() self.shown = true end
    function bar:Hide() self.shown = false end
    function bar:IsShown() return self.shown end
    function bar:Power(name, low, high, value) self.name, self.low, self.high, self.value = name, low, high, value end
    RT.Display = {
        PowerBar = function() return bar end,
        IsUnlocked = function() return world.unlocked == true end,
        KindShown = function() return true end,
        Show = function(reminder, duration) shown[#shown + 1] = { text = reminder.text, duration = duration } end,
    }
    Load({ "NaowhForever_RaidTools/View/PowerBar.lua", "NaowhForever_RaidTools/RoleCheck.lua" }, env)
    for i = 1, #frames do
        local f = frames[i]
        if f.events.PLAYER_LOGIN then f.script(f, "PLAYER_LOGIN") end
    end
    local function Listening(event)
        for _, f in ipairs(frames) do
            if f.events[event] then return f.events[event] end
        end
    end
    local function Fire(event, ...)
        for _, f in ipairs(frames) do
            if f.events[event] and event ~= "PLAYER_LOGIN" then f.script(f, event, ...) end
        end
    end
    return { RT = RT, world = world, bar = bar, printed = printed, shown = shown, sounds = sounds,
        Listening = Listening, Fire = Fire }
end

-- Off, nothing listens
do
    local f = Fixture({ enabled = false })
    Check(not f.Listening("UNIT_POWER_BAR_SHOW") and not f.Listening("PLAYER_ENTERING_WORLD"),
        "with Raid Tools off, neither feature registers an event")
    f.Fire("PLAYER_ENTERING_WORLD", false, false)
    Check(#f.printed == 0 and not f.bar.shown, "and nothing is said or shown")
    f = Fixture({ powerBar = false, roleCheck = false })
    Check(not f.Listening("UNIT_POWER_BAR_SHOW") and not f.Listening("PLAYER_ENTERING_WORLD"),
        "with both switches off, nothing is registered either")
end

-- Defaults
do
    local f = Fixture()
    Check(f.RT.Settings.Get("powerBar") == true and f.RT.Settings.Get("roleCheck") == true,
        "both are on by default while Raid Tools is on")
    Check(f.Listening("UNIT_POWER_BAR_SHOW") == "player" and f.Listening("UNIT_POWER_BAR_HIDE") == "player",
        "the power bar listens for the player's bar only")
    Check(not f.Listening("UNIT_POWER_UPDATE"), "and not for power until a bar is up")
end

-- The power bar
do
    local f = Fixture()
    f.world.bar = { minPower = 0 }
    f.Fire("UNIT_POWER_BAR_SHOW", "player")
    Check(f.bar.shown and f.bar.name == "Corruption" and f.bar.low == 0 and f.bar.high == 100 and f.bar.value == 40,
        "UNIT_POWER_BAR_SHOW in a raid shows the bar with its name, value and max")
    Check(f.Listening("UNIT_POWER_UPDATE") == "player" and f.Listening("UNIT_MAXPOWER") == "player",
        "and listens for the player's power while it is up")
    f.world.power, f.world.max = 75, 120
    f.Fire("UNIT_POWER_UPDATE", "player", "ALTERNATE")
    Check(f.bar.value == 75 and f.bar.high == 120, "a power update repaints it")
    f.world.bar = nil
    f.Fire("UNIT_POWER_BAR_HIDE", "player")
    Check(not f.bar.shown, "UNIT_POWER_BAR_HIDE hides it")
    Check(not f.Listening("UNIT_POWER_UPDATE"), "and stops listening for power")
    f.world.instanceType = "party"
    f.world.bar = { minPower = 0 }
    f.Fire("UNIT_POWER_BAR_SHOW", "player")
    Check(not f.bar.shown, "outside a raid it stays hidden")
    f.world.instanceType = "raid"
    f.Fire("UNIT_POWER_BAR_SHOW", "player")
    Check(f.bar.shown, "back in a raid it shows")
    f.RT.Settings.Set("powerBar", false)
    Check(not f.bar.shown and not f.Listening("UNIT_POWER_BAR_SHOW") and not f.Listening("UNIT_POWER_UPDATE"),
        "turned off, it hides and stops listening")
end

-- The role check
do
    local f = Fixture()
    f.Fire("PLAYER_ENTERING_WORLD", true, false)
    Check(#f.printed == 1 and f.printed[1]:find("Your raid role is Damage.", 1, true), "entering a raid says your role")
    Check(#f.shown == 0 and #f.sounds == 0, "with no warning when you have one")
    f.Fire("PLAYER_ENTERING_WORLD", false, false)
    Check(#f.printed == 1, "once per zone-in")
    f.world.instanceType = "none"
    f.Fire("PLAYER_ENTERING_WORLD", false, false)
    Check(#f.printed == 1, "leaving says nothing")
    f.world.instanceType, f.world.role = "raid", "NONE"
    f.Fire("PLAYER_ENTERING_WORLD", false, false)
    Check(#f.printed == 2 and f.printed[2]:find("You have no raid role", 1, true), "entering again with no role warns")
    Check(#f.shown == 1 and f.shown[1].text:find("You have no raid role", 1, true) and #f.sounds == 1,
        "on screen and with a sound")
    f.world.instanceType = "none"
    f.Fire("PLAYER_ENTERING_WORLD", false, false)
    f.world.instanceType = "raid"
    f.Fire("PLAYER_ENTERING_WORLD", false, true)
    Check(#f.printed == 2, "a reload inside a raid is not a zone-in")
    f.RT.Settings.Set("roleCheck", false)
    f.world.instanceType = "none"
    f.Fire("PLAYER_ENTERING_WORLD", false, false)
    f.world.instanceType = "raid"
    f.Fire("PLAYER_ENTERING_WORLD", false, false)
    Check(#f.printed == 2 and #f.shown == 1, "turned off, it says nothing")
end

print(("test-raid-power-role: %d checks passed"):format(checks))
