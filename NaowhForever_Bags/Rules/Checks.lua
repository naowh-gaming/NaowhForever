-- Checks.lua: the order your sections' rules are checked in, kept apart from the order the sections show in (Bags.Checks).
local ns = _G.NaowhForever

local B = ns.Bags

local LAST = math.huge

local Checks = {}
B.Checks = Checks

function Checks.Read(sections, saved, hidden)
    local all, rules, place, shown = {}, {}, {}, {}
    for i, id in ipairs(type(saved) == "table" and saved or {}) do place[id] = i end
    for i, section in ipairs(sections) do all[i], shown[section.id] = section, i end
    table.sort(all, function(a, b)
        local x, y = place[a.id] or LAST, place[b.id] or LAST
        if x ~= y then return x < y end
        return shown[a.id] < shown[b.id]
    end)
    for _, section in ipairs(all) do
        local test = not (hidden and hidden[section.id]) and ns.Shared.Search.Matcher(section.rule)
        if test then rules[#rules + 1] = { id = section.id, test = test } end
    end
    return { all = all, rules = rules }
end

function Checks.Take(checks, f)
    local rules = checks.rules
    for i = 1, #rules do
        if rules[i].test(f) then return rules[i].id end
    end
end

function Checks.Ahead(checks, f, id, at)
    local n = 0
    for _, rule in ipairs(checks.rules) do
        if rule.id ~= id then
            n = n + 1
            if n >= at then return nil end
            if rule.test(f) then return rule.id end
        end
    end
end

function Checks.Others(checks, id)
    local ids = {}
    for _, rule in ipairs(checks.rules) do
        if rule.id ~= id then ids[#ids + 1] = rule.id end
    end
    return ids
end

function Checks.At(checks, id)
    local others = {}
    for _, other in ipairs(Checks.Others(checks, id)) do others[other] = true end
    local at = 1
    for _, section in ipairs(checks.all) do
        if section.id == id then return at end
        if others[section.id] then at = at + 1 end
    end
    return at
end

function Checks.Ids(checks)
    local ids = {}
    for i, section in ipairs(checks.all) do ids[i] = section.id end
    return ids
end

function Checks.Put(checks, id, at)
    local before = Checks.Others(checks, id)[at]
    local ids, placed = {}, false
    for _, section in ipairs(checks.all) do
        if section.id == before then ids[#ids + 1], placed = id, true end
        if section.id ~= id then ids[#ids + 1] = section.id end
    end
    if not placed then ids[#ids + 1] = id end
    return ids
end
