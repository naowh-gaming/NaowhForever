-- Players.lua: the panel's Players view: the players you grouped with lately and the ones you marked, each with Liked, Avoid and a note (ns.GroupFinder.UI.PlayersView).
local ns = _G.NaowhForever

local GF = ns.GroupFinder
if not GF then return end
local Players = GF.Players
local UI = GF.UI
local St = UI.Style
local T = ns.THEME
local Style = ns.Shared.Style
local Parts = ns.Shared.Parts

local RECENT_SHOWN = 20
local MARKED_SHOWN = 30
local SECONDS_PER_MINUTE, MINUTES_PER_HOUR, HOURS_PER_DAY = 60, 60, 24
local TEXT_RECENT = "Grouped with lately"
local TEXT_MARKED = "Marked players"
local TEXT_NO_RECENT = ns.L("Players you group with while the Group Finder is on show here.")
local TEXT_NO_MARKED = ns.L("Mark a player Liked or Avoid and they stay here, with your note.")
local TEXT_NOTE = "Note"
local TEXT_EDIT_NOTE = "Edit note"
local TEXT_CLEAR_NOTE = "Clear"
local TEXT_NOTE_PROMPT = ns.L("Your note about %s:")
local TEXT_LIKED_TIP = ns.L("Marks them Liked: green in the group finder and here.")
local TEXT_AVOID_TIP = ns.L("Marks them Avoid: red in the group finder, and a filter can hide them.")
local TEXT_NOW = ns.L("just now")
local TEXT_MINUTES = ns.L("%dm ago")
local TEXT_HOURS = ns.L("%dh ago")
local TEXT_DAYS = ns.L("%dd ago")
local TEXT_LEVEL = ns.L("Level %d")
local TEXT_MORE = ns.L("%d more")
local TEXT_DOT = Style.PLACE_DOT
local parts, marked = {}, {}

local View = {}
UI.PlayersView = View

local view

local function Ago(at)
    local minutes = math.floor((time() - at) / SECONDS_PER_MINUTE)
    if minutes < 1 then return TEXT_NOW end
    if minutes < MINUTES_PER_HOUR then return TEXT_MINUTES:format(minutes) end
    local hours = math.floor(minutes / MINUTES_PER_HOUR)
    if hours < HOURS_PER_DAY then return TEXT_HOURS:format(hours) end
    return TEXT_DAYS:format(math.floor(hours / HOURS_PER_DAY))
end

local function EditNote(line)
    local record = Players.Get(line.who)
    ns.PromptText(TEXT_NOTE_PROMPT:format(line.who), record and record.note or "", Players.NOTE_MAX, function(text)
        Players.SetNote(line.who, text, line.class)
    end)
end

local function MarkButton(line, mark, tip)
    local button = ns.Button(line, UI.MARK_LABEL[mark], St.MARK_W, St.SMALL_BUTTON_H, function()
        Players.SetMark(line.who, mark, line.class)
    end)
    button.mark = mark
    ns.Tooltip(button, UI.MARK_LABEL[mark], tip)
    return button
end

local function PaintMark(button, on)
    local color = on and UI.MARK_COLOR[button.mark] or T.line
    button._rest = color
    button._border:SetColor(color.r, color.g, color.b, 1)
    local text = on and UI.MARK_COLOR[button.mark] or T.muted
    button.label:SetTextColor(text.r, text.g, text.b)
end

local function NewLine()
    local line = CreateFrame("Frame", nil, view)
    ns.Solid(line, "BACKGROUND", T.fg, Style.WINDOW_CARD_FILL):SetAllPoints()
    ns.Border(line, Style.BORDER_RGB)
    line.avoid = MarkButton(line, Players.AVOID, TEXT_AVOID_TIP)
    line.avoid:SetPoint("TOPRIGHT", -St.CARD_PAD, -St.CARD_PAD)
    line.liked = MarkButton(line, Players.LIKED, TEXT_LIKED_TIP)
    line.liked:SetPoint("RIGHT", line.avoid, "LEFT", -St.GAP / 2, 0)
    line.label = ns.Font(line, St.LINE_SIZE)
    line.label:SetJustifyH("LEFT")
    line.label:SetPoint("LEFT", line, "TOPLEFT", St.CARD_PAD, -St.CARD_PAD - St.SMALL_BUTTON_H / 2)
    line.label:SetPoint("RIGHT", line.liked, "LEFT", -St.GAP, 0)
    line.sub = ns.Font(line, St.SUB_SIZE, nil, T.muted)
    line.sub:SetJustifyH("LEFT")
    line.sub:SetPoint("TOPLEFT", St.CARD_PAD, -(St.CARD_PAD + St.SMALL_BUTTON_H + St.ROW_LINE_GAP))
    line.edit = Parts.Link(line, function() EditNote(line) end)
    line.edit:SetPoint("TOPRIGHT", -St.CARD_PAD, -(St.CARD_PAD + St.SMALL_BUTTON_H + St.ROW_LINE_GAP))
    line.clear = Parts.Link(line, function() Players.SetNote(line.who, "") end)
    Parts.SetLink(line.clear, TEXT_CLEAR_NOTE)
    line.clear:SetPoint("RIGHT", line.edit, "LEFT", -St.GAP, 0)
    line.sub:SetPoint("RIGHT", line.clear, "LEFT", -St.GAP, 0)
    line.note = UI.Wrapped(line, St.SUB_SIZE)
    line.note:SetPoint("TOPLEFT", St.CARD_PAD, -(St.CARD_PAD + St.SMALL_BUTTON_H + St.ROW_LINE_GAP + St.LINE_H))
    line.note:SetPoint("RIGHT", -St.CARD_PAD, 0)
    return line
