-- Conjured.lua: grouped conjure and trade controls, with one hardware click per action.
local ns = _G.NaowhForever
local A = ns.AuraBuffs
local C, S, Cell = A.Conjured, A.Settings, A.BuffCell
if #C.types == 0 or A.OLD_COPY then return end

local HOME_Y, LABEL, GAP, FONT, LINE = -245, 123, 6, 12, 8
local CARD = A.PAGE .. ":conjured"
local DRIVER = "[combat] hide; show"
local TITLE = ns.L("Conjured Items")
local CREATE, READY = ns.L("Conjure"), ns.L("Open trade")
local MANUAL, DONE = ns.L("Drag manually"), ns.L("Review trade")
local WAIT, MORE = ns.L("Check trade"), ns.L("Make more")
local OFFER, HEAVY = ns.L("Add %d/%d"), ns.L("Stock ready")
local BLOCKED = ns.L("Unavailable")
local SECOND = ns.L("Right-click for details")
local PAUSE = 30
local WARNING = { r = 1, g = 0.34, b = 0.22 }
local frame, events, unlocked, queued, lastSend, active, layoutDirty
local Refresh, Queue

local function Stock(kind)
    if kind == C.stone then
        return (ns.L("%d Healthstone(s), %d Soul Shards")):format(kind.count, kind.shards)
    end
    return (ns.L("%s: %d items, %d full stacks available")):format(kind.name, kind.count, kind.full)
end

local function Message(kind)
    if kind == C.stone then
        if kind.shards < S.Get("conjuredShards") or kind.shards == 0 then
            return (ns.L("Low on Soul Shards (%d left).")):format(kind.shards)
        end
        if kind.full > 0 then return ns.L("Healthstone available for trade.") end
    elseif kind.full >= S.Get("conjuredStock") then
        return (ns.L("Conjured %s available for trade: %d full stacks.")):format(kind.name, kind.full)
    end
end

local function Send(kind, message, channel)
    if InCombatLockdown() or not C.On() or C.trading or not S.Get("conjuredAnnounce")
        or not C.Selected(kind) or not IsInGroup() or unlocked then return end
    C.Scan()
    if message ~= Message(kind) then return ns.Print(ns.L("Stock changed. Check the message again.")) end
    if lastSend and GetTime() - lastSend < PAUSE then return ns.Print(ns.L("Wait before announcing again.")) end
    if C_ChatInfo.InChatMessagingLockdown() or (channel == "RAID" and not IsInRaid()) then return end
    lastSend = GetTime()
    C_ChatInfo.SendChatMessage(message, channel)
end

