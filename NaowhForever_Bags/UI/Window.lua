-- Window.lua: the bag window: a search box and bag bar, your bags as one grid or by category, the keyring beside it, gold and free slots below.
local ns = _G.NaowhForever

local GetContainerNumFreeSlots = C_Container.GetContainerNumFreeSlots

local Shared = ns.Shared
local Parts, St = Shared.Parts, Shared.Style
local B = ns.Bags
local S = B.Settings
local C = B.C
local Grid, Button, Layout, BagBar = B.Grid, B.Button, B.Layout, B.BagBar

local PAGE = "Bags/Settings"
local POSITION = "bagsWindow"
local SPOT = { "BOTTOMRIGHT", -90, 110 }
local HEADER, FOOTER = St.WINDOW_HEADER, St.WINDOW_FOOTER
local BUTTON_W, BUTTON_H = 64, 22
local START_W, START_H = 400, 300
local NOTE_JOIN = "   "
local FLYOUT_GAP = 4
local TEXT_TITLE = ns.L("Bags")
local TEXT_SORT = ns.L("Sort")
local TEXT_SORT_TIP = ns.L("Sorts your bags.")
local TEXT_SORT_LATER = ns.L("Not in combat, or with a vendor, mailbox or trade open.")
local TEXT_BY_TYPE = ns.L("By Type")
local TEXT_BY_BAG = ns.L("By Bag")
local TEXT_VIEW_TIP = ns.L("Switches between one grid and category sections.")
local TEXT_SEARCH = ns.L("Search")
local TEXT_SEARCH_TIP = ns.L("Names, types, quality, boe, quest, junk, ilvl>40; & and | to combine, ! to leave out.")
local TEXT_REAGENT = ns.L("Reagent Bag")
local TEXT_KEYRING = ns.L("Keyring")
local TEXT_FREE = ns.L("%d free")
local TEXT_STEPPED = ns.L("Bags steps aside while %s is loaded.")
local EVENTS = { "BAG_UPDATE", "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "PLAYER_MONEY",
    "MERCHANT_SHOW", "MERCHANT_CLOSED", "QUEST_ACCEPTED", "QUEST_REMOVED", "BAG_NEW_ITEMS_UPDATED",
    "PLAYER_REGEN_ENABLED" }
local REAGENT_LIST, KEYRING_LIST = { C.REAGENT_BAG }, { C.KEYRING }
local ALL_BAGS = { C.REAGENT_BAG }
for i = #C.BAGS, 1, -1 do table.insert(ALL_BAGS, 1, C.BAGS[i]) end
local MINE = {}
for _, bag in ipairs(ALL_BAGS) do MINE[bag] = true end
MINE[C.KEYRING] = true

local window, content, events, search, bar, viewButton, flyout, flyoutView, view
local queued, relayout, sizes, dirty, barBags = false, false, {}, {}, {}
local only

local Window = {}
B.Window = Window

local function Columns()
    return math.max(C.MIN_COLUMNS, math.min(C.MAX_COLUMNS, S.Get("columns")))
end

local function Free()
    local free = 0
    for _, bag in ipairs(ALL_BAGS) do free = free + (GetContainerNumFreeSlots(bag) or 0) end
    return free
end

local function Footer()
    local note = window.note
    note.text:SetText(Parts.Coins(GetMoney()) .. NOTE_JOIN .. TEXT_FREE:format(Free()))
    note:SetWidth(math.max(1, math.ceil(note.text:GetStringWidth())))
end

local function SizesChanged()
    local changed = false
    for bag in pairs(MINE) do
        local size = Grid.Size(bag)
        if sizes[bag] ~= size then sizes[bag], changed = size, true end
    end
    return changed
end

local function LayoutFlyout()
    local size = Grid.Size(C.KEYRING)
    if not (flyout and flyout:IsShown()) or size == 0 then
        Grid.Hide(C.KEYRING)
        if flyout then flyout:Hide() end
        return
    end
    Layout.Reset(flyoutView)
    local top = Layout.Section(flyoutView, "keyring", TEXT_KEYRING, C.PAD)
    local h = Layout.Plain(flyoutView, KEYRING_LIST, C.KEYRING_COLUMNS, top)
    Layout.Done(flyoutView)
    flyout:SetSize(Grid.Width(C.KEYRING_COLUMNS) + 2 * C.PAD, top + h + C.PAD)
    Layout.Dim(flyoutView)
