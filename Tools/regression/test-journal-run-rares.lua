-- Run with Lua 5.1 from the repository root: the Run Panel's rares (NaowhForever_DungeonJournal/UI/RunRares.lua).
-- Off, none are listed; on, the dungeon's rares are. Pointing at one lays a single secure button over it that
-- targets it by name; it is made and moved only out of combat, goes when combat starts or the mouse leaves, and
-- comes back when combat ends over a rare still pointed at.
local count = 0
local function Case(name, fn) fn(); count = count + 1; print("PASS " .. name) end

local Frame = {}
Frame.__index = Frame

function Frame:SetScript(name, fn) self.scripts[name] = fn end
function Frame:GetScript(name) return self.scripts[name] end
function Frame:RegisterEvent(event) self.events[event] = true end
function Frame:UnregisterEvent(event) self.events[event] = nil end
function Frame:IsShown() return self.shown end
function Frame:IsMouseOver() return self.hovered end
function Frame:IsMouseMotionFocus() return self.hovered end
function Frame:RegisterForClicks(...) self.clicks = { ... } end
function Frame:GetEffectiveScale() return self.scale end
function Frame:GetLeft() return 10 end
function Frame:GetBottom() return 270 end
function Frame:GetWidth() return 40 end
function Frame:GetHeight() return 40 end
function Frame:GetFrameLevel() return 5 end
function Frame:GetFrameStrata() return "MEDIUM" end

