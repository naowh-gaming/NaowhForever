-- Consumes.lua: the pre-pull raid grid, personal history and player-initiated reports.
local ns = _G.NaowhForever
local RT, T = ns.RaidTools, ns.THEME
local C, S, W = RT.Consumes, RT.Settings, RT.UI
local Parts, St = ns.Shared.Parts, ns.Shared.Style
local WIDTH, LIMIT, ROW = 864, 20, 25
local PAD, GAP, BUTTON = W.PAD, W.GAP, W.BUTTON_HEIGHT
local TOP = St.WINDOW_HEADER + PAD
local CARDS, BAR, HEAD = 52, TOP + 61, TOP + 95
local FIRST = HEAD + 23
local BOTTOM = FIRST + ROW * LIMIT + GAP
local HEIGHT = BOTTOM + BUTTON + PAD + St.WINDOW_FOOTER
local NAME, ROLE, CELL, COL, ICON = 12, 155, 244, 115, 18
local RAIL, HIT_PAD = 10, 3
local INNER = WIDTH - PAD * 2
local CARD = (INNER - GAP * 3) / 4
local MINUTE, HOUR, REFRESH, DELAY, CHAT_LIMIT = 60, 3600, 15, 0.35, 240
local GREEN, GOLD, RED = { r = .36, g = .91, b = .69 }, { r = 1, g = .78, b = .34 }, { r = 1, g = .48, b = .45 }
local colors = { ready = GREEN, missing = RED, low = GOLD, unknown = T.muted }
local labels = { ready = "Ready", missing = "Missing", low = "Expiring", unknown = "Unverified" }
local order = { "ready", "missing", "low", "unknown" }
local priority = { missing = 1, low = 2, unknown = 3, ready = 4 }
local window, auto, filter, preview, snapshot, counts, timer, pending
local status, counter, report, sample, rules, all, bar, thumb, empty
local offset, sortKey, descending, syncing = 0, nil, false, false
local editor, editing, playerHeader, roleHeader, demoRules
local switches = {}
local cards, lines, visible = {}, {}, {}
local dirty = {}
local Refresh, Paint, Show

local function Text(parent, size, color, x, y, width)
    local f = W.Label(parent, size, color)
    f:SetPoint("TOPLEFT", x, -y)
    f:SetSize(width, size + GAP)
    f:SetWordWrap(false)
    return f
end

local function Set(label, text, color)
    label:SetText(text)
    label:SetTextColor(color.r, color.g, color.b)
end

local function Button(text, x, y, width, fn)
    local b = ns.Button(window, text, width, BUTTON, fn)
    b:SetPoint("TOPLEFT", PAD + x, -y)
    return b
end

local function Time(left)
    if not left then return ns.L("Active") end
    if left >= HOUR then return ("%dh %02dm"):format(math.floor(left / HOUR), math.floor(left % HOUR / MINUTE)) end
    if left < MINUTE then return "<1m" end
    return ("%dm"):format(math.floor(left / MINUTE))
end

local function Frozen()
    return not preview and C.Locked()
end

local function Tip(line)
    local row = line.data
    if not row then return end
    GameTooltip:SetOwner(line, "ANCHOR_RIGHT")
    GameTooltip:SetText(row.name .. "  -  " .. ns.L(row.role))
    for i, name in ipairs(C.columns) do
        local cell = row[i]
        local tint = colors[cell.state]
        local title = ns.L(name) .. (cell.need and " *" or "")
        if cell.first then
            for _, buff in ipairs(cell.buffs) do
                local duration = Time(buff.expires and buff.expires - snapshot.at)
                GameTooltip:AddDoubleLine(buff.name, duration, 1, 1, 1, tint.r, tint.g, tint.b)
            end
        else
            local state = cell.state == "missing" and not cell.need and "Optional" or labels[cell.state]
            GameTooltip:AddDoubleLine(title, ns.L(state), 1, 1, 1, tint.r, tint.g, tint.b)
        end
    end
    GameTooltip:AddLine(ns.L("Main hand is only readable for your character."), .7, .78, .9, true)
    if not preview then GameTooltip:AddLine(ns.L("Click for role and whisper options."), .4, .85, 1) end
    GameTooltip:Show()
end

