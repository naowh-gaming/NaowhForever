-- Layout.lua: a set of bags drawn into a window's content, as one grid under your own By Bag sections, with your ammo and soul bags apart, or as category sections you fold, move and pin to, with locked items kept where you drop them, and dimmed by search.
local ns = _G.NaowhForever

local GetContainerNumFreeSlots = C_Container.GetContainerNumFreeSlots
local PickupContainerItem = C_Container.PickupContainerItem

local B = ns.Bags
local S = B.Settings
local C = B.C
local T = ns.THEME
local St = ns.Shared.Style
local Grid, Button, Items, Categories, Sections = B.Grid, B.Button, B.Items, B.Categories, B.Sections
local Sorter, Haul = B.Sorter, B.Haul

local LABEL_RISE = 2
local FOLDED = "%s (%d)"
local PART = "%s: %s"
local LINE_GAP, LINE_ALPHA = 8, 0.35
local GROUP_STEP = St.TEXT_SIZE - St.SMALL_SIZE
local TEXT_FREE = ns.L("Empty")
local TEXT_CLEAR = "Clear"
local TEXT_SPLIT, TEXT_JOIN, SIGN_REACH, SIGN_ROOM = "+", "-", 5, 16
local JOINED, APART = "joined", "apart"
local POUCHES = {
    { key = "ammoBag", cat = "ammo", family = 3, folded = "ammoFolded", sign = "ammoSign", stacks = "ammoStacks",
        name = ns.L("Ammo"), title = ns.L("Ammo (%d/%d)"), tip = ns.L("Click to fold. Drop ammo here to stow it."),
        split = ns.L("Show every stack of ammo"), join = ns.L("Show each kind of ammo once") },
    { key = "soulBag", cat = "soul", family = 4, folded = "soulFolded", sign = "soulSign", stacks = "soulStacks",
        name = ns.L("Soul Shards"), title = ns.L("Soul Shards (%d/%d)"),
        tip = ns.L("Click to fold. Drop soul shards here to stow them."),
        split = ns.L("Show every soul shard"), join = ns.L("Show your soul shards as one") },
}
local TEXT_REAGENT = ns.L("Reagent Bag")
local TEXT_SECTION_TIP = ns.L("Click to fold. Drag onto another section to move it there. Drop an item here to pin it. "
    .. "Right-click for more.")
local TEXT_GROUP_TIP = ns.L("Click to fold. Drag a section here to add it, or drag this to move them all. Right-click for more.")
local KEY_FREE, KEY_NEW = "free", "new"
local SPACE = { gap = true }
local KEY_REAGENT = "reagent"
local KEY_SECTION = "bag:"
local KEY_GROUP = "group:"
local KEY_END = "end:"
local CATCH_LEVEL, COVER_LEVEL = 10, 20
local SORTING_ALPHA = 0.5
local BY_TYPE, BY_BAG = "type", "bag"
local LEAVE_WAIT = 1
local UP, DOWN = 1, -1
local SECTION_ORDERS = {
    type = { { "classID", UP }, { "subclassID", UP }, { "quality", DOWN }, { "ilvl", DOWN }, { "name", UP } },
    quality = { { "quality", DOWN }, { "classID", UP }, { "subclassID", UP }, { "name", UP } },
    ilvl = { { "ilvl", DOWN }, { "quality", DOWN }, { "classID", UP }, { "subclassID", UP }, { "name", UP } },
    name = { { "name", UP }, { "quality", DOWN } },
    value = { { "price", DOWN }, { "classID", UP }, { "subclassID", UP }, { "name", UP } },
}

local views = {}
local kept, joined, spill, loose = {}, {}, {}, {}
local fixed = {}
local homes, stood, unlocked, tiles, lost, bare = {}, {}, {}, {}, {}, {}
local dragging, stale, keys, questLast, types

local Layout = {}
B.Layout = Layout

local function Paint(header, lit)
    local c = lit and T.accent or B.Themes.Header()
    header.text:SetTextColor(c.r, c.g, c.b)
end

local function Holding()
    local kind, itemID = GetCursorInfo()
    return kind == "item" and itemID or nil
end

function Layout.Stacks(f)
    return (f.stack or 1) > 1 or f.id == C.SOUL_SHARD
end

function Layout.PouchOf(bag)
    local _, family = GetContainerNumFreeSlots(bag)
    for _, pouch in ipairs(POUCHES) do
        if bit.band(family or 0, pouch.family) ~= 0 then return pouch end
    end
end

