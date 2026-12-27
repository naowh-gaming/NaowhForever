-- Compare.lua: your list and your Second List slot by slot, for the window's Compare view (B.Compare).
local ns = _G.NaowhForever

local B = ns.BiS
local L, R, Second = B.Lists, B.Rankings, B.Second
local Items = ns.Shared.Items

local OFF_HAND = B.C.OFF_HAND
local PAIR = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }
local FIRST_OF_PAIR = { [11] = 11, [12] = 11, [13] = 13, [14] = 13 }

local columns = { {}, {} }
local entries = {}
local counts = {}
local leftKey

local function Fill(column, list, id, spec, used)
    column.id, column.name, column.spec, column.slots, column.used = id, list.name, spec, list.slots, used
    column.idle = B.OffHandIdle(list)
    column.have, column.total = R.Had(list)
end

local function Crossed(slot)
    local first = FIRST_OF_PAIR[slot]
    if not first then return false end
    local a, b, other = columns[1].slots, columns[2].slots, PAIR[first]
    if a[first] == b[first] or a[other] == b[other] then return false end
    return a[first] ~= nil and a[first] == b[other] or a[other] ~= nil and a[other] == b[first]
end

local function Pick(column, slot)
    if slot == OFF_HAND and column.idle then return nil end
    return column.slots[slot]
end

local function ToGet(itemID)
    return itemID ~= nil and not Items.Owned(itemID)
end

local C = { columns = columns, entries = entries, counts = counts }
B.Compare = C

function C.Read()
    local list, spec, second = L.List(), L.CurrentSpec(), Second.List()
    if leftKey ~= second.key then leftKey = Second.Key(list.id, spec.key) end
    local used = leftKey == second.key and 2 or 1
    C.used = used
    Fill(columns[used], list, list.id, spec, true)
    Fill(columns[3 - used], second, second.id, second.spec, false)
    counts.get, counts.both = 0, 0
    for i, gear in ipairs(Items.GEAR_SLOTS) do
        local entry = entries[i] or { slots = {}, items = {} }
        entries[i] = entry
        local slot = gear[1]
        local slots, items = entry.slots, entry.items
        slots[1], slots[2] = slot, Crossed(slot) and PAIR[slot] or slot
        items[1], items[2] = Pick(columns[1], slots[1]), Pick(columns[2], slots[2])
        entry.both = items[1] ~= nil and items[1] == items[2]
        entry.get = ToGet(items[1]) or ToGet(items[2])
        if entry.both then counts.both = counts.both + 1 end
        if entry.get then counts.get = counts.get + 1 end
    end
end
