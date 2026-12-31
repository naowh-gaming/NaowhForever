-- Categories.lua: the sections items land in: built-in ones, one per gear set, your own search rules and pinned items, in the order, names and folds you set, and the spots of locked items (Bags.Categories).
local ns = _G.NaowhForever

local B = ns.Bags
local S = B.Settings
local Checks, Groups, Splits = B.Checks, B.Groups, B.Splits
local Class = Enum.ItemClass

local ORDER, HIDDEN, FOLDED, NAMES, CUSTOM, PINS, BREAKS, SPOTS, CHECKS =
    "catOrder", "catHidden", "catFolded", "catNames", "catCustom", "catPins", "catBreak", "catSpots", "catChecks"
local GROUPS, GROUP, SPLITS = "catGroups", "catGroup", "catSplit"
local SPLIT_SETS = "splitSets"
local CUSTOM_ID = "c%d"
local SET_PREFIX, SETS = "set:", "sets"
local BUILT_IN = {
    { id = "new", name = ns.L("New") },
    { id = "quest", name = ns.L("Quest") },
    { id = "sets", name = ns.L("Gear Sets") },
    { id = "gear", name = ns.L("Equipment") },
    { id = "tools", name = ns.L("Tools") },
    { id = "consumable", name = ns.L("Consumables") },
    { id = "trade", name = ns.L("Trade Goods") },
    { id = "recipe", name = ns.L("Recipes") },
    { id = "ammo", name = ns.L("Ammo") },
    { id = "soul", name = ns.L("Soul Shards"), after = "ammo" },
    { id = "container", name = ns.L("Bags") },
    { id = "key", name = ns.L("Keys") },
    { id = "other", name = ns.L("Other") },
    { id = "junk", name = ns.L("Junk") },
}
local BY_CLASS = {
    [Class.Weapon] = "gear", [Class.Armor] = "gear", [Class.Consumable] = "consumable",
    [Class.Tradegoods] = "trade", [Class.Reagent] = "trade", [Class.Recipe] = "recipe",
    [Class.Projectile] = "ammo", [Class.Quiver] = "container", [Class.Container] = "container",
    [Class.Questitem] = "quest", [Class.Key] = "key",
}

local builtIn = {}
for _, cat in ipairs(BUILT_IN) do builtIn[cat.id] = cat end
local ordered, setSections, stale = {}, {}, true
local checks, blocks

local Categories = {}
B.Categories = Categories

local function Custom()
    local list = S.Raw(CUSTOM)
    return type(list) == "table" and list or {}
end

local function Map(key)
    local t = S.Raw(key)
    return type(t) == "table" and t or nil
end

local function ReadSetSections()
    wipe(setSections)
    local list = {}
    if not S.Get(SPLIT_SETS) then return list end
    for i, name in ipairs(B.Items.SetNames()) do
        local cat = { id = SET_PREFIX .. name, name = name }
        list[i], setSections[cat.id] = cat, cat
    end
    return list
end

local function PlaceSets(list, seen)
    local at = 1
    while ordered[at].id ~= "sets" do at = at + 1 end
    for _, cat in ipairs(list) do
        if not seen[cat.id] then
            table.insert(ordered, at, cat)
            at = at + 1
        end
    end
end

