-- Keep Windows on Screen (Core/Core.lua, Core/Options/SettingsPage.lua): how far past the screen's
-- edge the addon's windows can be dragged, with the switch off (as it always was) and on. The drag
-- is a model of the client's clamp: the frame's rect, moved in by its clamp insets, stays on screen.
-- Run from the repo root: lua Tools/regression/test-windows-on-screen.lua
local TocFiles = dofile("Tools/regression/toc_files.lua")

local count = 0
local function Case(name, fn) fn(); count = count + 1; print("PASS " .. name) end
local function Near(a, b) return math.abs(a - b) < 1e-6 end

local function Read(path)
    local f = assert(io.open(path, "rb"), path)
    local s = f:read("*a"):gsub("\r\n", "\n")
    f:close()
    return s
end

local function Slice(path, from, to)
    local source = Read(path)
    local first = assert(source:find(from, 1, true), from)
    return source:sub(first, assert(source:find(to, first, true), to) - 1)
end

local SCREEN_W, SCREEN_H = 1365, 768

-- A clamped frame, at (x, y) from the screen's bottom left corner.
local function Frame(w, h)
    local f = { w = w, h = h, insets = { 0, 0, 0, 0 }, sized = {}, clamped = true }
    function f:GetWidth() return self.w end
    function f:GetHeight() return self.h end
    function f:SetClampRectInsets(left, right, top, bottom) self.insets = { left, right, top, bottom } end
    function f:HookScript(event, fn)
        assert(event == "OnSizeChanged", "only size changes are hooked")
        self.sized[#self.sized + 1] = fn
    end
    function f:SetSize(width, height)
        self.w, self.h = width, height
        for _, fn in ipairs(self.sized) do fn(self, width, height) end
    end
    function f:Drag(x, y)
        local left, right, top, bottom = unpack(self.insets)
        self.x = math.max(-left, math.min(SCREEN_W - self.w - right, x))
        self.y = math.max(-bottom, math.min(SCREEN_H - self.h - top, y))
    end
    -- How much of the frame is past the left, right, bottom and top edges, as shares of its size.
    function f:Past()
        return math.max(0, -self.x) / self.w, math.max(0, self.x + self.w - SCREEN_W) / self.w,
            math.max(0, -self.y) / self.h, math.max(0, self.y + self.h - SCREEN_H) / self.h
    end
    return f
end

local FAR = 5000
local function PastEach(f)
    f:Drag(-FAR, 100)
    local left = f:Past()
    f:Drag(FAR, 100)
    local _, right = f:Past()
    f:Drag(100, -FAR)
    local _, _, bottom = f:Past()
    f:Drag(100, FAR)
    local _, _, _, top = f:Past()
    return left, right, bottom, top
end

local function World(saved)
    local account = { windowsOnScreen = saved }
    local ns = { L = function(s) return s end, AccountSettings = function() return account end }
    local features = assert(loadstring(Read("Core/Features.lua")))
    setfenv(features, setmetatable({ _G = { NaowhForever = ns } }, { __index = _G }))
    features()
    local offscreen = assert(Read("Core/Core.lua"):match("\nlocal OFFSCREEN = ([%d.]+)\n"))
    local core = assert(loadstring("local OFFSCREEN = " .. offscreen .. "\n"
        .. Slice("Core/Core.lua", "local function ClampOffscreen(", "function ns.Button(")))
    setfenv(core, setmetatable({ ns = ns }, { __index = _G }))
    core()
    return ns, account
end

Case("off by default: a window goes 90% past the left, right and bottom edges, never the top", function()
    local ns = World()
    assert(ns.WindowsOnScreen() == false, "the switch starts off")
    local window = Frame(700, 500)
    ns.AllowOffscreen(window)
    local left, right, bottom, top = PastEach(window)
    assert(Near(left, 0.9) and Near(right, 0.9) and Near(bottom, 0.9) and top == 0, "the edges as they were")
    window:SetSize(400, 300)
    left, right, bottom, top = PastEach(window)
    assert(Near(left, 0.9) and Near(right, 0.9) and Near(bottom, 0.9) and top == 0, "and after a resize")
end)

Case("on: the whole window stays on screen, after a resize too", function()
    local ns = World(true)
    local window = Frame(700, 500)
    ns.AllowOffscreen(window)
    for _ = 1, 2 do
        local left, right, bottom, top = PastEach(window)
        assert(left == 0 and right == 0 and bottom == 0 and top == 0, "nothing past any edge")
        window:SetSize(900, 650)
    end
    assert(#window.sized == 0, "nothing is hooked")
end)

Case("turned off again it is as it was", function()
    local ns = World(false)
    local window = Frame(700, 500)
    ns.AllowOffscreen(window)
    assert(Near((PastEach(window)), 0.9), "past the edge again")
end)

Case("the settings row saves the switch and asks for a reload", function()
    local ns, account = World()
    local rows, asked = {}, nil
    ns.SetWindowScale = function() end
    ns.ConfirmReload = function(text) asked = text end
    local W = {}
    function W:SectionHeader() return nil, 10 end
    function W:DualRow(_, _, left, right)
        rows[left.text], rows[right.text] = left, right
        return nil, 20
    end
    local page = assert(loadstring(
        Slice("Core/Options/SettingsPage.lua", "local TEXT_SCREEN_RELOAD", "local colorsPending")
        .. "local function Empty() return { type = 'label', text = '' } end\n"
        .. Slice("Core/Options/SettingsPage.lua", "local function WindowSection(", "local function GameFontDropdown(")
        .. "return WindowSection"))
    setfenv(page, setmetatable({ ns = ns }, { __index = _G }))
    assert(page()(W, nil, 0) == -50, "a header and two rows")
    local row = assert(rows["Keep Windows on Screen"], "the row is there")
    assert(row.type == "toggle" and row.getValue() == false, "off to start")
    row.setValue(true)
    assert(account.windowsOnScreen == true and row.getValue() == true, "saved on")
    assert(asked == "Reload UI to apply Keep Windows on Screen.", "the reload is asked for")
    row.setValue(false)
    assert(account.windowsOnScreen == false and row.getValue() == false, "saved off")
end)

-- With the switch on, SetClampedToScreen is all that holds a window, so each one needs it.
Case("every window that may leave the screen is clamped to it", function()
    local ON_A_PANEL = { ["Shared/UI/Tracker.lua"] = "Shared/UI/Panels.lua" }
    local found = 0
    for _, path in ipairs(TocFiles("%.lua$")) do
        local source = Read(path)
        for frame in source:gmatch("\n%s+ns%.AllowOffscreen%((%w+)%)") do
            found = found + 1
            if ON_A_PANEL[path] then source, frame = Read(ON_A_PANEL[path]), "panel" end
            if path == "Core/Options/Window.lua" then
                assert(source:find("window:SetClampedToScreen(true)", 1, true), path)
                frame = "win"
            end
            assert(source:find(frame .. ":SetClampedToScreen(true)", 1, true), path .. " clamps " .. frame)
        end
    end
    assert(found >= 14, "the windows were found")
end)

print(count .. " windows on screen checks passed")
