-- Window.lua: the bag window: a search box and bag bar, your bags as one grid or by category, the keyring beside it, vendor and bank actions, gold and free space.
local ns = _G.NaowhForever

local Shared = ns.Shared
local Parts, St = Shared.Parts, Shared.Style
local B = ns.Bags
local S = B.Settings
local C = B.C
local Grid, Button, Layout, BagBar = B.Grid, B.Button, B.Layout, B.BagBar
local Sorter, Mover = B.Sorter, B.Mover

local PAGE = "Bags/Settings"
local POSITION = "bagsWindow"
local SPOT = { "BOTTOMRIGHT", -90, 110 }
local HEADER, FOOTER = St.WINDOW_HEADER, St.WINDOW_FOOTER
local COMPACT_H, CLOSE_INSET = 34, 8
local REAL_CURRENCY, REAL_ITEM = 3469, 226404
local MAX_TRACKED = 24
local TOKEN, ITEM_TOKEN = "[^,%s]+", "item:%d"
local TEXT_REALS = ns.L("Tarnished Undermine Reals")
local TEXT_UNTRACK, TEXT_UNTRACK_TIP = ns.L("Stop Tracking"), ns.L("Right-click to stop tracking one.")
local TEXT_TRACK_FULL = ns.L("You can track %d at most. Right-click your gold to stop tracking one.")
local TEXT_MORE, TEXT_QUICK = ns.L("More"), ns.L("Quick")
local TEXT_MORE_TIP = ns.L("Settings, view options and any header buttons you hide.")
local TEXT_SETTINGS, TEXT_UNDO = ns.L("Bag Settings"), ns.L("Undo Sort")
local TEXT_CLEAR_NEW = ns.L("Clear New Items")
local TEXT_QUICK_TIP = ns.L("Show or hide the Quick Actions row.")
local BUTTON_W, BUTTON_H = 64, 22
local ACTION_W = 120
local DISABLED_ALPHA = 0.55
local START_W, START_H = 400, 300
local PAD = C.BAG_PAD
local ROW_H = PAD + C.BAR_SLOT
local GRIP_SIZE, GRIP_INSET = 16, 3
local GOLD_INSET = GRIP_SIZE + 2 * GRIP_INSET
local SORT_KIND = "bags"
local TEXT_TITLE = ns.L("Bags")
local TEXT_SORT = ns.L("Sort")
local TEXT_SORT_TIP = ns.L("Merges stacks and puts your bags in order, special bags first.")
local TEXT_SORT_GAME = ns.L("Puts your bags in the game's order.")
local TEXT_SORT_LATER = ns.L("Can't sort in combat, with an item on your cursor, or with a vendor, mailbox or trade "
    .. "window open.")
local TEXT_UNDO_TIP = ns.L("Right-click to undo the last sort.")
local TEXT_BY_TYPE = ns.L("By Type")
local TEXT_BY_BAG = ns.L("By Bag")
local TEXT_VIEW_TIP = ns.L("Switches between one grid and category sections.")
local TEXT_ALTS = ns.L("Characters")
local TEXT_ALTS_TIP = ns.L("Every character's bags, bank, mail and gear as last seen, and your guild banks, to look through and search.")
local TEXT_SEARCH = ns.L("Search")
local TEXT_SEARCH_TIP = ns.L("Names, types, sections, quality, boe, quest, junk, locked, bis, set, ilvl>40; & and | "
    .. "to combine, ! to leave out.")
local TEXT_SELL_JUNK = ns.L("Sell Junk %s")
local TEXT_JUNK = ns.L("Sell Junk")
local TEXT_SELL = ns.L("Sell Matches")
local TEXT_DEPOSIT = ns.L("Deposit Matches")
local TEXT_ATTACH = ns.L("Attach Matches")
local TEXT_TRADE = ns.L("Trade Matches")
local TEXT_STOP, TEXT_STOP_TIP = ns.L("Stop"), ns.L("Stops moving items.")
local TEXT_KEYRING = ns.L("Keyring")
local TEXT_STEPPED = ns.L("Bags steps aside while %s is loaded.")
local TEXT_OFF = ns.L("%s is switched off. Turn it on under Settings > Modules."):format(TEXT_TITLE)
local EVENTS = { "BAG_UPDATE", "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "PLAYER_MONEY",
    "MERCHANT_SHOW", "MERCHANT_CLOSED", "QUEST_ACCEPTED", "QUEST_REMOVED", "BAG_NEW_ITEMS_UPDATED",
    "PLAYER_REGEN_ENABLED", "EQUIPMENT_SETS_CHANGED", "MAIL_SHOW", "MAIL_CLOSED", "TRADE_SHOW", "TRADE_CLOSED",
    "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "GET_ITEM_INFO_RECEIVED", "PLAYER_LEVEL_CHANGED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED",
    "TRANSMOG_COLLECTION_SOURCE_ADDED", "TRANSMOG_COLLECTION_SOURCE_REMOVED" }