local function CanSend()
    return window:IsShown() and not preview and not C.Locked() and IsInGroup()
end

local function Summary()
    local msg = ns.L("Consumes: %d/%d ready, %d missing, %d expiring, %d unverified.",
        counts.ready, #snapshot, counts.missing, counts.low, counts.unknown)
    local names = {}
    for _, row in ipairs(snapshot) do
        if row.state == "missing" then names[#names + 1] = row.name end
    end
    if #names > 0 then
        local prefix = msg .. " " .. ns.L("Missing") .. ": "
        local list = prefix .. table.concat(names, ", ")
        while #list > CHAT_LIMIT and #names > 0 do
            table.remove(names)
            list = prefix .. table.concat(names, ", ") .. " +" .. (counts.missing - #names)
        end
        if #names > 0 then msg = list end
    end
    return msg
end

local function Report()
    ns.ContextMenu(report, function(_, root)
        if not snapshot then
            root:CreateTitle(ns.L("Waiting for readable buffs"))
            return
        end
        root:CreateButton(ns.L("View report"), function()
            if not snapshot then return end
            local title = preview and "Sample report" or Frozen() and "Paused - last scan" or "Consume Tracker"
            ns.ShowCopyBox(ns.L(title), Summary())
        end)
        if not CanSend() then
            local reason = preview and "Preview only" or Frozen() and "Reports are sent outside combat."
                or "Join a group to post."
            root:CreateTitle(ns.L(reason))
            return
        end
        local channel = IsInRaid() and "RAID" or "PARTY"
        root:CreateButton(ns.L(channel == "RAID" and "Post to raid" or "Post to party"), function()
            if not CanSend() or channel ~= (IsInRaid() and "RAID" or "PARTY") then
                return RT.Print(ns.L("Cannot post now. Reopen Report to check the group."))
            end
            Refresh()
            if not snapshot or not CanSend() then
                return RT.Print(ns.L("Cannot post now. Reopen Report to check the group."))
            end
            local msg = Summary()
            if #msg > CHAT_LIMIT then return ns.ShowCopyBox(ns.L("Report too long for chat"), msg) end
            C_ChatInfo.SendChatMessage(msg, channel)
        end)
    end, true)
end

local function MemberMenu(line)
    if preview or Frozen() or not line.data then return end
    local row = line.data
    if not row.known then return end
    GameTooltip:Hide()
    ns.ContextMenu(line, function(_, root)
        root:CreateTitle(row.name)
        if not row.mine and #row.issues > 0 then
            root:CreateButton(ns.L("Whisper needs"), function()
                if not CanSend() then return end
                Refresh()
                if not snapshot or not CanSend() then return end
                for _, now in ipairs(snapshot) do
                    if now.name == row.name and now.known and not now.mine and #now.issues > 0 then
                        local msg = ns.L("Please check your consumes: %s", table.concat(now.issues, ", "))
                        if #msg <= CHAT_LIMIT then C_ChatInfo.SendChatMessage(msg, "WHISPER", nil, now.name) end
                        return
                    end
                end
            end)
        end
        root:CreateTitle(ns.L("Role this session"))
        local function Pick(value)
            if not preview and not Frozen() then C.SetRole(row.name, value); Refresh() end
        end
        root:CreateButton(ns.L("Automatic"), function() Pick(nil) end)
        for _, value in ipairs(C.roles) do
            root:CreateButton(ns.L(value), function() Pick(value) end)
        end
    end, true)
end

local function Requirement(role, index, y)
    local b = ns.Button(editor, "Optional", COL - GAP, BUTTON + GAP, function()
        if not editing or not snapshot or Frozen() then return end
        C.ToggleRule(snapshot.raid, role, index, demoRules)
        counts = C.Score(snapshot)
        Paint()
    end)
    b:SetPoint("TOPLEFT", CELL + (index - 1) * COL, -y)
    b.role, b.index = role, index
    b.mark = ns.Solid(b, "ARTWORK", T.accent, .9)
    b.mark:SetPoint("TOPLEFT")
    b.mark:SetPoint("BOTTOMLEFT")
    b.mark:SetWidth(3)
    switches[#switches + 1] = b
end

local function BuildEditor()
    editor = CreateFrame("Frame", nil, window)
    editor:SetPoint("TOPLEFT", PAD, -HEAD)
    editor:SetSize(INNER, BOTTOM - HEAD)
    Text(editor, W.BODY_SIZE, T.fg, NAME, 0, CELL - NAME):SetText(ns.L("Role"))
    local stride = BUTTON + GAP * 3
    for i, role in ipairs(C.roles) do
        local y = FIRST - HEAD + (i - 1) * stride
        Text(editor, W.BODY_SIZE, T.fg, NAME, y + GAP, CELL - NAME):SetText(ns.L(role))
        for j = 1, #C.columns do Requirement(role, j, y) end
    end
    local y = FIRST - HEAD + #C.roles * stride + PAD
    editor.title = Text(editor, W.TITLE_SIZE, T.accent, NAME, y, INNER - NAME)
    editor.hint = Text(editor, W.BODY_SIZE, T.fg, NAME, y + 28, INNER - NAME)
    Text(editor, W.BODY_SIZE, T.muted, NAME, y + 54, INNER - NAME):SetText(ns.L("Main hand is only readable for your character."))
    local done = ns.Button(editor, "Back to roster", 164, BUTTON, function() editing = false; Paint() end)
    done:SetPoint("TOPLEFT", NAME, -y - 90)
    ns.PrimaryButton(done)
end

local function PaintEditor()
    editor:SetShown(editing)
    playerHeader:SetShown(not editing)
    roleHeader:SetShown(not editing)
    rules.label:SetText(ns.L(editing and "Back to roster" or "Requirements"))
    if not editing then return end
    editor.title:SetText(ns.L("Requirements") .. "  /  " .. ns.L(snapshot.raid))
    editor.hint:SetText(ns.L(preview and "Click a cell to try a requirement. Preview changes are temporary."
        or "Click a cell to change a requirement. Changes save automatically for this raid."))
    for _, b in ipairs(switches) do
        local need = C.Required(snapshot.raid, b.role, b.index, demoRules)
        b.mark:SetShown(need)
        Set(b.label, ns.L(need and "Required" or "Optional"), need and T.accent or T.muted)
    end
end

local function Draw(line, row)
    line.data = row
    line:SetShown(row ~= nil)
    if not row then
        if GameTooltip:IsOwned(line) then GameTooltip:Hide() end
        return
    end
    local color = colors[row.state]
    line.strip:SetColorTexture(color.r, color.g, color.b, 1)
    Set(line.name, row.name, RAID_CLASS_COLORS[row.class] or T.fg)
    line.role:SetText(ns.L(row.offline and "Offline" or row.role))
    for i, cell in ipairs(line.cells) do
        local item = row[i]
        local tint = colors[item.state]
        local icon = item.first and item.first.icon
        cell.icon:SetShown(icon ~= nil)
        if icon then cell.icon:SetTexture(icon) end
        local text = item.first and Time(item.left) or item.state == "unknown" and "?"
            or item.need and ns.L("Missing") or "-"
        if not item.need and not item.first then tint = T.muted end
        Set(cell.value, text, tint)
        cell.fill:SetColorTexture(tint.r, tint.g, tint.b, item.need and .105 or .035)
    end
    if GameTooltip:IsOwned(line) then Tip(line) end
end

local function Compare(a, b)
    if descending then a, b = b, a end
    if sortKey == "role" then
        local left, right = ns.L(a.offline and "Offline" or a.role), ns.L(b.offline and "Offline" or b.role)
        if left ~= right then return left < right end
    elseif not sortKey and a.state ~= b.state then
        return priority[a.state] < priority[b.state]
    end
    return a.name < b.name
end

local function SortHeader(key, label, x, width)
    local b = CreateFrame("Button", nil, window)
    b:SetPoint("TOPLEFT", PAD + x, -HEAD)
    b:SetSize(width, FIRST - HEAD)
    b.label = Text(b, W.SMALL_SIZE, T.muted, 0, 0, width)
    b.key, b.title = key, ns.L(label)
    b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
    b:GetHighlightTexture():SetVertexColor(1, 1, 1, .08)
    b:SetScript("OnClick", function()
        descending = sortKey == key and not descending
        sortKey, offset = key, 0
        Paint()
    end)
    return b
end

local function PaintHeader(b)
    local active = sortKey == b.key
    local arrow = active and (descending and "  v" or "  ^") or "  <>"
    Set(b.label, b.title .. arrow, active and T.accent or T.muted)
end

local function Scroll(value)
    local limit = math.max(0, #visible - LIMIT)
    offset = math.max(0, math.min(limit, math.floor(value + .5)))
    for i, line in ipairs(lines) do Draw(line, not editing and visible[offset + i] or nil) end
    counter:SetShown(not editing and #visible > 0)
    counter:SetText(("%d-%d / %d"):format(offset + 1, math.min(offset + LIMIT, #visible), #visible))
    bar:SetShown(not editing and limit > 0)
    if limit > 0 then
        syncing = true
        thumb:SetHeight(ROW * LIMIT * LIMIT / #visible)
        bar:SetMinMaxValues(0, limit)
        bar:SetValue(offset)
        syncing = false
    end
end

Paint = function()
    local locked = Frozen()
    local total = snapshot and #snapshot or 0
    wipe(visible)
    for _, row in ipairs(snapshot or {}) do
        if not filter or row.state == filter then visible[#visible + 1] = row end
    end
    table.sort(visible, Compare)
    for key, card in pairs(cards) do
        card.count:SetText(counts and tostring(counts[key]) or "-")
        card.bar:SetWidth(math.max(1, CARD * (counts and counts[key] or 0) / math.max(1, total)))
        card.bar:SetShown(counts and counts[key] > 0 or false)
        card.selected:SetShown(filter == key)
    end
    if locked or not snapshot then editing = false end
    PaintEditor()
    PaintHeader(playerHeader)
    PaintHeader(roleHeader)
    Scroll(offset)
    empty:SetShown(not editing and #visible == 0)
    empty:SetText(ns.L(not snapshot and "Waiting for readable buffs" or "No players match this filter"))
    sample.label:SetText(ns.L(preview and "Live roster" or "Preview"))
    window.subtitle:SetText(ns.L(preview and "Sample roster - private reports only" or "Hover a player for buff details"))
    all.label:SetText(ns.L("All") .. "  " .. total)
    rules:SetEnabled(snapshot ~= nil and not locked)
    local desc = preview and "Preview only" or locked and "Paused - last scan" or "Live"
    local raid = snapshot and ns.L(snapshot.raid) or "-"
    Set(status, ns.L(desc) .. "    /    " .. raid .. "    /    " .. ns.L("Warn at %d min", S.Get("consumeWarn")),
        (preview or locked) and GOLD or T.muted)
end

local function Stop()
    if timer then timer:Cancel(); timer = nil end
    if pending then pending:Cancel(); pending = nil end
end

Refresh = function()
    if not window or not window:IsShown() then return end
    Stop()
    if not RT.On() then window:Hide(); return end
    if preview then
        snapshot = C.Preview(demoRules)
    elseif not C.Locked() then
        snapshot = C.Scan()
        timer = C_Timer.NewTimer(REFRESH, Refresh)
    elseif not InCombatLockdown() then
        -- Aura restrictions can outlast the end-of-combat event.
        timer = C_Timer.NewTimer(REFRESH, Refresh)
    end
    wipe(dirty)
    counts = snapshot and C.Score(snapshot)
    Paint()
end

local function Queue(_, event, unit, boss)
    if preview then return end
    if event == "UNIT_AURA" then
        if C.Locked() or issecretvalue(unit) or not unit then return end
        if unit ~= "player" and not unit:match("^raid%d+$") and not unit:match("^party%d+$") then return end
        dirty[unit] = true
        if not pending then
            pending = C_Timer.NewTimer(DELAY, function()
                pending = nil
                if not snapshot or C.Locked() then Refresh(); return end
                C.Update(snapshot, dirty)
                wipe(dirty)
                counts = C.Score(snapshot)
                Paint()
            end)
        end
        return
    end
    if event == "ENCOUNTER_START" then C.Remember(snapshot, boss) end
    if C.Locked() or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_REGEN_DISABLED" then Refresh(); return end
    if pending then pending:Cancel() end
    pending = C_Timer.NewTimer(DELAY, Refresh)
end

local function Card(key, i)
    local tint = colors[key]
    local card = CreateFrame("Button", nil, window)
    cards[key] = card
    card:SetSize(CARD, CARDS)
    card:SetPoint("TOPLEFT", PAD + (i - 1) * (CARD + GAP), -TOP)
    ns.Solid(card, "BACKGROUND", tint, .085):SetAllPoints()
    card.selected = ns.Solid(card, "ARTWORK", tint, .12)
    card.selected:SetAllPoints()
    card.bar = ns.Solid(card, "ARTWORK", tint, .95)
    card.bar:SetPoint("BOTTOMLEFT")
    card.bar:SetHeight(3)
    card.count = Text(card, W.HEAD_SIZE, tint, NAME, 13, 42)
    Text(card, W.BODY_SIZE, T.fg, 58, 17, CARD - 62):SetText(ns.L(labels[key]))
    card:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
    card:GetHighlightTexture():SetVertexColor(1, 1, 1, .065)
    card:SetScript("OnClick", function()
        if filter == key then filter = nil else filter = key end
        offset, editing = 0, false
        Paint()
    end)
end

local function Line(i)
    local line = CreateFrame("Button", nil, window)
    lines[i] = line
    line.cells = {}
    line:SetSize(INNER - RAIL - GAP, ROW - 2)
    line:SetPoint("TOPLEFT", PAD, -FIRST - ROW * (i - 1))
    ns.Solid(line, "BACKGROUND", T.accent, i % 2 == 1 and .045 or .015):SetAllPoints()
    line.strip = ns.Solid(line, "ARTWORK", T.accent, 1)
    line.strip:SetPoint("TOPLEFT")
    line.strip:SetPoint("BOTTOMLEFT")
    line.strip:SetWidth(3)
    line.name = Text(line, W.BODY_SIZE, T.fg, NAME, 2, ROLE - NAME - GAP)
    line.role = Text(line, W.SMALL_SIZE, T.muted, ROLE, 3, CELL - ROLE - GAP)
    for j = 1, #C.columns do
        local x = CELL + (j - 1) * COL
        local cell = { icon = line:CreateTexture(nil, "ARTWORK"), fill = ns.Solid(line, "BACKGROUND", T.accent, .1) }
        line.cells[j] = cell
        cell.fill:SetPoint("TOPLEFT", x, 0)
        cell.fill:SetSize(COL - 2, ROW - 2)
        cell.icon:SetPoint("LEFT", x + GAP, 0)
        cell.icon:SetSize(ICON, ICON)
        cell.icon:SetTexCoord(.08, .92, .08, .92)
        cell.value = Text(line, W.BODY_SIZE, T.fg, x + ICON + PAD, 2, COL - ICON - PAD - GAP)
    end
    line:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
    line:GetHighlightTexture():SetVertexColor(1, 1, 1, .07)
    line:SetScript("OnEnter", Tip)
    line:SetScript("OnLeave", function() GameTooltip:Hide() end)
    line:SetScript("OnClick", MemberMenu)
end

local function BuildScrollbar()
    bar = CreateFrame("Slider", nil, window)
    bar:SetOrientation("VERTICAL")
    bar:SetSize(RAIL, ROW * LIMIT)
    bar:SetPoint("TOPRIGHT", -PAD, -FIRST)
    bar:SetValueStep(1)
    bar:SetObeyStepOnDrag(true)
    ns.Solid(bar, "BACKGROUND", T.line, .5):SetAllPoints()
    thumb = ns.Solid(bar, "ARTWORK", T.muted, .85)
    thumb:SetWidth(RAIL)
    bar:SetThumbTexture(thumb)
    bar:SetScript("OnValueChanged", function(_, value)
        if not syncing and not editing then Scroll(value) end
    end)
    local function Wheel(_, delta)
        if not editing then Scroll(offset - delta) end
    end
    local grip = ns.UI.ScrollGrip(bar, thumb)
    grip:SetHitRectInsets(-HIT_PAD, -HIT_PAD, 0, 0)
    grip:EnableMouseWheel(true)
    grip:SetScript("OnMouseWheel", Wheel)
    window:EnableMouseWheel(true)
    window:SetScript("OnMouseWheel", Wheel)
end

local function Build()
    window = Parts.Window(WIDTH, HEIGHT, "consumeTrackerWindow")
    window.backdrop:Card(GAP, St.WINDOW_HEADER + GAP, GAP, St.WINDOW_FOOTER + GAP)
    Parts.TitleBar(window, "Consume Tracker", "Hover a player for buff details", RT.CONSUME_PAGE)
    Parts.FooterBrand(window, RT.CONSUME_PAGE)
    for i, key in ipairs(order) do Card(key, i) end
    all = Button("All", 0, BAR, 74, function() filter, offset, editing = nil, 0, false; Paint() end)
    rules = Button("Requirements", 80, BAR, 174, function()
        if snapshot and not Frozen() then editing = not editing; Paint() end
    end)
    Button("Raid Ready", 260, BAR, 114, function() ns.OpenRaidReady(false) end)
    Button("Smart Shopping", 380, BAR, 143, function() ns.OpenRaidReady(true) end)
    sample = Button("Preview", 529, BAR, 104, function() Show(not preview) end)
    Button("Refresh", 639, BAR, 86, Refresh)
    report = Button("Report", 731, BAR, INNER - 731, Report)
    ns.PrimaryButton(report)
    playerHeader = SortHeader("name", "Player", NAME, ROLE - NAME)
    roleHeader = SortHeader("role", "Role", ROLE, CELL - ROLE)
    BuildEditor()
    for j, name in ipairs(C.columns) do
        Text(window, W.SMALL_SIZE, T.muted, PAD + CELL + (j - 1) * COL + GAP, HEAD, COL - GAP):SetText(ns.L(name))
    end
    for i = 1, LIMIT do Line(i) end
    empty = Text(window, W.TITLE_SIZE, T.muted, PAD, FIRST + ROW, INNER)
    empty:SetJustifyH("CENTER")
    status = Text(window, W.SMALL_SIZE, T.muted, PAD, BOTTOM + GAP, 462)
    Button("My pulls", 464, BOTTOM, 100, function()
        local history = C.History()
        ns.ShowCopyBox(ns.L("My pre-pull buffs"), history ~= "" and history or ns.L("No pulls recorded this session."))
    end)
    Button("Options", 570, BOTTOM, 94, function() ns.OpenOptionsWindow("Raid Tools > Raid List") end)
    counter = Text(window, W.BODY_SIZE, T.fg, PAD + 684, BOTTOM + 5, INNER - 684)
    counter:SetJustifyH("CENTER")
    BuildScrollbar()
    window:SetScript("OnEvent", Queue)
    window:HookScript("OnHide", function()
        Stop()
        window:UnregisterAllEvents()
        snapshot, counts, preview = nil, nil, false
        wipe(visible)
        wipe(dirty)
        for _, line in ipairs(lines) do line.data = nil end
    end)
end

Show = function(demo)
    if not RT.On() then return RT.Print(ns.L("Turn on Raid Tools")) end
    if not window then
        if InCombatLockdown() then return RT.Print(ns.L("Open Consume Tracker after combat.")) end
        Build()
    end
    preview, filter, offset, snapshot, counts = demo, nil, 0, nil, nil
    editing, demoRules = false, demo and {} or nil
    window:UnregisterAllEvents()
    if not preview then
        for _, event in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
            "ENCOUNTER_START", "ENCOUNTER_END", "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "UNIT_AURA" }) do
            window:RegisterEvent(event)
        end
    end
    local fit = math.min(UIParent:GetHeight() / (HEIGHT + PAD), UIParent:GetWidth() / (WIDTH + PAD))
    window:SetScale(math.min(ns.UIScale(window), fit))
    window:Show()
    window.backdrop:Paint(1)
    Refresh()
end

function ns.OpenConsumeTracker(demo)
    Show(demo == true)
end

local function Apply()
    if not RT.On() and window then window:Hide() end
    if RT.On() and S.Get("consumeReady") then
        if not auto then
            auto = CreateFrame("Frame")
            auto:SetScript("OnEvent", function()
                if not C.Locked() and not (window and window:IsShown()) then Show(false) end
            end)
        end
        auto:RegisterEvent("READY_CHECK")
    elseif auto then auto:UnregisterAllEvents() end
    Refresh()
end

S.OnChange(function(key)
    if key == "consumeReady" or key == "enabled" or key == "consumeWarn" then Apply() end
end)
ns.OnApply(Apply)

