-- Menus.lua: the view's options in the bag window's More menu, the right-click menu on a section's name, By Type's or By Bag's, and the Alt-right-click menu on an item: move, fold, hide, rename, pin, Ignore Sort and lock.
local ns = _G.NaowhForever

local B = ns.Bags
local S = B.Settings
local Categories, Sections, Lock, Button = B.Categories, B.Sections, B.Lock, B.Button
local Share, Mover = B.Share, B.Mover

local NAME_LETTERS = 40
local SET_SECTION = "^set:"
local TEXT_TOP = ns.L("Move to Top")
local TEXT_UP = ns.L("Move Up")
local TEXT_DOWN = ns.L("Move Down")
local TEXT_BOTTOM = ns.L("Move to Bottom")
local TEXT_FOLD = ns.L("Fold")
local TEXT_BREAK = ns.L("Start a New Row")
local TEXT_HIDE = ns.L("Hide (items go to the next section)")
local TEXT_SHOW = ns.L("Hidden Sections")
local TEXT_RENAME = ns.L("Rename")
local TEXT_RENAME_ASK = ns.L("Name this section")
local TEXT_RULE = ns.L("Edit Section...")
local TEXT_NEW = ns.L("New Section")
local TEXT_NEW_ASK = ns.L("Name the new section")
local TEXT_DELETE = ns.L("Delete Section")
local TEXT_DELETE_ASK = ns.L("Delete the %s section? Its items go back where they were.")
local TEXT_UNPIN = ns.L("Unpin %d Items")
local TEXT_RESET = ns.L("Reset Sections")
local TEXT_RESET_ASK = ns.L("Put built-in sections back in their first order, names and folds, and undo groups and splits?")
local TEXT_PROTECT = ns.L("Protect")
local TEXT_SORT_PIN = ns.L("Pin in Place (NF Sort)")
local TEXT_PIN = ns.L("Pin to Section")
local TEXT_UNPIN_ONE = ns.L("Unpin")
local TEXT_TRACK = ns.L("Track Beside Gold")
local TEXT_TRACK_TIP = ns.L("Shows how many you carry next to your gold. Right-click your gold to stop.")
local TEXT_JUNK = ns.L("Mark as Junk")
local TEXT_NOT_JUNK = ns.L("Not Junk")
local TEXT_IGNORE_SORT = ns.L("Ignore Sort")
local TEXT_IGNORE_SORT_TIP = ns.L("Sort leaves this section's items where you put them.")
local TEXT_NEEDS_NF_SORT = ns.L("Needs the Sorter setting in Bags set to NF.")
local TEXT_ACCOUNT_SORT = ns.L("The account bank always uses the game's sort, which can't leave items in place.")
local TEXT_SECTION = ns.L("Section")
local TEXT_HEADER = ns.L("Header Buttons")
local NO_TITLE = {}
local HEADER_BUTTONS = {
    { key = "showCharacters", text = ns.L("Characters") }, { key = "showView", text = ns.L("By Type") },
    { key = "showSort", text = ns.L("Sort") }, { key = "quickShortcut", text = ns.L("Quick Actions") },
}
local TEXT_NEW_DOTS = ns.L("New Section...")
local TEXT_LEAVE = ns.L("Remove from Section")
local TEXT_WHY = ns.L("Why in %s? %s")
local TEXT_WHY_PIN, TEXT_WHY_RULE = ns.L("You Pinned It"), ns.L("Its Rule")
local TEXT_WHY_SET, TEXT_WHY_TYPE = ns.L("In a Gear Set"), ns.L("Item Type")
local WHY = { new = ns.L("Just Picked Up"), quest = ns.L("Quest Item"), sets = TEXT_WHY_SET, tools = ns.L("A Tool"),
    junk = ns.L("Junk"), other = ns.L("Nothing Else Fits") }
local MOVE_ALL = { vendor = ns.L("Sell All"), bank = ns.L("Deposit All"), guild = ns.L("Deposit All"),
    mail = ns.L("Attach All"), trade = ns.L("Trade All") }
