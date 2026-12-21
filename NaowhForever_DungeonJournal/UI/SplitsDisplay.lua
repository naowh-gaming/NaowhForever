-- SplitsDisplay.lua: the raid clock, boss progress and split columns shared by Speedrun Splits and its settings preview.
local ns = _G.NaowhForever
local J, T = ns.Journal, ns.THEME
local S, St, Parts = J.Settings, J.Style, ns.Shared.Parts
local Clock = J.View.Parts.FightLength
local Display = {}
J.SplitsDisplay = Display

local PAD, GAP, INSET, BAR_H = St.PANEL_PAD, 6, 4, 5
local TOP = St.PANEL_HEADER + INSET
local TICK, NAME_MIN, BASE_SIZE = 12, 94, 14
local STAGE_H, MARGIN = 290, 10
local SAMPLE_BEST, SAMPLE_NOW, SAMPLE_COUNT = 1520, 863, 3
local SAMPLE = {
    { name = "Bandalar", at = 171, best = 185 },
    { name = "Old Gloomlurker", at = 422, best = 407 },
    { name = "Time-Lost Battalion", at = 779, best = 797 },
    { name = "Sylvestris Dusksong", at = 1045, best = 1060 },
    { name = "Priestess of the Eclipse", at = 1494, best = 1520 },
}
local TEXT_BEST, TEXT_NONE = ns.L("best %s"), ns.L("No best yet")
local TEXT_COUNT, PENDING = "%d / %d", "--:--"

local function Style(text, prefix)
    local size = S.Get(prefix .. "FontSize")
    Parts.HudFont(text, S.Get(prefix .. "Font"), size, S.Get(prefix .. "Outline"))
    return size
end

local function Difference(at, best)
    if not at or not best or S.Get("splitsHideDelta") then return "" end
    local delta = at - best
    local sign = delta < 0 and "-" or delta > 0 and "+" or ""
    return J.Colored(delta <= 0 and St.HAVE_RGB or St.RED_RGB, sign .. Clock(math.abs(delta)))
end

local function Label(parent, color, align)
    local text = ns.Font(parent, BASE_SIZE, nil, color)
    text:SetJustifyH(align)
    text:SetWordWrap(false)
    return text
end

function Display.Build(frame)
    frame.splitRows = {}
    frame.clock = Label(frame, T.fg, "LEFT")
    frame.clock:SetPoint("TOPLEFT", PAD, -TOP)
    frame.count = Label(frame, T.accentSoft, "RIGHT")
    frame.best = Label(frame, T.muted, "LEFT")
    frame.result = Label(frame, T.fg, "RIGHT")
    frame.progress = CreateFrame("StatusBar", nil, frame)
    frame.progress:SetStatusBarTexture(St.WHITE)
    frame.progress:SetStatusBarColor(T.accent.r, T.accent.g, T.accent.b)
    frame.progress:SetHeight(BAR_H)
    ns.Solid(frame.progress, "BACKGROUND", T.fg, St.STRIPE):SetAllPoints()
end

function Display.ClockFits(frame)
    return frame.clock:GetStringWidth() + frame.count:GetStringWidth() + GAP <= frame:GetWidth() - PAD * 2
end

local function Header(frame, total, done, best, finish)
    local timerSize = Style(frame.clock, "splitsTimer")
    local bestSize = Style(frame.count, "splitsBest")
    Style(frame.title, "splitsTitle")
    Style(frame.best, "splitsBest")
    local deltaSize = Style(frame.result, "splitsDelta")
    frame.count:SetText(TEXT_COUNT:format(done, total))
    local width = frame:GetWidth() - PAD * 2
    local clockHeight = math.max(timerSize, frame.clock:GetStringHeight())
    local countHeight = math.max(bestSize, frame.count:GetStringHeight())
    local y = TOP + math.max(clockHeight, countHeight) + GAP
    frame.count:ClearAllPoints()
    frame.stackCount = not Display.ClockFits(frame)
    if frame.stackCount then
        frame.count:SetPoint("TOPRIGHT", -PAD, -TOP - clockHeight - GAP)
        y = TOP + clockHeight + countHeight + GAP * 2
    else
        frame.count:SetPoint("RIGHT", frame.clock, "LEFT", width, 0)
    end
    local delta = Difference(finish, best)
    local showBest = not S.Get("splitsHideBest")
    frame.best:SetShown(showBest)
    frame.best:SetText(best and TEXT_BEST:format(Clock(best)) or TEXT_NONE)
    frame.result:SetText(delta)
    if showBest or delta ~= "" then
        frame.best:SetPoint("TOPLEFT", PAD, -y)
        local bestHeight = showBest and math.max(bestSize, frame.best:GetStringHeight()) or 0
        if showBest and delta ~= "" and frame.best:GetStringWidth() + frame.result:GetStringWidth() + GAP > width then
            y = y + bestHeight + INSET
            bestHeight = 0
        end
        frame.result:SetPoint("TOPRIGHT", -PAD, -y)
        y = y + math.max(bestHeight, delta ~= "" and math.max(deltaSize, frame.result:GetStringHeight()) or 0) + GAP
    end
    frame.progress:SetPoint("TOPLEFT", PAD, -y)
    frame.progress:SetPoint("TOPRIGHT", -PAD, -y)
    frame.progress:SetMinMaxValues(0, math.max(1, total))
    frame.progress:SetValue(done)
    frame.headerExtra = y + BAR_H + GAP - TOP
