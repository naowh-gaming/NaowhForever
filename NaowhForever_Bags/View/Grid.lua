-- Grid.lua: the item buttons of a set of bags laid out as one grid, made once per slot and kept.
local ns = _G.NaowhForever

local GetContainerNumSlots = C_Container.GetContainerNumSlots

local B = ns.Bags
local C = B.C
local Button = B.Button

local STEP = C.SLOT + C.SLOT_GAP

local holders, buttons = {}, {}

local Grid = {}
B.Grid = Grid

local function Holder(parent, bag)
    local holder = holders[bag]
    if not holder then
        holder = CreateFrame("Frame", nil, parent)
        holder:SetID(bag)
        holder:SetAllPoints()
        holders[bag] = holder
        buttons[bag] = {}
    end
    return holder
end

local function Slot(holder, bag, slot)
    local list = buttons[bag]
    local button = list[slot]
    if not button then
        button = Button.New(holder, slot)
        list[slot] = button
    end
    return button
end

function Grid.Size(bag)
    return GetContainerNumSlots(bag)
end

function Grid.Place(parent, bags, columns, top)
    local n = 0
    for _, bag in ipairs(bags) do
        local size = Grid.Size(bag)
        local holder = Holder(parent, bag)
        holder:Show()
        local list = buttons[bag]
        for slot = 1, size do
            local button = Slot(holder, bag, slot)
            local col, row = n % columns, math.floor(n / columns)
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", parent, "TOPLEFT", C.PAD + col * STEP, -(top + row * STEP))
            button:Show()
            Button.Draw(button)
            n = n + 1
        end
        for slot = size + 1, #list do list[slot]:Hide() end
    end
    local rows = math.ceil(n / columns)
    return rows > 0 and rows * STEP - C.SLOT_GAP or 0, n
end

function Grid.Hide(bag)
    if holders[bag] then holders[bag]:Hide() end
end

function Grid.Width(columns)
    return columns * STEP - C.SLOT_GAP
end

function Grid.Redraw(bag)
    local list = buttons[bag]
    if not (list and holders[bag]:IsShown()) then return end
    for slot = 1, Grid.Size(bag) do
        if list[slot] then Button.Draw(list[slot]) end
    end
end

function Grid.Each(fn)
    for bag, list in pairs(buttons) do
        if holders[bag]:IsShown() then
            for slot = 1, #list do
                if list[slot]:IsShown() then fn(list[slot], bag, slot) end
            end
        end
    end
end

function Grid.At(bag, slot)
    local list = buttons[bag]
    return list and list[slot]
end
