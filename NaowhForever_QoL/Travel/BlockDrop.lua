-- BlockDrop.lua: Block Drop, a falling-blocks game for flights and any time with /nf blocks.
local ns = _G.NaowhForever

local GetTime = GetTime
local floor, max, random = math.floor, math.max, math.random

local S = ns.QoLSettings
local T = ns.THEME
local UI = ns.UI
local Parts, St = ns.Shared.Parts, ns.Shared.Style
local BORDER_RGB = St.BORDER_RGB

local COLS, ROWS = 10, 20
local KINDS = 7
local SHAPES = {
    { 4, 0, 1, 1, 1, 2, 1, 3, 1 },
    { 2, 0, 0, 1, 0, 0, 1, 1, 1 },
    { 3, 1, 0, 0, 1, 1, 1, 2, 1 },
    { 3, 1, 0, 2, 0, 0, 1, 1, 1 },
    { 3, 0, 0, 1, 0, 1, 1, 2, 1 },
    { 3, 0, 0, 0, 1, 1, 1, 2, 1 },
    { 3, 2, 0, 0, 1, 1, 1, 2, 1 },
}
local KIND_QUALITY = { 5, 1, 4, 2, 6, 3, 0 }
local TURNS = 4
local KICKS = { 0, -1, 1, -2, 2 }
local QUEUE = 3
local LINE_POINTS = { 100, 300, 500, 800 }
local BIG_CLEAR, B2B_RATE = 4, 1.5
local COMBO_POINTS, ALL_CLEAR_POINTS = 50, 2000
local SOFT_POINTS, HARD_POINTS = 1, 2
local LINES_PER_LEVEL = 10
local FIRST_FALL, FALL_STEP, MIN_FALL = 0.8, 0.85, 0.08
local REPEAT_DELAY, REPEAT_EVERY = 0.17, 0.05
local CALLOUT_TIME = 1.2
local IDLE, RUNNING, PAUSED, OVER = 1, 2, 3, 4
local KEYS = { LEFT = "left", A = "left", RIGHT = "right", D = "right", DOWN = "down", S = "down",
    UP = "cw", W = "cw", X = "cw", Z = "ccw", Q = "ccw", LCTRL = "ccw", RCTRL = "ccw",
    C = "hold", E = "hold", LSHIFT = "hold", RSHIFT = "hold", SPACE = "drop", P = "pause" }
local REPEATS = { left = true, right = true, down = true }
local START_KEYS = { SPACE = true, ENTER = true }

local PAGE = "QoL/Travel"
local PAD, SIDE_GAP, SIDE_W = 10, 10, 84
local HEADER_H = St.WINDOW_HEADER
local CELL, CELL_GAP, SMALL_CELL = 16, 1, 12
local PREVIEW_COLS, PREVIEW_ROWS, PREVIEW_GAP = 4, 2, 8
local BOARD_W, BOARD_H = COLS * CELL, ROWS * CELL
local PANEL_W = PAD + SIDE_W + SIDE_GAP + BOARD_W + SIDE_GAP + SIDE_W + PAD
local PANEL_H = HEADER_H + PAD + BOARD_H + PAD
local PANEL_ALPHA = 0.96
local EMPTY_ALPHA, GHOST_ALPHA, HOLD_USED_ALPHA = 0.5, 0.25, 0.4
local LABEL_SIZE, VALUE_SIZE, LABEL_GAP, STAT_GAP = 10, 16, 2, 10
local HINT_SIZE, SUB_SIZE, HELP_SIZE, CALLOUT_SIZE, LINE_GAP = 18, 11, 10, 16, 6
local PREVIEW_TOP, CALLOUT_TOP = 18, 60
local MESSAGE_LEVEL = 5
local HIDE_GAP = 4
local DEFAULT_Y = 40

