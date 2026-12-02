-- Offline checks for Block Drop (NaowhForever_QoL/Travel/BlockDrop.lua): the pieces and their turns, fitting,
-- clearing lines, the fall speed and the bag, nothing built while off, keys kept from the game's bindings only
-- while a round runs, scoring, game over and the best score, combat and flights.
-- These do not emulate client taint or rendering. Run with Lua 5.1 from the repository root.
local checks = 0
local function check(label, ok) assert(ok, label); checks = checks + 1 end

local function fixture(settings)
    local s = { created = 0, frames = {}, settings = settings or {}, account = {}, combat = false, now = 100,
        taxi = false }
    local any
    local function noop() return any end
    any = setmetatable({}, { __index = function() return noop end })
    local M = {}
    local meta = { __index = function(_, k)
        if M[k] then return M[k] end
        if k:match("^%u") then return noop end
    end }
    local function new(kind, parent)
        return setmetatable({ kind = kind, parent = parent, scripts = {}, events = {}, shown = true, text = "" }, meta)
    end
    function M:SetScript(k, fn) self.scripts[k] = fn end
    function M:GetScript(k) return self.scripts[k] end
    function M:RegisterEvent(e) self.events[e] = true end
    function M:UnregisterAllEvents() self.events = {} end
    function M:Show()
        if self.kind == "Texture" then s.paints = (s.paints or 0) + 1 end
        if self.shown then return end
        self.shown = true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function M:Hide()
        if self.kind == "Texture" then s.paints = (s.paints or 0) + 1 end
        if not self.shown then return end
        self.shown = false
        if self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    function M:SetShown(v) if v then self:Show() else self:Hide() end end
    function M:IsShown() return self.shown end
    function M:SetText(t) self.text = t end
    function M:SetFormattedText(f, ...) self.text = f:format(...) end
    function M:SetColorTexture(r, g, b, a)
        self.color = { r, g, b, a }
        s.paints = (s.paints or 0) + 1
    end
    function M:GetStringWidth() return #tostring(self.text) * 12 end
    function M:SetTextScale(v) self.textScale = v end
    function M:SetPropagateKeyboardInput(v) self.propagate = v end
    function M:CreateTexture() return new("Texture", self) end
    function M:GetHeight() return 22 end
    function M:GetFrameLevel() return 1 end
    local function frame(kind, _, parent)
        s.created = s.created + 1
        local f = new(kind, parent)
        s.frames[#s.frames + 1] = f
        return f
    end
    local S = {
        Get = function(k) local v = s.settings[k]; if v == nil and k == "enabled" then return true end; return v end,
        Set = function(k, v) s.settings[k] = v end,
    }
    local ns = {
        L = dofile("Tools/regression/locale_stub.lua").L, QoLSettings = S,
        QoLConstants = dofile("Tools/regression/qol_constants.lua"),
        THEME = { bg = {}, panel = { r = 0, g = 0, b = 0 }, muted = {}, accent = {}, fg = {} },
        UI = { CenterPosition = function() return { point = "CENTER", relPoint = "CENTER", x = 1, y = 2 } end,
            CloseOnEscape = function(self, key)
                if key == "ESCAPE" then
                    self:Hide()
                    self:SetPropagateKeyboardInput(false)
                else
                    self:SetPropagateKeyboardInput(true)
                end
            end },
        Shared = { Style = dofile("Tools/regression/shared_style.lua"),
            Parts = { TitleBar = function(window) return frame("Button", nil, window) end,
                Backdrop = function() return any end },
            Settings = { Page = function() return { Card = function(_, card) s.card = card end } end } },
        AccountSettings = function() return s.account end,
        AllowOffscreen = function() end, Hairline = function() end,
        Solid = function(parent) return new("Texture", parent) end,
        Border = function(parent) return new("Border", parent) end,
        Font = function(parent) return new("FontString", parent) end,
        Print = function(msg) s.printed = msg end,
        Confirm = function(_, fn) fn() end,
        RegisterMinimapFeature = function(feature) s.minimap = feature end,
        FlightGameHideButton = function(parent)
            local b = frame("Button", nil, parent)
            b.shown = false
            s.eye = b
            return b
        end,
        FlightGameOffered = function(reason) return reason == "flight" end,
    }
    local qualities = {}
    for q = 0, 6 do qualities[q] = { r = q / 10, g = 0, b = 0 } end
    local env = setmetatable({
        _G = { NaowhForever = ns },
        CreateFrame = frame, UIParent = new("Frame"),
        GetTime = function() return s.now end,
        InCombatLockdown = function() return s.combat end,
        UnitOnTaxi = function() return s.taxi end,
        ITEM_QUALITY_COLORS = qualities,
        BreakUpLargeNumbers = function(n) return tostring(n) end,
        wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
        hooksecurefunc = function(t, k, fn) local old = t[k]; t[k] = function(...) old(...); fn(...) end end,
    }, { __index = _G })
    local chunk = assert(loadfile("NaowhForever_QoL/Travel/BlockDrop.lua"))
    setfenv(chunk, env)
    chunk()
    s.ns, s.R = ns, ns.BlockDropRules
    function s.window()
        for _, f in ipairs(s.frames) do if f.cells then return f end end
    end
    function s.key(key)
        local w = s.window()
        w.propagate = nil
        w.scripts.OnKeyDown(w, key)
        return w.propagate
    end
    function s.update()
        local w = s.window()
        if w.scripts.OnUpdate then w.scripts.OnUpdate(w) end
    end
    function s.watching()
        for _, f in ipairs(s.frames) do if f.events.PLAYER_REGEN_DISABLED then return true end end
        return false
    end
    return s
end

local function Cells(R, k, r)
    local out = {}
    local cells = R.turns[k][r]
    for i = 1, #cells, 2 do out[#out + 1] = cells[i] .. "," .. cells[i + 1] end
    table.sort(out)
    return table.concat(out, " ")
end

do
    local s = fixture()
    local R = s.R
    check("seven pieces of four cells each, in four turns", #R.turns == 7 and #R.turns[1][3] == 8)
    for k = 1, 7 do
        local seen = {}
        for r = 0, 3 do
            local cells = R.turns[k][r]
            for i = 1, #cells, 2 do
                local key = cells[i] .. "," .. cells[i + 1]
                check("piece " .. k .. " turn " .. r .. " has no cell twice", not seen[r .. key])
                seen[r .. key] = true
            end
        end
    end
    check("the square looks the same every turn", Cells(R, 2, 0) == Cells(R, 2, 1) and Cells(R, 2, 0) == Cells(R, 2, 3))
    check("the bar stands up when turned", Cells(R, 1, 0) == "0,1 1,1 2,1 3,1" and Cells(R, 1, 1) == "2,0 2,1 2,2 2,3")

    check("an empty board fits a piece at the top", R.Fits(3, 0, 0, 0))
    check("a piece above the board still fits", R.Fits(3, 0, 0, -1))
    check("but not past the walls or the floor", not R.Fits(3, 0, -1, 0) and not R.Fits(3, 0, 8, 0)
        and not R.Fits(3, 0, 0, 19))
    R.board[19 * R.COLS + 2] = 3
    check("nor over a filled cell", not R.Fits(3, 0, 0, 18) and R.Fits(3, 0, 0, 17))
    R.board[19 * R.COLS + 2] = 0

    for col = 0, R.COLS - 1 do R.board[19 * R.COLS + col + 1] = 1 end
    R.board[18 * R.COLS + 5] = 4
    R.board[17 * R.COLS + 1] = 6
    check("a full row clears", R.ClearLines() == 1)
    check("and the rows above drop by one", R.board[19 * R.COLS + 5] == 4 and R.board[18 * R.COLS + 1] == 6
        and R.board[17 * R.COLS + 1] == 0 and R.board[1] == 0)
    for row = 18, 19 do
        for col = 0, R.COLS - 1 do R.board[row * R.COLS + col + 1] = 2 end
    end
    check("two full rows clear together", R.ClearLines() == 2)
    local empty = true
    for i = 1, R.COLS * R.ROWS do if R.board[i] ~= 0 then empty = false end end
    check("leaving the board empty", empty)
    check("nothing full, nothing cleared", R.ClearLines() == 0)

    check("the fall speeds up each level", R.Interval(2) < R.Interval(1) and R.Interval(1) == 0.8)
    check("but never past its fastest", R.Interval(100) == R.Interval(200) and R.Interval(100) > 0)
    local kinds = {}
    for _ = 1, 7 do kinds[R.Draw()] = true end
    local all = true
    for k = 1, 7 do all = all and kinds[k] end
    check("each seven pieces drawn hold one of each", all)

    local P = R.ClearPoints
    check("no lines, no points", P(0, 3, 0, false, false) == 0)
    check("one to four lines score by the table", P(1, 1, 0, false, false) == 100 and P(4, 1, 0, false, false) == 800)
    check("times the level", P(2, 3, 0, false, false) == 900)
    check("back-to-back four lines score half again", P(4, 1, 0, true, false) == 1200)
    check("each clear in a row before adds to it", P(1, 1, 2, false, false) == 200)
    check("emptying the board adds a bonus", P(1, 1, 0, false, true) == 2100)
end

local function Shown(grid)
    for i = 1, #grid do
        local c = grid[i].color
        if grid[i].shown and c then return c[1], c[4] end
    end
end

do
    local s = fixture({ blockDrop = true })
    s.ns.BlockDropPlay(nil)
    local w = s.window()
    check("waiting: Hold and Next are empty", not Shown(w.hold) and not Shown(w.next[1]) and not Shown(w.next[3]))
    s.key("ENTER")
    check("Enter starts a round too", w.scripts.OnUpdate and not w.message.shown)
    check("Next shows three pieces", Shown(w.next[1]) and Shown(w.next[2]) and Shown(w.next[3]))
    check("Enter during a round goes on to chat", s.key("ENTER") == true)
    check("Q and Ctrl turn back, kept from the game", s.key("Q") == false and s.key("LCTRL") == false)

    local second = Shown(w.next[2])
    check("C holds the piece, kept from the game", s.key("C") == false and Shown(w.hold) ~= nil)
    local held, alpha = Shown(w.hold)
    check("the held piece greys until the next piece locks", alpha < 1)
    check("and the queue moves up one", Shown(w.next[1]) == second)
    local coming = Shown(w.next[1])
    s.key("E")
    check("a second hold for the same piece does nothing", Shown(w.hold) == held)
    s.key("SPACE")
    local _, after = Shown(w.hold)
    check("locking a piece frees Hold again", after == 1)
    s.key("LSHIFT")
    check("Shift swaps the piece in play into Hold", Shown(w.hold) == coming)

    s.key("P")
    check("Enter carries on a paused game", s.key("ENTER") == false and not w.message.shown and w.scripts.OnUpdate)
end

do
    local s = fixture()
    check("off by default: nothing is built and Play does nothing", s.created == 0 and s.card and s.card.switch == "blockDrop")
    s.ns.BlockDropPlay(nil)
    check("still nothing", s.created == 0)
    s.ns.ToggleBlockDrop()
    check("the command says where to turn it on", s.printed and s.printed:find("Map & Travel", 1, true) and s.created == 0)
    check("the minimap entry toggles it", s.minimap.open == s.ns.ToggleBlockDrop)
end

do
    local s = fixture({ blockDrop = true })
    s.combat = true
    s.ns.BlockDropPlay(nil)
    check("it does not open in combat", s.created == 0 and s.printed:find("combat", 1, true))
    s.combat = false
    s.ns.BlockDropPlay(nil)
    local w = s.window()
    check("out of combat it opens, waiting for a start", w.shown and w.message.shown and s.watching())
    check("a key with no round running goes on to the game", s.key("LEFT") == true)
    check("Space starts a round and is kept from the game", s.key("SPACE") == false and not w.message.shown
        and w.scripts.OnUpdate)
    check("arrow keys are kept from the game while it runs", s.key("LEFT") == false and s.key("UP") == false)
    check("other keys still go on to it", s.key("M") == true)

    local score = tonumber(w.stats[1].text)
    s.key("SPACE")
    check("a hard drop scores for the cells it fell", tonumber(w.stats[1].text) > score)
    local filled = 0
    for i = 1, 200 do if s.R.board[i] ~= 0 then filled = filled + 1 end end
    check("and locks the piece into the board", filled == 4)

    s.now = s.now + 10
    s.update()
    filled = 0
    for i = 1, 200 do if s.R.board[i] ~= 0 then filled = filled + 1 end end
    check("time makes the next piece fall without locking it", filled == 4 and w.scripts.OnUpdate)

    s.key("P")
    check("P pauses: the fall stops and says so", w.message.shown and not w.scripts.OnUpdate)
    check("while paused, game keys go on to the game", s.key("LEFT") == true)
    s.key("P")
    check("P again carries on", not w.message.shown and w.scripts.OnUpdate)

    for _ = 1, 40 do
        if not w.scripts.OnUpdate then break end
        s.key("SPACE")
    end
    check("stacking to the top ends the round", w.message.shown and not w.scripts.OnUpdate)
    check("with the best score kept for the account", (s.account.blockDropBest or 0) > 0)
    local best = s.account.blockDropBest
    check("Space plays again", s.key("SPACE") == false and w.scripts.OnUpdate)
    s.ns.BlockDropDismiss("flight")
    check("landing closes only what a flight opened", w.shown)
    s.key("ESCAPE")
    check("Escape closes it", not w.shown and not s.watching())
    check("a smaller score leaves the best alone", s.account.blockDropBest == best)
    s.card.rows[3].button()
    check("Reset Best clears it", s.account.blockDropBest == nil)
end

do
    local s = fixture({ blockDrop = true })
    math.randomseed(1)
    s.ns.BlockDropPlay(nil)
    local w = s.window()
    local R = s.R
    local function fillBottom(rows)
        for row = R.ROWS - rows, R.ROWS - 1 do
            for col = 0, R.COLS - 1 do R.board[row * R.COLS + col + 1] = 3 end
        end
    end
    s.key("SPACE")
    check("no row flashes before a clear", not w.flashes[19].shown and not w.flashes[18].shown)
    fillBottom(2)
    s.key("SPACE")
    check("a first clear names no combo", not w.callout.shown and tonumber(w.stats[2].text) == 2)
    check("the cleared rows flash", w.flashes[19].shown and w.flashes[18].shown and not w.flashes[17].shown)
    fillBottom(1)
    s.key("SPACE")
    check("the second clear in a row is Combo x2", w.callout.shown and w.callout.label.text == "Combo x2")
    fillBottom(4)
    s.key("SPACE")
    check("four lines at once say so", w.callout.label.text == "Four Lines!")
    fillBottom(3)
    s.key("SPACE")
    check("the tenth line calls out the new level", w.callout.label.text == "Level 2"
        and tonumber(w.stats[3].text) == 2)
    check("a score that fits keeps its full size", w.stats[1].textScale == 1)
    local before = s.paints
    s.key("LEFT")
    check("a move repaints only the cells that change", s.paints - before <= 80)
    fillBottom(1)
    s.key("SPACE")
    s.key("ESCAPE")
    s.ns.BlockDropPlay(nil)
    local lit = false
    for row = 0, R.ROWS - 1 do lit = lit or w.flashes[row].shown end
    check("closing mid-flash leaves no row lit on the next open", w.shown and not lit)
end

do
    local s = fixture({ blockDrop = true })
    s.taxi = true
    s.ns.ToggleBlockDrop()
    local w = s.window()
    check("opened in flight, it offers the eye", s.eye.shown)
    s.key("SPACE")
    check("which hides while a round runs", not s.eye.shown)
    s.key("SPACE")
    s.ns.BlockDropDismiss("flight")
    check("landing closes a game the flight opened", not w.shown)
    check("and keeps a best scored mid-round", (s.account.blockDropBest or 0) > 0)
end

do
    local s = fixture({ blockDrop = true })
    s.ns.BlockDropPlay("flight")
    local w = s.window()
    s.key("SPACE")
    s.combat = true
    for _, f in ipairs(s.frames) do
        if f.events.PLAYER_REGEN_DISABLED then f.scripts.OnEvent(f, "PLAYER_REGEN_DISABLED") end
    end
    check("combat closes it", not w.shown and not w.scripts.OnUpdate)
    s.combat = false
    s.ns.BlockDropPlay(nil)
    s.ns.QoLSettings.Set("blockDrop", false)
    check("turning it off closes it", not w.shown)
end

print(checks .. " block drop checks passed")
