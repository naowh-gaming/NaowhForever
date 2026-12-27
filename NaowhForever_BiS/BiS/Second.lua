-- Second.lua: Second List, another list marked beside the one you use, such as your off spec's (B.Second).
local ns = _G.NaowhForever

local B = ns.BiS
local L, R = B.Lists, B.Rankings
local Items, Parts = ns.Shared.Items, ns.Shared.Parts
local St = ns.Shared.Style
local REPLACED = ns.Shared.Replaced

local OFF = "none"
local KEY, KEY_PARTS = "%d:%s", "^(%d+):(.+)$"
local ICON = "|TInterface\\Icons\\%s:0:0:0:%d:64:64:5:59:5:59|t"
local BAG_DROP = -1
local PLACE_DOT = St.PLACE_DOT
local TEXT_OFF = ns.L("None")

local second
local picks = {}
local icons = {}

local function Saved()
    local store = ns.AccountSettings().bisSecond
    return store and store[L.CharKey()]
end

local function IsUsed(id, key)
    local spec = L.CurrentSpec()
    return id == L.List().id and spec ~= nil and key == spec.key
end

local function Ranks(from)
    local ranks = {}
    for slot in pairs(Items.SLOT_NAME) do
        for rank, id in ipairs(B.Picks(from, slot, picks)) do
            id = REPLACED[id] or id
            if not ranks[id] or rank < ranks[id] then ranks[id] = rank end
        end
    end
    return ranks
end

local function Read()
    local saved = Saved()
    if not saved then return false end
    local id, key = saved.id, saved.spec
    if IsUsed(id, key) then id, key = saved.mainID, saved.mainSpec end
    local list, spec = L.Find(id), L.SpecOf(key)
    local slots, extra = L.PicksOn(id, key)
    if not (spec and slots) then return false end
    local found = { id = id, key = KEY:format(id, key), name = list.name, spec = spec, slots = slots, extra = extra }
    found.label = id == L.List().id and L.SpecShort(spec) or list.name
    found.ranks = Ranks(found)
    return found
end

local Second = {}
B.Second = Second

function Second.List()
    if not B.On() then return nil end
    if second == nil then second = Read() end
    return second or nil
end

function Second.Key(id, key)
    return KEY:format(id, key)
end

function Second.Comparing()
    return Second.List() ~= nil and Saved().compare == true
end

function Second.StopComparing()
    Saved().compare = nil
    L.Changed()
end

function Second.Rank(itemID)
    local list = Second.List()
    return list and itemID and list.ranks[itemID] or nil
end

function Second.Icon(key, drop)
    local at = icons[drop] or {}
    icons[drop] = at
    at[key] = at[key] or ICON:format(ns.BiSSpecIcons[key], -drop)
    return at[key]
end

function Second.BagMark(itemID)
    return Second.Rank(itemID) and Second.Icon(second.spec.key, BAG_DROP) or nil
end

function Second.Labels()
    local list = Second.List()
    if not list then return nil end
    local drop = Parts.TOOLTIP_DROP
    return Second.Icon(L.CurrentSpec().key, drop) .. " " .. L.List().name, Second.Icon(list.spec.key, drop) .. " " .. list.label
end

function ns.OnBisLists(itemID)
    return (ns.IsBisItem(itemID) or Second.Rank(itemID)) ~= nil
end

function ns.BisSecondChoices()
    local list = Second.List()
    local current = list and list.key or OFF
    local values, order = { [OFF] = TEXT_OFF }, { OFF }
    for _, l in ipairs(L.All()) do
        for _, spec in ipairs(R.ClassSpecs()) do
            local key = KEY:format(l.id, spec.key)
            local slots = not IsUsed(l.id, spec.key) and L.PicksOn(l.id, spec.key)
            if slots and (next(slots) or key == current) then
                values[key], order[#order + 1] = l.name .. PLACE_DOT .. L.SpecShort(spec), key
            end
        end
    end
    return values, order, current
end

local function Select(value, compare)
    local account = ns.AccountSettings()
    local id, key = value:match(KEY_PARTS)
    local saved = Saved()
    account.bisSecond = account.bisSecond or {}
    account.bisSecond[L.CharKey()] = id and { id = tonumber(id), spec = key, mainID = L.List().id,
        mainSpec = L.CurrentSpec().key, compare = compare or saved and saved.compare } or nil
    L.Changed()
end

function ns.SelectBisSecond(value)
    Select(value)
end

function Second.CompareWith(value)
    Select(value, true)
end

B.OnListChange(function()
    second = nil
    local saved = Saved()
    local spec = saved and L.CurrentSpec()
    if spec and spec.key == saved.mainSpec and not IsUsed(saved.id, saved.spec) then saved.mainID = L.List().id end
end)