end

local function Draw(drawn)
    local columns = Columns()
    local top = C.PAD
    Layout.Reset(view)
    if S.Get("categories") then
        top = top + Layout.Categories(view, ALL_BAGS, columns, top, only, drawn)
    elseif only then
        top = top + Layout.Plain(view, ALL_BAGS, columns, top, only, drawn)
    else
        top = top + Layout.Plain(view, C.BAGS, columns, top, nil, drawn)
        if S.Get("reagentSection") and Grid.Size(C.REAGENT_BAG) > 0 then
            top = Layout.Section(view, "reagent", TEXT_REAGENT, top + C.SECTION_GAP)
            top = top + Layout.Plain(view, REAGENT_LIST, columns, top, nil, drawn)
        else
            Grid.Hide(C.REAGENT_BAG)
        end
    end
    Layout.Done(view)
    local width = math.max(Grid.Width(columns), C.SEARCH_MIN_W + C.TOOL_GAP + BagBar.Width(#barBags))
        + 2 * C.PAD
    content:SetSize(width, top + C.PAD)
    window:SetSize(width, HEADER + C.TOOL_H + top + C.PAD + FOOTER)
    Layout.Dim(view)
    BagBar.Paint(bar)
    LayoutFlyout()
    Footer()
end

local function BarBags()
    wipe(barBags)
    for _, bag in ipairs(ALL_BAGS) do barBags[#barBags + 1] = bag end
    if S.Get("keyringSection") and Grid.Size(C.KEYRING) > 0 then barBags[#barBags + 1] = C.KEYRING end
    return barBags
end

local function Relayout()
    SizesChanged()
    bar.only = only
    BagBar.Set(bar, BarBags())
    if not S.Get("keyringSection") then flyout:Hide() end
    Draw()
end

local function Redraw()
    queued = false
    if not (window and window:IsShown()) then return wipe(dirty) end
    if SizesChanged() or relayout then
        relayout = false
        wipe(dirty)
        return Relayout()
    end
    if S.Get("categories") then
        Draw(dirty)
    else
        for bag in pairs(dirty) do Grid.Redraw(bag) end
        Layout.Dim(view)
        if flyout:IsShown() then
            Grid.Redraw(C.KEYRING)
            Layout.Dim(flyoutView)
        end
        BagBar.Paint(bar)
        Footer()
    end
    wipe(dirty)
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

local function MarkAll()
    for bag in pairs(MINE) do dirty[bag] = true end
end

local function OnEvent(_, event, bag, slot)
    if event == "BAG_UPDATE" then
        if MINE[bag] then dirty[bag] = true end
    elseif event == "ITEM_LOCK_CHANGED" then
        local button = bag and slot and Grid.At(bag, slot)
        if button then Button.Locked(button) end
    elseif event == "BAG_UPDATE_COOLDOWN" then
        Grid.Each(Button.Cooldown, MINE)
    elseif event == "PLAYER_MONEY" then
        Footer()
    elseif event == "BAG_UPDATE_DELAYED" then
        RedrawSoon()
    else
        MarkAll()
        RedrawSoon()
    end
end

local function ClearNew(button, bag, slot)
    if C_NewItems.IsNewItem(bag, slot) then C_NewItems.RemoveNewItem(bag, slot) end
    button:UpdateNewItem()
end

local function OnShow()
    for _, name in ipairs(EVENTS) do events:RegisterEvent(name) end
    Relayout()
end

local function OnHide()
    events:UnregisterAllEvents()
    Grid.Each(ClearNew, MINE)
    B.focus = nil
    if only then
        only = nil
        relayout = true
    end
end

local function TipEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(self.tipTitle)
    GameTooltip:AddLine(self.tipText(), 1, 1, 1, true)
    GameTooltip:Show()
end

local function SortTip()
    return SortBlocked() and TEXT_SORT_LATER or TEXT_SORT_TIP
end

local function ViewTip()
    return TEXT_VIEW_TIP
end

local function PaintViewButton()
    viewButton.label:SetText(S.Get("categories") and TEXT_BY_BAG or TEXT_BY_TYPE)
end

local function FlipView()
    S.Set("categories", not S.Get("categories"))
end

local function Searched(text)
    B.matcher = Shared.Search.Matcher(text)
    Layout.DimAll()
end

local function Picked(bag, kind)
    if kind == "keyring" then
        flyout:SetShown(not flyout:IsShown())
        return LayoutFlyout()
    end
    only = only ~= bag and bag or nil
    bar.only = only
    Draw()
end

local function Hovered(bag)
    B.focus = bag
    Layout.DimAll()
end

local function SearchEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(TEXT_SEARCH)
    GameTooltip:AddLine(TEXT_SEARCH_TIP, 1, 1, 1, true)
    GameTooltip:Show()
end

local function BuildFlyout()
    flyout = CreateFrame("Frame", nil, window)
    flyout:SetPoint("TOPRIGHT", window, "TOPLEFT", -FLYOUT_GAP, 0)
    flyout:EnableMouse(true)
    Parts.Backdrop(flyout):Paint(1)
    ns.Border(flyout, St.BORDER_RGB)
    flyout:Hide()
    flyoutView = Layout.New(flyout)
end

local function Build()
    window = Parts.Window(START_W, START_H, POSITION, SPOT)
    window.backdrop:Paint(1)
    local close = Parts.TitleBar(window, TEXT_TITLE, "", PAGE)
    local sort = ns.Button(window, TEXT_SORT, BUTTON_W, BUTTON_H, Sort)
    sort:SetPoint("RIGHT", close, "LEFT", -St.BAR_GAP, 0)
    sort.tipTitle, sort.tipText = TEXT_SORT, SortTip
    sort:SetScript("OnEnter", TipEnter)
    sort:SetScript("OnLeave", GameTooltip_Hide)
    viewButton = ns.Button(window, TEXT_BY_TYPE, BUTTON_W, BUTTON_H, FlipView)
    viewButton:SetPoint("RIGHT", sort, "LEFT", -C.BAR_GAP, 0)
    viewButton.tipTitle, viewButton.tipText = TEXT_BY_TYPE, ViewTip
    viewButton:SetScript("OnEnter", TipEnter)
    viewButton:SetScript("OnLeave", GameTooltip_Hide)
    window.subtitle:SetPoint("RIGHT", viewButton, "LEFT", -St.BAR_GAP, 0)
    Parts.FooterBrand(window, PAGE)
    window.note = Parts.FooterNote(window, "")
    bar = BagBar.New(window, Picked, Hovered)
    bar:SetPoint("TOPRIGHT", window, "TOPRIGHT", -C.PAD, -(HEADER + (C.TOOL_H - C.BAR_SLOT) / 2))
    search = Parts.SearchBox(window, TEXT_SEARCH, Searched)
    search:SetHeight(St.SEARCH_H)
    search:SetPoint("TOPLEFT", window, "TOPLEFT", C.PAD, -(HEADER + (C.TOOL_H - St.SEARCH_H) / 2))
    search:SetPoint("RIGHT", bar, "LEFT", -C.TOOL_GAP, 0)
    search:HookScript("OnEnter", SearchEnter)
    search:HookScript("OnLeave", GameTooltip_Hide)
    content = CreateFrame("Frame", nil, window)
    content:SetPoint("TOPLEFT", 0, -(HEADER + C.TOOL_H))
    view = Layout.New(content)
    BuildFlyout()
    events = CreateFrame("Frame")
    events:SetScript("OnEvent", OnEvent)
    window:HookScript("OnShow", OnShow)
    window:HookScript("OnHide", OnHide)
    PaintViewButton()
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
    if window then PaintViewButton() end
    if Window.IsShown() then Relayout() end
end

function Window.Frame()
    return window
end

function ns.ToggleBagsWindow()
    local other = B.Other()
    if other then return ns.Print(TEXT_STEPPED:format(other)) end
    if not B.On() then return end
    if Window.IsShown() then Window.Close() else Window.Open() end
end

S.OnChange(function(key)
    if key == "columns" or key == "reagentSection" or key == "keyringSection" or key == "categories" then
        Window.Relayout()
    end
end)
