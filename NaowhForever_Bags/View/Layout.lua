-- Layout.lua: a set of bags drawn into a window's content, as one grid or as category sections, and dimmed by search.
local ns = _G.NaowhForever

local B = ns.Bags
local C = B.C
local T = ns.THEME
local St = ns.Shared.Style
local Grid, Button, Items, Categories = B.Grid, B.Button, B.Items, B.Categories

local STEP = Grid.STEP
local LABEL_RISE = 2
local TEXT_FREE = ns.L("Empty")

local views = {}

local Layout = {}
B.Layout = Layout

function Layout.New(content)
    local v = { content = content, labels = {}, used = {}, groups = {}, bags = {} }
    views[#views + 1] = v
    return v
end

local function Label(v, key, text, left, top)
    local label = v.labels[key]
    if not label then
        label = ns.Font(v.content, St.SMALL_SIZE, nil, T.muted)
        v.labels[key] = label
    end
    label:SetText(text)
    label:ClearAllPoints()
    label:SetPoint("TOPLEFT", v.content, "TOPLEFT", left, -(top - LABEL_RISE))
    label:Show()
    v.used[key] = true
end

local function Begin(v)
    wipe(v.used)
end

local function Finish(v)
    for key, label in pairs(v.labels) do
        if not v.used[key] then label:Hide() end
    end
end

local function Track(v, bags, only)
    for _, bag in ipairs(bags) do
        if only and bag ~= only then
            Grid.Hide(bag)
        else
            v.bags[bag] = true
        end
    end
end

function Layout.Reset(v)
    wipe(v.bags)
    Begin(v)
end

function Layout.Done(v)
    Finish(v)
end

function Layout.Section(v, key, text, top)
    Label(v, key, text, C.PAD, top)
    return top + C.LABEL_H
end

local function Draw(button, bag, drawn)
    if not drawn or drawn[bag] then button.has = Button.Draw(button) end
    return button.has
end

function Layout.Plain(v, bags, columns, top, only, drawn)
    Track(v, bags, only)
    local n = 0
    for _, bag in ipairs(bags) do
        if not only or bag == only then
            local size = Grid.Size(bag)
            Grid.Holder(v.content, bag)
            for slot = 1, size do
                local button = Grid.Slot(bag, slot)
                Grid.Put(button, v.content, C.PAD + (n % columns) * STEP, top + math.floor(n / columns) * STEP)
                Draw(button, bag, drawn)
                Button.Free(button, nil)
                button.facts = nil
                n = n + 1
            end
            Grid.HideFrom(bag, size + 1)
        end
    end
    return Grid.Height(math.ceil(n / columns))
end

local function ByQuality(a, b)
    local fa, fb = a.facts, b.facts
    if fa.quality ~= fb.quality then return (fa.quality or 0) > (fb.quality or 0) end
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

local function Gather(v, bags, only, drawn)
    for _, list in pairs(v.groups) do wipe(list) end
    local free, firstFree, order = 0, nil, 0
    for _, bag in ipairs(bags) do
        if not only or bag == only then
            local size = Grid.Size(bag)
            Grid.Holder(v.content, bag)
            for slot = 1, size do
                local button = Grid.Slot(bag, slot)
                Button.Free(button, nil)
                order = order + 1
                button.order = order
                if Draw(button, bag, drawn) then
                    button.facts = Items.Facts(bag, slot)
                    local list = Group(v, Categories.Of(button.facts))
                    list[#list + 1] = button
                else
                    button.facts = nil
                    free = free + 1
                    if firstFree then button:Hide() else firstFree = button end
                end
            end
            Grid.HideFrom(bag, size + 1)
        end
    end
    return free, firstFree
end

local function Pack(v, key, text, list, columns, at)
    local n = #list
    local w = math.min(n, columns)
    if at.x > 0 and at.x + w > columns then
        at.top, at.x, at.lineH = at.top + at.lineH + C.SECTION_GAP, 0, 0
    end
    local left = C.PAD + at.x * STEP
    Label(v, key, text, left, at.top)
    local itemsTop = at.top + C.LABEL_H
    for i, button in ipairs(list) do
        local col, row = (i - 1) % w, math.floor((i - 1) / w)
        Grid.Put(button, v.content, left + col * STEP, itemsTop + row * STEP)
    end
    at.lineH = math.max(at.lineH, C.LABEL_H + Grid.Height(math.ceil(n / w)))
    at.x = at.x + w + 1
end

function Layout.Categories(v, bags, columns, top, only, drawn)
    Track(v, bags, only)
    local free, firstFree = Gather(v, bags, only, drawn)
    local at = { x = 0, top = top, lineH = 0 }
    for _, cat in ipairs(Categories.LIST) do
        local list = v.groups[cat.id]
        if list and #list > 0 then
            table.sort(list, ByQuality)
            Pack(v, cat.id, cat.name, list, columns, at)
        end
    end
    if firstFree then
        Button.Free(firstFree, free)
        Pack(v, "free", TEXT_FREE, { firstFree }, columns, at)
    end
    return at.top + at.lineH - top
end

local function Lit(button, bag)
    if B.focus and B.focus ~= bag then return false end
    if not B.matcher then return true end
    local f = button.facts or Items.Facts(bag, button:GetID())
    return f ~= nil and B.matcher(f)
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
