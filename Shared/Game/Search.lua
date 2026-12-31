-- Search.lua: the item search language: text read into terms, written back out, and turned into a test an item's facts pass or fail (Shared.Search).
local ns = _G.NaowhForever

local OR, NOT, OPEN, CLOSE, QUOTE = "|", "!", "(", ")", '"'
local ESCAPED_OR = "||"
local JOINS = { ["and"] = " & ", ["or"] = " | " }
local GAP, OR_GAP = "^[%s&]+", "^[%s&|]+"
local WORD = "^[^%s&|()\"]+"
local KEYED = "^(%a+)%s*([<>=:]=?)%s*"
local UNKNOWN_KEY = "^%a+%s*[<>=]"
local NEEDS_QUOTES = "[%s&|()<>=:!]"
local WITHIN = "^(.-)%s*>%s*(.+)$"
local LOOSE = "bracket"
local COPPER = { g = 10000, s = 100, c = 1 }
local LINE_BREAK = "\n"

local QUALITY = {
    poor = 0, grey = 0, gray = 0, common = 1, white = 1, uncommon = 2, green = 2, rare = 3, blue = 3,
    epic = 4, purple = 4, legendary = 5, orange = 5,
}
local QUALITY_WORDS = { [0] = "poor", "common", "uncommon", "rare", "epic", "legendary" }
local FLAGS = {
    boe = "boe", soulbound = "bound", bound = "bound", quest = "quest", junk = "junk", new = "new",
    gear = "gear", equipment = "gear", locked = "locked", bis = "bis", tool = "tool", tools = "tool",
    set = "set", sets = "set", newlook = "look", upgrade = "upgrade",
}
local FLAG_WORDS = { boe = "boe", bound = "soulbound", quest = "quest", junk = "junk", new = "new", gear = "gear",
    locked = "locked", bis = "bis", tool = "tool", set = "set", look = "newlook",
    upgrade = "upgrade" }
local NUMBERS = { ilvl = "ilvl", level = "level", lvl = "level", count = "count", id = "id" }
local MONEY = { price = "price", value = "price" }
local TEXTS = { name = "name", type = "type", slot = "slot", set = "set", tip = "tip", tooltip = "tip" }
local SIGNS = { [":"] = "=", [":="] = "=", ["=="] = "=", ["="] = "=", [">"] = ">", ["<"] = "<", [">="] = ">=",
    ["<="] = "<=" }
local COMPARERS = {
    [">"] = function(a, b) return a > b end, ["<"] = function(a, b) return a < b end,
    ["="] = function(a, b) return a == b end,
    [">="] = function(a, b) return a >= b end, ["<="] = function(a, b) return a <= b end,
}
local TEXT_FIELDS = { "name", "type", "subtype", "slot", "category", "set" }

local cache, tips, derived = {}, {}, {}
local source, at, problems
local Either, Build, Write

local Search = {}
ns.Shared.Search = Search

local function Trim(text)
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function Take(pattern)
    local first, last = source:find(pattern, at)
    if not first then return nil end
    at = last + 1
    return source:sub(first, last)
end

local function Peek()
    return source:sub(at, at)
end

local function Quoted()
    if Peek() ~= QUOTE then return nil end
    local stop = source:find(QUOTE, at + 1, true) or #source + 1
    local text = source:sub(at + 1, stop - 1)
    at = stop + 1
    return text
end

