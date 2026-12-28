-- Sections.lua: your own sections in the By Bag view, one set for the bag window and one for the bank window: their order, names, folds, search rules, pinned items, and the ones Sort leaves where you put them (Bags.Sections).
local ns = _G.NaowhForever

local B = ns.Bags
local S = B.Settings
local Checks = B.Checks

local LIST, PINS, CHECKS = "bagSections", "bagPins", "bagChecks"
local SECTION_ID = "b%d"
local NONE = {}

local checks, stale, stores = {}, { bags = true, bank = true }, {}

local Sections = {}
B.Sections = Sections

local function Saved(key, kind)
    local t = S.Raw(key)
    local list = type(t) == "table" and t[kind]
    return type(list) == "table" and list or nil
end

local function Own(key, kind)
    local t = B.Table(key)
    if type(t[kind]) ~= "table" then t[kind] = {} end
    return t[kind]
end

local function Find(kind, id)
    for i, section in ipairs(Saved(LIST, kind) or NONE) do
        if section.id == id then return section, i end
    end
end

local function Changed(kind)
    stale[kind] = true
    B.Changed(LIST)
end

local function Checked(kind)
    if stale[kind] then
        stale[kind] = false
        checks[kind] = Checks.Read(Saved(LIST, kind) or NONE, Saved(CHECKS, kind))
    end
    return checks[kind]
end

local function SaveChecks(kind, ids)
    B.Table(CHECKS)[kind] = ids
    stale[kind] = true
    B.Changed(CHECKS)
end

local function KeepChecks(kind)
    if not Saved(CHECKS, kind) and #Checked(kind).rules > 1 then SaveChecks(kind, Checks.Ids(checks[kind])) end
end

function Sections.For(kind)
    if not stores[kind] then
        stores[kind] = setmetatable({}, { __index = function(store, name)
            local fn = Sections[name]
            store[name] = function(...) return fn(kind, ...) end
            return store[name]
        end })
    end
    return stores[kind]
end

function Sections.Ordered(kind)
    return Saved(LIST, kind) or NONE
end

function Sections.Any(kind)
    return #Sections.Ordered(kind) > 0
end

function Sections.Exists(kind, id)
    return Find(kind, id) ~= nil
end

function Sections.Name(kind, id)
    local section = Find(kind, id)
    return section and section.name or id
end

function Sections.Rename(kind, id, name)
    name = name and name:match("^%s*(.-)%s*$") or ""
    local section = Find(kind, id)
    if not section or name == "" then return end
    section.name = name
    Changed(kind)
end

function Sections.Add(kind, name, rule)
    local list = Own(LIST, kind)
    local n = #list + 1
    local id = SECTION_ID:format(n)
    while Find(kind, id) do
        n = n + 1
        id = SECTION_ID:format(n)
    end
    list[#list + 1] = { id = id, name = name, rule = rule or "", noSort = false, folded = false }
    Changed(kind)
    return id
end

function Sections.Remove(kind, id)
    local _, index = Find(kind, id)
    if not index then return end
    table.remove(Own(LIST, kind), index)
    local saved = Saved(CHECKS, kind) or NONE
    for i = #saved, 1, -1 do
        if saved[i] == id then table.remove(saved, i) end
    end
    local pins = Saved(PINS, kind)
    for item, to in pairs(pins or NONE) do
        if to == id then pins[item] = nil end
    end
    B.Changed(PINS)
    Changed(kind)
end

function Sections.Rule(kind, id)
    local section = Find(kind, id)
    return section and section.rule
end

function Sections.SetRule(kind, id, rule)
    local section = Find(kind, id)
    if not section then return end
    section.rule = rule or ""
    Changed(kind)
end

function Sections.Index(kind, id)
    local _, index = Find(kind, id)
    return index
end

function Sections.CheckAt(kind, id)
    return id and Checks.At(Checked(kind), id) or 1
end

function Sections.CheckOthers(kind, id)
    return Checks.Others(Checked(kind), id)
end

function Sections.SetCheck(kind, id, at)
    if at ~= Sections.CheckAt(kind, id) then SaveChecks(kind, Checks.Put(Checked(kind), id, at)) end
end

function Sections.MoveTo(kind, id, index)
    local from = Sections.Index(kind, id)
    if not from then return end
    KeepChecks(kind)
    local list = Own(LIST, kind)
    index = math.max(1, math.min(#list, index))
    if index == from then return end
    table.insert(list, index, table.remove(list, from))
    Changed(kind)
end

function Sections.MoveBy(kind, id, delta)
    local from = Sections.Index(kind, id)
    if from then Sections.MoveTo(kind, id, from + delta) end
end

function Sections.Folded(kind, id)
    local section = Find(kind, id)
    return section ~= nil and section.folded == true
end

function Sections.SetFolded(kind, id, on)
    local section = Find(kind, id)
    if not section then return end
    section.folded = on == true
    Changed(kind)
end

function Sections.NoSort(kind, id)
    local section = Find(kind, id)
    return section ~= nil and section.noSort == true
end

function Sections.SetNoSort(kind, id, on)
    local section = Find(kind, id)
    if not section then return end
    section.noSort = on == true
    Changed(kind)
end

function Sections.Pin(kind, itemID, id)
    Own(PINS, kind)[itemID] = id
    B.Changed(PINS)
end

function Sections.PinOf(kind, itemID)
    local pins = Saved(PINS, kind)
    return pins and pins[itemID]
end

function Sections.Pins(kind, id)
    local n = 0
    for _, to in pairs(Saved(PINS, kind) or NONE) do
        if to == id then n = n + 1 end
    end
    return n
end

function Sections.ClearPins(kind, id)
    local pins = Saved(PINS, kind)
    if not pins then return end
    for item, to in pairs(pins) do
        if to == id then pins[item] = nil end
    end
    B.Changed(PINS)
end

local function Pinned(kind, f)
    local pin = Sections.PinOf(kind, f.id)
    return pin and Find(kind, pin) and pin or nil
end

function Sections.Of(kind, f)
    local pin = Pinned(kind, f)
    if pin then return pin end
    if #Checked(kind).rules == 0 then return nil end
    local category = f.category
    f.category = nil
    local id = Checks.Take(checks[kind], f)
    f.category = category
    return id
end

function Sections.Ahead(kind, f, id, at)
    local pin = Pinned(kind, f)
    if pin then return pin ~= id and pin or nil end
    return Checks.Ahead(Checked(kind), f, id, at)
end

local function AnyNoSort(kind)
    for _, section in ipairs(Saved(LIST, kind) or NONE) do
        if section.noSort == true then return true end
    end
    return false
end

function Sections.Holds(kind, bag, slot)
    if not AnyNoSort(kind) then return false end
    local f = B.Items.Facts(bag, slot)
    local id = f and Sections.Of(kind, f)
    return id ~= nil and Sections.NoSort(kind, id)
end

function Sections.Invalidate()
    stale.bags, stale.bank = true, true
end

S.OnChange(function(key)
    if key == LIST or key == CHECKS then Sections.Invalidate() end
end)
