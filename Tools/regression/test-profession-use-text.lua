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

check("the description uses the item's text when the recipe has one",
    detail:find("lines[1] = desc ~= \"\" and UseText(output) or desc", 1, true))

print(checks .. " profession use text checks passed")