end

local function Paint(line, name, class, level, where, at)
    line.who, line.class = name, class
    local record = Players.Get(name)
    local color = UI.ClassColor(class or record and record.class)
    line.label:SetText(name)
    line.label:SetTextColor(color.r, color.g, color.b)
    PaintMark(line.liked, record ~= nil and record.mark == Players.LIKED)
    PaintMark(line.avoid, record ~= nil and record.mark == Players.AVOID)
    wipe(parts)
    if level then parts[#parts + 1] = TEXT_LEVEL:format(level) end
    if where and where ~= "" then parts[#parts + 1] = where end
    if at then parts[#parts + 1] = Ago(at) end
    line.sub:SetText(table.concat(parts, TEXT_DOT))
    local note = record and record.note
    Parts.SetLink(line.edit, note and TEXT_EDIT_NOTE or TEXT_NOTE)
    line.note:SetText(note or "")
    line.note:SetShown(note ~= nil)
    line.clear:SetShown(note ~= nil)
    local height = 2 * St.CARD_PAD + St.SMALL_BUTTON_H + St.ROW_LINE_GAP + St.LINE_H
    if note then height = height + math.ceil(line.note:GetStringHeight()) + St.ROW_LINE_GAP end
    return height
end

local function Build(parent)
    view = CreateFrame("Frame", nil, parent)
    view.stack = UI.Stack(view)
    view.recentKicker = UI.Kicker(view, TEXT_RECENT)
    view.markedKicker = UI.Kicker(view, TEXT_MARKED)
    view.noRecent = UI.Wrapped(view, St.LINE_SIZE, T.muted)
    view.noRecent:SetText(TEXT_NO_RECENT)
    view.noMarked = UI.Wrapped(view, St.LINE_SIZE, T.muted)
    view.noMarked:SetText(TEXT_NO_MARKED)
    view.moreRecent = UI.Wrapped(view, St.SUB_SIZE, T.muted)
    view.moreMarked = UI.Wrapped(view, St.SUB_SIZE, T.muted)
    view.lines = {}
    return view
end

local function Line(n)
    local line = view.lines[n] or NewLine()
    view.lines[n] = line
    return line
end

function View.Refresh()
    if not (view and view:IsShown()) then return end
    local stack = view.stack
    stack:Reset()
    for _, region in ipairs({ view.noRecent, view.noMarked, view.moreRecent, view.moreMarked }) do region:Hide() end
    for _, line in ipairs(view.lines) do line:Hide() end
    local n = 0
    stack:Put(view.recentKicker, St.KICKER_SIZE + 2, St.GAP)
    local recent = Players.Recent()
    if #recent == 0 then stack:Text(view.noRecent, St.PANEL_GAP) end
    for i = 1, math.min(#recent, RECENT_SHOWN) do
        local player = recent[i]
        n = n + 1
        local line = Line(n)
        stack:Put(line, Paint(line, player.name, player.class, player.level, player.where, player.at), St.APPLICANT_GAP)
    end
    if #recent > RECENT_SHOWN then
        view.moreRecent:SetText(TEXT_MORE:format(#recent - RECENT_SHOWN))
        stack:Text(view.moreRecent, St.PANEL_GAP)
    end
    stack:Space(St.GAP)
    stack:Put(view.markedKicker, St.KICKER_SIZE + 2, St.GAP)
    Players.Marked(marked)
    if #marked == 0 then stack:Text(view.noMarked) end
    for i = 1, math.min(#marked, MARKED_SHOWN) do
        local record = marked[i]
        n = n + 1
        local line = Line(n)
        stack:Put(line, Paint(line, record.name, record.class), St.APPLICANT_GAP)
    end
    if #marked > MARKED_SHOWN then
        view.moreMarked:SetText(TEXT_MORE:format(#marked - MARKED_SHOWN))
        stack:Text(view.moreMarked)
    end
    return stack:Finish()
end

function View.Build(parent)
    return Build(parent)
end
