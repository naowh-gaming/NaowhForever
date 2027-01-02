-- BankWindow.lua: the bank in the bag window's style over the game's faded bank: bank bags on a bar, one grid or by category, deposit and withdraw tools, the account bank when the server allows it.
local ns = _G.NaowhForever

local GetContainerNumSlots, GetContainerItemID = C_Container.GetContainerNumSlots, C_Container.GetContainerItemID
local GetContainerNumFreeSlots = C_Container.GetContainerNumFreeSlots

local Shared = ns.Shared
local Parts, St = Shared.Parts, Shared.Style
local B = ns.Bags
local S = B.Settings
local C = B.C
local Grid, Button, Layout, BagBar = B.Grid, B.Button, B.Layout, B.BagBar
local Sorter, Mover = B.Sorter, B.Mover

local PAGE = "Bags/Settings"
local POSITION = "bagsBankWindow"
local SPOT = { "TOPLEFT", 60, -120 }
local HEADER, FOOTER = St.WINDOW_HEADER, St.WINDOW_FOOTER
local BUTTON_W, BUTTON_H = 64, 22
local ACTION_W = 118
local BUY_NAME = "NaowhForeverBuyBankSlots"
local SORT_KIND = "bank"
local QUIVER, AMMO_POUCH, SOUL_BAG = 1, 2, 4
local CLASS_BAGS = { [QUIVER] = true, [AMMO_POUCH] = true, [SOUL_BAG] = true }
local TRADE = { [Enum.ItemClass.Tradegoods] = true, [Enum.ItemClass.Reagent] = true }
local START_W, START_H = 400, 300
local CHARACTER, ACCOUNT = Enum.BankType.Character, Enum.BankType.Account
local TEXT_TITLE = ns.L("Bank")
local TEXT_ACCOUNT_TITLE = ns.L("Account Bank")
local TEXT_SORT = ns.L("Sort")
local TEXT_SORT_TIP = ns.L("Merges stacks and puts your bank in order, special bags first.")
local TEXT_SORT_GAME = ns.L("Puts your bank in the game's order.")
local TEXT_SORT_LATER = ns.L("Can't sort in combat or with an item on your cursor.")
local TEXT_UNDO_TIP = ns.L("Right-click to undo the last sort.")
local TEXT_WITHDRAW = ns.L("Withdraw Matches")
local TEXT_QUEST = ns.L("Withdraw Quest Items")
local TEXT_TRADE = ns.L("Deposit Trade Goods")
local TEXT_TOP_UP = ns.L("Top Up Bank")
local TEXT_TOP_UP_TIP = ns.L("Deposits more of what your bank already holds. Protected items, quest items, gear sets and what is in an ammo or soul bag stay.")
local TEXT_GROUPS = ns.L("Bank by Group")
local TEXT_ACCOUNT = ns.L("Account")
local TEXT_CHARACTER = ns.L("Bank")
local TEXT_BY_TYPE, TEXT_BY_BAG = ns.L("By Type"), ns.L("By Bag")
local TEXT_VIEW_TIP = ns.L("Switches your bank between one grid and category sections.")
local TEXT_ACCOUNT_TIP = ns.L("Switches between your bank and the account bank.")
local SUMMARY = { C.BAG_TOGGLE }
local PAD, ROW_H = C.BAG_PAD, C.BAG_PAD + C.BAR_SLOT
local EVENTS = { "BAG_UPDATE", "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "PLAYERBANKSLOTS_CHANGED",
    "BANK_TABS_CHANGED", "BAG_UPDATE_COOLDOWN", "GET_ITEM_INFO_RECEIVED", "PLAYER_LEVEL_CHANGED",
    "EQUIPMENT_SETS_CHANGED", "QUEST_ACCEPTED", "QUEST_REMOVED",
    "TRANSMOG_COLLECTION_SOURCE_ADDED", "TRANSMOG_COLLECTION_SOURCE_REMOVED" }
local LOOK_EVENT = "^TRANSMOG"
local CURSOR = "CURSOR_CHANGED"