local function Review(cell)
    local kind = cell.kind
    C.Scan()
    local why = C.Check()
    if C.trading then
        local lines = { why or ns.L("Review the offer in Blizzard's trade window.") }
        for _, item in ipairs(C.types) do
            if C.Selected(item) then
                lines[#lines + 1] = ("%s %d/%d"):format(item.name, item.offered, C.Limit(item))
            end
        end
        return ns.Print(table.concat(lines, "  "))
    end
    local message = S.Get("conjuredAnnounce") and Message(kind)
    if not message then return ns.Print(Stock(kind)) end
    ns.ContextMenu(cell, function(_, root)
        root:CreateTitle(message)
        local chat = IsInGroup() and not C_ChatInfo.InChatMessagingLockdown()
        root:CreateButton(ns.L("Say"), function() Send(kind, message, "SAY") end):SetEnabled(chat)
        root:CreateButton(ns.L("Raid"), function() Send(kind, message, "RAID") end):SetEnabled(chat and IsInRaid())
        root:CreateButton(ns.L("Copy"), function() ns.ShowCopyLine(TITLE, message) end)
    end)
end

local function Click(cell, button, down)
    if down or InCombatLockdown() or unlocked or not C.On() then return end
    if button == "RightButton" then return Review(cell) end
    if button ~= "LeftButton" then return end
    if not C.trading then
        if cell.kind.full == 0 or IsShiftKeyDown() then return end
        local why = C.Open()
        if why then ns.Print(why) end
        return
    end
    if not cell.offer then
        ns.Print(cell.reason or cell.action)
    else
        local why = C.Place(cell.kind, cell.offer, cell.before)
        if why then ns.Print(why) end
    end
    Queue()
end

local function Enter(cell)
    local kind = cell.kind
    GameTooltip:SetOwner(cell, "ANCHOR_TOP")
    GameTooltip:SetText(Stock(kind))
    if cell.reason then GameTooltip:AddLine(cell.reason) end
    if C.trading then
        local name = GetUnitName("npc", true)
        if not issecretvalue(name) and name then GameTooltip:AddLine(name) end
        if kind.slot then
            GameTooltip:AddLine((ns.L("Bag %d, slot %d")):format(kind.bag, kind.slot))
        end
        if cell.offer then GameTooltip:AddLine(ns.L("Left-click to add one stack.")) end
        GameTooltip:AddLine(ns.L("Confirm in Blizzard's trade window."))
    else
        if kind.full > 0 then GameTooltip:AddLine(ns.L("Left-click to trade with your target.")) end
        if C.mage and kind.count > 0 then GameTooltip:AddLine(ns.L("Shift-left-click to conjure more.")) end
    end
    GameTooltip:AddLine(SECOND)
    GameTooltip:Show()
end

local function Save(pos)
    S.Set("conjuredPos", pos)
end

local function Build()
    frame = CreateFrame("Frame", "NaowhForeverConjured", UIParent)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame.mover = ns.UI.AttachMover(frame, TITLE, Save, A.PAGE, CARD)
    for _, kind in ipairs(C.types) do
        local cell = Cell.New(frame, "SecureActionButtonTemplate")
        cell.kind, kind.cell = kind, cell
        cell:RegisterForClicks("AnyUp", "AnyDown")
        cell:SetScript("PostClick", Click)
        cell:SetScript("OnEnter", Enter)
        cell:SetScript("OnLeave", GameTooltip_Hide)
        cell.title = ns.Font(cell, FONT, "OUTLINE")
        cell.title:SetPoint("LEFT", cell, "RIGHT", GAP, LINE)
        cell.status = ns.Font(cell, FONT, "OUTLINE", ns.THEME.accent)
        cell.status:SetPoint("LEFT", cell, "RIGHT", GAP, -LINE)
        ns.Shared.Parts.Press(cell)
    end
end

local function Action(cell, kind, why)
    cell.offer, cell.reason, cell.before = nil, nil, nil
    if C.trading then
        cell.reason = why
        if why then return WAIT, true end
        if kind.offered >= C.Limit(kind) then return DONE end
        if not kind.id then
            cell.reason = kind.blocked and ns.L("Check Protect, Display Only and item binding.") or ns.L("No full stack available.")
            return kind.blocked and BLOCKED or MORE, true
        end
        if C.Manual() then return MANUAL end
        cell.offer, cell.before = kind.id, kind.offered
        return OFFER:format(kind.offered + 1, C.Limit(kind))
    end
    local usable, reason = C.CanMake(kind)
    cell.usable, cell.resource = usable, reason
    cell.reason = reason
    if kind.count == 0 then return reason or CREATE, not usable, usable and kind.spell or nil end
    local topUp = C.mage and usable and kind.spell or nil
    if kind.full == 0 then
        if kind.blocked then cell.reason = ns.L("Check Protect, Display Only and item binding.") end
        return kind.blocked and BLOCKED or reason or MORE, not topUp, nil, topUp
    end
    if C.mage and kind.full >= S.Get("conjuredStock") then return HEAVY, false, nil, topUp end
    return READY, false, nil, topUp
end

local function Spell(cell, prefix, id)
    if unlocked then id = nil end
    if cell[prefix .. "cast"] == id then return end
    cell[prefix .. "cast"] = id
    cell:SetAttribute(prefix .. "type1", id and "spell" or nil)
    cell:SetAttribute(prefix .. "spell1", id)
end

local function Paint(kind, why)
    local cell = kind.cell
    local action, dim, create, topUp = Action(cell, kind, why)
    Spell(cell, "", create)
    Spell(cell, "shift-", topUp)
    cell.action = action
    local icon = (kind.id and C_Item.GetItemIconByID(kind.id)) or (kind.spell and C_Spell.GetSpellTexture(kind.spell))
    cell.icon:SetTexture(icon or kind.icon)
    cell.icon:SetDesaturated(dim == true)
    cell.count:SetText(kind.count)
    local label = kind.name
    if kind == C.stone then
        label = (ns.L("Shards: %d")):format(kind.shards)
        if kind.shards == 0 or kind.shards < S.Get("conjuredShards") then label = ns.Color(WARNING, label) end
    elseif kind.full > 0 then
        label = ("%s x%d"):format(label, kind.full)
    end
    cell.title:SetText(label)
    cell.status:SetText(action)
    Cell.PaintEdge(cell)
end

local function Position()
    local pos = S.Get("conjuredPos")
    frame:ClearAllPoints()
    if pos then
        frame:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, HOME_Y)
    end
    local size, x = S.Get("conjuredSize"), 0
    for _, kind in ipairs(C.types) do
        local cell = kind.cell
        cell:ClearAllPoints()
        cell:SetShown(C.Selected(kind))
        if C.Selected(kind) then
            cell:SetSize(size, size)
            cell:SetPoint("LEFT", frame, "LEFT", x, 0)
            x = x + size + LABEL
        end
    end
    frame:SetSize(math.max(size, x), size)
    frame.mover:SetShown(unlocked == true)
