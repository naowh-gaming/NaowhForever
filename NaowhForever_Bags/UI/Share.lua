-- Share.lua: your own sections as a code to send, and a pasted code read as plain data and added beside yours (Bags.Share).
local ns = _G.NaowhForever

local B = ns.Bags
local C = B.C
local Categories, Groups, Splits, Rule = B.Categories, B.Groups, B.Splits, B.Rule
local Shared = ns.Shared
local Search = Shared.Search

local PREFIX, BODY = "NFBAGS1:", "^%s*NFBAGS1:(%S+)%s*$"
local VERSION = 1
local LIMITS = { maxChars = 40000, maxBytes = 131072, maxDepth = 4, maxValues = 2000 }
local MAX_SECTIONS, NAME_BYTES, RULE_BYTES = 200, 160, 4000
local NAMES_SHOWN = 6
local SLOT_ID = "#%s"
local TEXT_COPY = ns.L("Share Sections")
local TEXT_COPY_LINE = ns.L("Copy this code and send it. Others paste it with Import Sections in the More menu of their bags.")
local TEXT_PASTE = ns.L("Import Sections")
local TEXT_PASTE_LINE = ns.L("Paste a code someone sent you. It adds sections and never changes the ones you have.")
local TEXT_IMPORT, TEXT_CLOSE = ns.L("Import"), ns.L("Close")
local TEXT_BAD = ns.L("That isn't a whole sections code. Copy it again from start to end.")
local TEXT_TOO_MUCH = ns.L("That's too much for one code. Share fewer sections at a time.")
local TEXT_NEWER = ns.L("That code is from a newer Naowh Forever: update first.")
local TEXT_HAVE = ns.L("You already have every section in that code.")
local TEXT_ASK_ONE, TEXT_ASK = ns.L("Add the section %s?"), ns.L("Add %d sections: %s?")
local TEXT_MORE = ns.L("%s and %d more")
local TEXT_WORDS = ns.L("It was made in another language, so words in its rules may need changing.")

local Share = {}
B.Share = Share

local toID, toName

local function ReadNames()
    toID, toName = {}, {}
    local function Add(id, value)
        toName[id] = value
        toID[value] = toID[value] or id
    end
    for _, kind in ipairs(Rule.Types()) do
        Add(kind.id, kind.value)
        for _, sub in ipairs(kind.kinds) do
            Add(sub.id, sub.value)
            Add(sub.shortID, sub.short:lower())
        end
    end
    for _, slot in ipairs(C.SLOTS) do
        if _G[slot] and _G[slot] ~= "" then Add(SLOT_ID:format(slot:lower()), _G[slot]:lower()) end
    end
end

local function EachPart(node, fn)
    if #node == 0 then return fn(node) end
    for _, part in ipairs(node) do EachPart(part, fn) end
end

local function Readable(rule)
    local _, problem = Rule.Read(rule)
    if problem then return nil end
    return (Search.Parse(rule))
end

local function Swap(text, names)
    local node = Readable(text)
    if not node then return text, text ~= "" end
    local words = false
    EachPart(node, function(part)
        if part.kind ~= "any" and part.kind ~= "text" then return end
        local swapped = part.field ~= "name" and part.field ~= "tip" and part.field ~= "set" and names[part.value]
        if swapped then part.value = swapped else words = true end
    end)
    return Search.Write(node), words
end

local function Store(kind)
    return kind and B.Sections.For(kind) or Categories
end

