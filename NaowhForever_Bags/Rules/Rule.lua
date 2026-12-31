-- Rule.lua: a section's search rule as conditions picked from lists: read from its text, written back, put in words, and tried on your items (Bags.Rule).
local ns = _G.NaowhForever

local GetContainerNumSlots = C_Container.GetContainerNumSlots
local GetItemClassInfo = C_Item.GetItemClassInfo
local GetItemSubClassInfo = C_Item.GetItemSubClassInfo

local B = ns.Bags
local Class = Enum.ItemClass
local Search = ns.Shared.Search

local MAX_CONDITIONS = 6
local WITHIN = "%s > %s"
local TYPE_ID, KIND_ID, SHORT_ID = "#%d", "#%d:%d", "#%d.%d"
local BAR, ESCAPED_BAR = "|", "||"
local BEST, WORST = 5, 0
local ALL, ANY, NONE = "all", "any", "none"
local JOINS = { [ALL] = "and", [ANY] = "or" }
local OPPOSITE = { has = "hasnt", is = "isnt" }
local NOT_QUOTES = '[^"]'
local PLAIN = { hasnt = "has", isnt = "is" }

local TEXT_LINE = "%s %s %s"
local TEXT_BETWEEN = ns.L("%s and %s")
local HEADINGS = {
    [ALL] = ns.L("Takes items that fit all of these:"),
    [ANY] = ns.L("Takes items that fit any of these:"),
    [NONE] = ns.L("Takes items that fit none of these:"),
}
local TEXT_OWN = ns.L("Takes items that fit this rule:")
local PROBLEMS = {
    key = ns.L("%s isn't something a rule can look at."),
    number = ns.L("%s needs a number."),
    money = ns.L("%s needs a price with its coin, such as 50s or 1g."),
    quality = ns.L("%s needs a quality, such as rare."),
    text = ns.L("%s needs a word after a colon."),
}

local HOWS = {
    has = ns.L("contains"), hasnt = ns.L("doesn't contain"), is = ns.L("is"), isnt = ns.L("isn't"),
    min = ns.L("is at least"), max = ns.L("is at most"), over = ns.L("is more than"), under = ns.L("is less than"),
    between = ns.L("is between"),
}
local SIGNS = { has = ":", is = "=", min = ">=", max = "<=", over = ">", under = "<", between = "-" }
local HOW_OF = {}
for how, sign in pairs(SIGNS) do HOW_OF[sign] = how end

local WORDS, PICK, EITHER = { "has", "hasnt" }, { "is", "isnt" }, { "is", "isnt", "has", "hasnt" }
local AMOUNT = { "min", "max", "between", "is", "isnt" }
local PRICE = { "over", "under", "between", "min", "max" }
local FIELDS = {
    { id = "type", text = ns.L("Type"), hows = EITHER },
    { id = "name", text = ns.L("Name"), hows = { "has", "hasnt", "is", "isnt" } },
    { id = "quality", text = ns.L("Quality"), hows = { "is", "isnt", "min", "max" } },
    { id = "flag", text = ns.L("Item"), hows = PICK },
    { id = "ilvl", text = ns.L("Item Level"), hows = AMOUNT, number = true },
    { id = "level", text = ns.L("Required Level"), hows = AMOUNT, number = true },
    { id = "price", text = ns.L("Vendor Price"), hows = PRICE, money = true },
    { id = "count", text = ns.L("Stack Size"), hows = AMOUNT, number = true },
    { id = "slot", text = ns.L("Equipment Slot"), hows = EITHER },
    { id = "set", text = ns.L("Gear Set"), hows = EITHER },
    { id = "tip", text = ns.L("Tooltip"), hows = WORDS },
    { id = "any", text = ns.L("Any Text"), hows = WORDS },
    { id = "id", text = ns.L("Item ID"), hows = PICK, number = true },
}
local FLAGS = {
    { "boe", ns.L("Bind on Equip") }, { "bound", ns.L("Soulbound") }, { "gear", ns.L("Equipment") },
    { "set", ns.L("In a Gear Set") }, { "bis", ns.L("On Your BiS List") }, { "upgrade", ns.L("An Upgrade") }, { "quest", ns.L("A Quest Item") },
    { "tool", ns.L("A Tool") }, { "look", ns.L("A Look You Don't Have") }, { "locked", ns.L("Protected") }, { "junk", ns.L("Junk") }, { "new", ns.L("New") },
}
local KINDS = {
    { Class.Weapon, 0, 1, 4, 5, 7, 8, 15, 13, 6, 10, 2, 18, 3, 16, 19, 20 },
    { Class.Armor, 1, 2, 3, 4, 6, 7, 8, 9, 0 },
    { Class.Consumable, 1, 2, 3, 4, 5, 7, 6, 0, 14, 8 },
    { Class.Tradegoods, 5, 6, 7, 8, 9, 10, 12, 1, 11 },
    { Class.Recipe, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9 },
    { Class.Container, 0, 1, 2, 3, 6, 7, 11 },
    { Class.Quiver, 2, 3 }, { Class.Projectile, 2, 3 }, { Class.Questitem }, { Class.Key }, { Class.Reagent },
    { Class.Miscellaneous, 2, 5, 0, 1, 3, 4 },
}
local EXAMPLE_KINDS = { { Class.Consumable, 1 }, { Class.Consumable, 5 }, { Class.Consumable, 7 },
    { Class.Tradegoods, 9 }, { Class.Tradegoods, 7 }, { Class.Tradegoods, 5 }, { Class.Tradegoods, 6 },
    { Class.Tradegoods, 8 }, { Class.Tradegoods, 12 } }