end

local function Visible()
    return C.On() and (unlocked or IsInGroup() or S.Get("conjuredSolo"))
end

local function Hide()
    if not active then return end
    active = nil
    UnregisterStateDriver(frame, "visibility")
    frame:Hide()
    frame.mover:Hide()
end

function Refresh()
    queued = nil
    if InCombatLockdown() then return end
    if not Visible() then return Hide() end
    if not frame then Build() end
    if not active or layoutDirty then
        Position()
        layoutDirty = nil
    end
    C.Scan()
    local why = C.Check()
    if C.trading and not why and not unlocked then
        C.Fill()
        why = C.Check()
    end
    for _, kind in ipairs(C.types) do
        if C.Selected(kind) then Paint(kind, why) end
    end
    if not active then
        RegisterStateDriver(frame, "visibility", DRIVER)
        frame:Show()
        active = true
    end
end

function Queue()
    if queued or InCombatLockdown() then return end
    queued = true
    C_Timer.After(0, Refresh)
end

local function OnEvent(_, event, a, b)
    if event == "TRADE_CLOSED" or event == "PLAYER_ENTERING_WORLD" then
        C.End()
    elseif event == "TRADE_SHOW" then
        C.Begin()
    elseif event == "TRADE_ACCEPT_UPDATE" then
        C.Accepted(a, b)
    elseif event == "UNIT_POWER_UPDATE" then
        if frame and not InCombatLockdown() and Visible() and not C.trading and not queued then
            for _, kind in ipairs(C.types) do
                if C.Selected(kind) and (C.mage or kind.count == 0) then
                    local usable, reason = C.CanMake(kind)
                    if usable ~= kind.cell.usable or reason ~= kind.cell.resource then Paint(kind) end
                end
            end
        end
        return
    end
    if event == "PLAYER_REGEN_ENABLED" and not C.On() then
        events:UnregisterAllEvents()
        C.End()
        return Hide()
    end
    if event == "PLAYER_REGEN_ENABLED" then return Refresh() end
    Queue()
end

local WATCH = { "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "TRADE_SHOW", "TRADE_CLOSED", "TRADE_UPDATE",
    "TRADE_TARGET_ITEM_CHANGED", "TRADE_PLAYER_ITEM_CHANGED", "TRADE_ACCEPT_UPDATE", "BAG_UPDATE_DELAYED",
    "ITEM_LOCK_CHANGED", "TRADE_MONEY_CHANGED", "SPELLS_CHANGED", "PLAYER_REGEN_ENABLED",
    "PLAYER_ALIVE", "PLAYER_UNGHOST" }

local function Apply()
    layoutDirty = true
    if not C.On() then
        if not events then return end
        events:UnregisterAllEvents()
        C.End()
        if InCombatLockdown() then return events:RegisterEvent("PLAYER_REGEN_ENABLED") end
        return Hide()
    end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    for _, event in ipairs(WATCH) do events:RegisterEvent(event) end
    events:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
    Refresh()
end

local function Changed(key)
    if key == "conjuredPos" then return end
    if key == "enabled" or key == "conjured" then return Apply() end
    if C.On() and (key:find("^conjured") or key == "displayItems" or key == "displaySpells") then
        layoutDirty = true
        Refresh()
    end
end

local function Unlock()
    unlocked, layoutDirty = true, true
    if C.On() then Refresh() end
end

local function Lock()
    unlocked, layoutDirty = false, true
    if C.On() then Refresh() end
end

S.OnChange(Changed)
ns.OnApply(Apply)
hooksecurefunc(ns, "ShowUnlockMode", Unlock)
hooksecurefunc(ns, "HideUnlockMode", Lock)