local TEXT_TITLE = "Block Drop"
local TEXT_IN_COMBAT = ns.L("Block Drop can't open in combat.")
local TEXT_OFF = ns.L("Block Drop is off. Turn it on in Map & Travel > Flight Games.")
local TEXT_HOLD, TEXT_NEXT = ns.L("Hold"), ns.L("Next")
local STAT_LABELS = { ns.L("Score"), ns.L("Lines"), ns.L("Level"), ns.L("Best") }
local TEXT_START = ns.L("Click or press Space")
local TEXT_START_SUB = ns.L("Clear lines before you land.")
local TEXT_PAUSED = ns.L("Paused")
local TEXT_PAUSED_SUB = ns.L("Press P or Enter to carry on.")
local TEXT_OVER = ns.L("Game Over")
local TEXT_NEW_BEST = ns.L("New Best!")
local TEXT_OVER_SUB = ns.L("Click or press Space to play again.")
local TEXT_HELP = ns.L("Arrows move\nUp turns, Z back\nSpace drops\nC holds\nP pauses")
local TEXT_ALL_CLEAR = ns.L("All Clear!")
local TEXT_B2B = ns.L("Back-to-Back")
local TEXT_FOUR = ns.L("Four Lines!")
local TEXT_COMBO = ns.L("Combo x%d")
local TEXT_SUMMARY_BEST = ns.L("Best %s")
local TEXT_SUMMARY_NONE = ns.L("No best yet")
local TEXT_RESET = "Clear your Block Drop best score?"
local TEXT_COUNT = "%d"
local TEXT_FLIGHT = "flight"

local turns = {}
local board, bag, queue = {}, {}, {}
local panel, openedFor, events
local state = IDLE
local kind, turn, px, py = 1, 0, 0, 0
local holdKind, canHold = 0, true
local score, lines, level, fallAt = 0, 0, 1, 0
local combo, backToBack = -1, false
local heldAction, repeatAt, calloutUntil = nil, 0, nil