local function Rebuild()
    stale = false
    wipe(ordered)
    local all, seen = {}, {}
    local setList = ReadSetSections()
    for _, cat in ipairs(setList) do all[cat.id] = cat end
    for _, cat in ipairs(BUILT_IN) do all[cat.id] = cat end
    for _, cat in ipairs(Custom()) do all[cat.id] = cat end
    for _, id in ipairs(Map(ORDER) or {}) do
        if all[id] and not seen[id] then
            ordered[#ordered + 1], seen[id] = all[id], true
        end
    end
    for _, cat in ipairs(BUILT_IN) do
        if not seen[cat.id] then
            local at = #ordered
            for i, other in ipairs(ordered) do
                if other.id == cat.after then at = i end
            end
            table.insert(ordered, at + 1, cat)
            seen[cat.id] = true
        end
    end
    for _, cat in ipairs(Custom()) do
        if not seen[cat.id] then ordered[#ordered + 1], seen[cat.id] = cat, true end
    end
    PlaceSets(setList, seen)
    blocks = Groups.Arrange(ordered)
    wipe(ordered)
    for _, block in ipairs(blocks) do
        for _, cat in ipairs(block.sections) do ordered[#ordered + 1] = cat end
    end
    local own = {}
    for _, cat in ipairs(ordered) do
        if cat.rule then own[#own + 1] = cat end
    end
    checks = Checks.Read(own, S.Raw(CHECKS), Map(HIDDEN))
end

local function Checked()
    if stale then Rebuild() end
    return checks
end

function Categories.Ordered()
    if stale then Rebuild() end
    return ordered
end

function Categories.Blocks()
    if stale then Rebuild() end
    return blocks
end

function Categories.Name(id)
    local names = Map(NAMES)
    local own = names and names[id]
    if own then return own end
    local cat = builtIn[id] or setSections[id]
    if cat then return cat.name end
    for _, c in ipairs(Custom()) do
        if c.id == id then return c.name end
    end
    return id
end

function Categories.IsCustom(id)
    return builtIn[id] == nil and id:find(SET_PREFIX, 1, true) ~= 1
end

function Categories.Rule(id)
    for _, c in ipairs(Custom()) do
        if c.id == id then return c.rule end
    end
end

function Categories.Exists(id)
    if builtIn[id] or setSections[id] then return true end
    for _, c in ipairs(Custom()) do
        if c.id == id then return true end
    end
    return false
end

function Categories.Hidden(id)
    local hidden = Map(HIDDEN)
    return hidden ~= nil and hidden[id] == true
end

function Categories.Folded(id)
    local folded = Map(FOLDED)
    return folded ~= nil and folded[id] == true
end

function Categories.Breaks(id)
    local breaks = Map(BREAKS)
    return breaks ~= nil and breaks[id] == true
end

local function Flag(key, id, on)
    B.Table(key)[id] = on or nil
    B.Changed(key)
end

function Categories.SetHidden(id, on) Flag(HIDDEN, id, on) end
function Categories.SetFolded(id, on) Flag(FOLDED, id, on) end
function Categories.SetBreak(id, on) Flag(BREAKS, id, on) end

function Categories.Rename(id, name)
    name = name and name:match("^%s*(.-)%s*$") or ""
    local names = B.Table(NAMES)
    names[id] = name ~= "" and name or nil
    for _, c in ipairs(Custom()) do
        if c.id == id and name ~= "" then
            c.name, names[id] = name, nil
        end
    end
    B.Changed(NAMES)
end

function Categories.Index(id)
    for i, cat in ipairs(Categories.Ordered()) do
        if cat.id == id then return i end
    end
end

local function SaveOrder(sections)
    local moved = {}
    for _, cat in ipairs(sections) do moved[cat.id] = true end
    local list = B.Table(ORDER)
    local absent, before = {}, {}
    for _, id in ipairs(list) do
        if not Categories.Index(id) then
            if not Categories.IsCustom(id) then absent[#absent + 1] = id end
        elseif not moved[id] then
            before[id], absent = absent, {}
        end
    end
    wipe(list)
    for _, cat in ipairs(ordered) do
        for _, id in ipairs(before[cat.id] or {}) do list[#list + 1] = id end
        list[#list + 1] = cat.id
    end
    for _, id in ipairs(absent) do list[#list + 1] = id end
    stale = true
    B.Changed(ORDER)
end

local function SaveChecks(ids)
    S.DB()[CHECKS] = ids
    stale = true
    B.Changed(CHECKS)
end

local function KeepChecks()
    if not Map(CHECKS) and #Checked().all > 1 then SaveChecks(Checks.Ids(checks)) end
end

local function Where(id)
    for i, block in ipairs(Categories.Blocks()) do
        if block.id == id then return blocks, i end
        for j, cat in ipairs(block.group and block.sections or {}) do
            if cat.id == id then return block.sections, j, i end
        end
    end
end

local function SaveBlocks(sections)
    wipe(ordered)
    for _, block in ipairs(blocks) do
        for _, cat in ipairs(block.sections) do ordered[#ordered + 1] = cat end
    end
    SaveOrder(sections)
end

local function Move(id, index)
    local list, from = Where(id)
    if not list then return end
    index = math.max(1, math.min(#list, index))
    if index == from then return end
    local entry = table.remove(list, from)
    table.insert(list, index, entry)
    SaveBlocks(entry.sections or { entry })
end

function Categories.MoveTo(id, index)
    KeepChecks()
    Move(id, index)
end

function Categories.MoveBy(id, delta)
    local list, from = Where(id)
    if list then Categories.MoveTo(id, from + delta) end
end

function Categories.SetGroup(id, group)
    if Groups.Of(id) == group then return end
    KeepChecks()
    if not Where(id) then return end
    local moving, at, to = {}, nil, nil
    for _, cat in ipairs(ordered) do
        if cat.id == id or (id == SETS and Groups.Follows(cat.id)) then moving[#moving + 1] = cat end
    end
    for _, cat in ipairs(moving) do
        local list, i, home = Where(cat.id)
        table.remove(list, i)
        if cat.id == id then at = home and home + 1 or i end
    end
    for _, block in ipairs(blocks) do
        if group and block.id == group then to = block end
    end
    if group and not to then
        to = { id = group, group = group, sections = {} }
        table.insert(blocks, at, to)
    end
    for i, cat in ipairs(moving) do
        if to then
            to.sections[#to.sections + 1] = cat
        else
            table.insert(blocks, at + i - 1, { id = cat.id, sections = { cat } })
        end
    end
    SaveBlocks(moving)
    Groups.Set(id, group)
end

function Categories.NewGroup(name, id)
    name = name and name:match("^%s*(.-)%s*$") or ""
    if name ~= "" then Categories.SetGroup(id, Groups.New(name)) end
end

function Categories.DropOn(id, target)
    if not Groups.Exists(id) then
        Categories.SetGroup(id, Groups.Exists(target) and target or Groups.Of(target))
        if Groups.Exists(target) then return end
    else
        target = Groups.Of(target) or target
    end
    local _, at = Where(target)
    if at then Categories.MoveTo(id, at) end
end

function Categories.Add(name, rule)
    local list = B.Table(CUSTOM)
    local n = #list + 1
    local id = CUSTOM_ID:format(n)
    local taken = {}
    for _, c in ipairs(list) do taken[c.id] = true end
    while taken[id] do
        n = n + 1
        id = CUSTOM_ID:format(n)
    end
    list[#list + 1] = { id = id, name = name, rule = rule }
    local saved = Map(CHECKS)
    if saved then table.insert(saved, 1, id) end
    stale = true
    Move(id, 1)
    B.Changed(CUSTOM)
    return id
end

function Categories.CheckAt(id)
    return id and Checks.At(Checked(), id) or 1
end

function Categories.CheckOthers(id)
    return Checks.Others(Checked(), id)
end

function Categories.SetCheck(id, at)
    if at ~= Categories.CheckAt(id) then SaveChecks(Checks.Put(Checked(), id, at)) end
end

function Categories.SetRule(id, rule)
    for _, c in ipairs(Custom()) do
        if c.id == id then c.rule = rule end
    end
    B.Changed(CUSTOM)
end

function Categories.Remove(id)
    local list = B.Table(CUSTOM)
    for i = #list, 1, -1 do
        if list[i].id == id then table.remove(list, i) end
    end
    Groups.Forget(id)
    Splits.Forget(id)
    local saved = Map(CHECKS)
    for i = #(saved or {}), 1, -1 do
        if saved[i] == id then table.remove(saved, i) end
    end
    local pins = Map(PINS)
    for item, cat in pairs(pins or {}) do
        if cat == id then pins[item] = nil end
    end
    for _, key in ipairs({ HIDDEN, FOLDED, NAMES, BREAKS }) do
        local map = Map(key)
        if map then map[id] = nil end
    end
    B.Changed(CUSTOM)
end

function Categories.Pin(itemID, id)
    B.Table(PINS)[itemID] = id
    B.Changed(PINS)
end

function Categories.PinOf(itemID)
    local pins = Map(PINS)
    return pins and pins[itemID]
end

function Categories.Pins(id)
    local n = 0
    for _, cat in pairs(Map(PINS) or {}) do
        if cat == id then n = n + 1 end
    end
    return n
end

function Categories.ClearPins(id)
    local pins = B.Table(PINS)
    for item, cat in pairs(pins) do
        if cat == id then pins[item] = nil end
    end
    B.Changed(PINS)
end

function Categories.Spot(itemID)
    local spots = Map(SPOTS)
    return spots and spots[itemID]
end

function Categories.SetSpot(itemID, n)
    Flag(SPOTS, itemID, n)
end

B.Lock.OnChange(function(itemID)
    if not B.Lock.Pinned(itemID) and Categories.Spot(itemID) then Categories.SetSpot(itemID, nil) end
end)

function Categories.Reset()
    KeepChecks()
    for _, key in ipairs({ ORDER, HIDDEN, FOLDED, NAMES, BREAKS, GROUPS, GROUP, SPLITS }) do S.Set(key, nil) end
end

local function Open(id)
    return id ~= nil and not Categories.Hidden(id)
end

local function SetSection(f)
    local own = f.onlySet and SET_PREFIX .. f.onlySet
    if own and setSections[own] and Open(own) then return own end
    return Open("sets") and "sets" or nil
end

local function BuiltIn(f)
    if f.new and not f.arrived and Open("new") then return "new" end
    if f.junk and Open("junk") then return "junk" end
    if f.quest and Open("quest") then return "quest" end
    local set = f.set and SetSection(f)
    if set then return set end
    if f.tool and Open("tools") then return "tools" end
    if f.id == B.C.SOUL_SHARD and Open("soul") then return "soul" end
    local id = BY_CLASS[f.classID]
    if Open(id) then return id end
    return "other"
end

local function Pinned(f)
    local pin = Categories.PinOf(f.id)
    return Open(pin) and Categories.Exists(pin) and pin or nil
end

function Categories.Of(f)
    if stale then Rebuild() end
    return Pinned(f) or Checks.Take(checks, f) or BuiltIn(f)
end

function Categories.Under(f)
    local category = f.category
    f.category = nil
    local id = Categories.Of(f)
    f.category = category
    return id
end

function Categories.Ahead(f, id, at)
    local pin = Pinned(f)
    if pin then return pin ~= id and pin or nil end
    return Checks.Ahead(Checked(), f, id, at)
end

function Categories.SetsChanged()
    stale = true
end

S.OnChange(function(key)
    if key == ORDER or key == HIDDEN or key == CUSTOM or key == NAMES or key == SPLIT_SETS or key == CHECKS or key == GROUPS
        or key == GROUP then
        stale = true
    end
end)
