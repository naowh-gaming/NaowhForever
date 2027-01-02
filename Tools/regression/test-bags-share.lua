-- Loads the Bags module's section sharing (NaowhForever_Bags/UI/Share.lua) with its real rules, the real search, and
-- the real encoder and decoder on the embedded libraries, and checks: a code made on one profile adds the same
-- sections, in the same order, checked in the same order, in their groups and splits, beside the ones already there;
-- a rule's item types and slots arrive in the reader's own language, and words that can't are pointed out; sections
-- you already have are left out; By Bag sections share the same way; and a cut, foreign, newer or crafted code adds
-- nothing. Run from the repo root: lua Tools/regression/test-bags-share.lua
strmatch = string.match
dofile("Libs/LibStub/LibStub.lua")
dofile("Libs/LibDeflate/LibDeflate.lua")
dofile("Libs/LibSerialize/LibSerialize.lua")
local PlainText = dofile("Tools/regression/plain_text.lua")()
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end

local ENGLISH = { locale = "enUS", classes = { [0] = "Consumable", [4] = "Armor", [7] = "Trade Goods" },
    kinds = { ["0:1"] = "Potion", ["7:9"] = "Herb", ["7:5"] = "Cloth", ["4:1"] = "Cloth" },
    slots = { INVTYPE_CHEST = "Chest", INVTYPE_HEAD = "Head" } }
local GERMAN = { locale = "deDE", classes = { [0] = "Verbrauchbar", [4] = "Ruestung", [7] = "Handwerkswaren" },
    kinds = { ["0:1"] = "Trank", ["7:9"] = "Kraeuter", ["7:5"] = "Stoff", ["4:1"] = "Stoff" },
    slots = { INVTYPE_CHEST = "Brust", INVTYPE_HEAD = "Kopf" } }

