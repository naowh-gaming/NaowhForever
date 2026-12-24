-- Sections.lua: your own sections in the By Bag view, one set for the bag window and one for the bank window: their order, names, folds, search rules, pinned items, and the ones Sort leaves where you put them (Bags.Sections).
local ns = _G.NaowhForever

local B = ns.Bags
local S = B.Settings

local LIST, PINS = "bagSections", "bagPins"
local SECTION_ID = "b%d"
local NONE = {}

local rules, stale = { bags = {}, bank = {} }, { bags = true, bank = true }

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

local function Rebuild(kind)
    stale[kind] = false
    local list = wipe(rules[kind])
    for _, section in ipairs(Saved(LIST, kind) or NONE) do
        local matcher = ns.Shared.Search.Matcher(section.rule)
        if matcher then list[#list + 1] = { id = section.id, test = matcher } end
    end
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

function Sections.MoveTo(kind, id, index)
    local from = Sections.Index(kind, id)
    if not from then return end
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

function Sections.Of(kind, f)
    local pin = Sections.PinOf(kind, f.id)
    if pin and Find(kind, pin) then return pin end
    if stale[kind] then Rebuild(kind) end
    local list = rules[kind]
    if #list == 0 then return nil end
    local category = f.category
    f.category = nil
    local id
    for i = 1, #list do
        if list[i].test(f) then
            id = list[i].id
            break
        end
    end
    f.category = category
    return id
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
    if key == LIST then Sections.Invalidate() end
end)