local LOOK_EVENT = "^TRANSMOG"
local CURSOR = "CURSOR_CHANGED"
local READY_EVENTS = { "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED" }
local RELAYOUT_KEYS = { compactHeader = true, showCharacters = true, showView = true, showSort = true,
    quickShortcut = true, ammoBag = true, ammoFolded = true, ammoSign = true, ammoStacks = true,
    soulBag = true, soulFolded = true, soulSign = true, soulStacks = true, showReals = true, balanceIDs = true,
    bagCorner = true, bagX = true, bagY = true, barMode = true, goldPosition = true, mainFree = true, goldSize = true, categorySize = true, freeSize = true, bagCountSize = true,
    specialtyColors = true, reagentColor = true, ammoColor = true, soulColor = true, otherColor = true, columns = true, reagentSection = true, keyringSection = true, categories = true, splitSets = true, holdPlaces = true,
    layout = true, foldEmpty = true, hideEmpty = true, combineStacks = true, fillTopDown = true, markLevel = true, markBound = true, markJunk = true,
    markLock = true, markLook = true, markUnusable = true, levelCorner = true, boundCorner = true, junkCorner = true,
    lockCorner = true, lookCorner = true, starCorner = true, upgradeCorner = true, quickActions = true, catOrder = true, catHidden = true, catFolded = true, catNames = true, catCustom = true,
    bankView = true, bankCategories = true, bankLayout = true, catPins = true, catBreak = true, catSpots = true, sortOrder = true, questLast = true, bagSections = true, bagPins = true,
    catChecks = true, bagChecks = true, catGroups = true, catGroup = true, catSplit = true, catBank = true }
local RESIZE_KEYS = { squareIcons = true, font = true, stackSize = true, markSize = true, cooldownSize = true,
    slotSize = true, spacing = true }
local REAGENT_LIST, KEYRING_LIST = { C.REAGENT_BAG }, { C.KEYRING }
local ALL_BAGS = { C.REAGENT_BAG }
for i = #C.BAGS, 1, -1 do table.insert(ALL_BAGS, 1, C.BAGS[i]) end
local MINE = {}
for _, bag in ipairs(ALL_BAGS) do MINE[bag] = true end
MINE[C.KEYRING] = true

local window, content, events, search, bar, viewButton, flyout, flyoutView, view, listener
local actions, sellJunk, moveMatches, firstTitleButton, titleNeed
local queued, relayout, sizes, dirty, barBags = false, false, {}, {}, {}
local pouches, hasPouch = {}, false
local only, expanded, summary, arrow, brand, footerHeight, goldWidth
local barMode, collapsePending, carrying
local titleButtons, balances, tracked = {}, {}, {}
local close, fixed, dragStart
local own, ownList = {}, {}

local Window = {}
B.Window = Window

local function Columns()
    return math.max(C.MIN_COLUMNS, math.min(C.MAX_COLUMNS, S.Get("columns")))
end

local function Free()
    local free = 0
    for _, bag in ipairs(S.Get("mainFree") and C.BAGS or ALL_BAGS) do free = free + Grid.Free(bag) end
    return free
end