local function Problem(code, text)
    problems[#problems + 1] = { code = code, text = Trim(text) }
end

local function Whole()
    return tonumber(Take("^%d+"))
end

local function Money()
    local copper
    while true do
        local n, unit = source:match("^%s*(%d+)([gsc])", at)
        if not n then return copper end
        copper = (copper or 0) + tonumber(n) * COPPER[unit]
        Take("^%s*%d+[gsc]")
    end
end

local function Amount(kind, field, sign, Read, start)
    local value, high = Read(), nil
    if value and sign == "=" and Take("^%s*%-%s*") then
        high = Read()
        if not high then value = nil end
    end
    local rest = Take(WORD)
    if not value or rest then
        Problem(kind, source:sub(start, at - 1))
        return nil
    end
    if high then return { kind = kind, field = field, sign = "-", value = math.min(value, high), high = math.max(value, high) } end
    return { kind = kind, field = field, sign = sign, value = value }
end

local function Grade(sign, start)
    local word = Take(WORD)
    local value = QUALITY[word] or tonumber(word)
    if not (value and QUALITY_WORDS[value]) then
        Problem("quality", source:sub(start, at - 1))
        return nil
    end
    return { kind = "quality", sign = sign, value = value }
end

local function Text(field, sign, start)
    local value = Quoted() or Take(WORD)
    if not value or value == "" or sign ~= ":" and sign ~= "=" then
        Problem("text", source:sub(start, at - 1))
        return nil
    end
    return { kind = "text", field = field, sign = sign, value = value }
end

local function Keyed()
    local start = at
    local key, sign = source:match(KEYED, at)
    if not key then return nil end
    local number, money, text = NUMBERS[key], MONEY[key], TEXTS[key]
    if number or money or text or key == "quality" then
        Take(KEYED)
        if number then return Amount("number", number, SIGNS[sign], Whole, start) end
        if money then return Amount("money", money, SIGNS[sign], Money, start) end
        if text then return Text(text, sign == ":" and ":" or SIGNS[sign], start) end
        return Grade(SIGNS[sign], start)
    end
    if not source:find(UNKNOWN_KEY, at) then return nil end
    Take(KEYED)
    Take(WORD)
    Problem("key", source:sub(start, at - 1))
end

local function Term()
    local quoted = Quoted()
    if quoted then return quoted ~= "" and { kind = "any", value = quoted } or nil end
    local start = at
    local keyed = Keyed()
    if keyed or at > start then return keyed end
    local word = Take(WORD)
    if QUALITY[word] then return { kind = "quality", sign = "=", value = QUALITY[word] } end
    if FLAGS[word] then return { kind = "flag", field = FLAGS[word] } end
    return { kind = "any", value = word }
end

local function One()
    local negate = false
    while Take("^!%s*") do negate = not negate end
    local mark = Peek()
    if mark == "" or mark == OR or mark == CLOSE or mark == "&" then return nil end
    local node
    if mark == OPEN then
        at = at + 1
        node = Either()
        if Peek() == CLOSE then at = at + 1 else Problem("bracket", OPEN) end
    else
        node = Term()
    end
    if negate and node then return { kind = "not", node } end
    return node
end

local function Both()
    local list = { kind = "and" }
    while true do
        Take(GAP)
        local mark = Peek()
        if mark == "" or mark == OR or mark == CLOSE then break end
        list[#list + 1] = One()
    end
    return #list > 1 and list or list[1]
end

function Either()
    local list = { kind = "or" }
    while true do
        list[#list + 1] = Both()
        if not Take(OR_GAP) then break end
    end
    return #list > 1 and list or list[1]
end

local function Clean(text)
    return Trim((text or ""):lower():gsub(ESCAPED_OR, OR))
end

function Search.Parse(text)
    source, at, problems = Clean(text), 1, {}
    local node = Either()
    while at <= #source do
        Take("^%)")
        local more = Either()
        if more then node = node and { kind = "and", node, more } or more end
    end
    return node, problems
end

local function TipText(f)
    if not f.link then return nil end
    if tips[f.link] then return tips[f.link] end
    local data = f.complete and C_TooltipInfo.GetHyperlink(f.link)
    if not data then return nil end
    local lines = {}
    for _, line in ipairs(data.lines) do
        if line.leftText then lines[#lines + 1] = line.leftText:lower() end
        if line.rightText then lines[#lines + 1] = line.rightText:lower() end
    end
    tips[f.link] = table.concat(lines, LINE_BREAK)
    return tips[f.link]
end

local function Has(text, value)
    return text ~= nil and text:find(value, 1, true) ~= nil
end

local function Is(text, value)
    return text == value
end

local function TypeTest(value, Same)
    local outer, inner = value:match(WITHIN)
    if outer then return function(f) return Same(f.type, outer) and Same(f.subtype, inner) end end
    return function(f) return Same(f.type, value) or Same(f.subtype, value) end
end

local function InSet(value)
    local line = LINE_BREAK .. value .. LINE_BREAK
    return function(f) return f.set ~= nil and Has(LINE_BREAK .. f.set .. LINE_BREAK, line) end
end

local BUILD = {
    any = function(node)
        local value = node.value
        return function(f)
            for i = 1, #TEXT_FIELDS do
                if Has(f[TEXT_FIELDS[i]], value) then return true end
            end
            return false
        end
    end,
    text = function(node)
        local field, value, Same = node.field, node.value, node.sign == "=" and Is or Has
        if field == "type" then return TypeTest(value, Same) end
        if field == "set" and Same == Is then return InSet(value) end
        if field == "tip" then return function(f) return Has(TipText(f), value) end end
        return function(f) return Same(f[field], value) end
    end,
    quality = function(node)
        local compare, value = COMPARERS[node.sign], node.value
        return function(f) return f.quality ~= nil and compare(f.quality, value) end
    end,
    flag = function(node)
        local field = node.field
        local Work = derived[field]
        if Work then return function(f) return Work(f) ~= nil end end
        return function(f) return f[field] and true or false end
    end,
    number = function(node)
        local field, value, high = node.field, node.value, node.high
        if high then return function(f) return f[field] ~= nil and f[field] >= value and f[field] <= high end end
        local compare = COMPARERS[node.sign]
        return function(f) return f[field] ~= nil and compare(f[field], value) end
    end,
    ["not"] = function(node)
        local test = Build(node[1])
        return function(f) return not test(f) end
    end,
    ["and"] = function(node)
        local tests = {}
        for i, part in ipairs(node) do tests[i] = Build(part) end
        return function(f)
            for i = 1, #tests do
                if not tests[i](f) then return false end
            end
            return true
        end
    end,
    ["or"] = function(node)
        local tests = {}
        for i, part in ipairs(node) do tests[i] = Build(part) end
        return function(f)
            for i = 1, #tests do
                if tests[i](f) then return true end
            end
            return false
        end
    end,
}

function BUILD.money(node)
    local test = BUILD.number(node)
    return function(f) return (f.price or 0) > 0 and test(f) end
end

function Build(node)
    return BUILD[node.kind](node)
end

local function Nothing()
    return false
end

function Search.TipsChanged()
    wipe(tips)
end

function Search.Derive(field, Work)
    derived[field] = Work
end

function Search.Test(node)
    return Build(node)
end

function Search.Matcher(text)
    text = Clean(text)
    if text == "" then return nil end
    local matcher = cache[text]
    if matcher == nil then
        local node, wrong = Search.Parse(text)
        matcher = node and Build(node) or false
        for _, problem in ipairs(wrong) do
            if problem.code ~= LOOSE then matcher = Nothing end
        end
        cache[text] = matcher
    end
    return matcher or nil
end

local function Value(text, plain)
    text = text:gsub(QUOTE, "")
    if plain and not text:find(NEEDS_QUOTES) and not QUALITY[text] and not FLAGS[text] then return text end
    return QUOTE .. text .. QUOTE
end

function Search.Coins(copper)
    local out = ""
    for _, unit in ipairs({ "g", "s", "c" }) do
        local n = math.floor(copper / COPPER[unit])
        copper = copper - n * COPPER[unit]
        if n > 0 then out = out .. n .. unit end
    end
    return out ~= "" and out or "0c"
end

local function Measured(node, Show)
    if node.high then return ("%s:%s-%s"):format(node.field, Show(node.value), Show(node.high)) end
    return node.field .. node.sign .. Show(node.value)
end

local WRITE = {
    any = function(node) return Value(node.value, true) end,
    text = function(node) return node.field .. node.sign .. Value(node.value) end,
    quality = function(node)
        local word = QUALITY_WORDS[node.value]
        return node.sign == "=" and word or "quality" .. node.sign .. word
    end,
    flag = function(node) return FLAG_WORDS[node.field] end,
    number = function(node) return Measured(node, tostring) end,
    money = function(node) return Measured(node, Search.Coins) end,
}

local function Part(node)
    local text = Write(node)
    return #node > 1 and OPEN .. text .. CLOSE or text
end

function Write(node)
    if node.kind == "not" then return NOT .. Part(node[1]) end
    local join = JOINS[node.kind]
    if not join then return WRITE[node.kind](node) end
    local out = {}
    for i, part in ipairs(node) do out[i] = Part(part) end
    return table.concat(out, join)
end

function Search.Write(node)
    return node and Write(node) or ""
end