-- One player's client: their language, their saved settings.
local function Client(language)
    local values, listeners, said, asked, modal = {}, {}, {}, {}, {}
    local ns = {
        L = function(s) return s end,
        AccountSettings = function() return {} end,
        PlainText = PlainText,
        Print = function(text) said[#said + 1] = text end,
        Confirm = function(text, yes) asked[#asked + 1] = { text = text, yes = yes } end,
        FEATURES = { bags = {} },
        UI = { ModuleSettings = function(_, defaults)
            local S = {}
            function S.Get(k) if values[k] == nil then return defaults[k] end return values[k] end
            function S.Raw(k) return values[k] end
            function S.DB() return values end
            function S.Set(k, v) values[k] = v for _, fn in ipairs(listeners) do fn(k, v) end end
            function S.OnChange(fn) listeners[#listeners + 1] = fn end
            return S
        end },
        Shared = { Bags = {}, Style = {}, Parts = { CodeModal = function(opts) modal.opts = opts end } },
    }
    local globals = { NaowhForever = ns }
    for slot, name in pairs(language.slots) do globals[slot] = name end
    local env = setmetatable({
        _G = globals,
        wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
        strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end,
        GetLocale = function() return language.locale end,
        C_Container = {},
        C_Item = { GetItemClassInfo = function(id) return language.classes[id] end,
            GetItemSubClassInfo = function(id, sub) return language.kinds[id .. ":" .. sub] end },
        Enum = { BagIndex = setmetatable({}, { __index = function() return 0 end }),
            ItemClass = { Consumable = 0, Container = 1, Weapon = 2, Armor = 4, Reagent = 5, Projectile = 6,
                Tradegoods = 7, Recipe = 9, Quiver = 11, Questitem = 12, Key = 13, Miscellaneous = 15 } },
    }, { __index = _G })
    local function Load(path)
        local chunk = assert(loadfile(path))
        setfenv(chunk, env)
        chunk()
    end
    for _, path in ipairs({ "Shared/Encode.lua", "Shared/Decode.lua", "Shared/Game/Search.lua", "NaowhForever_Bags/Bags.lua",
        "NaowhForever_Bags/Constants.lua", "Shared/Game/Bags.lua" }) do Load(path) end
    ns.Bags.Items = { SetNames = function() return {} end }
    for _, file in ipairs({ "Rules/Lock", "Rules/Checks", "Rules/Groups", "Rules/Splits", "Rules/Categories", "Rules/Sections",
        "Rules/Rule", "UI/Share" }) do Load("NaowhForever_Bags/" .. file .. ".lua") end
    return { B = ns.Bags, ns = ns, values = values, said = said, asked = asked, modal = modal }
end

local me = Client(ENGLISH)
local Cat, Share = me.B.Categories, me.B.Share
Check("nothing of your own, nothing to share", #Share.Sections(Cat) == 0)
local plain = Cat.Add("Leftovers", "type:trade")
local herbs = Cat.Add("Herbs", 'type="trade goods > herb"')
local chests = Cat.Add("Chests & Heads", 'slot=chest | slot=head & ilvl:20-40')
Cat.Add("My Things", 'name:naowh | cloth & price>1g')
Cat.SetCheck(plain, 1)
Cat.NewGroup("Mats", herbs)
Cat.SetGroup(plain, me.B.Groups.Of(herbs))
me.B.Splits.Set(chests, "quality")
local ids = Share.Sections(Cat)
Check("every section you made", #ids == 4)
Check("or only a group's", #Share.Sections(Cat, me.B.Groups.Of(herbs)) == 2)
local code = Share.Code(Cat, ids)
Check("a code is one plain word", code:find("^NFBAGS1:%S+$") ~= nil)

Share.Copy(Cat, ids)
Check("Copy shows it with what is in it", me.modal.opts.copy and me.modal.opts.code == code
    and me.modal.opts.summary:find("Herbs", 1, true))
Share.Paste(Cat)
me.modal.opts.onAccept(code)
Check("your own code has nothing new for you", #me.asked == 0 and me.said[1]:find("already have", 1, true))

local friend = Client(ENGLISH)
local theirs = friend.B.Categories.Add("Food", "type:consumable")
friend.B.Share.Paste(friend.B.Categories)
friend.modal.opts.onAccept("  " .. code .. "\n")
local ask = friend.asked[1]
Check("they are asked first, by name", ask and ask.text:find("Add 4 sections", 1, true) and ask.text:find("Herbs", 1, true)
    and not ask.text:find("another language", 1, true) and #friend.B.Share.Sections(friend.B.Categories) == 1)
ask.yes()
local FCat = friend.B.Categories
local function Named(cat, name)
    for i, section in ipairs(cat.Ordered()) do
        if section.name == name and section.rule then return section.id, i end
    end
end
local names, theirNames = {}, {}
for _, id in ipairs(ids) do names[#names + 1] = Cat.Name(id) end
for _, id in ipairs(friend.B.Share.Sections(friend.B.Categories)) do theirNames[#theirNames + 1] = FCat.Name(id) end
Check("the sections arrive in the order they show, above theirs",
    table.concat(theirNames, ",") == table.concat(names, ",") .. ",Food")
Check("with their rules", FCat.Rule(Named(FCat, "Herbs")) == 'type="trade goods > herb"'
    and FCat.Rule(Named(FCat, "Chests & Heads")) == 'slot="chest" | (slot="head" & ilvl:20-40)')
Check("checked in the same order, before theirs", FCat.CheckAt((Named(FCat, "Leftovers"))) == 1
    and FCat.CheckAt(theirs) == 5)
local group = friend.B.Groups.Of((Named(FCat, "Herbs")))
Check("in the same group", group and friend.B.Groups.Name(group) == "Mats"
    and friend.B.Groups.Of((Named(FCat, "Leftovers"))) == group and #friend.B.Groups.List() == 1)
Check("and split the same way", friend.B.Splits.Of((Named(FCat, "Chests & Heads"))) == "quality")
friend.B.Share.Paste(friend.B.Categories)
friend.modal.opts.onAccept(code)
Check("a second paste adds nothing", #friend.asked == 1 and #friend.B.Share.Sections(friend.B.Categories) == 5)

local german = Client(GERMAN)
german.B.Share.Paste(german.B.Categories)
german.modal.opts.onAccept(code)
Check("another language is told its words may need changing", german.asked[1].text:find("another language", 1, true))
german.asked[1].yes()
local GCat = german.B.Categories
Check("types and slots are in the reader's language", GCat.Rule((Named(GCat, "Herbs"))) == 'type="handwerkswaren > kraeuter"'
    and GCat.Rule((Named(GCat, "Chests & Heads"))) == 'slot="brust" | (slot="kopf" & ilvl:20-40)')
Check("so is a type typed as a plain word, and a name stays", GCat.Rule((Named(GCat, "My Things")))
    == 'name:"naowh" | (stoff & price>1g)')
Check("and it takes the reader's items", GCat.Of({ id = 1, type = "handwerkswaren", subtype = "kraeuter", classID = 7 })
    == (Named(GCat, "Herbs")))
local onlyTypes = Share.Read(Share.Code(Cat, { herbs }))
Check("a code with no words says nothing about them", #onlyTypes == 1 and not german.B.Share.Read(Share.Code(Cat, { herbs })).words)

local bagged = me.B.Sections.Add("bags", "Potions", "type:potion")
me.B.Sections.Add("bags", "Second", "price>1s")
local bagCode = Share.Code(me.B.Sections.For("bags"), Share.Sections(me.B.Sections.For("bags")))
friend.B.Share.Paste(friend.B.Sections.For("bank"))
friend.modal.opts.onAccept(bagCode)
friend.asked[2].yes()
local bank = friend.B.Sections.Ordered("bank")
Check("By Bag sections go into the window you paste them in", #bank == 2 and bank[1].name == "Potions" and bank[2].name == "Second"
    and #friend.B.Sections.Ordered("bags") == 0 and me.B.Sections.CheckAt("bags", bagged) == 1
    and friend.B.Sections.CheckAt("bank", bank[1].id) == 1)
friend.B.Share.Paste(friend.B.Categories)
friend.modal.opts.onAccept(bagCode)
Check("or into By Type", friend.asked[3].text:find("Potions", 1, true))

local Encode = me.ns.Shared.Encode
local before = #friend.B.Share.Sections(friend.B.Categories)
local function Bad(label, text)
    local asked, said = #friend.asked, #friend.said
    friend.modal.opts.onAccept(text)
    Check(label, #friend.asked == asked and #friend.said == said + 1 and #friend.B.Share.Sections(friend.B.Categories) == before)
end
friend.B.Share.Paste(friend.B.Categories)
Bad("a cut code", code:sub(1, #code - 6))
Bad("some other text", "hello")
Bad("another kind of code", "NFPROFILE1:" .. code:sub(9))
Bad("a newer code", Encode.String("NFBAGS1:", { v = 2, s = { { n = "A", r = "" } } }))
Check("which says so", friend.said[#friend.said]:find("newer", 1, true))
Bad("no sections", Encode.String("NFBAGS1:", { v = 1, s = {} }))
Bad("a section with no name", Encode.String("NFBAGS1:", { v = 1, s = { { n = "  ", r = "junk" } } }))
Bad("a rule that isn't text", Encode.String("NFBAGS1:", { v = 1, s = { { n = "A", r = { 1 } } } }))
Bad("a rule past the limit", Encode.String("NFBAGS1:", { v = 1, s = { { n = "A", r = ("x"):rep(4001) } } }))
Bad("a rule with a line break", Encode.String("NFBAGS1:", { v = 1, s = { { n = "A", r = "a\nb" } } }))
local many = {}
for i = 1, 201 do many[i] = { n = "S" .. i, r = "x" .. i } end
Bad("too many sections", Encode.String("NFBAGS1:", { v = 1, s = many }))

local crafted = friend.B.Share.Read(Encode.String("NFBAGS1:", { v = 1, l = "enUS", g = { "|cffff0000G|r" },
    s = { { n = "|TInterface\\x:0|t", r = "type=\"#99999:4\" & ((((boe", c = 1, g = 1, p = "Of" },
        { n = "B", r = "ivl>3", c = 900, g = 7, p = "kind" } } }))
Check("a crafted name is shown as text", crafted[1].name:find("^||T") and crafted[1].group:find("^||c"))
Check("an unknown type, split or group is dropped", crafted[1].split == nil and crafted[1].rule:find("#99999:4", 1, true)
    and crafted[2].group == nil and crafted[2].split == "kind")
friend.B.Share.Add(FCat, crafted)
Check("and a rule it can't read holds nothing", FCat.Of({ id = 5, name = "x", type = "consumable", classID = 0 }) == theirs)

local writer, reader = Client(ENGLISH), Client(ENGLISH)
local long = ("\208\182"):rep(990)
writer.B.Categories.Add("Typo", "gear & ilvll>40")
writer.B.Categories.Add("Gear", "gear")
writer.B.Categories.Add("Long", "name:" .. long)
local odd = writer.B.Share.Code(writer.B.Categories, writer.B.Share.Sections(writer.B.Categories))
reader.B.Categories.Add("Typo", "gear")
reader.B.Share.Paste(reader.B.Categories)
reader.modal.opts.onAccept(odd)
reader.asked[1].yes()
local RCat = reader.B.Categories
Check("a rule with a term it can't read is not the same rule without it", reader.asked[1].text:find("Add 3 sections", 1, true))
local typo = RCat.Ordered()[3]
RCat.SetCheck(typo.id, 1)
Check("and arrives as it was, still holding nothing", typo.name == "Typo" and typo.rule == "gear & ilvll>40"
    and RCat.Of({ id = 6, name = "axe", type = "weapon", gear = true, classID = 2 }) ~= typo.id)
Check("the longest rule the editor takes arrives whole, in any alphabet", RCat.Ordered()[1].rule:find(long, 1, true))
for i = 1, 200 do writer.B.Categories.Add("More " .. i, "junk") end
writer.B.Share.Copy(writer.B.Categories, writer.B.Share.Sections(writer.B.Categories))
Check("more than a code can carry is said up front, not to whoever pastes it", writer.modal.opts == nil
    and writer.said[1]:find("too much for one code", 1, true))

print(("PASS bags share: %d checks"):format(checks))