for k = 1, KINDS do
    local shape, size = SHAPES[k], SHAPES[k][1]
    local list = {}
    for r = 0, TURNS - 1 do
        local cells = {}
        for i = 2, #shape, 2 do
            local x, y = shape[i], shape[i + 1]
            for _ = 1, r do x, y = size - 1 - y, x end
            cells[#cells + 1] = x
            cells[#cells + 1] = y
        end
        list[r] = cells
    end
    turns[k] = list
end
for i = 1, COLS * ROWS do board[i] = 0 end

local function On()
    return (S.Get("enabled") and S.Get("blockDrop")) and true or false
end

local function Fits(k, r, x, y)
    local cells = turns[k][r]
    for i = 1, #cells, 2 do
        local cx, cy = x + cells[i], y + cells[i + 1]
        if cx < 0 or cx >= COLS or cy >= ROWS then return false end
        if cy >= 0 and board[cy * COLS + cx + 1] ~= 0 then return false end
    end
    return true
end

local function ClearLines()
    local cleared, write = 0, ROWS - 1
    for row = ROWS - 1, 0, -1 do
        local full = true
        for col = 0, COLS - 1 do
            if board[row * COLS + col + 1] == 0 then full = false break end
        end
        if full then
            cleared = cleared + 1
        else
            if write ~= row then
                for col = 0, COLS - 1 do board[write * COLS + col + 1] = board[row * COLS + col + 1] end
            end
            write = write - 1
        end
    end
    for i = 1, (write + 1) * COLS do board[i] = 0 end
    return cleared
end

local function Empty()
    for i = 1, COLS * ROWS do
        if board[i] ~= 0 then return false end
    end
    return true
end

local function ClearPoints(cleared, lvl, streak, b2b, allClear)
    if cleared == 0 then return 0 end
    local points = LINE_POINTS[cleared]
    if b2b then points = floor(points * B2B_RATE) end
    points = points + COMBO_POINTS * streak
    if allClear then points = points + ALL_CLEAR_POINTS end
    return points * lvl
end

local function Interval(lvl)
    return max(MIN_FALL, FIRST_FALL * FALL_STEP ^ (lvl - 1))
end

local function Draw()
    if #bag == 0 then
        for i = 1, KINDS do bag[i] = i end
        for i = KINDS, 2, -1 do
            local j = random(i)
            bag[i], bag[j] = bag[j], bag[i]
        end
    end
    return table.remove(bag)
end

ns.BlockDropRules = { COLS = COLS, ROWS = ROWS, board = board, turns = turns, Fits = Fits,
    ClearLines = ClearLines, ClearPoints = ClearPoints, Interval = Interval, Draw = Draw,
    LINE_POINTS = LINE_POINTS }

local function Best()
    return ns.AccountSettings().blockDropBest
end

local Look = {}

function Look.Cell(tex, k, alpha)
    if k == 0 then
        tex:SetColorTexture(T.panel.r, T.panel.g, T.panel.b, EMPTY_ALPHA)
    else
        local c = ITEM_QUALITY_COLORS[KIND_QUALITY[k]]
        tex:SetColorTexture(c.r, c.g, c.b, alpha or 1)
    end
end

local function NewGrid(parent, cols, rows, size)
    local cells = {}
    for row = 0, rows - 1 do
        for col = 0, cols - 1 do
            local tex = parent:CreateTexture(nil, "ARTWORK")
            tex:SetSize(size - CELL_GAP, size - CELL_GAP)
            tex:SetPoint("TOPLEFT", col * size, -row * size)
            cells[row * cols + col + 1] = tex
        end
    end
    return cells
end

local function NewPreview(column, y)
    local frame = CreateFrame("Frame", nil, column)
    frame:SetPoint("TOPLEFT", 0, -y)
    frame:SetSize(PREVIEW_COLS * SMALL_CELL, PREVIEW_ROWS * SMALL_CELL)
    return NewGrid(frame, PREVIEW_COLS, PREVIEW_ROWS, SMALL_CELL), frame
end

local function Label(parent, text)
    local label = ns.Font(parent, LABEL_SIZE, nil, T.muted)
    label:SetText(text)
    return label
end

function Look.Header(f)
    local rule = ns.Solid(f, "ARTWORK", BORDER_RGB, 1)
    rule:SetPoint("TOPLEFT", 0, -HEADER_H)
    rule:SetPoint("TOPRIGHT", 0, -HEADER_H)
    ns.Hairline(rule, "h")
    f.close = Parts.TitleBar(f, TEXT_TITLE, "", PAGE)
    local hideButton = ns.FlightGameHideButton
    if not hideButton then return end
    f.notOnFlights = hideButton(f, f.close:GetHeight())
    f.notOnFlights:SetPoint("RIGHT", f.close, "LEFT", -HIDE_GAP, 0)
end

function Look.Board(f)
    local area = CreateFrame("Frame", nil, f)
    area:SetPoint("TOPLEFT", PAD + SIDE_W + SIDE_GAP, -(HEADER_H + PAD))
    area:SetSize(BOARD_W, BOARD_H)
    area:EnableMouse(true)
    f.area = area
    f.cells = NewGrid(area, COLS, ROWS, CELL)
    f.callout = ns.Font(area, CALLOUT_SIZE, "OUTLINE", T.accent)
    f.callout:SetPoint("TOP", 0, -CALLOUT_TOP)
    f.callout:Hide()
    local message = CreateFrame("Frame", nil, area)
    message:SetAllPoints()
    message:SetFrameLevel(area:GetFrameLevel() + MESSAGE_LEVEL)
    message.shade = ns.Solid(message, "BACKGROUND", T.bg, PANEL_ALPHA)
    message.shade:SetAllPoints()
    message.hint = ns.Font(message, HINT_SIZE, nil, T.accent)
    message.hint:SetPoint("BOTTOM", message, "CENTER", 0, LINE_GAP)
    message.sub = ns.Font(message, SUB_SIZE, nil, T.muted)
    message.sub:SetPoint("TOP", message, "CENTER", 0, 0)
    message.sub:SetWidth(BOARD_W - 2 * PAD)
    f.message = message
end

local function Column(f, anchor, x)
    local column = CreateFrame("Frame", nil, f)
    column:SetPoint("TOPLEFT", f.area, anchor, x, 0)
    column:SetSize(SIDE_W, BOARD_H)
    return column
end

function Look.Left(f)
    local column = Column(f, "TOPLEFT", -(SIDE_GAP + SIDE_W))
    Label(column, TEXT_HOLD):SetPoint("TOPLEFT")
    local hold, frame = NewPreview(column, PREVIEW_TOP)
    f.hold = hold
    f.stats = {}
    local above = frame
    for i, name in ipairs(STAT_LABELS) do
        local key = Label(column, name)
        key:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -STAT_GAP)
        local value = ns.Font(column, VALUE_SIZE)
        value:SetPoint("TOPLEFT", key, "BOTTOMLEFT", 0, -LABEL_GAP)
        f.stats[i] = value
        above = value
    end
end

function Look.Right(f)
    local column = Column(f, "TOPRIGHT", SIDE_GAP)
    Label(column, TEXT_NEXT):SetPoint("TOPLEFT")
    f.next = {}
    for i = 1, QUEUE do
        f.next[i] = NewPreview(column, PREVIEW_TOP + (i - 1) * (PREVIEW_ROWS * SMALL_CELL + PREVIEW_GAP))
    end
    local help = ns.Font(column, HELP_SIZE, nil, T.muted)
    help:SetPoint("BOTTOMLEFT")
    help:SetWidth(SIDE_W)
    help:SetJustifyH("LEFT")
    help:SetText(TEXT_HELP)
end

function Look.New(f)
    f:SetSize(PANEL_W, PANEL_H)
    f.backdrop = Parts.Backdrop(f)
    f.backdrop:Paint(PANEL_ALPHA)
    ns.Border(f, BORDER_RGB)
    Look.Header(f)
    Look.Board(f)
    Look.Left(f)
    Look.Right(f)
end

function Look.Message(f, hint, sub)
    f.message.hint:SetText(hint)
    f.message.sub:SetText(sub)
    f.message:SetShown(hint ~= nil)
end

function Look.Preview(grid, k, alpha)
    for i = 1, #grid do Look.Cell(grid[i], 0) end
    if k == 0 then return end
    local cells = turns[k][0]
    local top = k == 1 and 1 or 0
    for i = 1, #cells, 2 do
        Look.Cell(grid[(cells[i + 1] - top) * PREVIEW_COLS + cells[i] + 1], k, alpha)
    end
end

local function PaintQueue()
    for i = 1, QUEUE do Look.Preview(panel.next[i], queue[i] or 0) end
end

local function PaintHold()
    Look.Preview(panel.hold, holdKind, canHold and 1 or HOLD_USED_ALPHA)
end

local function PaintStats()
    local s = panel.stats
    s[1]:SetFormattedText(TEXT_COUNT, score)
    s[2]:SetFormattedText(TEXT_COUNT, lines)
    s[3]:SetFormattedText(TEXT_COUNT, level)
    s[4]:SetText(BreakUpLargeNumbers(max(Best() or 0, score)))
end

local function PaintPiece(k, x, y, alpha)
    local cells = turns[k][turn]
    for i = 1, #cells, 2 do
        local cx, cy = x + cells[i], y + cells[i + 1]
        if cy >= 0 then Look.Cell(panel.cells[cy * COLS + cx + 1], k, alpha) end
    end
end

local function Paint()
    for i = 1, COLS * ROWS do Look.Cell(panel.cells[i], board[i]) end
    if state == RUNNING or state == PAUSED then
        local ghost = py
        while Fits(kind, turn, px, ghost + 1) do ghost = ghost + 1 end
        if ghost ~= py then PaintPiece(kind, px, ghost, GHOST_ALPHA) end
        PaintPiece(kind, px, py, 1)
    end
    PaintStats()
end

local function Callout(text)
    panel.callout:SetText(text)
    panel.callout:SetShown(text ~= nil)
    calloutUntil = text and GetTime() + CALLOUT_TIME or nil
end

local function SaveBest()
    local account = ns.AccountSettings()
    if score <= 0 or score <= (account.blockDropBest or 0) then return false end
    account.blockDropBest = score
    return true
end

local function Stop()
    panel:SetScript("OnUpdate", nil)
    heldAction = nil
end

local function GameOver()
    Stop()
    state = OVER
    Callout(nil)
    local record = SaveBest()
    Paint()
    Look.Message(panel, record and TEXT_NEW_BEST or TEXT_OVER, TEXT_OVER_SUB)
end

local function Spawn(k)
    kind, turn = k, 0
    px, py = floor((COLS - SHAPES[k][1]) / 2), k == 1 and -1 or 0
    if not Fits(kind, turn, px, py) then return GameOver() end
    fallAt = GetTime() + Interval(level)
end

local function NextPiece()
    local k = table.remove(queue, 1)
    queue[QUEUE] = Draw()
    PaintQueue()
    Spawn(k)
end

local function Scored(cleared)
    if cleared == 0 then
        combo = -1
        return
    end
    combo = combo + 1
    local big = cleared == BIG_CLEAR
    local b2b = big and backToBack
    local allClear = Empty()
    backToBack = big
    score = score + ClearPoints(cleared, level, combo, b2b, allClear)
    lines = lines + cleared
    level = floor(lines / LINES_PER_LEVEL) + 1
    if allClear then
        Callout(TEXT_ALL_CLEAR)
    elseif b2b then
        Callout(TEXT_B2B)
    elseif big then
        Callout(TEXT_FOUR)
    elseif combo > 0 then
        Callout(TEXT_COMBO:format(combo + 1))
    end
end

local function Lock()
    local cells = turns[kind][turn]
    for i = 1, #cells, 2 do
        local cy = py + cells[i + 1]
        if cy < 0 then return GameOver() end
        board[cy * COLS + px + cells[i] + 1] = kind
    end
    Scored(ClearLines())
    canHold = true
    PaintHold()
    NextPiece()
end

local function Fall()
    if Fits(kind, turn, px, py + 1) then
        py = py + 1
        fallAt = GetTime() + Interval(level)
    else
        Lock()
    end
end

local function Turn(dir)
    local r = (turn + dir) % TURNS
    for _, kick in ipairs(KICKS) do
        if Fits(kind, r, px + kick, py) then
            turn, px = r, px + kick
            return
        end
    end
end

local function Hold()
    if not canHold then return end
    canHold = false
    local held = holdKind
    holdKind = kind
    PaintHold()
    if held == 0 then NextPiece() else Spawn(held) end
end

local Tick

local function Pause()
    if state == RUNNING then
        Stop()
        state = PAUSED
        Look.Message(panel, TEXT_PAUSED, TEXT_PAUSED_SUB)
    elseif state == PAUSED then
        state = RUNNING
        Look.Message(panel, nil)
        fallAt = GetTime() + Interval(level)
        panel:SetScript("OnUpdate", Tick)
    end
end

local function Act(action)
    if action == "pause" then return Pause() end
    if action == "left" or action == "right" then
        local step = action == "left" and -1 or 1
        if Fits(kind, turn, px + step, py) then px = px + step end
    elseif action == "down" then
        if Fits(kind, turn, px, py + 1) then score = score + SOFT_POINTS end
        Fall()
    elseif action == "cw" or action == "ccw" then
        Turn(action == "cw" and 1 or -1)
    elseif action == "hold" then
        Hold()
    elseif action == "drop" then
        while Fits(kind, turn, px, py + 1) do
            py = py + 1
            score = score + HARD_POINTS
        end
        Lock()
    end
    if state ~= OVER then Paint() end
end

function Tick()
    local now = GetTime()
    if calloutUntil and now >= calloutUntil then Callout(nil) end
    if heldAction and now >= repeatAt then
        repeatAt = now + REPEAT_EVERY
        Act(heldAction)
    end
    if state == RUNNING and now >= fallAt then
        Fall()
        if state == RUNNING then Paint() end
    end
end

local function Reset()
    for i = 1, COLS * ROWS do board[i] = 0 end
    score, lines, level = 0, 0, 1
    holdKind, canHold = 0, true
    combo, backToBack = -1, false
end

local function Start()
    Reset()
    wipe(bag)
    for i = 1, QUEUE do queue[i] = Draw() end
    state = RUNNING
    Look.Message(panel, nil)
    Callout(nil)
    if panel.notOnFlights then panel.notOnFlights:Hide() end
    PaintHold()
    NextPiece()
    if state ~= RUNNING then return end
    Paint()
    panel:SetScript("OnUpdate", Tick)
end

local function Idle()
    Stop()
    state = IDLE
    Reset()
    wipe(queue)
    Callout(nil)
    PaintQueue()
    PaintHold()
    Paint()
    Look.Message(panel, TEXT_START, TEXT_START_SUB)
    if panel.notOnFlights then panel.notOnFlights:SetShown(ns.FlightGameOffered(openedFor)) end
end

local function OnKeyDown(self, key)
    if InCombatLockdown() then return end
    local action = KEYS[key]
    local resume = state == PAUSED and (action == "pause" or key == "ENTER")
    if state == RUNNING and action or resume then
        self:SetPropagateKeyboardInput(false)
        local act = resume and "pause" or action
        if act == heldAction then return end
        Act(act)
        if REPEATS[act] and state == RUNNING then
            heldAction, repeatAt = act, GetTime() + REPEAT_DELAY
        end
    elseif (state == IDLE or state == OVER) and START_KEYS[key] then
        self:SetPropagateKeyboardInput(false)
        Start()
    else
        UI.CloseOnEscape(self, key)
    end
end

local function OnKeyUp(_, key)
    if KEYS[key] == heldAction then heldAction = nil end
end

local function OnAreaDown(_, button)
    if button == "LeftButton" and (state == IDLE or state == OVER) then Start() end
end

local function OnDragStop(self)
    self:StopMovingOrSizing()
    S.Set("blockDropPos", UI.CenterPosition(self))
end

local function OnShow(self)
    if not InCombatLockdown() then
        self:EnableKeyboard(true)
        self:SetPropagateKeyboardInput(true)
    end
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
end

local function OnHide(self)
    events:UnregisterAllEvents()
    if state == RUNNING or state == PAUSED then SaveBest() end
    if not InCombatLockdown() then self:SetPropagateKeyboardInput(true) end
    openedFor = nil
    Idle()
end

local function Build()
    panel = CreateFrame("Frame", nil, UIParent)
    panel:SetFrameStrata("HIGH")
    panel:SetToplevel(true)
    panel:SetMovable(true)
    panel:SetClampedToScreen(true)
    ns.AllowOffscreen(panel)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    Look.New(panel)
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", OnDragStop)
    panel:SetScript("OnKeyDown", OnKeyDown)
    panel:SetScript("OnKeyUp", OnKeyUp)
    panel:SetScript("OnShow", OnShow)
    panel:SetScript("OnHide", OnHide)
    panel.area:SetScript("OnMouseDown", OnAreaDown)
    events = CreateFrame("Frame")
    events:SetScript("OnEvent", function() panel:Hide() end)
    panel:Hide()
end

local function Place()
    local pos = S.Get("blockDropPos")
    panel:ClearAllPoints()
    if type(pos) == "table" and pos.point then
        panel:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        panel:SetPoint("CENTER", UIParent, "CENTER", 0, DEFAULT_Y)
    end
end

local function Open(reason)
    if not On() then return end
    if InCombatLockdown() then
        ns.Print(TEXT_IN_COMBAT)
        return
    end
    if not panel then Build() end
    if panel:IsShown() then return end
    openedFor = reason
    Place()
    Idle()
    panel:Show()
end

function ns.BlockDropOn()
    return On()
end

function ns.BlockDropPlay(reason)
    Open(reason)
end

function ns.BlockDropDismiss(reason)
    if not (panel and panel:IsShown()) then return end
    if reason and openedFor ~= reason then return end
    panel:Hide()
end

function ns.ToggleBlockDrop()
    if panel and panel:IsShown() then
        panel:Hide()
    elseif not On() then
        ns.Print(TEXT_OFF)
    else
        Open(UnitOnTaxi("player") and TEXT_FLIGHT or nil)
    end
end

hooksecurefunc(S, "Set", function(key)
    if (key == "enabled" or key == "blockDrop") and not On() then ns.BlockDropDismiss() end
end)

local function ResetPosition()
    S.Set("blockDropPos", nil)
    if panel then Place() end
end

local function ForgetBest()
    ns.AccountSettings().blockDropBest = nil
    if panel and panel:IsShown() and state == IDLE then PaintStats() end
end

local function Summary()
    local best = Best()
    return best and TEXT_SUMMARY_BEST:format(BreakUpLargeNumbers(best)) or TEXT_SUMMARY_NONE
end

ns.Shared.Settings.Page("QoL/Travel", S):Card({
    id = "blockDrop", name = "Block Drop", order = 28, switch = "blockDrop",
    help = "Stack falling blocks and clear full lines before you land.",
    summary = Summary,
    rows = {
        { label = "Play Now", buttonText = "Play", button = function() ns.BlockDropPlay(nil) end,
          help = "Opens Block Drop now, out of combat." },
        { label = "Block Drop Position", buttonText = "Reset", button = ResetPosition,
          help = "Puts Block Drop back where it first opened." },
        { label = "Reset Best", buttonText = "Reset", button = function() ns.Confirm(TEXT_RESET, ForgetBest) end,
          always = true, help = "Clears your Block Drop best score on every character." },
    },
})

ns.RegisterMinimapFeature({
    id = "BlockDrop", name = "Block Drop", icon = "Interface\\Icons\\INV_Misc_Gem_Variety_01",
    open = ns.ToggleBlockDrop, tooltip = "Click to open or close Block Drop.",
})