local function Fixture(on)
    local w = { secure = {}, plain = {}, combat = false, lines = {}, left = {}, clicked = {}, entered = {}, before = {} }
    local function Guard(frame)
        assert(not (frame.template and w.combat), "a secure button is touched in combat")
    end
    function Frame:Show()
        Guard(self)
        if self.shown then return end
        self.shown = true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function Frame:Hide()
        Guard(self)
        if not self.shown then return end
        self.shown = false
        if self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    function Frame:SetAttribute(key, value) Guard(self) self.attributes[key] = value end
    function Frame:ClearAllPoints() Guard(self) self.point = nil end
    function Frame:SetPoint(...) Guard(self) self.point = { ... } end
    function Frame:SetSize(width, height) Guard(self) self.w, self.h = width, height end
    function Frame:SetFrameStrata(strata) Guard(self) self.strata = strata end
    function Frame:SetFrameLevel(level) Guard(self) self.level = level end
    local function NewFrame(template)
        return setmetatable({ scripts = {}, events = {}, attributes = {}, shown = true, hovered = true, scale = 1,
            template = template }, Frame)
    end
    w.boss = { npc = 1, name = "Interrogator Vishas", encounters = { 444 } }
    w.azshir = { npc = 2, name = "Azshir the Sleepless", rare = true }
    w.champion = { npc = 3, name = "Fallen Champion", rare = true }
    w.dungeon = { wings = { { bosses = { w.boss, w.azshir, { name = "Trash", trash = true } } }, { bosses = { w.champion } } } }
    w.run = { dungeon = "Graveyard", kills = {} }
    local ns = { L = dofile("Tools/regression/locale_stub.lua").L,
        THEME = { muted = {}, accentSoft = {} },
        Journal = {
            Settings = { Get = function(key) return key == "runRares" and on end },
            Get = function(key) return key == "Graveyard" and w.dungeon end,
            Runs = { DeadBefore = function(run, boss) return not run.kills[boss.encounters[1]] and w.before[boss] end },
            RareMacro = function(name) return "/targetexact " .. name end,
        },
    }
    local env = setmetatable({
        _G = { NaowhForever = ns },
        wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
        CreateFrame = function(_, _, _, template)
            assert(not (template and w.combat), "a secure button is made in combat")
            local frame = NewFrame(template)
            local made = template and w.secure or w.plain
            made[#made + 1] = frame
            return frame
        end,
        UIParent = NewFrame(),
        InCombatLockdown = function() return w.combat end,
        GameTooltip = { AddLine = function(_, text) w.lines[#w.lines + 1] = text end },
    }, { __index = _G })
    local chunk = assert(loadfile("NaowhForever_DungeonJournal/UI/RunRares.lua"))
    setfenv(chunk, env)
    chunk()
    w.R = ns.Journal.RunRares
    function w.Face(boss)
        local face = NewFrame()
        face.boss = boss
        face.scripts.OnEnter = function(f) w.entered[#w.entered + 1] = f end
        face.scripts.OnLeave = function(f) w.left[#w.left + 1] = f end
        face.scripts.OnClick = function(f, button) w.clicked[#w.clicked + 1] = { f, button } end
        return face
    end
    return w
end

Case("off, no rare is listed and nothing is made", function()
    local w = Fixture(false)
    assert(#w.R.Of(w.run) == 0 and #w.secure == 0)
    w.R.Hide()
    assert(not w.R.Covers(w.Face(w.azshir)) and #w.secure == 0, "drawing and leaving make nothing")
end)

Case("on, the rares of every wing are listed, and no boss or trash is", function()
    local w = Fixture(true)
    local rares = w.R.Of(w.run)
    assert(#rares == 2 and rares[1] == w.azshir and rares[2] == w.champion)
    assert(#w.R.Of(w.run) == 2, "listed again, not added to")
    assert(#w.secure == 0, "listing makes no secure button")
end)

Case("a rare killed before this run is left out, and one killed in it stays", function()
    local w = Fixture(true)
    w.azshir.encounters = { 555 }
    w.before[w.azshir] = true
    local rares = w.R.Of(w.run)
    assert(#rares == 1 and rares[1] == w.champion, "dead since the run before it")
    w.run.kills[555] = 90
    assert(#w.R.Of(w.run) == 2, "killed in this one, it is listed for its check")
end)

Case("pointing at a rare lays the secure button over its face", function()
    local w = Fixture(true)
    local face = w.Face(w.azshir)
    face.scale = 2
    w.R.Cover(face)
    local cover = w.secure[1]
    assert(cover.template == "SecureActionButtonTemplate" and cover.attributes["*type1"] == "macro",
        "a left-click with any modifier held")
    assert(cover.attributes["*macrotext1"] == "/targetexact Azshir the Sleepless", "targets the rare by name")
    for name in pairs(cover.attributes) do assert(name:find("1$"), "no other button runs anything secure") end
    assert(cover.shown and cover.point[1] == "BOTTOMLEFT" and cover.point[4] == 20 and cover.point[5] == 540
        and cover.w == 80 and cover.h == 80, "at the face's place and size on screen")
    assert(cover.level == 6 and w.R.Covers(face), "above the face")
    local other = w.Face(w.champion)
    w.R.Cover(other)
    assert(#w.secure == 1 and cover.attributes["*macrotext1"] == "/targetexact Fallen Champion", "one button for every rare")
    assert(w.R.Covers(other) and not w.R.Covers(face))
end)

Case("the mouse leaving the button hides it and leaves the face", function()
    local w = Fixture(true)
    local face = w.Face(w.azshir)
    w.R.Cover(face)
    local cover = w.secure[1]
    cover.hovered = false
    cover.scripts.OnLeave(cover)
    assert(not cover.shown and w.left[1] == face and not w.R.Covers(face))
    assert(not next(cover.events), "hidden, it listens to nothing")
end)

Case("combat hides the button before the lockdown, and none is made or moved in it", function()
    local w = Fixture(true)
    local face = w.Face(w.azshir)
    w.R.Cover(face)
    local cover = w.secure[1]
    assert(cover.events.PLAYER_REGEN_DISABLED, "listens while shown")
    cover.scripts.OnEvent(cover, "PLAYER_REGEN_DISABLED")
    assert(not cover.shown)
    w.combat = true
    w.R.Cover(face)
    w.R.Hide()
    cover.scripts.OnLeave(cover)
    assert(not cover.shown and not w.R.Covers(face))
    local fresh = Fixture(true)
    fresh.combat = true
    fresh.R.Cover(fresh.Face(fresh.azshir))
    assert(#fresh.secure == 0, "none made in combat")
end)

Case("combat ending over a rare still pointed at points at it again, once", function()
    local w = Fixture(true)
    local face = w.Face(w.azshir)
    w.combat = true
    w.R.Cover(face)
    w.R.Cover(face)
    local waiter = w.plain[1]
    assert(#w.plain == 1 and waiter.events.PLAYER_REGEN_ENABLED, "waits for combat to end")
    w.combat = false
    waiter.scripts.OnEvent(waiter, "PLAYER_REGEN_ENABLED")
    assert(#w.entered == 1 and w.entered[1] == face and not next(waiter.events))
    w.combat = true
    w.R.Cover(face)
    face.hovered, w.combat = false, false
    waiter.scripts.OnEvent(waiter, "PLAYER_REGEN_ENABLED")
    assert(#w.entered == 1 and not next(waiter.events), "not one the mouse has left")
end)

Case("a right-click on the button is the face's, once; a left-click is the macro's alone", function()
    local w = Fixture(true)
    local face = w.Face(w.azshir)
    w.R.Cover(face)
    local cover = w.secure[1]
    cover.scripts.PostClick(cover, "RightButton", true)
    cover.scripts.PostClick(cover, "RightButton", false)
    cover.scripts.PostClick(cover, "LeftButton", true)
    cover.scripts.PostClick(cover, "LeftButton", false)
    assert(#w.clicked == 1 and w.clicked[1][1] == face and w.clicked[1][2] == "RightButton")
end)

Case("the tooltip says what a click does, and in combat to leave it first", function()
    local w = Fixture(true)
    w.R.AddTip()
    assert(w.lines[1]:find("skull", 1, true) and w.lines[2]:find("isn't up", 1, true) and w.lines[3]:find("loot", 1, true))
    w.lines, w.combat = {}, true
    w.R.AddTip()
    assert(#w.lines == 2 and w.lines[1]:find("Leave combat", 1, true))
end)

print(count .. " cases passed")
