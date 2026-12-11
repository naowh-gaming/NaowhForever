-- Grid.lua: the item buttons of every bag, made once per slot and kept, and placed by the layouts.
local ns = _G.NaowhForever

local GetContainerNumSlots = C_Container.GetContainerNumSlots

local B = ns.Bags
local C = B.C
local Button = B.Button

local STEP = C.SLOT + C.SLOT_GAP

local holders, buttons = {}, {}

local Grid = { STEP = STEP }
B.Grid = Grid

function Grid.Holder(parent, bag)
    local holder = holders[bag]
    if not holder then
        holder = CreateFrame("Frame", nil, parent)
        holder:SetID(bag)
        holder:SetAllPoints()
        holders[bag] = holder
        buttons[bag] = {}
    end
    holder:Show()
    return holder
end

function Grid.Slot(bag, slot)
    local list = buttons[bag]
    local button = list[slot]
    if not button then
        button = Button.New(holders[bag], bag, slot)
        list[slot] = button
    end
    return button
end

function Grid.Size(bag)
    return GetContainerNumSlots(bag)
end

function Grid.Put(button, parent, left, top)
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", left, -top)
    button:Show()
end

function Grid.HideFrom(bag, first)
    local list = buttons[bag]
    if not list then return end
    for slot = first, #list do list[slot]:Hide() end
end

function Grid.Hide(bag)
    if holders[bag] then holders[bag]:Hide() end
end

function Grid.Width(columns)
    return columns * STEP - C.SLOT_GAP
end

function Grid.Height(rows)
    return rows > 0 and rows * STEP - C.SLOT_GAP or 0
end

function Grid.Redraw(bag)
    local list = buttons[bag]
    if not (list and holders[bag]:IsShown()) then return end
    for slot = 1, math.min(#list, Grid.Size(bag)) do list[slot].has = Button.Draw(list[slot]) end
end

function Grid.Each(fn, bags)
    for bag, list in pairs(buttons) do
        if holders[bag]:IsShown() and (not bags or bags[bag]) then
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