local function TrackBalance(id, item)
    if not id or id < 1 or id > 2147483647 or #tracked >= MAX_TRACKED then return end
    if item and id == REAL_ITEM and S.Get("showReals") then return end
    for _, entry in ipairs(tracked) do
        if entry.id == id and entry.item == item then return end
    end
    tracked[#tracked + 1] = { id = id, item = item }
end

local function WatchBalances()
    wipe(tracked)
    if S.Get("showReals") then TrackBalance(REAL_CURRENCY, false) end
    for token in (S.Get("balanceIDs") or ""):gmatch(TOKEN) do
        local item = token:match("^item:(%d+)$")
        TrackBalance(tonumber(item or token:match("^(%d+)$") or ""), item ~= nil)
    end
    if #tracked > 0 then events:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
    else events:UnregisterEvent("CURRENCY_DISPLAY_UPDATE") end
end

local function SetTracked(token, on)
    local tokens = {}
    for other in (S.Get("balanceIDs") or ""):gmatch(TOKEN) do
        if other ~= token then tokens[#tokens + 1] = other end
    end
    if on then tokens[#tokens + 1] = token end
    S.Set("balanceIDs", table.concat(tokens, " "))
end

function Window.Tracks(itemID)
    local token = ITEM_TOKEN:format(itemID)
    for other in (S.Get("balanceIDs") or ""):gmatch(TOKEN) do
        if other == token then return true end
    end
    return false
end

function Window.Track(itemID, on)
    if on and #tracked >= MAX_TRACKED then return ns.Print(TEXT_TRACK_FULL:format(MAX_TRACKED)) end
    SetTracked(ITEM_TOKEN:format(itemID), on)
end

local function Balance(entry)
    local id = entry.id
    if not entry.item then
        local info = C_CurrencyInfo.GetCurrencyInfo(id)
        if info then return info.name, info.quantity, info.iconFileID end
        if id ~= REAL_CURRENCY then return end
        id = REAL_ITEM
    end
    return id == REAL_ITEM and TEXT_REALS or C_Item.GetItemNameByID(id) or ("item:" .. id),
        C_Item.GetItemCount(id, false), C_Item.GetItemIconByID(id)
end

local function Gold()
    local note = window.note
    Parts.FooterText(brand, note, S.Get("font"), S.Get("goldSize"), B.Themes.FooterColors())
    local color = B.Themes.Gold()
    note.text:SetTextColor(color.r, color.g, color.b)
    local coins = Parts.Coins(GetMoney())
    wipe(balances)
    for _, entry in ipairs(tracked) do
        local name, amount, icon = Balance(entry)
        if name and amount then
            local label = icon and ("|T%d:14|t"):format(icon) or name
            balances[#balances + 1] = { name = name, value = amount, text = label .. " " .. amount }
        end
    end
    note.text:SetText(coins)
    if #balances > 0 then
        local limit = math.max(note.text:GetStringWidth() + 34, Grid.Width(Columns()) * 0.55)
        local prefix = ""
        for i, entry in ipairs(balances) do
            local candidate = prefix .. entry.text .. "  "
            note.text:SetText(candidate .. (i < #balances and "...  " or "") .. coins)
            if note.text:GetStringWidth() > limit then
                note.text:SetText(prefix .. "...  " .. coins)
                break
            end
            prefix = candidate
        end
    end
    goldWidth = math.max(1, math.ceil(note.text:GetStringWidth()))
    note:SetWidth(goldWidth)
end

function Window.ResetCorner()
    if not window then return end
    local saved = ns.AccountSettings()[POSITION]
    window:ClearAllPoints()
    if type(saved) == "table" then
        window:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    else
        window:SetPoint(SPOT[1], UIParent, SPOT[1], SPOT[2], SPOT[3])
    end
end

local function Position()
    local corner = S.Get("bagCorner")
    if not corner or corner == "auto" then
        if fixed then
            fixed, window.fixedZoomAnchor = nil, nil
            window:SetScript("OnDragStart", dragStart)
            Window.ResetCorner()
        end
        return
    end
    if not fixed then
        dragStart = window:GetScript("OnDragStart")
        window:SetScript("OnDragStart", nil)
    end
    fixed, window.fixedZoomAnchor = corner, true
    local x, y = S.Get("bagX"), S.Get("bagY")
    window:ClearAllPoints()
    window:SetPoint(corner, UIParent, corner, corner:find("RIGHT") and -x or x, corner:find("TOP") and -y or y)
end

local function Header()
    local compact = S.Get("compactHeader")
    HEADER = compact and COMPACT_H or St.WINDOW_HEADER
    BagBar.AlignTitle(window, HEADER)
    if window.logo and not window.forever then
        local size = compact and 24 or St.LOGO_SIZE
        window.logo:SetSize(size, size)
    end
    if window.headerRule then
        window.headerRule:SetPoint("TOPLEFT", 0, -HEADER)
        window.headerRule:SetPoint("TOPRIGHT", 0, -HEADER)
    end
    if window.backdrop.band then window.backdrop.band:SetHeight(HEADER) end
    close:SetPoint("RIGHT", window, "TOPRIGHT", -CLOSE_INSET, -HEADER / 2)
    summary:SetPoint("TOPRIGHT", window, "TOPRIGHT", -PAD, -(HEADER + PAD))
    content:SetPoint("TOPLEFT", 0, -(HEADER + ROW_H))
    firstTitleButton, titleNeed = close, nil
    for _, entry in ipairs(titleButtons) do
        local button = entry.button
        local shown = not entry.key or S.Get(entry.key)
        button:SetShown(shown)
        if shown then
            button:SetPoint("RIGHT", firstTitleButton, "LEFT", -C.BAR_GAP, 0)
            firstTitleButton = button
        end
    end
    window.subtitle:SetPoint("RIGHT", firstTitleButton, "LEFT", -St.BAR_GAP, 0)
end

local function Chrome()
    Position()
    Header()
    WatchBalances()
    local header = S.Get("goldPosition") == "header"
    footerHeight = header and 0 or FOOTER
    brand:SetShown(not header)
    window.note:ClearAllPoints()
    local grip = window.resizeGrip
    grip:ClearAllPoints()
    if header then
        grip:SetSize(PAD, PAD)
        grip:SetPoint("BOTTOMRIGHT")
        window.note:SetPoint("RIGHT", firstTitleButton, "LEFT", -PAD, 0)
    else
        grip:SetSize(GRIP_SIZE, GRIP_SIZE)
        grip:SetPoint("BOTTOMRIGHT", -GRIP_INSET, GRIP_INSET)
        window.note:SetPoint("BOTTOMRIGHT", -GOLD_INSET, GRIP_INSET)
    end
    Gold()
end

local function MoveText(where)
    if where == "vendor" then return TEXT_SELL end
    if where == "bank" or where == "guild" then return TEXT_DEPOSIT end
    if where == "trade" then return TEXT_TRADE end
    return TEXT_ATTACH
end

local function JunkTip()
    return Mover.Preview("vendor", ALL_BAGS, Mover.Junk)
end

local function MatchesTip()
    if Mover.Busy() then return TEXT_STOP_TIP end
    return Mover.Preview(actions.where, ALL_BAGS, B.matcher)
end

function Window.UpdateMatches(button)
    local active = B.matcher ~= nil or (button == moveMatches and Mover.Busy())
    button:SetEnabled(active)
    if not ns.foreverSkin then button:SetAlpha(active and 1 or DISABLED_ALPHA) end
end

local function Actions()
    local where = Mover.Where()
    local junk = 0
    if where == "vendor" then junk = Mover.JunkValue(ALL_BAGS) end
    sellJunk:SetShown(junk ~= 0)
    if junk ~= 0 then sellJunk.label:SetText(junk and TEXT_SELL_JUNK:format(Parts.Coins(junk)) or TEXT_JUNK) end
    if where and actions.where ~= where then
        ns.Tooltip(moveMatches, MoveText(where), MatchesTip)
    end
    if where then moveMatches.label:SetText(Mover.Busy() and TEXT_STOP or MoveText(where)) end
    actions.where = where
    Window.UpdateMatches(moveMatches)
    actions:SetShown(where ~= nil)
    local bottom = footerHeight + B.WorthBar.Update(window, footerHeight)
    actions:SetPoint("BOTTOMLEFT", PAD, bottom)
    actions:SetPoint("BOTTOMRIGHT", -PAD, bottom)
    if where then bottom = bottom + C.TOOL_H end
    return bottom - footerHeight + B.QuickBar.Update(window, bottom)
end

local function TitleNeed()
    local extra = footerHeight == 0 and goldWidth + PAD or 0
    if titleNeed then return titleNeed + extra end
    local left, right = window:GetLeft(), window:GetRight()
    local titleRight, buttonsLeft = window.title:GetRight(), firstTitleButton:GetLeft()
    if not (left and right and titleRight and buttonsLeft) then return C.TITLE_MIN_W + extra end
    titleNeed = (titleRight - left) + C.TOOL_GAP + (right - buttonsLeft)
    return titleNeed + extra
end

local function WindowWidth(columns)
    return math.max(Grid.Width(columns) + 2 * PAD, C.SEARCH_MIN_W + PAD + C.BAR_ARROW_W
        + BagBar.Width(barBags) + BagBar.Width(ALL_BAGS) + 2 * PAD, TitleNeed())
end

local function SizesChanged()
    local changed = false
    hasPouch = false
    for bag in pairs(MINE) do
        local size = Grid.Size(bag)
        local pouch = size > 0 and Layout.PouchOf(bag) or nil
        if sizes[bag] ~= size or pouches[bag] ~= pouch then
            sizes[bag], pouches[bag], changed = size, pouch, true
        end
        hasPouch = hasPouch or pouch ~= nil and S.Get(pouch.key)
    end
    return changed
end

local function Painted()
    Shared.Bags.OwnUpdated(own)
    if not S.Get("hideEmpty") then return end
    B.Tray.Update(view)
    Layout.Leave(view)
end

function Window.UpdateDock()
    if B.Dock and window and window:IsShown() then B.Dock.Attach(window, flyout) end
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

local function PaintBags()
    BagBar.Paint(summary)
    if expanded then BagBar.Paint(bar) end
end

local function Draw(drawn)
    local columns = Columns()
    local top = PAD
    Layout.Reset(view)
    local combine = S.Get("combineStacks")
    if S.Get("categories") then
        top = top + Layout.Categories(view, ALL_BAGS, columns, top, only, drawn, combine)
    elseif only then
        top = top + Layout.Plain(view, ALL_BAGS, columns, top, only, drawn, combine)
    else
        local pouch = Layout.PouchOf(C.REAGENT_BAG)
        local reagents = Grid.Size(C.REAGENT_BAG) > 0 and S.Get(pouch and pouch.key or "reagentSection")
        if not reagents then Grid.Hide(C.REAGENT_BAG) end
        top = top + Layout.ByBag(view, C.BAGS, columns, top, drawn, reagents and REAGENT_LIST or nil, combine)
    end
    Layout.Done(view)
    local width = WindowWidth(columns)
    content:SetSize(width, top + PAD)
    actions.was = Actions()
    window:SetSize(width, B.QuickBar.Hold(HEADER + ROW_H + top + PAD + actions.was + footerHeight, window))
    Layout.Dim(view)
    Layout.Catch(view)
    PaintBags()
    LayoutFlyout()
    Painted()
end

local function Expand(show, deferPaint)
    expanded = show
    summary.expanded = show
    bar:SetShown(show)
    arrow.label:SetText(show and ">" or "<")
    search:ClearAllPoints()
    search:SetPoint("LEFT", window, "TOPLEFT", PAD, -(HEADER + PAD + C.BAR_SLOT / 2))
    search:SetPoint("RIGHT", show and bar or arrow, "LEFT", -PAD, 0)
    if not deferPaint then PaintBags() end
end

local function ToggleBar()
    Expand(not expanded)
    if not expanded and only then
        only, bar.only = nil, nil
        Draw()
    end
end

local function EnterBar()
    if barMode == "hover" and not expanded then Expand(true) end
end

local function CollapseAway()
    collapsePending = false
    if expanded and not only and barMode == "hover"
        and not (bar:IsMouseOver() or arrow:IsMouseOver() or summary:IsMouseOver()) then
        Expand(false)
    end
end

local function LeaveBar()
    if barMode ~= "hover" or collapsePending then return end
    collapsePending = true
    C_Timer.After(0, CollapseAway)
end

local function Combines()
    return S.Get("combineStacks") or Layout.AnyJoined()
end

local function Relayout()
    SizesChanged()
    Chrome()
    local mode = S.Get("barMode")
    if barMode ~= mode then barMode, expanded, only = mode, mode == "always", nil end
    if Combines() or S.Get("hideEmpty") then events:RegisterEvent(CURSOR) else events:UnregisterEvent(CURSOR) end
    wipe(barBags)
    barBags[1] = C.BAG_TOGGLE
    if S.Get("keyringSection") and Grid.Size(C.KEYRING) > 0 then barBags[2] = C.KEYRING end
    bar.only = only
    BagBar.Set(summary, barBags, nil, true)
    BagBar.Set(bar, ALL_BAGS, nil, true)
    Expand(expanded, true)
    if not S.Get("keyringSection") then flyout:Hide() end
    Draw()
    Window.UpdateDock()
end

local function Still()
    return not S.Get("categories") and not only and B.Sections.Any(SORT_KIND)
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
    if S.Get("categories") or S.Get("combineStacks") or (not only and hasPouch)
        or (Still() and Layout.NeedsPlace(view, dirty)) then
        Draw(dirty)
    else
        for bag in pairs(dirty) do Grid.Redraw(bag) end
        Layout.Dim(view)
        if flyout:IsShown() then
            Grid.Redraw(C.KEYRING)
            Layout.Dim(flyoutView)
        end
        PaintBags()
        if Actions() ~= actions.was then Draw() else Painted() end
    end
    wipe(dirty)
end

local function RedrawSoon()
    if queued then return end
    queued = true
    C_Timer.After(0, Redraw)
end

local function MarkAll()
    for bag in pairs(MINE) do dirty[bag] = true end
end

local function RedrawAll()
    if not Window.IsShown() then return end
    MarkAll()
    RedrawSoon()
end

local function Refresh()
    if not Window.IsShown() then return end
    MarkAll()
    relayout = true
    RedrawSoon()
end

local function Sorted()
    Layout.Freeze(view, false)
    Layout.Forget(view)
    Refresh()
end

local function Sort()
    Layout.Forget(view)
    Sorter.Run(SORT_KIND, ALL_BAGS, Sorted)
    Layout.Freeze(view, Sorter.Running(SORT_KIND))
end

local function SortClick(_, mouse)
    if mouse ~= "RightButton" then return Sort() end
    if not Sorter.CanUndo(SORT_KIND) then return end
    Layout.Forget(view)
    Sorter.Undo(SORT_KIND, Sorted)
    Layout.Freeze(view, Sorter.Running(SORT_KIND))
end

local function UpdateGold()
    local before = goldWidth
    Gold()
    if footerHeight == 0 and before ~= goldWidth then
        local width = WindowWidth(Columns())
        content:SetWidth(width)
        window:SetWidth(width)
    end
end

local function Restack()
    if Combines() and not Sorter.Running() then RedrawSoon() end
end

local function CursorChanged()
    local was = carrying
    carrying = GetCursorInfo() == "item"
    if was and not carrying then Restack() end
    if not window:IsShown() then return end
    Layout.Catch(view)
    if S.Get("hideEmpty") then B.Tray.Update(view) end
end

local function OnEvent(_, event, bag, slot)
    if event == "BAG_UPDATE" then
        if MINE[bag] then dirty[bag] = true end
    elseif event == "ITEM_LOCK_CHANGED" then
        local button = bag and slot and not Sorter.Running(SORT_KIND) and Grid.At(bag, slot)
        if button then
            Button.Locked(button)
            if button.facts and Layout.Stacks(button.facts) then Restack() end
        end
    elseif event == CURSOR then
        CursorChanged()
    elseif event == "BAG_UPDATE_COOLDOWN" then
        if not Sorter.Running(SORT_KIND) then Grid.Each(Button.Cooldown, MINE) end
    elseif event == "PLAYER_MONEY" or event == "CURRENCY_DISPLAY_UPDATE" then
        UpdateGold()
    elseif event == "BAG_UPDATE_DELAYED" then
        if #tracked > 0 then UpdateGold() end
        RedrawSoon()
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        local item, success = bag, slot
        if not (success and B.Items.Waiting(item)) then return end
        Layout.Loaded(view)
        if S.Get("categories") then Refresh() else RedrawAll() end
    else
        if event == "EQUIPMENT_SETS_CHANGED" then B.Items.SetsChanged() end
        if event:find(LOOK_EVENT) then B.Items.LooksChanged() end
        if event == "QUEST_ACCEPTED" or event == "QUEST_REMOVED" then B.Items.QuestsChanged() end
        if Still() then RedrawAll() else Refresh() end
    end
end

local function ClearNew(button, bag, slot)
    B.News.Closed(bag, slot)
    button:UpdateNewItem()
end

local function OnShow()
    for _, name in ipairs(EVENTS) do events:RegisterEvent(name) end
    B.Items.SetsChanged()
    B.Items.QuestsChanged()
    B.Items.LooksChanged()
    Shared.Search.TipsChanged()
    B.News.Age(MINE)
    Layout.Rerank(view)
    Relayout()
    if not titleNeed then
        relayout = true
        RedrawSoon()
    end
end

local function OnHide()
    events:UnregisterAllEvents()
    if S.Get("hideEmpty") then Layout.Closed(view) end
    Grid.Each(ClearNew, MINE)
    Layout.EachBehind(view, ClearNew)
    B.News.Remember(MINE)
    B.focus = nil
    B.QuickBar.Reset()
    if barMode == "hover" then expanded = false end
    if only then
        only = nil
        relayout = true
    end
    if B.Dock then B.Dock.Detach() end
    if S.Get("autoSort") and not Sorter.Blocked() then Sort() end
end

local function OnKey(self, key)
    if key == "ESCAPE" and B.Takeover.GameOpen() then
        if not InCombatLockdown() then self:SetPropagateKeyboardInput(true) end
        return
    end
    ns.UI.CloseOnEscape(self, key)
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
    local tip = S.Get("sorter") == "blizzard" and TEXT_SORT_GAME or TEXT_SORT_TIP
    GameTooltip:AddLine(Sorter.Blocked() and TEXT_SORT_LATER or tip, 1, 1, 1, true)
    if Sorter.CanUndo(SORT_KIND) then GameTooltip:AddLine(TEXT_UNDO_TIP, 1, 1, 1, true) end
    GameTooltip:Show()
end

local function ViewTip()
    return TEXT_VIEW_TIP
end

local function AltsTip()
    return TEXT_ALTS_TIP
end

local function OpenAlts()
    B.Alts.Toggle()
end

local function PaintViewButton()
    viewButton.label:SetText(S.Get("categories") and TEXT_BY_BAG or TEXT_BY_TYPE)
end

local function FlipView()
    S.Set("categories", not S.Get("categories"))
end

function Window.Search(text)
    if B.query == text then return end
    B.query = text
    if search and search:GetText() ~= text then search:SetText(text) end
    B.matcher = Shared.Search.Matcher(text)
    Layout.DimAll()
    if Window.IsShown() then
        if actions.where ~= Mover.Where() then Draw() else Window.UpdateMatches(moveMatches) end
    end
    B.BankWindow.Searched(text)
    B.GuildBank.Searched()
end

local function Picked(bag, kind)
    if kind == "keyring" then
        flyout:SetShown(not flyout:IsShown())
        LayoutFlyout()
        return Window.UpdateDock()
    end
    if kind == "toggle" then return ToggleBar() end
    only = only ~= bag and bag or nil
    bar.only = only
    Draw()
end

local function Filled()
    local list = {}
    for _, bag in ipairs(ALL_BAGS) do
        if Grid.Size(bag) > 0 then list[#list + 1] = bag end
    end
    return list
end

local function Page(dir)
    only = BagBar.Step(Filled(), only, dir)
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

local function SellJunk()
    Mover.Run("vendor", ALL_BAGS, Mover.Junk)
end

function Window.Move(where, bags, test)
    if Mover.Run(where, bags, test) then Refresh() end
end

local function MoveMatching()
    if Mover.Busy() then return Mover.Cancel() end
    Window.Move(actions.where, ALL_BAGS, B.matcher)
end

local function GoldEnter(self)
    if B.Alts then B.Alts.GoldTip(self) end
    if #balances > 0 then
        for _, entry in ipairs(balances) do GameTooltip:AddDoubleLine(entry.name, tostring(entry.value)) end
        GameTooltip:AddLine(TEXT_UNTRACK_TIP, 1, 1, 1, true)
        GameTooltip:Show()
    end
end

local function Untrack(entry)
    if entry.id == REAL_CURRENCY and not entry.item and S.Get("showReals") then return S.Set("showReals", false) end
    SetTracked(entry.item and ITEM_TOKEN:format(entry.id) or tostring(entry.id), false)
end

local function GoldMenu(self, mouse)
    if mouse ~= "RightButton" or #tracked == 0 then return end
    ns.ContextMenu(self, function(_, root)
        root:CreateTitle(TEXT_UNTRACK)
        for _, entry in ipairs(tracked) do
            root:CreateButton((Balance(entry)) or tostring(entry.id), function() Untrack(entry) end)
        end
    end)
end

local function More(self)
    ns.ContextMenu(self, function(_, root)
        if not S.Get("showCharacters") then root:CreateButton(TEXT_ALTS, OpenAlts) end
        if not S.Get("showView") then root:CreateButton(S.Get("categories") and TEXT_BY_BAG or TEXT_BY_TYPE, FlipView) end
        if not S.Get("showSort") then
            root:CreateButton(TEXT_SORT, Sort)
            if Sorter.CanUndo(SORT_KIND) then
                root:CreateButton(TEXT_UNDO, function() SortClick(nil, "RightButton") end)
            end
        end
        root:CreateButton(TEXT_CLEAR_NEW, function() B.News.Clear(MINE) end):SetEnabled(B.News.Any(MINE))
        B.ViewOptions(root, view)
        B.HeaderOptions(root)
        root:CreateButton(TEXT_SETTINGS, function() ns.OpenOptionsWindow(PAGE) end)
    end)
end

local function ToggleQuick()
    S.Set("quickActions", not S.Get("quickActions"))
end

local function TitleButton(text, anchor, onClick, tipTitle, tipText)
    local button = ns.Button(window, text, BUTTON_W, BUTTON_H, onClick)
    button:SetPoint("RIGHT", anchor, "LEFT", -C.BAR_GAP, 0)
    button.tipTitle, button.tipText = tipTitle, tipText
    button:SetScript("OnEnter", TipEnter)
    button:SetScript("OnLeave", GameTooltip_Hide)
    return button
end

local function BuildFlyout()
    flyout = CreateFrame("Frame", nil, window)
    flyout:SetClampedToScreen(true)
    flyout:EnableMouse(true)
    local backdrop = Parts.Backdrop(flyout)
    backdrop:Paint(1)
    if ns.foreverSkin then
        ns.Border(flyout, St.BORDER_RGB)
    else
        Parts.WindowEdge(flyout, backdrop.gradient)
    end
    B.Themes.Paint(flyout)
    flyout:Hide()
    flyoutView = Layout.New(flyout)
    B.Tray.Avoid(flyout)
end

local function BuildActions()
    actions = CreateFrame("Frame", nil, window)
    actions:SetHeight(C.TOOL_H)
    sellJunk = ns.Button(actions, "", ACTION_W * 2, BUTTON_H, SellJunk)
    sellJunk:SetPoint("LEFT")
    ns.Tooltip(sellJunk, TEXT_JUNK, JunkTip)
    moveMatches = ns.Button(actions, TEXT_SELL, ACTION_W, BUTTON_H, MoveMatching)
    moveMatches:SetPoint("RIGHT")
    actions:Hide()
end

local function EnumerateOwn()
    wipe(ownList)
    for _, button in ipairs(Layout.Placed(view)) do ownList[#ownList + 1] = button end
    if flyout:IsShown() then
        for _, button in ipairs(Layout.Placed(flyoutView)) do ownList[#ownList + 1] = button end
    end
    return ipairs(ownList)
end

local function BuildBar()
    summary = BagBar.New(window, Picked, Hovered)
    summary:SetPoint("TOPRIGHT", window, "TOPRIGHT", -PAD, -(HEADER + PAD))
    summary.free, summary.enter, summary.leave = Free, EnterBar, LeaveBar
    arrow = BagBar.Arrow(window, summary, ToggleBar)
    arrow:SetScript("OnEnter", EnterBar)
    arrow:SetScript("OnLeave", LeaveBar)
    bar = BagBar.New(window, Picked, Hovered)
    bar:SetPoint("RIGHT", arrow, "LEFT")
    bar.leave = LeaveBar
end

local function Build()
    window = Parts.Window(START_W, START_H, POSITION, SPOT)
    B.Tray.Avoid(window)
    window.backdrop:Paint(1)
    B.Themes.Paint(window)
    window:SetScript("OnKeyDown", OnKey)
    window.padPage = Page
    window.padPassBack = B.Takeover.GameOpen
    close = Parts.TitleBar(window, TEXT_TITLE, "", PAGE)
    local sort = TitleButton(TEXT_SORT, close, nil, TEXT_SORT)
    sort:SetPoint("RIGHT", close, "LEFT", -St.BAR_GAP, 0)
    sort:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    sort:SetScript("OnClick", SortClick)
    sort:SetScript("OnEnter", SortEnter)
    viewButton = TitleButton(TEXT_BY_TYPE, sort, FlipView, TEXT_BY_TYPE, ViewTip)
    local alts = TitleButton(TEXT_ALTS, viewButton, OpenAlts, TEXT_ALTS, AltsTip)
    local quick = TitleButton(TEXT_QUICK, alts, ToggleQuick, TEXT_QUICK, function() return TEXT_QUICK_TIP end)
    local more = Parts.BarButton(window, ns.UI.COGS_ICON, TEXT_MORE, TEXT_MORE_TIP, More)
    titleButtons = { { button = more }, { button = sort, key = "showSort" }, { button = viewButton, key = "showView" },
        { button = alts, key = "showCharacters" }, { button = quick, key = "quickShortcut" } }
    brand = Parts.FooterBrand(window, PAGE)
    B.Themes.OnChange(function() if window:IsShown() then Gold() end end)
    window.note = Parts.FooterNote(window, "", GoldEnter)
    window.note:SetScript("OnMouseUp", GoldMenu)
    BuildBar()
    search = Parts.SearchBox(window, TEXT_SEARCH, Window.Search)
    if B.query then search:SetText(B.query) end
    search:SetHeight(St.SEARCH_H)
    search:HookScript("OnEnter", SearchEnter)
    search:HookScript("OnLeave", GameTooltip_Hide)
    search.padClick = search.SetFocus
    content = CreateFrame("Frame", nil, window)
    content:SetPoint("TOPLEFT", 0, -(HEADER + ROW_H))
    view = Layout.New(content, SORT_KIND, PAD)
    view.Redraw = RedrawSoon
    BuildFlyout()
    BuildActions()
    events = CreateFrame("Frame")
    events:SetScript("OnEvent", OnEvent)
    window:HookScript("OnDragStop", Window.UpdateDock)
    window:HookScript("OnSizeChanged", Window.UpdateDock)
    window.resizeGrip:HookScript("OnMouseUp", Window.UpdateDock)
    window.resizeGrip:HookScript("OnMouseDown", Window.UpdateDock)
    window:HookScript("OnShow", OnShow)
    window:HookScript("OnHide", OnHide)
    function own.IsShown() return window:IsShown() end
    own.EnumerateValidItems = EnumerateOwn
    own.LevelFont = Button.LevelFont
    own.PlaceMarks = Button.PlaceMarks
    own.Fronts = Layout.Fronts
    Shared.Bags.AddOwn(own)
    PaintViewButton()
end

local function Ready()
    if InCombatLockdown() then return end
    if not window then Build() end
    for _, bag in ipairs(ALL_BAGS) do Grid.Ready(content, bag) end
    Grid.Ready(flyout, C.KEYRING)
end

function Window.Apply(on)
    if on then
        if not listener then
            listener = CreateFrame("Frame")
            listener:SetScript("OnEvent", Ready)
        end
        for _, name in ipairs(READY_EVENTS) do listener:RegisterEvent(name) end
        Ready()
    elseif listener then
        listener:UnregisterAllEvents()
    end
end

function Window.IsShown()
    return window ~= nil and window:IsShown()
end

function Window.Open()
    if not window then Build() end
    window:SetScale(ns.UIScale(window) * S.Get("scale"))
    window:Show()
end

function Window.Close()
    if window then window:Hide() end
end

function Window.Relayout()
    if window then PaintViewButton() end
    Layout.Settle()
    Refresh()
end

function Window.Frame()
    return window
end

function Window.Bags()
    return ALL_BAGS
end

function ns.ToggleBagsWindow()
    local other = B.Other()
    if other then return ns.Print(TEXT_STEPPED:format(other)) end
    if not B.On() then return end
    if Window.IsShown() then Window.Close() else Window.Open() end
end

local function FocusSearch()
    search:SetFocus()
    search:HighlightText()
end

function NaowhForever_BagSearch()
    local other = B.Other()
    if other then return ns.Print(TEXT_STEPPED:format(other)) end
    if not B.On() then return ns.Print(TEXT_OFF) end
    if not Window.IsShown() then Window.Open() end
    C_Timer.After(0, FocusSearch)
end

Window.Refresh = Refresh
B.Lock.OnChange(Refresh)
B.News.OnChange(Window.Relayout)

S.OnChange(function(key)
    if RESIZE_KEYS[key] then
        Grid.Resize()
        Window.Relayout()
    elseif RELAYOUT_KEYS[key] then
        Window.Relayout()
    elseif key == "dock" then
        Window.UpdateDock()
    elseif key == "scale" and window then
        window:SetScale(ns.UIScale(window) * S.Get("scale"))
        Window.UpdateDock()
    end
end)
