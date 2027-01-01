-- Run with Lua 5.1 from the repository root: the Dungeon Journal's Rare Alert
-- (NaowhForever_DungeonJournal/UI/RareAlert.lua). A rare of the dungeon you are in is seen on its
-- nameplate, as your target or under the mouse; with its GUID secret the game's rare mark is enough, its
-- name shown but never read, so with no Target button; a dead rare is skipped; it alerts
-- once a run; the chime backs off and stops; it plays the Sound picked, the Gruntling Horn by default
-- and for a sound no longer there; the Target button is a secure macro set up only out of combat; and
-- nothing is made or listened to while the alert is off.
local count = 0
local function Case(name, fn) fn(); count = count + 1; print("PASS " .. name) end

local RARE, BOSS, OTHER = 3586, 644, 9999
local SECRET = {}

local function Guid(npc)
    return "Creature-0-1-36-1-" .. npc .. "-0000000001"
end

local Frame = {}
Frame.__index = Frame

local function NewFrame(seen, template)
    local f = setmetatable({ scripts = {}, hooks = {}, events = {}, attributes = {}, shown = true,
        template = template, level = 1, strata = "MEDIUM" }, Frame)
    seen.frames[#seen.frames + 1] = f
    return f
end

function Frame:SetScript(name, fn) self.scripts[name] = fn end
function Frame:HookScript(name, fn)
    self.hooks[name] = self.hooks[name] or {}
    table.insert(self.hooks[name], fn)
end
function Frame:Fire(name, ...)
    if self.scripts[name] then self.scripts[name](self, ...) end
    for _, fn in ipairs(self.hooks[name] or {}) do fn(self, ...) end
end
function Frame:RegisterEvent(event) self.events[event] = true end
function Frame:RegisterUnitEvent(event) self.events[event] = true end
function Frame:UnregisterEvent(event) self.events[event] = nil end
function Frame:UnregisterAllEvents() self.events = {} end
function Frame:Show()
    if self.shown then return end
    self.shown = true
    self:Fire("OnShow")
end
function Frame:Hide()
    if not self.shown then return end
    self.shown = false
    self:Fire("OnHide")
end
function Frame:IsShown() return self.shown end
function Frame:SetShown(on) if on then self:Show() else self:Hide() end end
function Frame:ClearAllPoints() self.point = nil end
function Frame:SetPoint(...) self.point = { ... } end
function Frame:SetSize(w, h) self.w, self.h = w, h end
function Frame:SetFrameLevel(level) self.level = level end
function Frame:GetFrameLevel() return self.level end
function Frame:SetFrameStrata(strata) self.strata = strata end
function Frame:GetFrameStrata() return self.strata end
function Frame:RegisterForClicks(...) self.clicks = { ... } end
function Frame:SetAttribute(key, value) self.attributes[key] = value end
function Frame:GetEffectiveScale() return 1 end
function Frame:GetLeft() return 100 end
function Frame:GetBottom() return 200 end
function Frame:GetWidth() return 100 end
function Frame:GetHeight() return 26 end
function Frame:Cancel() self.cancelled = true end

-- opts: on (Rare Alert), journal (the Journal), inside (in the Deadmines), run (the run's start),
-- sound, soundKey, raid, leader. Returns the seen state and a function firing an event at the alert's frame.
local function Fixture(opts)
    opts = opts or {}
    local seen = { frames = {}, sounds = 0, timers = {}, filled = {}, shows = 0, played = {} }
    seen.units, seen.secret, seen.dead, seen.combat = {}, {}, {}, false
    seen.names, seen.kinds, seen.friends, seen.now = {}, {}, {}, 5000
    seen.run = opts.run or 1000
    local values = { enabled = opts.journal ~= false, rareAlert = opts.on ~= false,
        rareAlertSound = opts.sound ~= false, rareAlertSoundKey = opts.soundKey or "file:gruntlinghorn" }
    local listeners, applied = {}, {}
    local S = {
        Get = function(key) return values[key] end,
        Set = function(key, value)
            values[key] = value
            for _, fn in ipairs(listeners) do fn(key, value) end
        end,
        OnChange = function(fn) listeners[#listeners + 1] = fn end,
    }
    local deadmines = { key = "Deadmines", wings = { { bosses = {
        { npc = BOSS, name = "Rhahk'Zor" },
        { npc = RARE, name = "Miner Johnson", model = 556, rare = true },
    } } } }
    local Parts = {
        Toast = function(spec)
            local toast = NewFrame(seen)
            toast.shown, toast.spec = false, spec
            toast.buttons = { NewFrame(seen), NewFrame(seen) }
            toast.icons = { {} }
            toast.buttonsW = 198
            seen.toast = toast
            return toast
        end,
        FillToast = function(toast, title, line, faces)
            seen.filled = { title = title, line = line, faces = faces }
        end,
        ShowToast = function(toast)
            seen.shows = seen.shows + 1
            if toast.spec.on() then toast:Show() end
        end,
    }
    local ns = { L = dofile("Tools/regression/locale_stub.lua").L,
        THEME = { fg = {} },
        Solid = function() return { SetAllPoints = function() end } end,
        Shared = { Parts = Parts },
        UI = { SoundPathFor = function(key) return key == "lsm:Bell" and "Sound\bell.ogg" or nil end,
            PlaySoundKey = function(key) seen.played[#seen.played + 1] = key end },
        Apply = function() end,
        Journal = {
            Settings = S,
            Kills = { RunStart = function() return seen.run end },
            Current = function() if opts.inside ~= false then return { deadmines } end end,
        },
    }
    local J = ns.Journal
    function J.NpcID(guid)
        local kind, _, _, _, _, id = strsplit("-", guid)
        if kind == "Creature" then return tonumber(id) end
    end
    local env = setmetatable({
        _G = { NaowhForever = ns },
        wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
        CreateFrame = function(_, _, _, template) return NewFrame(seen, template) end,
        UIParent = NewFrame(seen),
        hooksecurefunc = function(t, key, fn) applied[#applied + 1] = fn; assert(t[key]) end,
        issecretvalue = function(v) return v == SECRET end,
        UnitGUID = function(unit)
            if seen.secret[unit] then return SECRET end
            return seen.units[unit] and Guid(seen.units[unit])
        end,
        UnitName = function(unit) return seen.names[unit] or seen.units[unit] and "Miner Johnson" end,
        UnitClassification = function(unit) return seen.kinds[unit] or "elite" end,
        UnitCanAttack = function(_, unit) return not seen.friends[unit] end,
        GetTime = function() return seen.now end,
        UnitIsDead = function(unit) return seen.dead[unit] == true end,
        IsInRaid = function() return opts.raid == true end,
        UnitIsGroupLeader = function() return opts.leader == true end,
        UnitIsGroupAssistant = function() return false end,
        InCombatLockdown = function() return seen.combat end,
        SOUNDKIT = { MAP_PING = 3175, RAID_WARNING = 8959 },
        PlaySound = function(kit) seen.sounds = seen.sounds + 1; seen.played[#seen.played + 1] = kit end,
        PlaySoundFile = function(file) seen.sounds = seen.sounds + 1; seen.played[#seen.played + 1] = file end,
        C_Timer = { NewTimer = function(delay, fn)
            local timer = setmetatable({ delay = delay, fn = fn }, Frame)
            seen.timers[#seen.timers + 1] = timer
            return timer
        end },
        SetPortraitTextureFromCreatureDisplayID = function(texture, model) texture.model = model end,
        strsplit = function(sep, text)
            local out = {}
            for part in (text .. sep):gmatch("(.-)%" .. sep) do out[#out + 1] = part end
            return unpack(out)
        end,
    }, { __index = _G })
    function ns.OnApply(fn) env.hooksecurefunc(ns, "Apply", fn) end
    setfenv(J.NpcID, env)
    for _, path in ipairs({ "Shared/Game/Sounds.lua", "NaowhForever_DungeonJournal/UI/RareAlert.lua" }) do
        local chunk = assert(loadfile(path))
        setfenv(chunk, env)
        chunk()
    end
    for _, fn in ipairs(applied) do fn() end
    local function Events()
        for _, f in ipairs(seen.frames) do
            if f.scripts.OnEvent then return f end
        end
    end
    local function Fire(event, ...)
        local f = Events()
        if f and f.events[event] then f.scripts.OnEvent(f, event, ...) end
    end
    local function Cover()
        for _, f in ipairs(seen.frames) do
            if f.template == "SecureActionButtonTemplate" then return f end
        end
    end
    return seen, Fire, Events, S, Cover, ns
end

local function See(seen, Fire, unit, npc)
    seen.units[unit] = npc
    if unit == "target" then
        Fire("PLAYER_TARGET_CHANGED")
    elseif unit == "mouseover" then
        Fire("UPDATE_MOUSEOVER_UNIT")
    else
        Fire("NAME_PLATE_UNIT_ADDED", unit)
    end
end

Case("off: nothing is made or listened to", function()
    local seen, _, _, S = Fixture({ on = false })
    assert(#seen.frames == 1, "only the test's UIParent")
    S.Set("enabled", false)
    assert(#seen.frames == 1)
end)

Case("the Journal off: nothing is made either", function()
    local seen = Fixture({ journal = false })
    assert(#seen.frames == 1)
end)

Case("on outside a dungeon: only the loading screen is listened for", function()
    local _, _, Events = Fixture({ inside = false })
    local events = Events().events
    assert(events.PLAYER_ENTERING_WORLD)
    assert(not events.NAME_PLATE_UNIT_ADDED and not events.PLAYER_TARGET_CHANGED and not events.UPDATE_MOUSEOVER_UNIT)
end)

Case("turned off again: every event goes", function()
    local _, _, Events, S = Fixture()
    assert(Events().events.NAME_PLATE_UNIT_ADDED)
    S.Set("rareAlert", false)
    assert(next(Events().events) == nil)
end)

Case("a rare's nameplate alerts: name, portrait, chime", function()
    local seen, Fire = Fixture()
    See(seen, Fire, "nameplate3", RARE)
    assert(seen.toast and seen.toast:IsShown())
    assert(seen.filled.title == "Miner Johnson")
    assert(seen.toast.icons[1].model == 556)
    assert(seen.sounds == 1)
end)

Case("a rare as your target or under the mouse alerts", function()
    local seen, Fire = Fixture()
    See(seen, Fire, "target", RARE)
    assert(seen.shows == 1 and seen.sounds == 1)
    assert(#seen.timers == 1 and seen.timers[1].cancelled, "already targeted: one chime, no repeat")
    local seen2, Fire2 = Fixture()
    See(seen2, Fire2, "mouseover", RARE)
    assert(seen2.shows == 1 and seen2.sounds == 1 and #seen2.timers == 1)
end)

Case("Discovery's rare alert is told which rares this one covers here", function()
    local seen, _, _, S, _, ns = Fixture()
    assert(ns.JournalRareHere(RARE) and not ns.JournalRareHere(OTHER))
    seen.run = nil
    assert(not ns.JournalRareHere(RARE), "no run yet: this one will not alert, so Discovery's may")
    seen.run = 1000
    S.Set("rareAlert", false)
    assert(not ns.JournalRareHere(RARE))
end)

Case("a boss or a creature not in the dungeon does not alert", function()
    local seen, Fire = Fixture()
    See(seen, Fire, "nameplate1", BOSS)
    See(seen, Fire, "nameplate2", OTHER)
    assert(seen.shows == 0 and seen.sounds == 0)
end)

-- A creature whose GUID and name are secret, as every one is in a dungeon.
local function Hide(seen, unit, kind)
    seen.secret[unit], seen.names[unit], seen.kinds[unit] = true, SECRET, kind
end

Case("a secret GUID the game does not mark rare is skipped without an error", function()
    local seen, Fire = Fixture()
    Hide(seen, "nameplate1", "elite")
    See(seen, Fire, "nameplate1", RARE)
    Hide(seen, "nameplate2", SECRET)
    See(seen, Fire, "nameplate2", RARE)
    assert(seen.shows == 0)
end)

Case("a secret GUID the game marks rare alerts: the name shown, no portrait, no Target button", function()
    for _, kind in ipairs({ "rare", "rareelite" }) do
        local seen, Fire, _, _, Cover = Fixture()
        Hide(seen, "nameplate1", kind)
        See(seen, Fire, "nameplate1", RARE)
        assert(seen.shows == 1 and seen.sounds == 1 and seen.filled.title == SECRET)
        assert(#seen.filled.faces == 0 and seen.toast.icons[1].model == nil)
        assert(not seen.toast.buttons[1]:IsShown() and seen.toast.buttons[2]:IsShown() and Cover() == nil)
        assert(seen.toast.buttons[2].point[1] == "CENTER" and seen.toast.buttons[2].point[4] == 99, "Dismiss is centred")
    end
end)

Case("a hidden rare in combat: the toast never offers to target it", function()
    local seen, Fire, _, _, Cover = Fixture()
    Hide(seen, "nameplate1", "rareelite")
    See(seen, Fire, "nameplate1", RARE)
    local line = seen.filled.line
    seen.combat = true
    Fire("PLAYER_REGEN_DISABLED")
    assert(seen.filled.line == line and not seen.toast.buttons[1]:IsShown())
    seen.combat = false
    Fire("PLAYER_REGEN_ENABLED")
    assert(seen.toast:IsShown() and Cover() == nil)
end)

Case("a hidden rare that is dead or friendly does not alert", function()
    local seen, Fire = Fixture()
    Hide(seen, "nameplate1", "rareelite")
    seen.dead.nameplate1 = true
    See(seen, Fire, "nameplate1", RARE)
    Hide(seen, "nameplate2", "rareelite")
    seen.friends.nameplate2 = true
    See(seen, Fire, "nameplate2", RARE)
    assert(seen.shows == 0)
end)

Case("a hidden GUID with a readable name keeps the Target button", function()
    local seen, Fire, _, _, Cover = Fixture()
    Hide(seen, "nameplate1", "rareelite")
    seen.names.nameplate1 = "Zerillis"
    See(seen, Fire, "nameplate1", RARE)
    assert(seen.filled.title == "Zerillis" and seen.toast.buttons[1]:IsShown())
    assert(Cover().attributes.macrotext:find("/targetexact Zerillis", 1, true))
end)

Case("a hidden rare alerts again once none was seen for a minute, or in the next run", function()
    local seen, Fire = Fixture()
    local function Pass(unit)
        Hide(seen, unit, "rareelite")
        See(seen, Fire, unit, RARE)
        Fire("NAME_PLATE_UNIT_REMOVED", unit)
    end
    Pass("nameplate1")
    seen.now = seen.now + 50
    Pass("nameplate2")
    seen.now = seen.now + 50
    Pass("nameplate3")
    assert(seen.shows == 1, "still about: seen less than a minute ago each time")
    seen.now = seen.now + 61
    Pass("nameplate4")
    assert(seen.shows == 2)
    seen.run = 2000
    Pass("nameplate5")
    assert(seen.shows == 3)
end)

Case("a hidden rare still up does not alert again, however long it is there", function()
    local seen, Fire = Fixture()
    Hide(seen, "nameplate1", "rareelite")
    See(seen, Fire, "nameplate1", RARE)
    Hide(seen, "target", "rareelite")
    See(seen, Fire, "target", RARE)
    seen.now = seen.now + 70
    Hide(seen, "mouseover", "rareelite")
    See(seen, Fire, "mouseover", RARE)
    seen.now = seen.now + 70
    See(seen, Fire, "target", RARE)
    seen.now = seen.now + 70
    Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    seen.now = seen.now + 50
    See(seen, Fire, "nameplate1", RARE)
    assert(seen.shows == 1)
end)

Case("a hidden rare's corpse does not count as seen", function()
    local seen, Fire = Fixture()
    Hide(seen, "nameplate1", "rareelite")
    See(seen, Fire, "nameplate1", RARE)
    Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    seen.now = seen.now + 40
    Hide(seen, "mouseover", "rareelite")
    seen.dead.mouseover = true
    See(seen, Fire, "mouseover", RARE)
    seen.now = seen.now + 30
    Hide(seen, "nameplate2", "rareelite")
    See(seen, Fire, "nameplate2", RARE)
    assert(seen.shows == 2)
end)

Case("a hidden rare you target with no nameplate does not alert again when you swap off it and back", function()
    local seen, Fire, Events = Fixture()
    Hide(seen, "target", "rareelite")
    See(seen, Fire, "target", RARE)
    seen.toast:Hide()
    seen.now = seen.now + 90
    Hide(seen, "target", "elite")
    See(seen, Fire, "target", RARE)
    assert(not Events().events.UNIT_HEALTH, "only a targeted rare's health is watched")
    Hide(seen, "target", "rareelite")
    See(seen, Fire, "target", RARE)
    assert(seen.shows == 1)
end)

Case("a hidden rare that dies as your target is last seen then, not when you leave its corpse", function()
    local seen, Fire = Fixture()
    Hide(seen, "target", "rareelite")
    See(seen, Fire, "target", RARE)
    seen.toast:Hide()
    seen.now = seen.now + 20
    Fire("UNIT_HEALTH", "target")
    seen.dead.target = true
    Fire("UNIT_HEALTH", "target")
    seen.now = seen.now + 61
    seen.dead.target = nil
    See(seen, Fire, "target", RARE)
    assert(seen.shows == 2, "the next rare alerts")
end)

Case("targeting a hidden rare ends its alert, and a known one after it has its Target button", function()
    local seen, Fire, _, _, Cover = Fixture()
    Hide(seen, "nameplate1", "rareelite")
    See(seen, Fire, "nameplate1", RARE)
    Hide(seen, "target", "rareelite")
    See(seen, Fire, "target", RARE)
    assert(not seen.toast:IsShown() and seen.timers[1].cancelled)
    See(seen, Fire, "nameplate2", RARE)
    assert(seen.toast.buttons[1]:IsShown() and Cover():IsShown())
end)

Case("Discovery is told this one covers the dungeon's hidden rares", function()
    local seen, _, _, S, _, ns = Fixture()
    assert(ns.JournalRareHere())
    seen.run = nil
    assert(not ns.JournalRareHere())
    seen.run = 1000
    S.Set("rareAlert", false)
    assert(not ns.JournalRareHere())
    local _, _, _, _, _, outside = Fixture({ inside = false })
    assert(not outside.JournalRareHere(), "outside a dungeon it covers none")
end)

Case("a dead rare does not alert", function()
    local seen, Fire = Fixture()
    seen.dead.nameplate1 = true
    See(seen, Fire, "nameplate1", RARE)
    assert(seen.shows == 0)
end)

Case("once a run, again the next run", function()
    local seen, Fire = Fixture()
    See(seen, Fire, "nameplate1", RARE)
    Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    assert(not seen.toast:IsShown(), "gone with its nameplate")
    See(seen, Fire, "nameplate2", RARE)
    See(seen, Fire, "mouseover", RARE)
    assert(seen.shows == 1)
    seen.run = 2000
    Fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
    See(seen, Fire, "nameplate4", RARE)
    assert(seen.shows == 2)
end)

Case("the chime backs off and stops", function()
    local seen, Fire = Fixture()
    See(seen, Fire, "nameplate1", RARE)
    local delays = {}
    while seen.timers[#delays + 1] do
        local timer = seen.timers[#delays + 1]
        delays[#delays + 1] = timer.delay
        timer.fn()
    end
    assert(table.concat(delays, ",") == "4,8,16", table.concat(delays, ","))
    assert(seen.sounds == 4)
end)

Case("no chime with its sound off", function()
    local seen, Fire = Fixture({ sound = false })
    See(seen, Fire, "nameplate1", RARE)
    assert(seen.shows == 1 and seen.sounds == 0 and #seen.timers == 0)
end)

Case("the chime is the Gruntling Horn by default", function()
    local seen, Fire = Fixture()
    See(seen, Fire, "nameplate1", RARE)
    assert(seen.played[1] == 598196, tostring(seen.played[1]))
end)

Case("the chime plays the Sound picked, every time", function()
    local seen, Fire = Fixture({ soundKey = "game:raidwarning" })
    See(seen, Fire, "nameplate1", RARE)
    seen.timers[1].fn()
    assert(seen.played[1] == 8959 and seen.played[2] == 8959)
    local seen2, Fire2 = Fixture({ soundKey = "game:mapping" })
    See(seen2, Fire2, "nameplate1", RARE)
    assert(seen2.played[1] == 3175)
    local seen3, Fire3 = Fixture({ soundKey = "lsm:Bell" })
    See(seen3, Fire3, "nameplate1", RARE)
    assert(seen3.played[1] == "lsm:Bell")
end)

Case("a Sound no longer there plays the Gruntling Horn", function()
    local seen, Fire = Fixture({ soundKey = "lsm:Gone" })
    See(seen, Fire, "nameplate1", RARE)
    assert(seen.played[1] == 598196 and #seen.played == 1)
end)

Case("targeting the rare ends the alert", function()
    local seen, Fire = Fixture()
    See(seen, Fire, "nameplate1", RARE)
    See(seen, Fire, "target", RARE)
    assert(seen.timers[1].cancelled and not seen.toast:IsShown())
end)

Case("the Target button: a secure macro that targets and marks", function()
    local seen, Fire, _, _, Cover = Fixture()
    See(seen, Fire, "nameplate1", RARE)
    local cover = Cover()
    assert(cover and cover:IsShown())
    local macro = cover.attributes.macrotext
    assert(macro:find("/targetexact Miner Johnson", 1, true) and macro:find("/tm [exists] !8", 1, true), macro)
    assert(cover.attributes.type == "macro")
    cover.scripts.PostClick(cover, "LeftButton", true)
    assert(seen.toast:IsShown(), "the press does nothing yet")
    cover.scripts.PostClick(cover, "LeftButton", false)
    assert(not seen.toast:IsShown() and not cover:IsShown())
end)

Case("no skull in a raid without lead or assist", function()
    local seen, Fire, _, _, Cover = Fixture({ raid = true })
    See(seen, Fire, "nameplate1", RARE)
    assert(not Cover().attributes.macrotext:find("/tm", 1, true))
end)

Case("combat: the button waits and the toast says so", function()
    local seen, Fire, _, _, Cover = Fixture()
    See(seen, Fire, "nameplate1", RARE)
    Fire("PLAYER_REGEN_DISABLED")
    seen.combat = true
    assert(not Cover():IsShown())
    assert(seen.filled.line:find("Leave combat", 1, true))
    seen.combat = false
    Fire("PLAYER_REGEN_ENABLED")
    assert(Cover():IsShown() and not seen.filled.line:find("Leave combat", 1, true))
end)

Case("seen in combat: no secure button is made until it ends", function()
    local seen, Fire, _, _, Cover = Fixture()
    seen.combat = true
    See(seen, Fire, "nameplate1", RARE)
    assert(seen.toast:IsShown() and Cover() == nil)
    assert(seen.filled.line:find("Leave combat", 1, true))
    seen.combat = false
    Fire("PLAYER_REGEN_ENABLED")
    assert(Cover() and Cover():IsShown())
end)

print("test-journal-rare-alert: " .. count .. " cases passed")