function Share.Sections(kind, group)
    local ids = {}
    for _, section in ipairs(Store(kind).Ordered()) do
        if section.rule and (not group or Groups.Of(section.id) == group) then ids[#ids + 1] = section.id end
    end
    return ids
end

function Share.Code(kind, ids)
    if not toID then ReadNames() end
    local store, rows, groups, groupAt = Store(kind), {}, {}, {}
    for i, id in ipairs(ids) do
        local group = not kind and Groups.Of(id)
        if group and not groupAt[group] then
            groups[#groups + 1] = Groups.Name(group)
            groupAt[group] = #groups
        end
        rows[i] = { n = store.Name(id), r = (Swap(store.Rule(id), toID)), c = store.CheckAt(id), g = group and groupAt[group] or nil,
            p = not kind and Splits.Of(id) or nil }
    end
    return Shared.Encode.String(PREFIX, { v = VERSION, l = GetLocale(), s = rows, g = groups })
end

local function ReadName(value)
    local name = ns.PlainText(value, NAME_BYTES)
    name = name and strtrim(name)
    return name ~= "" and name or nil
end

local function ReadSection(row, groups)
    if type(row) ~= "table" then return nil end
    local name, rule = ReadName(row.n), row.r
    if not name or type(rule) ~= "string" or #rule > RULE_BYTES or rule:find("%c") then return nil end
    local text, words = Swap(rule, toName)
    return { name = name, rule = text, words = words, check = tonumber(row.c) or 1, group = ReadName(groups[row.g]),
        split = Splits.Is(row.p) and row.p or nil }
end

function Share.Read(text)
    local body = type(text) == "string" and text:match(BODY)
    local data = body and Shared.Decode.String(body, LIMITS)
    if type(data) ~= "table" or type(data.v) ~= "number" then return nil, TEXT_BAD end
    if data.v > VERSION then return nil, TEXT_NEWER end
    if type(data.s) ~= "table" or #data.s == 0 or #data.s > MAX_SECTIONS then return nil, TEXT_BAD end
    if not toID then ReadNames() end
    local sections, groups = {}, type(data.g) == "table" and data.g or {}
    for i, row in ipairs(data.s) do
        sections[i] = ReadSection(row, groups)
        if not sections[i] then return nil, TEXT_BAD end
        if sections[i].words and data.l ~= GetLocale() then sections.words = true end
    end
    return sections
end

local function Plain(rule)
    local node = Readable(rule)
    return node and Search.Write(node) or rule
end

function Share.Missing(kind, sections)
    local have, missing = {}, { words = sections.words }
    for _, section in ipairs(Store(kind).Ordered()) do
        if section.rule then have[section.name .. "\n" .. Plain(section.rule)] = true end
    end
    for _, section in ipairs(sections) do
        if not have[section.name .. "\n" .. Plain(section.rule)] then missing[#missing + 1] = section end
    end
    return missing
end

local function GroupNamed(name)
    for _, group in ipairs(Groups.List()) do
        if group.name == name then return group.id end
    end
    return Groups.New(name)
end

function Share.Add(kind, sections)
    local store, byCheck = Store(kind), {}
    for i = 1, #sections do
        local section = sections[kind and i or #sections + 1 - i]
        section.id = store.Add(section.name, section.rule)
        if section.rule ~= "" then byCheck[#byCheck + 1] = section end
    end
    for i, section in ipairs(sections) do section.at = i end
    table.sort(byCheck, function(a, b)
        if a.check ~= b.check then return a.check < b.check end
        return a.at < b.at
    end)
    for i, section in ipairs(byCheck) do store.SetCheck(section.id, i) end
    if kind then return end
    for _, section in ipairs(sections) do
        if section.group then Categories.SetGroup(section.id, GroupNamed(section.group)) end
        if section.split then Splits.Set(section.id, section.split) end
    end
end

local function Names(sections)
    local names = {}
    for i = 1, math.min(#sections, NAMES_SHOWN) do names[i] = sections[i].name end
    local text = table.concat(names, ", ")
    return #sections > NAMES_SHOWN and TEXT_MORE:format(text, #sections - NAMES_SHOWN) or text
end

function Share.Copy(kind, ids)
    local shown, code = {}, Share.Code(kind, ids)
    if not Share.Read(code) then return ns.Print(TEXT_TOO_MUCH) end
    for i, id in ipairs(ids) do shown[i] = { name = Store(kind).Name(id) } end
    Shared.Parts.CodeModal({ title = TEXT_COPY, line = TEXT_COPY_LINE, code = code, copy = true,
        summary = Names(shown), closeText = TEXT_CLOSE })
end

local function Import(kind, text)
    local sections, problem = Share.Read(text)
    if not sections then return ns.Print(problem) end
    local missing = Share.Missing(kind, sections)
    if #missing == 0 then return ns.Print(TEXT_HAVE) end
    local ask = #missing == 1 and TEXT_ASK_ONE:format(missing[1].name) or TEXT_ASK:format(#missing, Names(missing))
    if missing.words then ask = ask .. "\n" .. TEXT_WORDS end
    ns.Confirm(ask, function() Share.Add(kind, missing) end, nil, TEXT_IMPORT, ns.L("Cancel"))
end

function Share.Paste(kind)
    Shared.Parts.CodeModal({ title = TEXT_PASTE, line = TEXT_PASTE_LINE, acceptText = TEXT_IMPORT, maxLetters = LIMITS.maxChars,
        onAccept = function(text) Import(kind, text) end })
end
