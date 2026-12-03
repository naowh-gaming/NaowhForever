-- Run with Lua 5.1 from the repository root: a recipe's description in the Detail pane (UI/Detail.lua).
-- The pane shows the made item's Use: text, as the item's own tooltip does, because the recipe's text
-- can be wrong: Instant Poison IV's recipe says 1,800 charges (its 30 minutes in seconds), the item 130.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local f = assert(io.open("NaowhForever_Professions/UI/Detail.lua", "rb"))
local detail = f:read("*a"):gsub("\r\n", "\n"); f:close()

local body = assert(detail:match("(local function UseText%(output%).-\nend\n)"), "UseText is in Detail.lua")

local ITEM_SPELLS = { [8926] = 11340, [2459] = 6613, [5512] = 99999 }
local SPELL_TEXT = {
    [11340] = "Coats a weapon with poison that lasts for 30 minutes. 130 charges.",
    [6613] = "",
}
local loads, renders = {}, 0
local env = {
    pcall = pcall,
    requestedText = {},
    C_Item = { GetItemSpell = function(item)
        local spell = ITEM_SPELLS[item]
        if spell then return "Use", spell end
    end },
    C_Spell = {
        GetSpellDescription = function(spell) return SPELL_TEXT[spell] end,
        DoesSpellExist = function(spell) return SPELL_TEXT[spell] ~= nil end,
    },
    Spell = { CreateFromSpellID = function(_, spell)
        return { ContinueOnSpellLoad = function(_, fn) loads[#loads + 1] = { spell = spell, fn = fn } end }
    end },
    win = { IsShown = function() return true end },
    Detail = { Render = function() renders = renders + 1 end },
}
local chunk = assert(loadstring(body .. "\nreturn UseText"))
setfenv(chunk, env)
local UseText = chunk()

check("Instant Poison IV shows the item's 130 charges", UseText(8926):find("130 charges", 1, true))
check("an item with no Use: spell keeps the recipe's text", UseText(4306) == nil)
check("a recipe that makes no item keeps its own text", UseText(nil) == nil)
check("loaded text asks for no load", #loads == 0)

check("a Use: spell whose text has not loaded keeps the recipe's text for now", UseText(2459) == nil)
check("the unloaded text is asked for", #loads == 1 and loads[1].spell == 6613)
UseText(2459)
check("the text is asked for only once", #loads == 1)
SPELL_TEXT[6613] = "Use: text that has now loaded."
loads[1].fn()
check("the pane redraws when the text loads", renders == 1)
check("the redraw shows the item's text", UseText(2459) == SPELL_TEXT[6613])
check("a Use: spell the client does not know keeps the recipe's text", UseText(5512) == nil and #loads == 1)


-- The charges: the item's tooltip has them on their own line ("130 Charges"); the spell text the recipe and
-- the item's Use: share says 1,800, so they are taken from that line.
local head = assert(detail:match("(local CHARGES_FORMAT.-\nlocal CHARGE_WORDS = {}\nfor .-\nend\n)"), "the charge constants")
local charged = assert(detail:match("(local function ChargesIn%(text%).-\nend\n\nlocal function Charged%(desc, output%).-\nend\n)"),
    "ItemCharges and Charged")
local TIPS = {
    [8926] = { "Instant Poison IV", "Use: Coats a weapon with poison that lasts for 30 minutes. 1,800 charges.",
        "130 Charges" },
    [3775] = { "Crippling Poison", "Use: Coats a weapon with poison that lasts for 30 minutes.", "60 Charges" },
    [2459] = { "Swiftness Potion", "Use: Increases run speed by 50% for 15 sec." },
    [4306] = {},
    [6950] = { "Instant Poison VI", "Use: Coats a weapon with poison that lasts for 30 minutes. 160 charges." },
}
local itemLoads, rendered = {}, 0
local cenv = {
    pcall = pcall, ipairs = ipairs, type = type, select = select, issecretvalue = function() return false end,
    requestedItem = {},
    C_TooltipInfo = { GetItemByID = function(id)
        local lines = {}
        for i, text in ipairs(TIPS[id] or {}) do lines[i] = { leftText = text } end
        return { lines = lines }
    end },
    Item = { CreateFromItemID = function(_, id)
        return { ContinueOnItemLoad = function(_, fn) itemLoads[#itemLoads + 1] = { id = id, fn = fn } end }
    end },
    win = { IsShown = function() return true end },
    Detail = { Render = function() rendered = rendered + 1 end },
}
cenv.string = string
local cchunk = assert(loadstring(head:gsub("ITEM_SPELL_CHARGES", "\"%%d |4Charge:Charges;\"", 1) .. charged
    .. "\nreturn Charged"))
setfenv(cchunk, setmetatable(cenv, { __index = _G }))
local Charged = cchunk()

local RECIPE = "Coats a weapon with poison that lasts for 30 minutes. Each strike has a 20% chance of poisoning the "
    .. "enemy which instantly inflicts 45 to 57 Nature damage. 1,800 charges."
check("Instant Poison IV: 1,800 charges becomes the item's 130",
    Charged(RECIPE, 8926) == RECIPE:gsub("1,800 charges", "130 charges"))
check("nothing else in the text changes", Charged(RECIPE, 8926):find("45 to 57", 1, true)
    and Charged(RECIPE, 8926):find("30 minutes", 1, true))
check("a text naming no charges gets the tooltip's line",
    Charged("Coats a weapon with poison that lasts for 30 minutes.", 3775)
    == "Coats a weapon with poison that lasts for 30 minutes.\n60 Charges")
check("an item without charges keeps its text", Charged("Increases run speed.", 2459) == "Increases run speed.")
check("an item the tooltip has no lines for yet keeps the text", Charged(RECIPE, 4306) == RECIPE)
check("and is asked for once", #itemLoads == 1 and itemLoads[1].id == 4306)
Charged(RECIPE, 4306)
check("only once", #itemLoads == 1)
TIPS[4306] = { "Loaded", "Use: Something. 1,800 charges.", "5 Charges" }
itemLoads[1].fn()
check("the pane redraws when it loads", rendered == 1)
check("then shows its charges", Charged(RECIPE, 4306):find("5 charges.", 1, true))
check("charges inside the tooltip's Use: line are used too",
    Charged(RECIPE, 6950):find("160 charges.", 1, true) and not Charged(RECIPE, 6950):find("1,800", 1, true))
check("no item made: the text is kept", Charged(RECIPE, nil) == RECIPE)
check("the description goes through Charged",
    detail:find("lines[1] = Charged(desc ~= \"\" and UseText(output) or desc, output)", 1, true))

print(checks .. " profession use text checks passed")
