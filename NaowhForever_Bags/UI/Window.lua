-- Window.lua: the bag window: your bags as one grid, the reagent bag and keyring below, gold and free slots in the footer.
local ns = _G.NaowhForever

local GetContainerNumFreeSlots = C_Container.GetContainerNumFreeSlots

local Shared = ns.Shared
local Parts, St = Shared.Parts, Shared.Style
local T = ns.THEME
local B = ns.Bags
local S = B.Settings
local C = B.C
local Grid, Button = B.Grid, B.Button

local PAGE = "Bags/Settings"
local POSITION = "bagsWindow"
local SPOT = { "BOTTOMRIGHT", -90, 110 }
local HEADER, FOOTER = St.WINDOW_HEADER, St.WINDOW_FOOTER
local SORT_W, SORT_H = 56, 22
local LABEL_RISE = 2
local START_W, START_H = 400, 300
local NOTE_JOIN = "   "
local TEXT_TITLE = ns.L("Bags")
local TEXT_SORT = ns.L("Sort")
local TEXT_SORT_TIP = ns.L("Sorts your bags.")
local TEXT_SORT_LATER = ns.L("Not in combat, or with a vendor, mailbox or trade open.")
local TEXT_REAGENT = ns.L("Reagent Bag")
local TEXT_KEYRING = ns.L("Keyring")
local TEXT_FREE = ns.L("%d free")
local TEXT_STEPPED = ns.L("Bags steps aside while %s is loaded.")
local EVENTS = { "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "PLAYER_MONEY",
    "MERCHANT_SHOW", "MERCHANT_CLOSED", "QUEST_ACCEPTED", "QUEST_REMOVED" }
local REAGENT_LIST, KEYRING_LIST = { C.REAGENT_BAG }, { C.KEYRING }
local EXTRA_BAGS = { C.REAGENT_BAG, C.KEYRING }

local window, content, events
local labels = {}
local queued, sizes = false, {}

local Window = {}
B.Window = Window

local function Columns()
    return math.max(C.MIN_COLUMNS, math.min(C.MAX_COLUMNS, S.Get("columns")))
end

local function Label(key, text)
    local label = labels[key]
    if not label then
        label = ns.Font(content, St.SMALL_SIZE, nil, T.muted)
        label:SetText(text)
        labels[key] = label
    end
    return label
end

local function Section(key, text, list, on, columns, top)
    local bag = list[1]
    if not (on and Grid.Size(bag) > 0) then
        Grid.Hide(bag)
        if labels[key] then labels[key]:Hide() end
        return top
    end
    local label = Label(key, text)
    top = top + C.SECTION_GAP
    label:ClearAllPoints()
    label:SetPoint("TOPLEFT", content, "TOPLEFT", C.PAD, -(top - LABEL_RISE))
    label:Show()
    top = top + C.LABEL_H
    local h = Grid.Place(content, list, columns, top)
    return top + h
end

local function Free()
    local free = 0
    for _, bag in ipairs(C.BAGS) do free = free + (GetContainerNumFreeSlots(bag) or 0) end
    if S.Get("reagentSection") then free = free + (GetContainerNumFreeSlots(C.REAGENT_BAG) or 0) end
    return free
end

local function Footer()
    local note = window.note
    note.text:SetText(Parts.Coins(GetMoney()) .. NOTE_JOIN .. TEXT_FREE:format(Free()))
    note:SetWidth(math.max(1, math.ceil(note.text:GetStringWidth())))
end

local function SizesChanged()
    local changed = false
    for _, bag in ipairs(C.BAGS) do
        local size = Grid.Size(bag)
        if sizes[bag] ~= size then sizes[bag], changed = size, true end
    end
    for _, bag in ipairs(EXTRA_BAGS) do
        local size = Grid.Size(bag)
        if sizes[bag] ~= size then sizes[bag], changed = size, true end
    end
    return changed
end

