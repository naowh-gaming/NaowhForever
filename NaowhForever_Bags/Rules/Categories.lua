-- Categories.lua: the sections items land in: built-in ones, one per gear set, your own search rules and pinned items, in the order, names and folds you set, and the spots of locked items, for both windows or for each (Bags.Categories).
local ns = _G.NaowhForever

local B = ns.Bags
local S = B.Settings
local Checks, Groups, Splits = B.Checks, B.Groups, B.Splits
local Class = Enum.ItemClass

local ORDER, HIDDEN, FOLDED, NAMES, CUSTOM, PINS, BREAKS, SPOTS, CHECKS =
    "catOrder", "catHidden", "catFolded", "catNames", "catCustom", "catPins", "catBreak", "catSpots", "catChecks"
local GROUPS, GROUP, SPLITS = "catGroups", "catGroup", "catSplit"
local SPLIT_SETS = "splitSets"
local BANK_VIEW, BANK_TYPES = "bankView", "catBank"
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
local setSections = {}
local states = { bags = { ordered = {}, stale = true }, bank = { ordered = {}, stale = true } }

local Categories = {}
local stores = { bags = B.Bind(Categories, "bags"), bank = B.Bind(Categories, "bank") }
for kind, store in pairs(stores) do store.Groups, store.Splits = Groups.For(kind), Splits.For(kind) end
B.Categories = stores.bags

local function Map(kind, key)
    local db = B.TypeDB(kind)
    local t = db and db[key]
    return type(t) == "table" and t or nil
end

local function Custom(kind)
    return Map(kind, CUSTOM) or {}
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

local function PlaceSets(ordered, list, seen)
    local at = 1
    while ordered[at].id ~= "sets" do at = at + 1 end
    for _, cat in ipairs(list) do
        if not seen[cat.id] then
            table.insert(ordered, at, cat)
            at = at + 1
        end
    end
end