local function BagsOf(pouch)
    local list = {}
    for _, bag in ipairs(C.BAGS) do
        if Layout.PouchOf(bag) == pouch then list[#list + 1] = bag end
    end
    if Layout.PouchOf(C.REAGENT_BAG) == pouch then list[#list + 1] = C.REAGENT_BAG end
    return list
end

local function DropOn(header, target)
    Categories.For(header.kind).DropOn(header.cat, target.cat)
end

local function FoldType(header, key)
    local own = Categories.For(header.kind)
    own.SetFolded(key, not own.Folded(key))
end

local STORES = {
    categories = {
        moves = BY_TYPE,
        Name = function(header)
            local name = Categories.For(header.kind).Name(header.cat)
            return header.part and PART:format(name, header.part) or name
        end,
        Pin = function(header, itemID) Categories.For(header.kind).Pin(itemID, header.cat) end,
        Fold = function(header) FoldType(header, header.key) end,
        Menu = function(header) if B.SectionMenu then B.SectionMenu(header, header.cat) end end,
        Move = DropOn,
        Tip = TEXT_SECTION_TIP,
        Note = function() return nil end,
        Rule = function(header) return Categories.For(header.kind).Rule(header.cat) end,
    },
    groups = {
        moves = BY_TYPE,
        Name = function(header) return Categories.For(header.kind).Groups.Name(header.cat) end,
        Drop = function() end,
        Fold = function(header) FoldType(header, header.cat) end,
        Menu = function(header) if B.GroupMenu then B.GroupMenu(header, header.cat) end end,
        Move = DropOn,
        Tip = TEXT_GROUP_TIP,
        Note = function() return nil end,
        Rule = function() return nil end,
    },
    sections = {
        moves = BY_BAG,
        Name = function(header) return Sections.Name(header.kind, header.cat) end,
        Pin = function(header, itemID) Sections.Pin(header.kind, itemID, header.cat) end,
        Fold = function(header)
            Sections.SetFolded(header.kind, header.cat, not Sections.Folded(header.kind, header.cat))
        end,
        Menu = function(header) if B.BagSectionMenu then B.BagSectionMenu(header, header.kind, header.cat) end end,
        Move = function(header, target)
            Sections.MoveTo(header.kind, header.cat, Sections.Index(header.kind, target.cat))
        end,
        Tip = TEXT_SECTION_TIP,
        Note = function(header)
            if not (B.NoSortReason and Sections.NoSort(header.kind, header.cat)) then return nil end
            return B.NoSortReason(header.kind)
        end,
        Rule = function(header) return Sections.Rule(header.kind, header.cat) end,
    },
}
for _, pouch in ipairs(POUCHES) do
    STORES[pouch.key] = {
        Name = function() return pouch.name end,
        Drop = function(header, itemID)
            local from, bags = Button.Held(), BagsOf(pouch)
            if from and not (from.facts and from.facts.id == itemID) then from = nil end
            local bag, slot = Haul.Spot(bags, itemID, from and from.facts.count or Haul.Most(itemID))
            if not bag then return end
            Button.Take()
            if from and from.cat then
                from.view.emptied = true
                if from.view == header.view and Sections.PinOf(header.kind, itemID) == from.cat then
                    Sections.Pin(header.kind, itemID, nil)
                end
            end
            PickupContainerItem(bag, slot)
            if from and not IsModifierKeyDown() then Layout.Rest(from, { bag = bag, slot = slot }, bags) end
        end,
        Fold = function() S.Set(pouch.folded, not S.Get(pouch.folded)) end,
        Menu = function() end,
        Tip = pouch.tip,
        Note = function() return nil end,
        Rule = function() return nil end,
    }
end

local function BagOf(button)
    return button:GetParent():GetID()
end

local function SlotOf(button)
    return { bag = BagOf(button), slot = button:GetID() }
end

function Layout.Rest(from, to, bags)
    local v, f = from.view, from.facts
    if not (v and f) then return end
    local stacks, inside = {}, {}
    for _, bag in ipairs(bags) do inside[bag] = true end
    for _, button in ipairs(v.behind) do
        if button.tile == from and not inside[BagOf(button)] then stacks[#stacks + 1] = SlotOf(button) end
    end
    if #stacks == 0 then return end
    if not inside[BagOf(from)] then stacks[#stacks + 1] = SlotOf(from) end
    Haul.Start(f.id, stacks, SlotOf(from), to, bags, function() return v.content:IsVisible() end)
end

function Layout.Bags(v, shown)
    local bags = {}
    for bag in pairs(v.bags) do
        if not (shown and v.unseen[bag]) then bags[#bags + 1] = bag end
    end
    table.sort(bags)
    return bags
end

local function Stow(v, itemID)
    local bags = Layout.Bags(v)
    local bag, slot = Sorter.FreeSlot(bags, itemID)
    if bag then PickupContainerItem(bag, slot) end
    return bags, bag and { bag = bag, slot = slot }
end

local function PinHeld(header)
    local itemID = Holding()
    if not (itemID and header.cat) then return false end
    if header.store.Drop then
        header.store.Drop(header, itemID)
        return true
    end
    header.store.Pin(header, itemID)
    local from = Button.Take()
    if from and from.view.kind and from.view ~= header.view then
        if from.cat then from.view.emptied = true end
        local bags, to = Stow(header.view, itemID)
        if to then Layout.Rest(from, to, bags) end
    end
    if GetCursorInfo() then ClearCursor() end
    return true
end

local function OnClick(header, mouse)
    if not header.cat or PinHeld(header) then return end
    if mouse == "RightButton" then return header.store.Menu(header) end
    header.store.Fold(header)
end

local function RuleLines(header)
    local rule = header.store.Rule(header)
    if not rule then return end
    local heading, lines = B.Rule.Lines(rule)
    if not heading then return end
    GameTooltip:AddLine(heading, T.accent.r, T.accent.g, T.accent.b, true)
    for _, line in ipairs(lines) do GameTooltip:AddLine(line, 1, 1, 1, true) end
end

local function OnEnter(header)
    if not header.cat then return end
    Paint(header, true)
    GameTooltip:SetOwner(header, "ANCHOR_TOP")
    GameTooltip:SetText(header.store.Name(header))
    GameTooltip:AddLine(header.tip or header.store.Tip, 1, 1, 1, true)
    RuleLines(header)
    local note = header.store.Note(header)
    if note then GameTooltip:AddLine(note, 1, 1, 1, true) end
    GameTooltip:Show()
end

local function OnLeave(header)
    if dragging ~= header then Paint(header, false) end
    GameTooltip:Hide()
end

local function OnDragStart(header)
    if not header.cat then return end
    dragging = header
    Paint(header, true)
end

local function Target(v, store)
    for _, header in pairs(v.headers) do
        if store.moves and header:IsShown() and header.cat and header.store.moves == store.moves and header ~= dragging
            and header:IsMouseOver() then
            return header
        end
    end
end

local function OnDragStop(header)
    if dragging ~= header then return end
    dragging = nil
    Paint(header, false)
    local target = Target(header.view, header.store)
    if target then header.store.Move(header, target) end
end

local function Grown()
    return math.max(0, S.Get("categorySize") - St.SMALL_SIZE)
end

local function LabelH()
    return C.LABEL_H + Grown()
end

local function NewHeader(v, size, parent)
    local header = CreateFrame("Button", nil, parent or v.content)
    header.view, header.size = v, size
    header.text = ns.Font(header, size, nil, B.Themes.Header())
    header.text:SetPoint("LEFT")
    header.text:SetPoint("RIGHT")
    header.text:SetJustifyH("LEFT")
    header.text:SetWordWrap(false)
    header:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnClick", OnClick)
    header:SetScript("OnEnter", OnEnter)
    header:SetScript("OnLeave", OnLeave)
    header:SetScript("OnDragStart", OnDragStart)
    header:SetScript("OnDragStop", OnDragStop)
    header:SetScript("OnReceiveDrag", PinHeld)
    return header
end

function Layout.NewTarget(v, parent, tip)
    local header = NewHeader(v, St.SMALL_SIZE, parent)
    header.tip = tip
    return header
end

function Layout.Aim(header, id)
    header.key, header.cat, header.kind = id, id, header.view.kind
    header.store = header.view.mode == BY_BAG and STORES.sections or STORES.categories
    Paint(header, false)
    header.text:SetText(header.store.Name(header))
end

function Layout.New(content, kind, pad)
    local v = { content = content, kind = kind, pad = pad or C.PAD, headers = {}, used = {}, groups = {}, claims = {}, bags = {}, unseen = {},
        placed = {}, ranks = {}, leads = {}, stands = {}, behind = {}, places = {}, fresh = {}, settling = true,
        tops = {}, seats = {}, catches = {}, known = {}, made = {}, had = {}, waits = {}, out = {} }
    views[#views + 1] = v
    return v
end

local function Header(v, key, text, left, top, width, cat, store, part)
    local header = v.headers[key]
    local size = S.Get("categorySize") + (store == STORES.groups and GROUP_STEP or 0)
    if not header then
        header = NewHeader(v, size)
        v.headers[key] = header
    elseif header.size ~= size then
        header.size = size
        header.text:SetFont(ns.UIFontPath(), size, "")
    end
    header:SetHeight(LabelH())
    header.key, header.cat, header.store, header.kind, header.part = key, cat, store or STORES.categories, v.kind, part
    Paint(header, false)
    header.text:SetText(text)
    header:ClearAllPoints()
    header:SetPoint("TOPLEFT", v.content, "TOPLEFT", left, -(top - LABEL_RISE))
    header:SetWidth(math.max(width, header.text:GetUnboundedStringWidth()))
    header:Show()
    v.used[key] = true
    return header
end

local function TintLine(header)
    local c = B.Themes.Header()
    header.line:SetColorTexture(c.r, c.g, c.b, LINE_ALPHA)
end

local function Line(header, left)
    if not header.line then
        header.line = ns.Hairline(header:CreateTexture(nil, "ARTWORK"), "h")
        header.line:SetPoint("RIGHT")
    end
    TintLine(header)
    header.line:SetPoint("LEFT", left, 0)
end

B.Themes.OnChange(function()
    for _, v in ipairs(views) do
        for _, header in pairs(v.headers) do
            Paint(header, header == dragging)
            if header.line then TintLine(header) end
        end
    end
end)

local function Track(v, bags, only)
    for _, bag in ipairs(bags) do
        if only and bag ~= only then
            Grid.Hide(bag)
        else
            v.bags[bag] = true
        end
    end
end

local function Place(v, button, left, top, cat, spot, part)
    Grid.Put(button, v.content, left, top)
    button.stamp, button.view, button.cat, button.spot, button.part = v.stamp, v, cat, spot, part
    v.placed[#v.placed + 1] = button
end

local function Dropped(from, to)
    local f, v = from.facts, from.view
    if not f then return end
    if from.cat and (v ~= to.view or from.cat ~= to.cat) then v.emptied = true end
    local typed = v == to.view and v.kind == "bags" and S.Get("categories")
    local together = typed or Haul.Together(BagOf(from), BagOf(to))
    if not together then Layout.Rest(from, SlotOf(to), Haul.Area(BagOf(to))) end
    if v ~= to.view then return end
    v.dropFrom, v.dropTo, v.dropID, v.dropSent, v.dropNear = from, to, f.id, nil, together
    if B.Lock.Pinned(f.id) and from.cat and from.cat == to.cat and from.part == to.part and to.spot then
        Categories.For(v.kind).SetSpot(f.id, to.spot)
    elseif from.cat and from.cat ~= to.cat and Sections.PinOf(v.kind, f.id) == from.cat then
        v.from, v.to, v.moving = from, to, f.id
        Sections.Pin(v.kind, f.id, nil)
    end
end

Button.OnDrop(Dropped)

local function Release(v)
    for _, catch in ipairs(v.catches) do catch:Hide() end
end

local function OnCatch(catch, mouse)
    local v, tile, itemID = catch.view, catch.tile, Holding()
    Release(v)
    if mouse == "RightButton" then return ClearCursor() end
    if not (itemID and tile.facts and tile.facts.id == itemID) then return end
    local from = Button.Take()
    if from and not (from.facts and from.facts.id == itemID) then from = nil end
    local own = from and (from == tile or from.tile == tile)
    local bags = Haul.Area(BagOf(tile))
    local bag, slot
    if not own then bag, slot = Haul.Spot(bags, itemID, from and from.facts.count or Haul.Most(itemID)) end
    if from and from.cat then from.view.emptied = true end
    if not bag then return PickupContainerItem(BagOf(tile), tile:GetID()) end
    PickupContainerItem(bag, slot)
    if from and not IsModifierKeyDown() then Layout.Rest(from, { bag = bag, slot = slot }, bags) end
end

local function OnCatchDrag(catch)
    OnCatch(catch)
end

local function NewCatch(v)
    local catch = CreateFrame("Button", nil, v.content)
    catch.view = v
    catch:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    catch:SetScript("OnClick", OnCatch)
    catch:SetScript("OnReceiveDrag", OnCatchDrag)
    v.catches[#v.catches + 1] = catch
    return catch
end

local function Own(v, tile, held)
    if held then return held == tile or held.tile == tile end
    if tile.busy then return true end
    for _, button in ipairs(v.behind) do
        if button.tile == tile and button.busy then return true end
    end
    return false
end

function Layout.Catch(v)
    Release(v)
    local itemID, n = #v.tops > 0 and Holding(), 0
    if not itemID then return end
    local held = Button.Held()
    if held and not (held.facts and held.facts.id == itemID) then held = nil end
    for _, tile in ipairs(v.tops) do
        if tile.facts and tile.facts.id == itemID and tile:IsShown() and not Own(v, tile, held) then
            n = n + 1
            local catch = v.catches[n] or NewCatch(v)
            catch.tile = tile
            catch:SetParent(tile)
            catch:SetAllPoints(tile)
            catch:SetFrameLevel(tile:GetFrameLevel() + CATCH_LEVEL)
            catch:Show()
        end
    end
end

function Layout.Freeze(v, on)
    local content = v.content
    if on and not v.cover then
        v.cover = CreateFrame("Frame", nil, content)
        v.cover:SetAllPoints()
        v.cover:SetFrameLevel(content:GetFrameLevel() + COVER_LEVEL)
        v.cover:EnableMouse(true)
    end
    if v.cover then v.cover:SetShown(on) end
    content:SetAlpha(on and SORTING_ALPHA or 1)
    content.padSkip = on or nil
end

function Layout.Reset(v)
    Release(v)
    wipe(v.tops)
    wipe(v.bags)
    wipe(v.unseen)
    wipe(v.used)
    wipe(v.out)
    wipe(v.placed)
    for _, button in ipairs(v.behind) do button.tile = nil end
    wipe(v.behind)
    v.stamp = (v.stamp or 0) + 1
    v.emptied = nil
end

local function Holds(button, id)
    return button.facts ~= nil and button.facts.id == id
end

local function Prune(marks)
    for button, id in pairs(marks) do
        if not Holds(button, id) then marks[button] = nil end
    end
end

function Layout.Done(v)
    if not v.dropFrom then
        Prune(v.leads)
        Prune(v.stands)
    end
    for key, header in pairs(v.headers) do
        if not v.used[key] then header:Hide() end
    end
end

function Layout.Placed(v)
    return v.placed
end

function Layout.Section(v, key, text, top)
    Header(v, key, text, v.pad, top, Grid.Width(C.MIN_SECTION))
    return top + LabelH()
end

local function Draw(button, bag, drawn)
    if not drawn or drawn[bag] or button.has == nil then button.has = Button.Draw(button) end
    button.total = nil
    return button.has
end

local function Reverse(list)
    local n = #list
    for i = 1, math.floor(n / 2) do list[i], list[n + 1 - i] = list[n + 1 - i], list[i] end
end

local function Beside(v, list, button)
    local id = button.facts and button.facts.id
    if not id or button == v.from then return false end
    local after
    for i = #list, 1, -1 do
        local f = list[i].facts
        if (f and f.id == id) or (list[i] == v.to and v.moving == id) then
            after = i
            break
        end
    end
    if not after then return false end
    for i = after + 1, #list do
        if not list[i].facts then
            spill[#spill + 1] = list[i]
            list[i] = button
            return true
        end
    end
    return false
end

local function Steady(v, key, list)
    if not Sections.Any(v.kind) then return list end
    local down = S.Get("fillTopDown")
    if not down then Reverse(list) end
    local ranks = v.ranks[key]
    if ranks then
        wipe(kept)
        wipe(joined)
        for _, button in ipairs(list) do
            if ranks[button] then kept[#kept + 1] = button else joined[#joined + 1] = button end
        end
        table.sort(kept, function(a, b) return ranks[a] < ranks[b] end)
        wipe(list)
        wipe(spill)
        for _, button in ipairs(kept) do list[#list + 1] = button end
        for _, button in ipairs(joined) do
            if not Beside(v, list, button) then spill[#spill + 1] = button end
        end
        for _, button in ipairs(spill) do list[#list + 1] = button end
        wipe(ranks)
    else
        ranks = {}
        v.ranks[key] = ranks
    end
    for i, button in ipairs(list) do ranks[button] = i end
    if not down then Reverse(list) end
    return list
end

function Layout.Rerank(v)
    wipe(v.ranks)
    v.settling = true
end

function Layout.Settle()
    for _, v in ipairs(views) do v.settling = true end
end

function Layout.Loaded(v)
    if not v.changed then v.settling = true end
end

function Layout.Forget(v)
    Layout.Rerank(v)
    wipe(v.leads)
    wipe(v.stands)
    wipe(v.seats)
end

local function Unwatch(v)
    v.mode, v.knownAt = nil, nil
    wipe(v.made)
    wipe(v.had)
    wipe(v.waits)
end

local function Known(v, id)
    if v.knownAt and v.known[id] ~= v.knownAt then v.made[id] = true end
    v.known[id] = v.stamp
end

local function Watch(v, mode, bag, only)
    if not S.Get("hideEmpty") then return Unwatch(v) end
    if v.mode ~= mode then Unwatch(v) end
    if v.watched ~= bag or v.watchedOnly ~= only then
        wipe(v.had)
        wipe(v.waits)
    end
    v.mode, v.watched, v.watchedOnly = mode, bag, only
    if mode == BY_BAG then
        for _, section in ipairs(Sections.Ordered(v.kind)) do Known(v, section.id) end
    else
        for _, cat in ipairs(types.Ordered()) do
            if types.IsCustom(cat.id) and not types.Hidden(cat.id) then Known(v, cat.id) end
        end
    end
    v.knownAt = v.stamp
end

local function Shows(v, id, count)
    if not v.mode then return true end
    if count > 0 then
        v.had[id], v.waits[id] = true, nil
        return true
    end
    if v.had[id] then v.had[id], v.waits[id] = nil, true end
    if v.waits[id] or v.made[id] then return true end
    v.out[id] = true
    return false
end

local function Bare(v)
    wipe(bare)
    for _, button in ipairs(v.placed) do
        local id = button.cat
        if id and v.had[id] then
            if button.facts then bare[id] = false elseif bare[id] == nil then bare[id] = true end
        end
    end
    local any = false
    for _, empty in pairs(bare) do any = any or empty end
    return any
end

local function InUse(v)
    return v.content:GetParent():IsMouseOver() or Holding() ~= nil or Sorter.Running()
end

local function Leave(v)
    local now = Bare(v)
    if not (now or next(v.waits)) or not v.content:IsVisible() then return end
    if InUse(v) then return Layout.Leave(v) end
    for id, empty in pairs(bare) do
        if empty then v.had[id] = nil end
    end
    wipe(v.waits)
    v.emptied = true
    v.Redraw()
end

function Layout.Leave(v)
    if v.leaving or not (Bare(v) or next(v.waits)) then return end
    v.leaving = true
    C_Timer.After(LEAVE_WAIT, function()
        v.leaving = nil
        Leave(v)
    end)
end

Layout.Closed = Unwatch

function Layout.Out(v)
    local list = {}
    for _, section in ipairs(v.mode == BY_BAG and Sections.Ordered(v.kind) or Categories.For(v.kind).Ordered()) do
        if v.out[section.id] then list[#list + 1] = section.id end
    end
    return list
end

local function Fill(v, list, columns, top, cat)
    local n, down, step = #list, S.Get("fillTopDown"), Grid.Step()
    for i, button in ipairs(list) do
        local at = down and i - 1 or n - i
        Place(v, button, v.pad + (at % columns) * step, top + math.floor(at / columns) * step, cat)
    end
    return Grid.Height(math.ceil(n / columns))
end

local function Led(v, id, to)
    for button, lead in pairs(v.leads) do
        if lead == id and Holds(button, id) and button ~= to and Haul.Together(BagOf(button), BagOf(to)) then return true end
    end
    return false
end

local function Land(v)
    local from, to, id = v.dropFrom, v.dropTo, v.dropID
    if not from then return end
    if Holds(from, id) then
        if from.busy then v.dropSent = true elseif v.dropSent then v.dropFrom = nil end
        return
    end
    if not Holds(to, id) then return end
    local leads, stands = v.leads, v.stands
    if not v.dropNear then
        if not Led(v, id, to) then leads[to] = id end
        v.dropFrom = nil
        return
    end
    leads[from], leads[to] = leads[to], leads[from]
    stands[from], stands[to] = stands[to], stands[from]
    if stands[to] ~= id then leads[to] = id end
    v.dropFrom = nil
end

local function NextHome(v, list, id)
    local home
    for _, button in ipairs(list) do
        if Holds(button, id) and Layout.Stacks(button.facts) then
            if v.leads[button] == id then return nil end
            if v.stands[button] == id then home = button end
            home = home or button
        end
    end
    return home
end

local function Swap(marks, a, b)
    marks[a], marks[b] = marks[b], marks[a]
end

local function SeatOf(v, button)
    return v.seats[button] or button
end

local function Trade(v, a, b)
    local x, y = SeatOf(v, a), SeatOf(v, b)
    v.seats[a], v.seats[b] = y ~= a and y or nil, x ~= b and x or nil
    for _, ranks in pairs(v.ranks) do
        if ranks[a] and ranks[b] then Swap(ranks, a, b) end
    end
end

local function Order(a, b)
    local x, y = BagOf(a), BagOf(b)
    if x ~= y then return x < y end
    return a:GetID() < b:GetID()
end

local function Ranked(v, a, b)
    for _, ranks in pairs(v.ranks) do
        if (ranks[a] == nil) ~= (ranks[b] == nil) then return false end
    end
    return true
end

local function Vacant(v, button)
    return button ~= nil and not button.facts and not v.leads[button]
end

local function Tidy(v)
    for button in pairs(v.seats) do
        if Vacant(v, button) then
            local sitter
            for other, taken in pairs(v.seats) do
                if taken == button then sitter = other end
            end
            if Vacant(v, sitter) and Ranked(v, button, sitter) then
                button.tucked, sitter.tucked = sitter.tucked, button.tucked
                Trade(v, button, sitter)
            end
        end
    end
end

local function Switch(v, list, i, j)
    Trade(v, list[i], list[j])
    list[i], list[j] = list[j], list[i]
end

local function Shown(button)
    local home = button.facts and homes[button.facts.id]
    return button.facts ~= nil and (home == nil or home == button)
end

local function LastShown(v, list)
    wipe(homes)
    for _, button in ipairs(list) do
        local id = v.leads[button]
        if id and Holds(button, id) then homes[id] = button end
    end
    for i = #list, 1, -1 do
        if Shown(list[i]) then return i end
    end
    return 0
end

local function Joins(v, list, last)
    for i = 1, last - 1 do
        local button = list[i]
        if button.vacant and button.facts and not Shown(button) then
            for j = #list, i + 1, -1 do
                if not list[j].facts then
                    Switch(v, list, i, j)
                    break
                end
            end
        end
    end
end

local function Leaves(v, list, last)
    for i = last - 1, 1, -1 do
        if list[i].tucked and not list[i].facts then
            for j = i, #list - 1 do Switch(v, list, j, j + 1) end
        end
    end
end

local function Seat(v, list, cat)
    Land(v)
    wipe(lost)
    for button, id in pairs(v.leads) do
        if not button.facts and not (v.dropNear and button == v.dropFrom) then lost[button] = id end
    end
    if next(lost) then
        local here = {}
        for _, button in ipairs(list) do here[button] = true end
        for button, id in pairs(lost) do
            local home = (here[button] or (cat and button.cat == cat)) and NextHome(v, list, id)
            if home then
                Trade(v, button, home)
                v.leads[button], v.leads[home] = nil, id
                button.tucked, home.tucked = home.tucked, nil
            end
        end
    end
    if next(v.seats) then
        Tidy(v)
        table.sort(list, function(a, b) return Order(SeatOf(v, a), SeatOf(v, b)) end)
    end
end

local function Still(v, list)
    local last = LastShown(v, list)
    Joins(v, list, last)
    Leaves(v, list, last)
end

local function Stays(v, id)
    return Holding() == id or (v.dropFrom and v.dropID == id and v.dropFrom.busy) or B.Sorter.Running()
end

local function TileOf(v, id)
    if v.leads[homes[id]] ~= id and stood[id] then homes[id] = stood[id] end
    local home = homes[id]
    local now = stood[id] or home
    if Stays(v, id) then return now end
    if not home.busy then return home end
    return now.busy and unlocked[id] or now
end

local function Combine(v, list)
    Land(v)
    wipe(homes)
    wipe(stood)
    wipe(unlocked)
    wipe(tiles)
    local leads, stands, n = v.leads, v.stands, 0
    for _, button in ipairs(list) do
        local f = button.facts
        button.total, button.vacant, button.tucked = f and f.count, not f, nil
        if f and Layout.Stacks(f) then
            local home = homes[f.id]
            if not home or (leads[button] == f.id and leads[home] ~= f.id) then homes[f.id] = button end
            if stands[button] == f.id then stood[f.id] = stood[f.id] or button end
            if not button.busy then unlocked[f.id] = unlocked[f.id] or button end
        end
    end
    for id in pairs(homes) do
        tiles[id] = TileOf(v, id)
        v.tops[#v.tops + 1] = tiles[id]
    end
    for _, button in ipairs(list) do
        local f = button.facts
        local tile = f and tiles[f.id]
        local home = tile and homes[f.id]
        if tile then
            leads[button] = button == home and f.id or nil
            stands[button] = button == tile and tile ~= home and f.id or nil
            button.tucked = button ~= home
        end
        if tile and tile ~= button then
            tile.total = tile.total + f.count
            button.tile = tile
            v.behind[#v.behind + 1] = button
            button:Hide()
        end
        if button == home or not tile then
            n = n + 1
            list[n] = tile or button
        end
    end
    for i = #list, n + 1, -1 do list[i] = nil end
    for i = 1, n do
        if list[i].total then Button.Total(list[i], list[i].total) end
    end
    return list
end

function Layout.EachBehind(v, fn)
    for _, button in ipairs(v.behind) do
        if button.tile:IsShown() then fn(button, button:GetParent():GetID(), button:GetID()) end
    end
end

function Layout.Fronts(button, bag, slot)
    local other = bag and Grid.At(bag, slot)
    return other ~= nil and other.tile == button
end

function Layout.Plain(v, bags, columns, top, only, drawn, combine)
    Track(v, bags, only)
    local list = {}
    for _, bag in ipairs(bags) do
        if not only or bag == only then
            local size = Grid.Size(bag)
            Grid.Holder(v.content, bag)
            for slot = 1, size do
                local button = Grid.Slot(bag, slot)
                Draw(button, bag, drawn)
                Button.Free(button, nil)
                list[#list + 1] = button
            end
            Grid.HideFrom(bag, size + 1)
        end
    end
    if combine then
        Seat(v, list)
        Still(v, list)
        Combine(v, list)
    end
    return Fill(v, list, columns, top)
end

local function SectionOf(v, button)
    return button.facts and Sections.Of(v.kind, Items.Fresh(button.facts))
end

local function Claim(v, bags, drawn, rest, apart)
    for _, bag in ipairs(bags) do
        local size = Grid.Size(bag)
        local pouch = apart and size > 0 and Layout.PouchOf(bag)
        local target = rest
        if pouch then target = apart[pouch] end
        if target then Grid.Holder(v.content, bag) else Grid.Hide(bag) end
        v.unseen[bag] = not target or nil
        for slot = 1, target and size or 0 do
            local button = Grid.Slot(bag, slot)
            Draw(button, bag, drawn)
            Button.Free(button, nil)
            local id = SectionOf(v, button)
            local list = id and v.claims[id] or target
            list[#list + 1] = button
        end
        Grid.HideFrom(bag, size + 1)
    end
end

local function Shelve(v, id, list, columns, top, combine)
    if combine then
        Seat(v, list, id)
        Combine(v, list)
    end
    local kind = v.kind
    local text = Sections.Name(kind, id)
    local open = #list > 0 and not Sections.Folded(kind, id)
    if not open then text = FOLDED:format(text, #list) end
    Header(v, KEY_SECTION .. id, text, v.pad, top, Grid.Width(columns), id, STORES.sections)
    top = top + LabelH()
    if not open then
        for _, button in ipairs(list) do
            button:Hide()
            button.stamp, button.view, button.cat, button.spot = v.stamp, v, id, nil
        end
        return top
    end
    return top + Fill(v, list, columns, top, id)
end

local function Once(pouch, combine)
    local own = S.Get(pouch.sign) and S.Get(pouch.stacks) or ""
    if own == "" then return combine end
    return own == JOINED
end

function Layout.AnyJoined()
    for _, pouch in ipairs(POUCHES) do
        if Once(pouch) then return true end
    end
    return false
end

local function Flip(sign)
    if PinHeld(sign:GetParent()) then return end
    for _, v in ipairs(views) do v.places[sign.pouch.cat] = nil end
    GameTooltip:Hide()
    S.Set(sign.pouch.stacks, sign.once and APART or JOINED)
end

local function SignEnter(sign)
    sign.underline:Hide()
    GameTooltip:SetOwner(sign, "ANCHOR_TOP")
    GameTooltip:SetText(sign.once and sign.pouch.split or sign.pouch.join)
    GameTooltip:Show()
end

local function SignLeave()
    GameTooltip:Hide()
end

local function Sign(header, pouch, combine)
    if pouch and not header.sign then
        header.sign = ns.Shared.Parts.Link(header, Flip)
        header.sign:SetHitRectInsets(-SIGN_REACH, -SIGN_REACH, 0, 0)
        header.sign:HookScript("OnEnter", SignEnter)
        header.sign:HookScript("OnLeave", SignLeave)
    end
    if not header.sign then return end
    header.sign:SetShown(pouch ~= nil)
    if not pouch then return end
    local once = Once(pouch, combine)
    header.sign.pouch, header.sign.once = pouch, once
    ns.Shared.Parts.SetLink(header.sign, once and TEXT_SPLIT or TEXT_JOIN)
    header.sign:SetPoint("LEFT", math.min(header.text:GetUnboundedStringWidth(), header:GetWidth()) + LINE_GAP, 0)
end

local function PouchRow(v, pouch, list, columns, top, combine)
    local folded, count = S.Get(pouch.folded), 0
    for _, button in ipairs(list) do
        if button.facts then count = count + 1 end
        button.stamp, button.view, button.cat, button.spot = v.stamp, v, nil, nil
    end
    local text = pouch.title:format(count, #list)
    local header = Header(v, pouch.key, text, v.pad, top, Grid.Width(columns), pouch.key, STORES[pouch.key])
    Sign(header, S.Get(pouch.sign) and count > 0 and not folded and pouch or nil, combine)
    top = top + LabelH()
    if Once(pouch, combine) then
        Seat(v, list)
        Still(v, list)
        Combine(v, list)
    end
    if folded then
        for _, button in ipairs(list) do button:Hide() end
        return top
    end
    return top + Fill(v, list, columns, top)
end

function Layout.ByBag(v, bags, columns, top, drawn, tail, combine)
    Track(v, bags)
    if tail then Track(v, tail) end
    Watch(v, BY_BAG, bags[1])
    local ordered = Sections.Ordered(v.kind)
    for _, list in pairs(v.claims) do wipe(list) end
    for _, section in ipairs(ordered) do
        v.claims[section.id] = v.claims[section.id] or {}
    end
    local main, rest = {}, {}
    local apart = v.kind == "bags" and {}
    for _, pouch in ipairs(apart and POUCHES or {}) do apart[pouch] = S.Get(pouch.key) and {} end
    Claim(v, bags, drawn, main, apart)
    if tail then Claim(v, tail, drawn, rest, apart) end
    local y = top
    for _, section in ipairs(ordered) do
        local list = v.claims[section.id]
        if Shows(v, section.id, #list) then y = Shelve(v, section.id, list, columns, y, combine) + C.SECTION_GAP end
    end
    if combine then Seat(v, main) end
    main = Steady(v, "main", main)
    if combine then
        Still(v, main)
        Combine(v, main)
    end
    y = y + Fill(v, main, columns, y)
    for _, pouch in ipairs(POUCHES) do
        local list = apart and apart[pouch]
        if list and #list > 0 then y = PouchRow(v, pouch, list, columns, y + C.SECTION_GAP, combine) end
    end
    if tail and #rest > 0 then
        y = Layout.Section(v, KEY_REAGENT, TEXT_REAGENT, y + C.SECTION_GAP)
        if combine then Seat(v, rest) end
        rest = Steady(v, "rest", rest)
        if combine then
            Still(v, rest)
            Combine(v, rest)
        end
        y = y + Fill(v, rest, columns, y)
    end
    v.from, v.to, v.moving = nil, nil, nil
    return y - top
end

function Layout.NeedsPlace(v, dirty)
    if v.emptied then return true end
    for bag in pairs(dirty) do
        if v.bags[bag] then
            for slot = 1, Grid.Size(bag) do
                local button = Grid.At(bag, slot)
                if not button or button.stamp ~= v.stamp then return true end
                local f = Items.Facts(bag, slot)
                if f and Sections.Of(v.kind, f) ~= button.cat then return true end
                if not f and button.cat and Sections.Folded(v.kind, button.cat) then return true end
            end
        end
    end
    return false
end

local function InOrder(a, b)
    local fa, fb = a.facts, b.facts
    if questLast and (not fa.quest) ~= (not fb.quest) then return not fa.quest end
    for i = 1, #keys do
        local field, way = keys[i][1], keys[i][2]
        local x, y = fa[field], fb[field]
        if x ~= y then
            if x == nil then return false end
            if y == nil then return true end
            if way == UP then return x < y end
            return x > y
        end
    end
    if fa.id ~= fb.id then return fa.id < fb.id end
    return a.order < b.order
end

local function Group(v, id)
    local list = v.groups[id]
    if not list then
        list = {}
        v.groups[id] = list
    end
    return list
end

local function Hold(v, bags, only)
    v.holds = S.Get("holdPlaces")
    v.still = v.holds and not v.settling and v.only == only and v.first == bags[1]
    if not v.still then
        wipe(v.places)
        wipe(v.fresh)
        v.cells, v.changed = nil, false
    end
    v.only, v.first = only, bags[1]
end

local function MarkArrived(v, f)
    if f.new and not v.still then v.fresh[f.id] = true end
    f.arrived = f.new and not v.fresh[f.id]
end

local function Gather(v, bags, only, drawn)
    for _, list in pairs(v.groups) do wipe(list) end
    local empty, order, moving = Group(v, KEY_FREE), 0, false
    local mainOnly = S.Get("mainFree") and not only
    v.freeCount, v.freeFirst = 0, nil
    for _, bag in ipairs(bags) do
        if not only or bag == only then
            local size = Grid.Size(bag)
            local counts = only or Grid.Free(bag) > 0 and not (mainOnly and bag == C.REAGENT_BAG)
            Grid.Holder(v.content, bag)
            for slot = 1, size do
                local button = Grid.Slot(bag, slot)
                Button.Free(button, nil)
                order = order + 1
                button.order = order
                if Draw(button, bag, drawn) and button.facts then
                    local f = Items.Fresh(button.facts)
                    f.category = nil
                    MarkArrived(v, f)
                    local id = types.Of(f)
                    f.category = types.Name(id):lower()
                    local list = Group(v, id)
                    list[#list + 1] = button
                    moving = moving or button.busy
                else
                    empty[#empty + 1] = button
                    if counts then
                        v.freeCount = v.freeCount + 1
                        v.freeFirst = v.freeFirst or button
                    end
                end
            end
            Grid.HideFrom(bag, size + 1)
        end
    end
    return moving
end

local function Sit(place, button)
    button.place, place.button, place.gap = place, button, false
    loose[button] = nil
end

local function Unseated(list, id)
    for _, button in ipairs(list) do
        if loose[button] and Holds(button, id) then return button end
    end
end

local function Reseat(v, id, list)
    wipe(loose)
    for _, button in ipairs(list) do
        button.place, loose[button] = nil, true
    end
    local places = v.places[id]
    if not places then
        v.changed = v.changed or v.still
        return
    end
    for _, place in ipairs(places) do
        place.gap = true
        if loose[place.button] and Holds(place.button, place.id) then Sit(place, place.button) end
    end
    for _, place in ipairs(places) do
        local button = place.gap and Unseated(list, place.id)
        if button then Sit(place, button) end
    end
    for _, place in ipairs(places) do
        if place.gap then list[#list + 1], v.changed = place, true end
    end
    if next(loose) then v.changed = true end
end

local function PlaceOf(button)
    return button.gap and button or button.place
end

local function ByRank(a, b)
    return PlaceOf(a).rank < PlaceOf(b).rank
end

local function GapFor(list, button)
    local first
    for i, place in ipairs(list) do
        if place.gap then
            if place.button == button then return i end
            first = first or i
        end
    end
    return first or #list + 1
end

local function Kept(list)
    wipe(kept)
    wipe(joined)
    for _, button in ipairs(list) do
        if PlaceOf(button) then kept[#kept + 1] = button else joined[#joined + 1] = button end
    end
    if #kept == 0 then return false end
    table.sort(kept, ByRank)
    table.sort(joined, InOrder)
    for _, button in ipairs(joined) do kept[GapFor(kept, button)] = button end
    wipe(list)
    for i, button in ipairs(kept) do list[i] = button end
    return true
end

local function Remember(v, id, list, from, part)
    local places = v.places[id] or {}
    v.places[id] = places
    for i, button in ipairs(list) do
        local place = PlaceOf(button) or {}
        if not button.gap then place.button, place.id = button, button.facts.id end
        place.rank, place.at, place.name = from + i, part and part.at, part and part.name
        places[from + i] = place
    end
    return from + #list
end

local function Count(list)
    local n = 0
    for _, button in ipairs(list) do
        if not button.gap then n = n + 1 end
    end
    return n
end

local function PlaceAll(v, list, w, left, top, cat, part)
    local step, spot = Grid.Step(), 0
    for i, button in ipairs(list) do
        if not button.gap then
            local col, row = (i - 1) % w, math.floor((i - 1) / w)
            spot = spot + 1
            Place(v, button, left + col * step, top + row * step, cat, cat and spot, part)
        end
    end
end

local function SpotOf(button)
    local f = button.facts
    return B.Lock.Pinned(f.id) and types.Spot(f.id)
end

local function BySpot(a, b)
    local sa, sb = SpotOf(a), SpotOf(b)
    if sa ~= sb then return sa < sb end
    return a.order < b.order
end

local function Spots(list)
    for i = #list, 1, -1 do
        if SpotOf(list[i]) then fixed[#fixed + 1] = table.remove(list, i) end
    end
    if #fixed == 0 then return end
    table.sort(fixed, BySpot)
    for _, button in ipairs(fixed) do table.insert(list, math.min(SpotOf(button), #list + 1), button) end
    wipe(fixed)
end

local function Fresh(cat, list)
    if cat ~= KEY_NEW then return nil end
    local ids
    for _, button in ipairs(list) do
        if not button.gap and button.facts.new then
            ids = ids or {}
            ids[button.facts.id] = true
        end
    end
    return ids
end

local function ClearNew(link)
    local header = link:GetParent()
    B.News.Clear(header.view.bags, header.fresh)
end

local function ClearLink(header, fresh)
    header.fresh = fresh
    if fresh and not header.clear then
        header.clear = ns.Shared.Parts.Link(header, ClearNew)
        ns.Shared.Parts.SetLink(header.clear, TEXT_CLEAR)
    end
    if not header.clear then return end
    header.clear:SetPoint("LEFT", header.text:GetUnboundedStringWidth() + LINE_GAP, 0)
    header.clear:SetShown(fresh ~= nil)
end

local function Box(key, list, max, wide)
    if #list == 0 or types.Folded(key) then return math.min(max, C.MIN_SECTION), 0 end
    local w = math.min(wide and math.max(#list, C.MIN_SECTION) or #list, max)
    return w, Grid.Height(math.ceil(#list / w))
end

local function Kinds(list)
    local seen, n = {}, 0
    for _, button in ipairs(list) do
        local f = button.facts
        if f and f.id == C.SOUL_SHARD then
            n = n + (button.total or f.count)
        elseif f and not (Layout.Stacks(f) and seen[f.id]) then
            seen[f.id], n = true, n + 1
        end
    end
    return n
end

local function Title(key, text, list)
    if Count(list) == 0 or types.Folded(key) then return FOLDED:format(text, Kinds(list)) end
    return text
end

local function PouchIn(v, cat)
    for _, pouch in ipairs(POUCHES) do
        if v.kind == "bags" and pouch.cat == cat then return pouch end
    end
end

local function Signed(v, cat, h)
    local pouch = h > 0 and PouchIn(v, cat)
    return pouch and S.Get(pouch.sign) and pouch or nil
end

local function Room(v, key, title, w, columns, signed)
    if Grown() == 0 and not signed then return w, w end
    local text = Header(v, key, title, 0, 0, 0).text:GetUnboundedStringWidth() + LINE_GAP + (signed and SIGN_ROOM or 0)
    local steps = math.min(columns, math.ceil(text / Grid.Step()))
    return math.max(w, steps), math.max(w, steps - 1)
end

local function Flow(v, key, cat, text, list, columns, at, newRow, part)
    local fresh = Fresh(cat, list)
    local w, h = Box(key, list, columns, fresh or v.holds and cat == KEY_NEW)
    local title = Title(key, text, list)
    local pouch = Signed(v, cat, h)
    local need, take = Room(v, key, title, w, columns, pouch)
    if at.x > 0 and (newRow or at.x + need > columns) then
        at.top, at.x, at.lineH = at.top + at.lineH + C.SECTION_GAP, 0, 0
    end
    local left = v.pad + at.x * Grid.Step()
    local header = Header(v, key, title, left, at.top, Grid.Width(w), cat, nil, part)
    ClearLink(header, fresh)
    Sign(header, pouch, v.combines)
    if h > 0 then PlaceAll(v, list, w, left, at.top + LabelH(), cat, key) end
    at.lineH = math.max(at.lineH, LabelH() + h)
    at.x = at.x + take + 1
end

local function Stack(v, key, cat, text, list, columns, cols, part)
    local k = #cols.tops
    local w = math.max(1, math.floor((columns + 1) / k) - 1)
    local pick = 1
    for i = 2, k do
        if cols.tops[i] < cols.tops[pick] then pick = i end
    end
    local fresh = Fresh(cat, list)
    local bw, h = Box(key, list, w, fresh or v.holds and cat == KEY_NEW)
    local pouch = Signed(v, cat, h)
    local left = v.pad + (pick - 1) * (w + 1) * Grid.Step()
    local top = cols.tops[pick]
    local header = Header(v, key, Title(key, text, list), left, top, Grid.Width(bw), cat, nil, part)
    if Grown() > 0 then
        local room = (w + 1) * Grid.Step() - LINE_GAP - (pouch and SIGN_ROOM or 0)
        header:SetWidth(math.max(Grid.Width(bw), math.min(header.text:GetUnboundedStringWidth(), room)))
    end
    ClearLink(header, fresh)
    Sign(header, pouch, v.combines)
    if h > 0 then PlaceAll(v, list, bw, left, top + LabelH(), cat, key) end
    cols.tops[pick] = top + LabelH() + h + C.SECTION_GAP
end

local function HideStale(button)
    if button.stamp ~= stale then button:Hide() end
end

local function Reserve(v, list)
    v.cells = v.cells or math.max(#list, 1)
    for i = #list, v.cells + 1, -1 do list[i] = nil end
    for i = #list + 1, v.cells do list[i] = SPACE end
end

local function Free(v)
    local list = v.groups[KEY_FREE]
    if S.Get("foldEmpty") then
        list = {}
        if v.freeCount > 0 then
            Button.Free(v.freeFirst, v.freeCount)
            list[1] = v.freeFirst
        end
    end
    if v.holds then Reserve(v, list) end
    return #list > 0 and list or nil
end

local function Below(pen)
    if pen.mode == "columns" then return math.max(unpack(pen.cols.tops)) end
    local at = pen.at
    return at.lineH > 0 and at.top + at.lineH + C.SECTION_GAP or at.top
end

local function StartAt(pen, y)
    pen.at.x, pen.at.top, pen.at.lineH = 0, y, 0
    for i = 1, C.FLOW_COLUMNS do pen.cols.tops[i] = y end
end

local function Put(pen, key, cat, text, list, newRow, part)
    if cat and not (pen.v.holds and Kept(list)) then
        table.sort(list, InOrder)
        Spots(list)
    end
    if pen.mode == "columns" then
        Stack(pen.v, key, cat, text, list, pen.columns, pen.cols, part)
    else
        Flow(pen.v, key, cat, text, list, pen.columns, pen.at, pen.mode == "rows" or newRow, part)
    end
end

local function ListOf(v, cat)
    local id = cat.id
    local list = Group(v, id)
    if #list == 0 and v.places[id] then return list end
    local own = types.IsCustom(id) and not types.Hidden(id)
    if own then return Shows(v, id, #list) and list or nil end
    return #list > 0 and list or nil
end

local function Combines(pen, id)
    local pouch = PouchIn(pen.v, id)
    if pouch then return Once(pouch, pen.combine) end
    return pen.combine
end

local function PutSection(pen, cat)
    local v, id, list = pen.v, cat.id, ListOf(pen.v, cat)
    if not list then return end
    if Combines(pen, id) then Combine(v, list) end
    if v.holds then Reseat(v, id, list) end
    local newRow = types.Breaks(id)
    if #list == 0 or types.Folded(id) or not types.Splits.Of(id) then
        Put(pen, id, id, types.Name(id), list, newRow)
        if v.holds then Remember(v, id, list, 0) end
        return
    end
    local n = 0
    for i, part in ipairs(types.Splits.Parts(id, list)) do
        Put(pen, part.key, id, part.name, part.list, newRow and i == 1, part.name)
        if v.holds then n = Remember(v, id, part.list, n, part) end
    end
end

local function EndGroup(pen)
    if not pen.group then return end
    local y = Below(pen)
    local header = Header(pen.v, KEY_END .. pen.group, "", pen.v.pad, y - C.LABEL_H / 2 + LABEL_RISE, Grid.Width(pen.columns))
    header:SetHeight(C.LABEL_H)
    Line(header, 0)
    StartAt(pen, y + C.SECTION_GAP)
    pen.group = nil
end

local function PutGroup(pen, block)
    local v, id = pen.v, block.id
    local count, shown, folded = 0, false, types.Folded(id)
    for _, cat in ipairs(block.sections) do
        local list = ListOf(v, cat)
        if list and folded and Combines(pen, cat.id) then Combine(v, list) end
        count, shown = count + (list and Kinds(list) or 0), shown or list ~= nil
    end
    if not shown then return end
    local name, y = types.Groups.Name(id), Below(pen)
    local header = Header(v, KEY_GROUP .. id, folded and FOLDED:format(name, count) or name, v.pad, y,
        Grid.Width(pen.columns), id, STORES.groups)
    Line(header, header.text:GetUnboundedStringWidth() + LINE_GAP)
    StartAt(pen, y + LabelH() + (folded and C.SECTION_GAP or 0))
    pen.group = id
    if folded then return end
    for _, cat in ipairs(block.sections) do PutSection(pen, cat) end
end

function Layout.Categories(v, bags, columns, top, only, drawn, combine)
    types = Categories.For(v.kind)
    Track(v, bags, only)
    Hold(v, bags, only)
    Watch(v, BY_TYPE, bags[1], only)
    v.settling = Gather(v, bags, only, drawn) and v.settling
    questLast, v.combines = S.Get("questLast"), combine
    keys = SECTION_ORDERS[S.Get("sortOrder")] or SECTION_ORDERS.type
    local pen = { v = v, columns = columns, mode = B.ViewSetting(v.kind, "layout"), combine = combine, at = {}, cols = { tops = {} } }
    StartAt(pen, top)
    for _, block in ipairs(types.Blocks()) do
        if block.group then
            PutGroup(pen, block)
        elseif ListOf(v, block.sections[1]) then
            EndGroup(pen)
            PutSection(pen, block.sections[1])
        end
    end
    local free = Free(v)
    if free then
        EndGroup(pen)
        Put(pen, KEY_FREE, nil, TEXT_FREE, free)
    end
    stale = v.stamp
    Grid.Each(HideStale, v.bags)
    return math.max(0, Below(pen) - C.SECTION_GAP - top)
end

local function Lit(button, bag)
    if B.pick then return B.pick(bag, button:GetID()) end
    if B.focus and B.focus ~= bag then return false end
    local matcher = B.trial or B.matcher
    if not matcher then return true end
    local f = button.facts or Items.Facts(bag, button:GetID())
    if not f then return false end
    local category = f.category
    if B.trial then f.category = nil end
    local lit = matcher(f)
    f.category = category
    return lit
end

local function DimOne(button, bag)
    Button.Dim(button, not Lit(button, bag))
end

function Layout.Dim(v)
    Grid.Each(DimOne, v.bags)
end

function Layout.DimAll()
    for _, v in ipairs(views) do
        if v.content:IsVisible() then Layout.Dim(v) end
    end
end