end

local function NewRow(body)
    local row = CreateFrame("Frame", nil, body)
    Parts.RowBands(row, 0)
    row.name = Label(row, T.fg, "LEFT")
    row.name:SetWordWrap(true)
    row.stamp = Label(row, T.fg, "RIGHT")
    row.delta = Label(row, T.fg, "RIGHT")
    row.tick = row:CreateTexture(nil, "ARTWORK")
    row.tick:SetTexture(St.CHECK)
    row.tick:SetSize(TICK, TICK)
    row.tick:SetPoint("LEFT", INSET, 0)
    return row
end

local function Fill(row, entry)
    Style(row.name, "splitsBoss")
    Style(row.stamp, "splitsTime")
    Style(row.delta, "splitsDelta")
    local color = entry.at and T.fg or T.muted
    row.name:SetTextColor(color.r, color.g, color.b)
    row.name:SetText(entry.name)
    row.tick:SetShown(entry.at ~= nil)
    row.stamp:SetTextColor(color.r, color.g, color.b)
    local target = not S.Get("splitsHideBest") and entry.best
    row.stamp:SetText(entry.at and Clock(entry.at) or target and TEXT_BEST:format(Clock(target)) or PENDING)
    row.delta:SetText(Difference(entry.at, entry.best))
end

local function Layout(frame, count)
    local body, rows = frame.body, frame.splitRows
    local left, y, stamp, delta = TICK + INSET + GAP, 0, 0, 0
    for i = 1, count do
        stamp = math.max(stamp, rows[i].stamp:GetStringWidth())
        delta = math.max(delta, rows[i].delta:GetStringWidth())
    end
    local right = INSET + (delta > 0 and math.ceil(delta) + GAP or 0)
    local room = body:GetWidth() - left
    local stacked = room - right - stamp - GAP < NAME_MIN
    for i = 1, count do
        local row = rows[i]
        row:SetWidth(body:GetWidth())
        row:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
        row.name:SetWidth(stacked and room - INSET or room - right - stamp - GAP)
        local nameH = math.ceil(row.name:GetStringHeight())
        local timeH = math.ceil(math.max(row.stamp:GetStringHeight(), row.delta:GetStringHeight()))
        local h = stacked and nameH + timeH + INSET or math.max(nameH, timeH, TICK)
        row.name:SetPoint("LEFT", left, stacked and (h - nameH) / 2 or 0)
        local offset = stacked and (timeH - h) / 2 or 0
        row.stamp:SetPoint("RIGHT", -right, offset)
        row.delta:SetPoint("RIGHT", -INSET, offset)
        row.stripe:SetShown(i % 2 == 0)
        row.divider:SetShown(i < count)
        row:SetHeight(h + INSET * 2)
        row:Show()
        y = y + row:GetHeight()
    end
    for i = count + 1, #rows do rows[i]:Hide() end
    body:SetHeight(math.max(1, y))
    return y
end

function Display.Paint(frame, title, entries, done, elapsed, best, finish)
    frame.title:SetText(title)
    frame.clock:SetText(Clock(elapsed))
    Header(frame, #entries, done, best, finish)
    local count = S.Get("splitsHidePending") and done or #entries
    for i = 1, count do
        local row = frame.splitRows[i] or NewRow(frame.body)
        frame.splitRows[i] = row
        Fill(row, entries[i])
    end
    return Layout(frame, count)
end

local function NewPreview(stage)
    local frame = CreateFrame("Frame", nil, stage)
    frame:SetPoint("CENTER")
    frame.backdrop = Parts.Backdrop(frame)
    frame.title = Label(frame, T.accentSoft, "LEFT")
    frame.title:SetPoint("TOPLEFT", PAD, -PAD)
    frame.body = CreateFrame("Frame", nil, frame)
    Display.Build(frame)
    return frame
end

function Display.Sample(frame, finished)
    frame.sample = frame.sample or {}
    local done = finished and #SAMPLE or SAMPLE_COUNT
    local elapsed = finished and SAMPLE[#SAMPLE].at or SAMPLE_NOW
    for i, boss in ipairs(SAMPLE) do
        local entry = frame.sample[i] or {}
        entry.name, entry.at, entry.best = ns.L(boss.name), i <= done and boss.at or nil, boss.best
        frame.sample[i] = entry
    end
    return Display.Paint(frame, ns.L("Hyjal Summit"), frame.sample, done, elapsed, SAMPLE_BEST, finished and elapsed)
end

local function PaintPreview(frame, state)
    local width = S.Get("splitsWidth")
    frame:SetWidth(width)
    frame.backdrop:Paint(S.Get("splitsAlpha"))
    frame.body:SetWidth(width - PAD * 2)
    local rows = Display.Sample(frame, state == "finished")
    local top = TOP + frame.headerExtra
    frame.body:SetPoint("TOPLEFT", PAD, -top)
    local height = top + rows + PAD
    frame:SetHeight(height)
    local stage = frame:GetParent()
    local w, h = stage:GetWidth() - MARGIN * 2, stage:GetHeight() - MARGIN * 2
    frame:SetScale(math.min(S.Get("splitsScale"), w > 0 and w / width or 1, h > 0 and h / height or 1))
end

Display.studio = {
    height = STAGE_H, new = NewPreview, paint = PaintPreview,
    states = { { key = "running", label = "In Progress" }, { key = "finished", label = "Finished" } },
}