local function Rebuild(kind)
    local state = states[kind]
    local ordered = wipe(state.ordered)
    state.stale = false
    local all, seen = {}, {}
    local setList = ReadSetSections()
    for _, cat in ipairs(setList) do all[cat.id] = cat end
    for _, cat in ipairs(BUILT_IN) do all[cat.id] = cat end
    for _, cat in ipairs(Custom(kind)) do all[cat.id] = cat end
    for _, id in ipairs(Map(kind, ORDER) or {}) do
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
    for _, cat in ipairs(Custom(kind)) do
        if not seen[cat.id] then ordered[#ordered + 1], seen[cat.id] = cat, true end
    end
    PlaceSets(ordered, setList, seen)
    state.blocks = Groups.For(kind).Arrange(ordered)
    wipe(ordered)
    for _, block in ipairs(state.blocks) do
        for _, cat in ipairs(block.sections) do ordered[#ordered + 1] = cat end
    end
    local own = {}
    for _, cat in ipairs(ordered) do
        if cat.rule then own[#own + 1] = cat end
    end
    state.checks = Checks.Read(own, Map(kind, CHECKS), Map(kind, HIDDEN))
end

local function Current(kind)
    if states[kind].stale then Rebuild(kind) end
    return states[kind]
end

function Categories.For(_, kind)
    return stores[B.TypeKind(kind)]
end

function Categories.Ordered(kind)
    return Current(kind).ordered
end

function Categories.Blocks(kind)
    return Current(kind).blocks
end

function Categories.Name(kind, id)
    local names = Map(kind, NAMES)
    local own = names and names[id]
    if own then return own end
    local cat = builtIn[id] or setSections[id]
    if cat then return cat.name end
    for _, c in ipairs(Custom(kind)) do
        if c.id == id then return c.name end
    end
    return id
end

function Categories.IsCustom(_, id)
    return builtIn[id] == nil and id:find(SET_PREFIX, 1, true) ~= 1
end

function Categories.Rule(kind, id)
    for _, c in ipairs(Custom(kind)) do
        if c.id == id then return c.rule end
    end
end

function Categories.Exists(kind, id)
    if builtIn[id] or setSections[id] then return true end
    for _, c in ipairs(Custom(kind)) do
        if c.id == id then return true end
    end
    return false
end

function Categories.Hidden(kind, id)
    local hidden = Map(kind, HIDDEN)
    return hidden ~= nil and hidden[id] == true
end

function Categories.Folded(kind, id)
    local folded = Map(kind, FOLDED)
    return folded ~= nil and folded[id] == true
end

function Categories.Breaks(kind, id)
    local breaks = Map(kind, BREAKS)
    return breaks ~= nil and breaks[id] == true
end

local function Flag(kind, key, id, on)
    B.TypeTable(kind, key)[id] = on or nil
    B.TypeChanged(kind, key)
end

function Categories.SetHidden(kind, id, on) Flag(kind, HIDDEN, id, on) end
function Categories.SetFolded(kind, id, on) Flag(kind, FOLDED, id, on) end
function Categories.SetBreak(kind, id, on) Flag(kind, BREAKS, id, on) end

function Categories.Rename(kind, id, name)
    name = name and name:match("^%s*(.-)%s*$") or ""
    local names = B.TypeTable(kind, NAMES)
    names[id] = name ~= "" and name or nil
    for _, c in ipairs(Custom(kind)) do
        if c.id == id and name ~= "" then
            c.name, names[id] = name, nil
        end
    end
    B.TypeChanged(kind, NAMES)
end

function Categories.Index(kind, id)
    for i, cat in ipairs(Categories.Ordered(kind)) do
        if cat.id == id then return i end
    end
end

local function SaveOrder(kind, sections)
    local moved = {}
    for _, cat in ipairs(sections) do moved[cat.id] = true end
    local list = B.TypeTable(kind, ORDER)
    local absent, before = {}, {}
    for _, id in ipairs(list) do
        if not Categories.Index(kind, id) then
            if not Categories.IsCustom(kind, id) then absent[#absent + 1] = id end
        elseif not moved[id] then
            before[id], absent = absent, {}
        end
    end
    wipe(list)
    for _, cat in ipairs(states[kind].ordered) do
        for _, id in ipairs(before[cat.id] or {}) do list[#list + 1] = id end
        list[#list + 1] = cat.id
    end
    for _, id in ipairs(absent) do list[#list + 1] = id end
    states[kind].stale = true
    B.TypeChanged(kind, ORDER)
end

local function SaveChecks(kind, ids)
    B.TypeDB(kind)[CHECKS] = ids
    states[kind].stale = true
    B.TypeChanged(kind, CHECKS)
end

local function KeepChecks(kind)
    local checks = Current(kind).checks
    if not Map(kind, CHECKS) and #checks.all > 1 then SaveChecks(kind, Checks.Ids(checks)) end
end

local function Where(kind, id)
    local blocks = Categories.Blocks(kind)
    for i, block in ipairs(blocks) do
        if block.id == id then return blocks, i end
        for j, cat in ipairs(block.group and block.sections or {}) do
            if cat.id == id then return block.sections, j, i end
        end
    end
end

local function SaveBlocks(kind, sections)
    local ordered = wipe(states[kind].ordered)
    for _, block in ipairs(states[kind].blocks) do
        for _, cat in ipairs(block.sections) do ordered[#ordered + 1] = cat end
    end
    SaveOrder(kind, sections)
end

local function Move(kind, id, index)
    local list, from = Where(kind, id)
    if not list then return end
    index = math.max(1, math.min(#list, index))
    if index == from then return end
    local entry = table.remove(list, from)
    table.insert(list, index, entry)
    SaveBlocks(kind, entry.sections or { entry })
end

function Categories.MoveTo(kind, id, index)
    KeepChecks(kind)
    Move(kind, id, index)
end

function Categories.MoveBy(kind, id, delta)
    local list, from = Where(kind, id)
    if list then Categories.MoveTo(kind, id, from + delta) end
end

function Categories.SetGroup(kind, id, group)
    local groups = Groups.For(kind)
    if groups.Of(id) == group then return end
    KeepChecks(kind)
    if not Where(kind, id) then return end
    local blocks = states[kind].blocks
    local moving, at, to = {}, nil, nil
    for _, cat in ipairs(states[kind].ordered) do
        if cat.id == id or (id == SETS and groups.Follows(cat.id)) then moving[#moving + 1] = cat end
    end
    for _, cat in ipairs(moving) do
        local list, i, home = Where(kind, cat.id)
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
    SaveBlocks(kind, moving)
    groups.Set(id, group)
end

function Categories.NewGroup(kind, name, id)
    name = name and name:match("^%s*(.-)%s*$") or ""
    if name ~= "" then Categories.SetGroup(kind, id, Groups.For(kind).New(name)) end
end

function Categories.DropOn(kind, id, target)
    local groups = Groups.For(kind)
    if not groups.Exists(id) then
        Categories.SetGroup(kind, id, groups.Exists(target) and target or groups.Of(target))
        if groups.Exists(target) then return end
    else
        target = groups.Of(target) or target
    end
    local _, at = Where(kind, target)
    if at then Categories.MoveTo(kind, id, at) end
end

function Categories.Add(kind, name, rule)
    local list = B.TypeTable(kind, CUSTOM)
    local n = #list + 1
    local id = CUSTOM_ID:format(n)
    local taken = {}
    for _, c in ipairs(list) do taken[c.id] = true end
    while taken[id] do
        n = n + 1
        id = CUSTOM_ID:format(n)
    end
    list[#list + 1] = { id = id, name = name, rule = rule }
    local saved = Map(kind, CHECKS)
    if saved then table.insert(saved, 1, id) end
    states[kind].stale = true
    Move(kind, id, 1)
    B.TypeChanged(kind, CUSTOM)
    return id
end

function Categories.CheckAt(kind, id)
    return id and Checks.At(Current(kind).checks, id) or 1
end

function Categories.CheckOthers(kind, id)
    return Checks.Others(Current(kind).checks, id)
end

function Categories.SetCheck(kind, id, at)
    if at ~= Categories.CheckAt(kind, id) then SaveChecks(kind, Checks.Put(Current(kind).checks, id, at)) end
end

function Categories.SetRule(kind, id, rule)
    for _, c in ipairs(Custom(kind)) do
        if c.id == id then c.rule = rule end
    end
    B.TypeChanged(kind, CUSTOM)
end

function Categories.Remove(kind, id)
    local list = B.TypeTable(kind, CUSTOM)
    for i = #list, 1, -1 do
        if list[i].id == id then table.remove(list, i) end
    end
    Groups.For(kind).Forget(id)
    Splits.For(kind).Forget(id)
    local saved = Map(kind, CHECKS)
    for i = #(saved or {}), 1, -1 do
        if saved[i] == id then table.remove(saved, i) end
    end
    local pins = Map(kind, PINS)
    for item, cat in pairs(pins or {}) do
        if cat == id then pins[item] = nil end
    end
    for _, key in ipairs({ HIDDEN, FOLDED, NAMES, BREAKS }) do
        local map = Map(kind, key)
        if map then map[id] = nil end
    end
    B.TypeChanged(kind, CUSTOM)
end

function Categories.Pin(kind, itemID, id)
    B.TypeTable(kind, PINS)[itemID] = id
    B.TypeChanged(kind, PINS)
end

function Categories.PinOf(kind, itemID)
    local pins = Map(kind, PINS)
    return pins and pins[itemID]
end

function Categories.Pins(kind, id)
    local n = 0
    for _, cat in pairs(Map(kind, PINS) or {}) do
        if cat == id then n = n + 1 end
    end
    return n
end

function Categories.ClearPins(kind, id)
    local pins = B.TypeTable(kind, PINS)
    for item, cat in pairs(pins) do
        if cat == id then pins[item] = nil end
    end
    B.TypeChanged(kind, PINS)
end

function Categories.Spot(kind, itemID)
    local spots = Map(kind, SPOTS)
    return spots and spots[itemID]
end

function Categories.SetSpot(kind, itemID, n)
    Flag(kind, SPOTS, itemID, n)
end

B.Lock.OnChange(function(itemID)
    if B.Lock.Pinned(itemID) then return end
    for kind in pairs(states) do
        if Categories.Spot(kind, itemID) then Categories.SetSpot(kind, itemID, nil) end
    end
end)

function Categories.Reset(kind)
    KeepChecks(kind)
    for _, key in ipairs({ ORDER, HIDDEN, FOLDED, NAMES, BREAKS, GROUPS, GROUP, SPLITS }) do
        B.TypeDB(kind)[key] = nil
        B.TypeChanged(kind, key)
    end
end

local function Open(kind, id)
    return id ~= nil and not Categories.Hidden(kind, id)
end

local function SetSection(kind, f)
    local own = f.onlySet and SET_PREFIX .. f.onlySet
    if own and setSections[own] and Open(kind, own) then return own end
    return Open(kind, "sets") and "sets" or nil
end

local function BuiltIn(kind, f)
    if f.new and not f.arrived and Open(kind, "new") then return "new" end
    if f.junk and Open(kind, "junk") then return "junk" end
    if f.quest and Open(kind, "quest") then return "quest" end
    local set = f.set and SetSection(kind, f)
    if set then return set end
    if f.tool and Open(kind, "tools") then return "tools" end
    if f.id == B.C.SOUL_SHARD and Open(kind, "soul") then return "soul" end
    local id = BY_CLASS[f.classID]
    if Open(kind, id) then return id end
    return "other"
end

local function Pinned(kind, f)
    local pin = Categories.PinOf(kind, f.id)
    return Open(kind, pin) and Categories.Exists(kind, pin) and pin or nil
end

function Categories.Of(kind, f)
    local checks = Current(kind).checks
    return Pinned(kind, f) or Checks.Take(checks, f) or BuiltIn(kind, f)
end

function Categories.Under(kind, f)
    local category = f.category
    f.category = nil
    local id = Categories.Of(kind, f)
    f.category = category
    return id
end

function Categories.Ahead(kind, f, id, at)
    local pin = Pinned(kind, f)
    if pin then return pin ~= id and pin or nil end
    return Checks.Ahead(Current(kind).checks, f, id, at)
end

function Categories.SetsChanged()
    states.bags.stale, states.bank.stale = true, true
end

S.OnChange(function(key)
    if key == BANK_VIEW then B.SplitTypes() end
    if key == BANK_VIEW or key == BANK_TYPES or key == SPLIT_SETS then states.bank.stale = true end
    if key == ORDER or key == HIDDEN or key == CUSTOM or key == NAMES or key == SPLIT_SETS or key == CHECKS or key == GROUPS
        or key == GROUP then
        states.bags.stale = true
    end
end)