local EXAMPLES = {
    { name = ns.L("Bind on Equip Gear"), text = "gear & boe" },
    { name = ns.L("Gear to Vendor"), text = "gear & soulbound & !set & !bis & !tool & quality<=uncommon" },
    { name = ns.L("Soulbound, Not an Upgrade"), text = "gear & soulbound & !upgrade & !set & !bis & !tool" },
    { name = ns.L("Worth Over 1 Gold"), text = "price>1g" },
    { name = ns.L("Looks to Collect"), text = "newlook" },
}
local SHARDS = { name = ns.L("Soul Shards"), text = "id=" .. B.C.SOUL_SHARD }

local byID = {}
for _, field in ipairs(FIELDS) do byID[field.id] = field end
local types, examples

local Rule = { FIELDS = FIELDS, HOWS = HOWS, MAX = MAX_CONDITIONS }
B.Rule = Rule

function Rule.Field(id)
    return byID[id]
end

function Rule.Show(text)
    return (text:gsub("||", BAR):gsub("|", ESCAPED_BAR))
end

function Rule.Types()
    if types then return types end
    types = {}
    for _, kind in ipairs(KINDS) do
        local name = GetItemClassInfo(kind[1])
        if name and name ~= "" then
            local entry = { id = TYPE_ID:format(kind[1]), value = name:lower(), text = name, kinds = {} }
            for i = 2, #kind do
                local sub = GetItemSubClassInfo(kind[1], kind[i])
                if sub and sub ~= "" then
                    local text = WITHIN:format(name, sub)
                    entry.kinds[#entry.kinds + 1] = { id = KIND_ID:format(kind[1], kind[i]), value = text:lower(), text = text,
                        short = sub, shortID = SHORT_ID:format(kind[1], kind[i]) }
                end
            end
            types[#types + 1] = entry
        end
    end
    return types
end

local function Listed(pairsOf)
    local values, order = {}, {}
    for _, entry in ipairs(pairsOf) do
        if not values[entry[1]] then order[#order + 1] = entry[1] end
        values[entry[1]] = entry[2]
    end
    return values, order
end

local CHOICES = {
    flag = function() return Listed(FLAGS) end,
    quality = function()
        local list = {}
        for value = WORST, BEST do list[#list + 1] = { value, _G["ITEM_QUALITY" .. value .. "_DESC"] } end
        return Listed(list)
    end,
    slot = function()
        local list = {}
        for _, name in ipairs(B.C.SLOTS) do
            if _G[name] and _G[name] ~= "" then list[#list + 1] = { _G[name]:lower(), _G[name] } end
        end
        return Listed(list)
    end,
    set = function()
        local list = {}
        for _, name in ipairs(B.Items.SetNames()) do list[#list + 1] = { name:lower(), name } end
        return Listed(list)
    end,
    type = function()
        local list = {}
        for _, entry in ipairs(Rule.Types()) do
            list[#list + 1] = { entry.value, entry.text }
            for _, kind in ipairs(entry.kinds) do list[#list + 1] = { kind.value, kind.text } end
        end
        return Listed(list)
    end,
}

function Rule.Input(condition)
    local field = byID[condition.field]
    if field.number then return "number" end
    if field.money then return "money" end
    if CHOICES[field.id] and condition.how ~= "has" and condition.how ~= "hasnt" then return "choice" end
    return "text"
end

function Rule.Choices(id)
    return CHOICES[id]()
end

function Rule.New(id)
    return { field = id, how = byID[id].hows[1] }
end

function Rule.SetHow(condition, how)
    local before = Rule.Input(condition)
    condition.how = how
    if Rule.Input(condition) ~= before then condition.value = nil end
    if how ~= "between" then condition.high = nil end
end

local function Node(condition)
    local id, how, value = condition.field, condition.how, condition.value
    if value == nil or not tostring(value):find(NOT_QUOTES) or (how == "between" and not condition.high) then return nil end
    local field, sign = byID[id], SIGNS[PLAIN[how] or how]
    local node
    if id == "any" then
        node = { kind = "any", value = value:lower() }
    elseif id == "flag" then
        node = { kind = "flag", field = value }
    elseif id == "quality" then
        node = { kind = "quality", sign = sign, value = value }
    elseif field.number or field.money then
        local low, high = value, condition.high
        if high and high < low then low, high = high, low end
        node = { kind = field.money and "money" or "number", field = id, sign = sign, value = low, high = high }
    else
        node = { kind = "text", field = id, sign = sign, value = value:lower() }
    end
    return PLAIN[how] and { kind = "not", node } or node
end

local STEPS = { [">"] = { "min", 1 }, ["<"] = { "max", -1 } }

local function Condition(node)
    local negate = node.kind == "not"
    if negate then node = node[1] end
    local id, how, value = node.field, HOW_OF[node.sign], node.value
    if node.kind == "any" then
        id, how = "any", "has"
    elseif node.kind == "flag" then
        id, how, value = "flag", "is", node.field
    elseif node.kind == "quality" then
        id = "quality"
    end
    if not (id and byID[id]) then return nil end
    local step = not byID[id].money and STEPS[node.sign]
    if step then how, value = step[1], value + step[2] end
    if step and value < 0 or id == "quality" and value > BEST then return nil end
    if negate then how = OPPOSITE[how] end
    for _, known in ipairs(byID[id].hows) do
        if known == how then return { field = id, how = how, value = value, high = node.high } end
    end
end

local function Conditions(match, nodes)
    if #nodes > MAX_CONDITIONS then return nil end
    local draft = { match = match }
    for i, node in ipairs(nodes) do
        draft[i] = Condition(node)
        if not draft[i] then return nil end
    end
    return draft
end

function Rule.Read(text)
    local node, wrong = Search.Parse(text)
    for _, problem in ipairs(wrong) do
        if PROBLEMS[problem.code] then return nil, PROBLEMS[problem.code]:format(Rule.Show(problem.text)) end
    end
    if not node then return { match = ALL } end
    if node.kind == "and" then return Conditions(ALL, node) end
    if node.kind == "or" then return Conditions(ANY, node) end
    if node.kind == "not" and node[1].kind == "or" then return Conditions(NONE, node[1]) end
    return Conditions(ALL, { node }) or node.kind == "not" and Conditions(NONE, node) or nil
end

function Rule.Write(draft)
    local nodes = { kind = JOINS[draft.match] or "or" }
    for _, condition in ipairs(draft) do nodes[#nodes + 1] = Node(condition) end
    if #nodes == 0 then return "" end
    local node = #nodes > 1 and nodes or nodes[1]
    if draft.match == NONE then node = node.kind == "not" and node[1] or { kind = "not", node } end
    return Search.Write(node)
end

local function ValueText(condition, id)
    local field, value = byID[id], condition.value
    if field.money then return Search.Coins(value) end
    if Rule.Input(condition) == "choice" then return Rule.Choices(id)[value] or value end
    return tostring(value)
end

local function Line(condition)
    local id = condition.field
    local value = ValueText(condition, id)
    if condition.high then
        value = TEXT_BETWEEN:format(value, ValueText({ field = id, how = condition.how, value = condition.high }, id))
    end
    return TEXT_LINE:format(byID[id].text, HOWS[condition.how], value)
end

function Rule.Lines(text)
    local draft, problem = Rule.Read(text)
    if problem then return problem, {} end
    if not draft then return TEXT_OWN, { Rule.Show(text) } end
    if #draft == 0 then return nil end
    local lines = {}
    for i, condition in ipairs(draft) do lines[i] = Line(condition) end
    return HEADINGS[draft.match], lines
end

function Rule.Examples()
    if examples then return examples end
    examples = {}
    for _, kind in ipairs(EXAMPLE_KINDS) do
        local name, sub = GetItemClassInfo(kind[1]), GetItemSubClassInfo(kind[1], kind[2])
        if name and sub and sub ~= "" then
            local node = { kind = "text", field = "type", sign = "=", value = WITHIN:format(name, sub):lower() }
            examples[#examples + 1] = { name = sub, text = Search.Write(node) }
        end
    end
    for _, example in ipairs(EXAMPLES) do examples[#examples + 1] = example end
    if select(2, UnitClass("player")) == "WARLOCK" then examples[#examples + 1] = SHARDS end
    return examples
end

function Rule.Try(text, draft, bags, store, id, at)
    local found = { stacks = 0, items = {}, ahead = {}, counts = {} }
    local test, tests, seen = Search.Matcher(text), {}, {}
    for i, condition in ipairs(draft or {}) do
        local node = Node(condition)
        tests[i], found.counts[i] = node and Search.Test(node), node and 0
    end
    for _, bag in ipairs(bags) do
        for slot = 1, GetContainerNumSlots(bag) do
            local f = B.Items.Facts(bag, slot)
            if f then
                local category = f.category
                f.category = nil
                for i, one in pairs(tests) do
                    if one(f) then found.counts[i] = found.counts[i] + 1 end
                end
                if test and test(f) then
                    found.stacks = found.stacks + 1
                    local other = store.Ahead(f, id, at)
                    local item = seen[f.id]
                    if not item then
                        item = { id = f.id, link = f.link, quality = f.quality, count = 0, other = other }
                        seen[f.id], found.items[#found.items + 1] = item, item
                    end
                    item.count = item.count + f.count
                    if other then
                        if not found.ahead[other] then found.ahead[#found.ahead + 1] = other end
                        found.ahead[other] = (found.ahead[other] or 0) + 1
                    end
                end
                f.category = category
            end
        end
    end
    return found
end