local function Layout()
    local columns = Columns()
    local top = C.PAD
    top = top + Grid.Place(content, C.BAGS, columns, top)
    top = Section("reagent", TEXT_REAGENT, REAGENT_LIST, S.Get("reagentSection"), columns, top)
    top = Section("keyring", TEXT_KEYRING, KEYRING_LIST, S.Get("keyringSection"), columns, top)
    local width = Grid.Width(columns) + 2 * C.PAD
    content:SetSize(width, top + C.PAD)
    window:SetSize(width, HEADER + top + C.PAD + FOOTER)
    SizesChanged()
    Footer()
end

local function Redraw()
    queued = false
    if not (window and window:IsShown()) then return end
    if SizesChanged() then return Layout() end
    for _, bag in ipairs(C.BAGS) do Grid.Redraw(bag) end
    Grid.Redraw(C.REAGENT_BAG)
    Grid.Redraw(C.KEYRING)
    Footer()
end

local function RedrawSoon()
    if queued then return end
    queued = true
    C_Timer.After(0, Redraw)
end

local function SortBlocked()
    return InCombatLockdown() or MerchantFrame:IsShown() or (MailFrame and MailFrame:IsShown())
        or (TradeFrame and TradeFrame:IsShown())
end

local function Sort()
    if SortBlocked() then return end
    C_Container.SortBags()
end

local function OnEvent(_, event, bag, slot)
    if event == "ITEM_LOCK_CHANGED" then
        local button = bag and slot and Grid.At(bag, slot)
        if button then Button.Locked(button) end
    elseif event == "BAG_UPDATE_COOLDOWN" then
        Grid.Each(Button.Cooldown)
    elseif event == "PLAYER_MONEY" then
        Footer()
    else
        RedrawSoon()
    end
end

local function ClearNew(button, bag, slot)
    if C_NewItems.IsNewItem(bag, slot) then C_NewItems.RemoveNewItem(bag, slot) end
    button:UpdateNewItem()
end

local function OnShow()
    for _, name in ipairs(EVENTS) do events:RegisterEvent(name) end
    Layout()
end

local function OnHide()
    events:UnregisterAllEvents()
    Grid.Each(ClearNew)
end

local function SortEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(TEXT_SORT)
    GameTooltip:AddLine(SortBlocked() and TEXT_SORT_LATER or TEXT_SORT_TIP, 1, 1, 1, true)
    GameTooltip:Show()
end

local function Build()
    window = Parts.Window(START_W, START_H, POSITION, SPOT)
    window.backdrop:Paint(1)
    local close = Parts.TitleBar(window, TEXT_TITLE, "", PAGE)
    local sort = ns.Button(window, TEXT_SORT, SORT_W, SORT_H, Sort)
    sort:SetPoint("RIGHT", close, "LEFT", -St.BAR_GAP, 0)
    sort:SetScript("OnEnter", SortEnter)
    sort:SetScript("OnLeave", GameTooltip_Hide)
    window.subtitle:SetPoint("RIGHT", sort, "LEFT", -St.BAR_GAP, 0)
    Parts.FooterBrand(window, PAGE)
    window.note = Parts.FooterNote(window, "")
    content = CreateFrame("Frame", nil, window)
    content:SetPoint("TOPLEFT", 0, -HEADER)
    events = CreateFrame("Frame")
    events:SetScript("OnEvent", OnEvent)
    window:HookScript("OnShow", OnShow)
    window:HookScript("OnHide", OnHide)
end

function Window.IsShown()
    return window ~= nil and window:IsShown()
end

function Window.Open()
    if not window then Build() end
    window:SetScale(ns.UIScale())
    window:Show()
end

function Window.Close()
    if window then window:Hide() end
end

function Window.Relayout()
    if Window.IsShown() then Layout() end
end

function ns.ToggleBagsWindow()
    local other = B.Other()
    if other then return ns.Print(TEXT_STEPPED:format(other)) end
    if not B.On() then return end
    if Window.IsShown() then Window.Close() else Window.Open() end
end

S.OnChange(function(key)
    if key == "columns" or key == "reagentSection" or key == "keyringSection" then Window.Relayout() end
end)