local TEXT_WITHDRAW_ALL, TEXT_MOVE_ALL = ns.L("Withdraw All"), ns.L("Move All")
local TEXT_MOVE_PART = "%s: %s"
local TEXT_MOVE_WHERE = ns.L("Open a vendor, mailbox, trade, your bank or the guild bank to move everything in here at once.")
local TEXT_SELL_ASK = ns.L("Sell everything in %s (%d) for %s? Protected items and gear sets stay.")
local TEXT_SELL_ASK_UNKNOWN = ns.L("Sell everything in %s (%d)? Protected items and gear sets stay.")
local TEXT_CLEAR_NEW, TEXT_NOT_NEW = ns.L("Clear New Items"), ns.L("Not New")
local TEXT_GROUP, TEXT_NO_GROUP = ns.L("Group"), ns.L("No Group")
local TEXT_NEW_GROUP, TEXT_NEW_GROUP_ASK = ns.L("New Group..."), ns.L("Name the new group")
local TEXT_RENAME_GROUP_ASK = ns.L("Name this group")
local TEXT_UNGROUP = ns.L("Ungroup")
local TEXT_SPLIT, TEXT_NO_SPLIT = ns.L("Split Up"), ns.L("Don't Split")
local SPLIT_NAMES = { kind = ns.L("By Kind"), slot = ns.L("By Slot"), quality = ns.L("By Quality") }
local TEXT_SHARE, TEXT_SHARE_ALL = ns.L("Share..."), ns.L("Share Sections...")
local TEXT_SHARE_ALL_TIP = ns.L("Makes a code of the sections you made, with their rules, for others to add.")
local TEXT_SHARE_NONE = ns.L("Only sections you made can be shared, and there are none here yet.")
local TEXT_PASTE = ns.L("Import Sections...")
local TEXT_WORTH = ns.L("Bag Worth")
local TEXT_WORTH_TIP = ns.L("What your bags would fetch, along the bottom of the window.")
local TEXT_WORTH_OFF = ns.L("Needs The Market on.")
local TEXT_WORTH_BANK = ns.L("Include Bank")
local TEXT_WORTH_BANK_TIP = ns.L("Adds your bank to the total, as it was when you last had it open. Point at the line for each.")
local TEXT_WORTH_NEEDED = ns.L("Needs Bag Worth on.")
local TEXT_FOLD_EMPTY = ns.L("Fold Empty Slots")
local TEXT_SETS = ns.L("Separate Gear Sets")
local TEXT_HOLD = ns.L("Hold Places")
local TEXT_HOLD_TIP = ns.L("An item you sell or use leaves a gap until you close your bags, so your next click can't hit the wrong one.")
local TEXT_REAGENTS = ns.L("Show Reagent Bag")
local TEXT_AMMO = ns.L("Show Ammo Bag")
local TEXT_SOUL = ns.L("Show Soul Bag")
local TEXT_COMBINE = ns.L("Combine Stacks")
local TEXT_AMMO_SIGN = ns.L("Combine Ammo Separately")
local TEXT_SOUL_SIGN = ns.L("Combine Soul Shards Separately")
local TEXT_HIDE_EMPTY = ns.L("Hide Empty Sections")
local TEXT_HIDE_EMPTY_TIP = ns.L("The sections you made stay out of sight until something goes in them.")
local TEXT_EMPTY, TEXT_EMPTY_BANK = ns.L("Empty Sections"), ns.L("Empty Bank Sections")

local function Hidden(root, types)
    local menu
    for _, cat in ipairs(types.Ordered()) do
        if types.Hidden(cat.id) then
            menu = menu or root:CreateButton(TEXT_SHOW)
            local id = cat.id
            menu:CreateButton(types.Name(id), function() types.SetHidden(id, false) end)
        end
    end
end