local window, content, events, bar, sortButton, viewButton, typeButton, view, listener
local actions, tools, withdraw, quests, trade, topUp, groups, search, buy
local summary, arrow, expanded
local own = {}
local bankOpen, closing, bankType = false, false, CHARACTER
local queued, relayout, only = false, false, nil
local bags, bought, mine, dirty, filled, sizes = {}, {}, {}, {}, {}, {}

local Bank = {}
B.BankWindow = Bank

local function Columns()
    return math.max(C.MIN_COLUMNS, math.min(C.MAX_COLUMNS, B.ViewSetting(SORT_KIND, "columns")))
end

local function ByType()
    return B.ViewSetting(SORT_KIND, "categories")
end

local function AccountOpen()
    return C_Bank.CanViewBank(ACCOUNT) == true
end

local function ReadBags()
    wipe(bags)
    wipe(bought)
    wipe(mine)
    local first = bankType == ACCOUNT and C.ACCOUNT_BAGS or C.BANK_BAGS
    local tabs = C_Bank.FetchPurchasedBankTabData(bankType) or {}
    for _, tab in ipairs(tabs) do bought[tab.ID] = true end
    local max = math.min(#first, C_Bank.FetchMaxNumBankTabs(bankType) or #first)
    buy:SetShown(#tabs < max)
    for i = 1, max do
        local bag = first[i]
        if bankType == CHARACTER or bought[bag] then
            bags[#bags + 1] = bag
            mine[bag] = true
        end
    end
end

local function Filled()
    local list = wipe(filled)
    for _, bag in ipairs(bags) do
        if Grid.Size(bag) > 0 then list[#list + 1] = bag end
    end
    return list
end

local function Capacity()
    local free, total = 0, 0
    for _, bag in ipairs(bags) do
        local size = sizes[bag]
        if size > 0 then
            free = free + Grid.Free(bag)
            total = total + size
        end
    end
    return free, total
end

local function PaintBar()
    BagBar.Paint(summary)
    if expanded then BagBar.Paint(bar) end
end

local function Expand(show)
    show = show and #bags > 0
    expanded = show
    summary.expanded = show
    summary.empty = #bags == 0
    arrow:SetShown(not summary.empty)
    bar:SetShown(show)
    arrow.label:SetText(show and ">" or "<")
    search:ClearAllPoints()
    search:SetPoint("LEFT", window, "TOPLEFT", PAD, -(HEADER + PAD + C.BAR_SLOT / 2))
    local edge = show and bar or summary.empty and summary or arrow
    search:SetPoint("RIGHT", edge, "LEFT", -PAD, 0)
end

local function Painted()
    ns.Shared.Bags.OwnUpdated(own)
    if not S.Get("hideEmpty") then return end
    B.Tray.Update(view)
    Layout.Leave(view)
end

local function ToolsWidth()
    local width = -C.BAR_GAP
    for _, tool in ipairs(tools) do
        if tool:IsShown() then width = width + tool:GetWidth() + C.BAR_GAP end
    end
    return width
end

local function Draw(drawn)
    local columns = Columns()
    local top = PAD
    local list = Filled()
    Layout.Reset(view)
    for _, bag in ipairs(C.BANK_BAGS) do
        if not mine[bag] or Grid.Size(bag) == 0 then Grid.Hide(bag) end
    end
    for _, bag in ipairs(C.ACCOUNT_BAGS) do
        if not mine[bag] then Grid.Hide(bag) end
    end
    if ByType() then
        top = top + Layout.Categories(view, list, columns, top, only, drawn)
    elseif only then
        top = top + Layout.Plain(view, list, columns, top, only, drawn)
    else
        top = top + Layout.ByBag(view, list, columns, top, drawn)
    end
    Layout.Done(view)
    local character, grouped = bankType == CHARACTER, ns.BankGroups ~= nil and ns.BankGroups.On()
    topUp:SetShown(character)
    groups:SetShown(grouped)
    groups:SetPoint("LEFT", character and topUp or trade, "RIGHT", C.BAR_GAP, 0)
    local width = math.max(Grid.Width(columns), BagBar.Width(bags) + C.BAR_ARROW_W + C.BAR_SLOT + PAD + C.SEARCH_MIN_W,
        ToolsWidth()) + 2 * PAD
    content:SetSize(width, top + PAD)
    window:SetSize(width, HEADER + ROW_H + top + PAD + C.TOOL_H + FOOTER)
    Layout.Dim(view)
    PaintBar()
    B.Window.UpdateMatches(withdraw)
    Painted()
end

local function SizesChanged()
    local changed = false
    for _, bag in ipairs(bags) do
        local size = Grid.Size(bag)
        if sizes[bag] ~= size then sizes[bag], changed = size, true end
    end
    return changed
end

local function Brand()
    Parts.FooterText(window.brand, nil, S.Get("font"), S.Get("goldSize"), B.Themes.FooterColors())
end

local function Relayout()
    Brand()
    local account = AccountOpen()
    if bankType == ACCOUNT and not account then bankType = CHARACTER end
    ReadBags()
    SizesChanged()
    if only and (not mine[only] or sizes[only] == 0) then only = nil end
    bar.only = only
    if S.Get("hideEmpty") then events:RegisterEvent(CURSOR) else events:UnregisterEvent(CURSOR) end
    BagBar.Set(summary, SUMMARY, nil, true)
    BagBar.Set(bar, bags, bought, true)
    Expand(expanded == true)
    window.title:SetText(bankType == ACCOUNT and TEXT_ACCOUNT_TITLE or TEXT_TITLE)
    typeButton.label:SetText(bankType == ACCOUNT and TEXT_CHARACTER or TEXT_ACCOUNT)
    typeButton:SetShown(account)
    viewButton:SetShown(S.Get("bankView"))
    viewButton.label:SetText(ByType() and TEXT_BY_BAG or TEXT_BY_TYPE)
    local beside = S.Get("bankView") and viewButton or sortButton
    typeButton:SetPoint("RIGHT", beside, "LEFT", -C.BAR_GAP, 0)
    buy:ClearAllPoints()
    buy:SetPoint("RIGHT", account and typeButton or beside, "LEFT", -C.BAR_GAP, 0)
    Draw()
end

local function Still()
    return not ByType() and not only and B.Sections.Any(SORT_KIND)
end

local function RedrawInPlace()
    for bag in pairs(dirty) do Grid.Redraw(bag) end
    Layout.Dim(view)
    PaintBar()
    Painted()
end

local function Redraw()
    queued = false
    if not (window and window:IsShown()) then return wipe(dirty) end
    if Sorter.Running(SORT_KIND) then return end
    if SizesChanged() or relayout then
        relayout = false
        wipe(dirty)
        return Relayout()
    end
    if Still() and not Layout.NeedsPlace(view, dirty) then RedrawInPlace() else Draw(dirty) end
    wipe(dirty)
end

local function RedrawSoon()
    if queued then return end
    queued = true
    C_Timer.After(0, Redraw)
end

local function OnEvent(_, event, bag, slot)
    if event == "BAG_UPDATE" then
        if mine[bag] then dirty[bag] = true end
    elseif event == "ITEM_LOCK_CHANGED" then
        local button = bag and slot and not Sorter.Running(SORT_KIND) and Grid.At(bag, slot)
        if button then Button.Locked(button) end
    elseif event == CURSOR then
        B.Tray.Update(view)
    elseif event == "BAG_UPDATE_COOLDOWN" then
        if not Sorter.Running(SORT_KIND) then Grid.Each(Button.Cooldown, mine) end
    elseif event == "BAG_UPDATE_DELAYED" then
        RedrawSoon()
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "PLAYER_LEVEL_CHANGED" then
        if event == "GET_ITEM_INFO_RECEIVED" and not (slot and B.Items.Waiting(bag)) then return end
        Layout.Loaded(view)
        for id in pairs(mine) do dirty[id] = true end
        RedrawSoon()
    elseif event == "PLAYERBANKSLOTS_CHANGED" then
        dirty[Enum.BagIndex.CharacterBankTab_1] = true
        RedrawSoon()
    else
        if event == "EQUIPMENT_SETS_CHANGED" then B.Items.SetsChanged() end
        if event:find(LOOK_EVENT) then B.Items.LooksChanged() end
        if event == "QUEST_ACCEPTED" or event == "QUEST_REMOVED" then B.Items.QuestsChanged() end
        relayout = true
        RedrawSoon()
    end
end

local function SortBlocked()
    return InCombatLockdown() or GetCursorInfo() ~= nil
end

local function Refresh()
    relayout = true
    RedrawSoon()
end

local function Sorted()
    Layout.Freeze(view, false)
    Layout.Forget(view)
    Refresh()
end

local function Sort()
    if SortBlocked() then return end
    Layout.Forget(view)
    if bankType == ACCOUNT then
        C_Container.SortBank(bankType)
        return Sorter.AfterGame(Sorted)
    end
    Sorter.Run(SORT_KIND, bags, Sorted)
    Layout.Freeze(view, Sorter.Running(SORT_KIND))
end

local function CanUndo()
    return bankType == CHARACTER and Sorter.CanUndo(SORT_KIND)
end

local function SortClick(_, mouse)
    if mouse ~= "RightButton" then return Sort() end
    if not CanUndo() then return end
    Layout.Forget(view)
    Sorter.Undo(SORT_KIND, Sorted)
    Layout.Freeze(view, Sorter.Running(SORT_KIND))
end

local function WithdrawTip()
    return Mover.Preview("bank", bags, B.matcher)
end

local function Withdraw()
    Mover.Run("bank", bags, B.matcher, Refresh)
end

local function Quest(f)
    return f.quest == true
end

local function QuestTip()
    return Mover.Preview("bank", bags, Quest)
end

local function WithdrawQuests()
    Mover.Run("bank", bags, Quest, Refresh)
end

local function Trade(f)
    return TRADE[f.classID] == true and not f.bound
end

local function TradeTip()
    return Mover.Preview("bank", B.Window.Bags(), Trade)
end

local function DepositTrade()
    Mover.Run("bank", B.Window.Bags(), Trade, Refresh)
end

local function Held()
    local held = {}
    for _, bag in ipairs(bags) do
        for slot = 1, GetContainerNumSlots(bag) do
            local id = GetContainerItemID(bag, slot)
            if id then held[id] = true end
        end
    end
    return function(f) return held[f.id] == true and not f.quest and not f.set end
end

local function Carried()
    local list = {}
    for _, bag in ipairs(B.Window.Bags()) do
        local _, family = GetContainerNumFreeSlots(bag)
        if not CLASS_BAGS[family] then list[#list + 1] = bag end
    end
    return list
end

local function TopUpTip()
    return TEXT_TOP_UP_TIP .. "\n" .. Mover.Preview("bank", Carried(), Held())
end

local function TopUp()
    Mover.Run("bank", Carried(), Held(), Refresh)
end

local function Groups()
    if ns.BankGroups then ns.BankGroups.Show() end
end

local function FlipType()
    bankType = bankType == ACCOUNT and CHARACTER or ACCOUNT
    only = nil
    Relayout()
end

local function FlipView()
    S.Set("bankCategories", not ByType())
end

local function TipEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(self.tipTitle)
    GameTooltip:AddLine(self.tipText(), 1, 1, 1, true)
    GameTooltip:Show()
end

local function SortEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(TEXT_SORT)
    local game = bankType == ACCOUNT or S.Get("sorter") == "blizzard"
    GameTooltip:AddLine(SortBlocked() and TEXT_SORT_LATER or game and TEXT_SORT_GAME or TEXT_SORT_TIP, 1, 1, 1, true)
    if CanUndo() then GameTooltip:AddLine(TEXT_UNDO_TIP, 1, 1, 1, true) end
    GameTooltip:Show()
end

local function AccountTip()
    return TEXT_ACCOUNT_TIP
end

local function ViewTip()
    return TEXT_VIEW_TIP
end

local function ToggleBar()
    if summary.empty then return end
    Expand(not expanded)
    if not expanded and only then
        only, bar.only = nil, nil
        Draw()
    else
        PaintBar()
    end
end

local function Picked(bag, kind)
    if kind == "toggle" then return ToggleBar() end
    if not mine[bag] or sizes[bag] == 0 then return end
    only = only ~= bag and bag or nil
    bar.only = only
    Draw()
end

local function Page(dir)
    only = BagBar.Step(Filled(), only, dir)
    if only and not expanded then Expand(true) end
    bar.only = only
    Draw()
end

local function Hovered(bag)
    B.focus = bag
    Layout.DimAll()
end

local function OnShow()
    for _, name in ipairs(EVENTS) do events:RegisterEvent(name) end
    B.Items.SetsChanged()
    B.Items.QuestsChanged()
    B.Items.LooksChanged()
    Layout.Forget(view)
    Relayout()
end

local function OnHide()
    events:UnregisterAllEvents()
    if S.Get("hideEmpty") then Layout.Closed(view) end
    B.focus = nil
    only, expanded = nil, false
    if bankOpen and not closing then C_Bank.CloseBankFrame() end
end

local function BuildBar()
    summary = BagBar.New(window, Picked, Hovered)
    summary.free = Capacity
    summary:SetPoint("TOPRIGHT", window, "TOPRIGHT", -PAD, -(HEADER + PAD))
    arrow = BagBar.Arrow(window, summary, ToggleBar)
    bar = BagBar.New(window, Picked, Hovered)
    bar:SetPoint("RIGHT", arrow, "LEFT")
    search = Parts.SearchBox(window, ns.L("Search"), B.Window.Search)
    search:SetHeight(St.SEARCH_H)
    search.padClick = search.SetFocus
    if B.query then search:SetText(B.query) end
end

local function BuildTools()
    actions = CreateFrame("Frame", nil, window)
    actions:SetHeight(C.TOOL_H)
    actions:SetPoint("BOTTOMLEFT", PAD, FOOTER)
    actions:SetPoint("BOTTOMRIGHT", -PAD, FOOTER)
    quests = ns.Button(actions, TEXT_QUEST, ACTION_W, BUTTON_H, WithdrawQuests)
    quests:SetPoint("LEFT")
    ns.Tooltip(quests, TEXT_QUEST, QuestTip)
    withdraw = ns.Button(actions, TEXT_WITHDRAW, ACTION_W, BUTTON_H, Withdraw)
    withdraw:SetPoint("LEFT", quests, "RIGHT", C.BAR_GAP, 0)
    ns.Tooltip(withdraw, TEXT_WITHDRAW, WithdrawTip)
    trade = ns.Button(actions, TEXT_TRADE, ACTION_W, BUTTON_H, DepositTrade)
    trade:SetPoint("LEFT", withdraw, "RIGHT", C.BAR_GAP, 0)
    ns.Tooltip(trade, TEXT_TRADE, TradeTip)
    topUp = ns.Button(actions, TEXT_TOP_UP, ACTION_W, BUTTON_H, TopUp)
    topUp:SetPoint("LEFT", trade, "RIGHT", C.BAR_GAP, 0)
    ns.Tooltip(topUp, TEXT_TOP_UP, TopUpTip)
    groups = ns.Button(actions, TEXT_GROUPS, ACTION_W, BUTTON_H, Groups)
    tools = { quests, withdraw, trade, topUp, groups }
end

local function Build()
    window = Parts.Window(START_W, START_H, POSITION, SPOT)
    B.Tray.Avoid(window)
    window.backdrop:Paint(1)
    B.Themes.Paint(window)
    local close = Parts.TitleBar(window, TEXT_TITLE, "", PAGE)
    BagBar.AlignTitle(window, HEADER)
    sortButton = ns.Button(window, TEXT_SORT, BUTTON_W, BUTTON_H)
    sortButton:SetPoint("RIGHT", close, "LEFT", -St.BAR_GAP, 0)
    sortButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    sortButton:SetScript("OnClick", SortClick)
    sortButton:SetScript("OnEnter", SortEnter)
    sortButton:SetScript("OnLeave", GameTooltip_Hide)
    viewButton = ns.Button(window, TEXT_BY_TYPE, BUTTON_W, BUTTON_H, FlipView)
    viewButton:SetPoint("RIGHT", sortButton, "LEFT", -C.BAR_GAP, 0)
    viewButton.tipTitle, viewButton.tipText = TEXT_BY_TYPE, ViewTip
    viewButton:SetScript("OnEnter", TipEnter)
    viewButton:SetScript("OnLeave", GameTooltip_Hide)
    typeButton = ns.Button(window, TEXT_ACCOUNT, BUTTON_W, BUTTON_H, FlipType)
    typeButton.tipTitle, typeButton.tipText = TEXT_ACCOUNT, AccountTip
    typeButton:SetScript("OnEnter", TipEnter)
    typeButton:SetScript("OnLeave", GameTooltip_Hide)
    buy = ns.Button(window, ns.L("Buy Slots"), BUTTON_W, BUTTON_H, nil, B.BuySlots.TEMPLATE, BUY_NAME)
    B.BuySlots.Wire(buy)
    window.subtitle:SetPoint("RIGHT", buy, "LEFT", -St.BAR_GAP, 0)
    window.brand = Parts.FooterBrand(window, PAGE)
    B.Themes.OnChange(function() if window:IsShown() then Brand() end end)
    window.padPage = Page
    BuildBar()
    content = CreateFrame("Frame", nil, window)
    content:SetPoint("TOPLEFT", 0, -(HEADER + ROW_H))
    view = Layout.New(content, SORT_KIND, PAD)
    view.Redraw = RedrawSoon
    BuildTools()
    function own.IsShown() return window:IsShown() end
    function own.EnumerateValidItems() return ipairs(Layout.Placed(view)) end
    own.LevelFont = Button.LevelFont
    own.PlaceMarks = Button.PlaceMarks
    ns.Shared.Bags.AddOwn(own)
    events = CreateFrame("Frame")
    events:SetScript("OnEvent", OnEvent)
    window:HookScript("OnShow", OnShow)
    window:HookScript("OnHide", OnHide)
end

local function Open()
    if not window then Build() end
    bankType = CHARACTER
    window:SetScale(ns.UIScale(window) * S.Get("scale"))
    window:Show()
end

local function Shut()
    if not window then return end
    closing = true
    window:Hide()
    closing = false
end

function Bank.BuySlots()
    if Bank.IsOpen() and B.Takeover.ShowBank() then Shut() end
end

local function OnBank(_, event)
    if event == "BANKFRAME_OPENED" then
        bankOpen = true
        Open()
    else
        bankOpen = false
        Mover.Cancel("bank")
        Shut()
    end
end

function Bank.Apply(on)
    if on then
        if not listener then
            listener = CreateFrame("Frame")
            listener:SetScript("OnEvent", OnBank)
        end
        listener:RegisterEvent("BANKFRAME_OPENED")
        listener:RegisterEvent("BANKFRAME_CLOSED")
    elseif listener then
        listener:UnregisterAllEvents()
        bankOpen = false
        Shut()
    end
end

function Bank.Relayout()
    if window and window:IsShown() then Relayout() end
end

function Bank.Account()
    return window ~= nil and window:IsShown() and bankType == ACCOUNT
end

function Bank.Type()
    return bankType
end

function Bank.View()
    return window and window:IsShown() and view or nil
end

function Bank.Bags()
    return bags
end

function Bank.IsOpen()
    return bankOpen and window ~= nil and window:IsShown()
end

function Bank.Searched(text)
    if search and search:GetText() ~= text then search:SetText(text) end
    if window and window:IsShown() then B.Window.UpdateMatches(withdraw) end
end

S.OnChange(function(key)
    if key == "scale" and window then window:SetScale(ns.UIScale(window) * S.Get("scale")) end
    if key ~= "enabled" and key ~= "bank" and key ~= "scale" and key ~= "dock" then Bank.Relayout() end
end)
B.Lock.OnChange(Bank.Relayout)
B.News.OnChange(Bank.Relayout)