local function Moves(root, types, id)
    root:CreateButton(TEXT_TOP, function() types.MoveTo(id, 1) end)
    root:CreateButton(TEXT_UP, function() types.MoveBy(id, -1) end)
    root:CreateButton(TEXT_DOWN, function() types.MoveBy(id, 1) end)
    root:CreateButton(TEXT_BOTTOM, function() types.MoveTo(id, #types.Ordered()) end)
    root:CreateDivider()
    root:CreateCheckbox(TEXT_FOLD, function() return types.Folded(id) end,
        function() types.SetFolded(id, not types.Folded(id)) end)
end

local function SellAll(name, bags, test)
    local count, value = Mover.Count("vendor", bags, test)
    local text = value and TEXT_SELL_ASK:format(name, count, ns.Shared.Parts.Coins(value))
        or TEXT_SELL_ASK_UNKNOWN:format(name, count)
    ns.Confirm(text, function() B.Window.Move("vendor", bags, test) end)
end

local function MoveAll(root, owner, name, holds, part)
    if not owner.view then return end
    local where, bags = Mover.Where(), B.Layout.Bags(owner.view, true)
    local test = where == "vendor" and function(f) return not f.set and holds(f) end or holds
    local text = where == "bank" and owner.view.kind == "bank" and TEXT_WITHDRAW_ALL or MOVE_ALL[where] or TEXT_MOVE_ALL
    local row = root:CreateButton(part and TEXT_MOVE_PART:format(text, part) or text, function()
        if where == "vendor" then return SellAll(part or name, bags, test) end
        B.Window.Move(where, bags, test)
    end)
    row:SetEnabled(where ~= nil and not Mover.Busy() and Mover.Count(where, bags, test) > 0)
    row:SetTooltip(function(tip)
        tip:SetText(text)
        tip:AddLine(where and Mover.Preview(where, bags, test) or TEXT_MOVE_WHERE, 1, 1, 1, true)
    end)
    root:CreateDivider()
end

local function GroupPick(root, types, id)
    local menu, groups = root:CreateButton(TEXT_GROUP), types.Groups
    menu:CreateRadio(TEXT_NO_GROUP, function() return groups.Of(id) == nil end, function() types.SetGroup(id, nil) end)
    for _, group in ipairs(groups.List()) do
        local to = group.id
        menu:CreateRadio(group.name, function() return groups.Of(id) == to end, function() types.SetGroup(id, to) end)
    end
    menu:CreateDivider()
    menu:CreateButton(TEXT_NEW_GROUP, function()
        ns.PromptText(TEXT_NEW_GROUP_ASK, "", NAME_LETTERS, function(name) types.NewGroup(name, id) end)
    end)
end

local function SplitPick(root, types, id)
    local menu, splits = root:CreateButton(TEXT_SPLIT), types.Splits
    menu:CreateRadio(TEXT_NO_SPLIT, function() return splits.Of(id) == nil end, function() splits.Set(id, nil) end)
    for _, mode in ipairs(splits.ORDER) do
        menu:CreateRadio(SPLIT_NAMES[mode], function() return splits.Of(id) == mode end, function() splits.Set(id, mode) end)
    end
end

local function ShareRow(root, text, store, group)
    local ids = Share.Sections(store, group)
    local row = root:CreateButton(text, function() Share.Copy(store, ids) end)
    row:SetEnabled(#ids > 0)
    row:SetTooltip(function(tip)
        tip:SetText(text)
        tip:AddLine(#ids > 0 and TEXT_SHARE_ALL_TIP or TEXT_SHARE_NONE, 1, 1, 1, true)
    end)
end

function B.GroupMenu(owner, id)
    local types = Categories.For(owner.view.kind)
    local groups = types.Groups
    ns.ContextMenu(owner, function(_, root)
        root:CreateTitle(groups.Name(id))
        MoveAll(root, owner, groups.Name(id), function(f) return groups.Of(types.Under(f)) == id end)
        Moves(root, types, id)
        root:CreateButton(TEXT_RENAME, function()
            ns.PromptText(TEXT_RENAME_GROUP_ASK, groups.Name(id), NAME_LETTERS, function(name) groups.Rename(id, name) end)
        end)
        ShareRow(root, TEXT_SHARE, types, id)
        root:CreateButton(TEXT_UNGROUP, function() groups.Remove(id) end)
    end)
end

local function UnderTitle(types, id, key)
    return function(f)
        return types.Under(f) == id and (key == nil or types.Splits.Of(id) ~= nil and types.Splits.Key(id, f) == key)
    end
end

local function TypeRows(root, owner, id, view)
    local types = Categories.For(view.kind)
    root:CreateTitle(types.Name(id))
    MoveAll(root, owner, types.Name(id), UnderTitle(types, id, owner.part and owner.key), owner.part)
    if id == "new" then
        root:CreateButton(TEXT_CLEAR_NEW, function() B.News.Clear(owner.view.bags, owner.fresh) end)
            :SetEnabled(owner.fresh ~= nil)
    end
    Moves(root, types, id)
    GroupPick(root, types, id)
    SplitPick(root, types, id)
    if B.ViewSetting(view.kind, "layout") == "flow" then
        root:CreateCheckbox(TEXT_BREAK, function() return types.Breaks(id) end,
            function() types.SetBreak(id, not types.Breaks(id)) end)
    end
    if id ~= "other" then root:CreateButton(TEXT_HIDE, function() types.SetHidden(id, true) end) end
    root:CreateButton(TEXT_RENAME, function()
        ns.PromptText(TEXT_RENAME_ASK, types.Name(id), NAME_LETTERS, function(name)
            types.Rename(id, name)
        end)
    end)
    local pins = types.Pins(id)
    if pins > 0 then root:CreateButton(TEXT_UNPIN:format(pins), function() types.ClearPins(id) end) end
    if not types.IsCustom(id) then return end
    root:CreateButton(TEXT_RULE, function() B.RuleEditor.Type(view.kind, id) end)
    root:CreateButton(TEXT_SHARE, function() Share.Copy(types, { id }) end)
    root:CreateButton(TEXT_DELETE, function()
        ns.Confirm(TEXT_DELETE_ASK:format(types.Name(id)), function() types.Remove(id) end)
    end)
end

function B.SectionMenu(owner, id)
    local kind = owner.view.kind
    local types = Categories.For(kind)
    ns.ContextMenu(owner, function(_, root)
        TypeRows(root, owner, id, owner.view)
        root:CreateDivider()
        root:CreateButton(TEXT_NEW_DOTS, function() B.RuleEditor.Type(kind) end)
        root:CreateButton(TEXT_PASTE, function() Share.Paste(types) end)
        Hidden(root, types)
        root:CreateButton(TEXT_RESET, function() ns.Confirm(TEXT_RESET_ASK, types.Reset) end)
    end)
end

function B.NoSortReason(kind)
    if kind == "bank" and B.BankWindow.Account() then return TEXT_ACCOUNT_SORT end
    if S.Get("sorter") == "blizzard" then return TEXT_NEEDS_NF_SORT end
    return nil
end

local function NewPinned(kind, itemID)
    ns.PromptText(TEXT_NEW_ASK, "", NAME_LETTERS, function(name)
        name = name and name:match("^%s*(.-)%s*$") or ""
        if name ~= "" then Sections.Pin(kind, itemID, Sections.Add(kind, name, "")) end
    end)
end

local function IgnoreSort(root, kind, id)
    local reason = B.NoSortReason(kind)
    local box = root:CreateCheckbox(TEXT_IGNORE_SORT, function() return Sections.NoSort(kind, id) end,
        function() Sections.SetNoSort(kind, id, not Sections.NoSort(kind, id)) end)
    box:SetEnabled(reason == nil)
    box:SetTooltip(function(tip)
        tip:SetText(TEXT_IGNORE_SORT)
        tip:AddLine(reason or TEXT_IGNORE_SORT_TIP, 1, 1, 1, true)
    end)
end

local function BagRows(root, owner, kind, id)
    root:CreateTitle(Sections.Name(kind, id))
    MoveAll(root, owner, Sections.Name(kind, id), function(f) return Sections.Of(kind, f) == id end)
    root:CreateButton(TEXT_TOP, function() Sections.MoveTo(kind, id, 1) end)
    root:CreateButton(TEXT_UP, function() Sections.MoveBy(kind, id, -1) end)
    root:CreateButton(TEXT_DOWN, function() Sections.MoveBy(kind, id, 1) end)
    root:CreateButton(TEXT_BOTTOM, function() Sections.MoveTo(kind, id, #Sections.Ordered(kind)) end)
    root:CreateDivider()
    root:CreateCheckbox(TEXT_FOLD, function() return Sections.Folded(kind, id) end,
        function() Sections.SetFolded(kind, id, not Sections.Folded(kind, id)) end)
    IgnoreSort(root, kind, id)
    root:CreateButton(TEXT_RENAME, function()
        ns.PromptText(TEXT_RENAME_ASK, Sections.Name(kind, id), NAME_LETTERS, function(name)
            Sections.Rename(kind, id, name)
        end)
    end)
    root:CreateButton(TEXT_RULE, function() B.RuleEditor.Bag(kind, id) end)
    root:CreateButton(TEXT_SHARE, function() Share.Copy(Sections.For(kind), { id }) end)
    local pins = Sections.Pins(kind, id)
    if pins > 0 then root:CreateButton(TEXT_UNPIN:format(pins), function() Sections.ClearPins(kind, id) end) end
    root:CreateButton(TEXT_DELETE, function()
        ns.Confirm(TEXT_DELETE_ASK:format(Sections.Name(kind, id)), function() Sections.Remove(kind, id) end)
    end)
end

function B.BagSectionMenu(owner, kind, id)
    ns.ContextMenu(owner, function(_, root)
        BagRows(root, owner, kind, id)
        root:CreateDivider()
        root:CreateButton(TEXT_NEW_DOTS, function() B.RuleEditor.Bag(kind) end)
        root:CreateButton(TEXT_PASTE, function() Share.Paste(Sections.For(kind)) end)
    end)
end

local function Toggle(root, text, key, tip, settings, needs, why)
    settings = settings or S
    local box = root:CreateCheckbox(text, function() return settings.Get(key) end,
        function() settings.Set(key, not settings.Get(key)) end)
    if tip then
        box:SetTooltip(function(tooltip)
            tooltip:SetText(text)
            tooltip:AddLine(needs and not needs() and why() or tip, 1, 1, 1, true)
        end)
    end
    if needs then box:SetEnabled(needs) end
    return box
end

local function WorthToggles(root)
    local market = ns.Market
    if not market then return end
    local function PanelsWhy()
        return market.On() and ns.GamepadWhy() or TEXT_WORTH_OFF
    end
    local function BankWhy()
        return market.PanelsOn() and TEXT_WORTH_NEEDED or PanelsWhy()
    end
    Toggle(root, TEXT_WORTH, "bagWorth", TEXT_WORTH_TIP, market.Settings, market.PanelsOn, PanelsWhy)
    Toggle(root, TEXT_WORTH_BANK, "bagWorthBank", TEXT_WORTH_BANK_TIP, market.Settings, market.BagWorth.On, BankWhy)
        :SetNested()
end

local function EmptyOnes(root, text, v)
    local kind, menu = not B.ViewSetting(v.kind, "categories") and v.kind, nil
    for _, id in ipairs(B.Layout.Out(v)) do
        menu = menu or root:CreateButton(text)
        if kind then
            BagRows(menu:CreateButton(Sections.Name(kind, id)), NO_TITLE, kind, id)
        else
            TypeRows(menu:CreateButton(Categories.For(v.kind).Name(id)), NO_TITLE, id, v)
        end
    end
end

function B.ViewOptions(root, view)
    local grouped = S.Get("categories")
    local warlock = select(2, UnitClass("player")) == "WARLOCK"
    root:CreateButton(TEXT_NEW_DOTS, function()
        if grouped then B.RuleEditor.Type("bags") else B.RuleEditor.Bag("bags") end
    end)
    local store = grouped and Categories or Sections.For("bags")
    ShareRow(root, TEXT_SHARE_ALL, store)
    root:CreateButton(TEXT_PASTE, function() Share.Paste(store) end)
    if S.Get("hideEmpty") then
        EmptyOnes(root, TEXT_EMPTY, view)
        local apart = not grouped or not B.ViewSetting("bank", "categories") or B.TypeKind("bank") == "bank"
        local bank = apart and B.BankWindow.View()
        if bank then EmptyOnes(root, TEXT_EMPTY_BANK, bank) end
    end
    root:CreateDivider()
    if grouped or B.ViewSetting("bank", "categories") then
        Toggle(root, TEXT_FOLD_EMPTY, "foldEmpty")
        Toggle(root, TEXT_SETS, "splitSets")
        Toggle(root, TEXT_HOLD, "holdPlaces", TEXT_HOLD_TIP)
    end
    if not grouped then
        Toggle(root, TEXT_REAGENTS, "reagentSection")
        Toggle(root, TEXT_AMMO, "ammoBag")
        if warlock then Toggle(root, TEXT_SOUL, "soulBag") end
    end
    Toggle(root, TEXT_HIDE_EMPTY, "hideEmpty", TEXT_HIDE_EMPTY_TIP)
    Toggle(root, TEXT_COMBINE, "combineStacks")
    Toggle(root, TEXT_AMMO_SIGN, "ammoSign")
    if warlock then Toggle(root, TEXT_SOUL_SIGN, "soulSign") end
    WorthToggles(root)
    root:CreateDivider()
end

function B.HeaderOptions(root)
    local menu = root:CreateButton(TEXT_HEADER)
    menu:SetFlyout()
    for _, button in ipairs(HEADER_BUTTONS) do Toggle(menu, button.text, button.key) end
end

local function CategoryPick(root, f, types)
    local pin = root:CreateButton(TEXT_PIN)
    for _, cat in ipairs(types.Ordered()) do
        if not types.Hidden(cat.id) then
            local id = cat.id
            pin:CreateRadio(types.Name(id), function() return types.PinOf(f.id) == id end,
                function() types.Pin(f.id, id) end)
        end
    end
    pin:CreateDivider()
    pin:CreateButton(TEXT_NEW, function()
        ns.PromptText(TEXT_NEW_ASK, "", NAME_LETTERS, function(name)
            name = name and name:match("^%s*(.-)%s*$") or ""
            if name ~= "" then types.Pin(f.id, types.Add(name, "")) end
        end)
    end)
    if types.PinOf(f.id) then
        root:CreateButton(TEXT_UNPIN_ONE, function() types.Pin(f.id, nil) end)
    end
end

local function Junk(root, f, bag, slot)
    local scrap = ns.ScrapMarker
    if not (scrap and scrap.On()) or f.locked then return end
    local marked = scrap.IsScrap(f.id)
    root:CreateButton(marked and TEXT_NOT_JUNK or TEXT_JUNK, function()
        if marked then scrap.Unscrap(f.id, f.link) else scrap.Mark(f.id, f.link, bag, slot) end
    end)
end

local function SectionPick(root, f, kind)
    local menu = root:CreateButton(TEXT_SECTION)
    for _, section in ipairs(Sections.Ordered(kind)) do
        local id = section.id
        menu:CreateRadio(section.name, function() return Sections.PinOf(kind, f.id) == id end,
            function() Sections.Pin(kind, f.id, id) end)
    end
    menu:CreateDivider()
    menu:CreateButton(TEXT_NEW_DOTS, function() NewPinned(kind, f.id) end)
    if Sections.PinOf(kind, f.id) then
        menu:CreateButton(TEXT_LEAVE, function() Sections.Pin(kind, f.id, nil) end)
    end
end

local function Why(root, button, f, kind, typed)
    local id = button.cat
    if not id then return end
    local store = typed and Categories.For(kind) or Sections.For(kind)
    if not store.Exists(id) then return end
    local pinned, rule = store.PinOf(f.id) == id, store.Rule(id)
    local reason = pinned and TEXT_WHY_PIN or rule and TEXT_WHY_RULE or WHY[id]
        or id:find(SET_SECTION) and TEXT_WHY_SET or TEXT_WHY_TYPE
    local row = root:CreateButton(TEXT_WHY:format(store.Name(id), reason), function()
        if typed then B.RuleEditor.Type(kind, id) else B.RuleEditor.Bag(kind, id) end
    end)
    row:SetEnabled(rule ~= nil and not pinned)
end

local function ItemMenu(button)
    local f = button.facts
    local bag, slot = button:GetParent():GetID(), button:GetID()
    local shown = button.view and button.view.kind
    local typed = B.ViewSetting(shown, "categories")
    local kind = not typed and shown
    ns.ContextMenu(button, function(_, root)
        root:CreateTitle(f.link or "")
        Why(root, button, f, shown, typed)
        local id = f.id
        if f.new then root:CreateButton(TEXT_NOT_NEW, function() B.News.Clear(button.view.bags, { [id] = true }) end) end
        root:CreateCheckbox(TEXT_PROTECT, function() return Lock.Is(id) end,
            function() Lock.Protect(id, not Lock.Is(id)) end)
        root:CreateCheckbox(TEXT_SORT_PIN, function() return Lock.Pinned(id) end,
            function() Lock.Pin(id, not Lock.Pinned(id)) end)
        root:CreateCheckbox(TEXT_TRACK, function() return B.Window.Tracks(id) end,
            function() B.Window.Track(id, not B.Window.Tracks(id)) end):SetTooltip(function(tooltip)
                tooltip:SetText(TEXT_TRACK)
                tooltip:AddLine(TEXT_TRACK_TIP, 1, 1, 1, true)
            end)
        if kind then
            SectionPick(root, f, kind)
        elseif typed then
            CategoryPick(root, f, Categories.For(shown))
        end
        Junk(root, f, bag, slot)
    end)
end

Button.OnMenu(ItemMenu)
