-- Run with Lua 5.1 from the repository root: Forget a Character on the Profiles page (ns.ForgetCharacter in
-- Core/Core.lua) removes the character from the profile records and from every account store keyed by its
-- "Name-Realm" or its GUID, and from the Alts roster, and leaves every other character alone.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local core = assert(io.open("Core/Core.lua", "rb")):read("*a"):gsub("\r\n", "\n")
local first = assert(core:find("function ns.ForgetCharacter", 1, true))
local last = assert(core:find("function ns.MarkSeen", first, true))

local GONE, KEPT, ME = "Xxawdqwd Ashfall-Realm 7", "Kreyn-Realm 7", "Die Dudu-Realm 3"
local GONE_GUID, KEPT_GUID = "Player-7-0000AAAA", "Player-7-0000BBBB"

local sv = {
    charActive = { [GONE] = "Raid", [KEPT] = "Raid", [ME] = "Default" },
    charSeen = { [GONE] = 1, [KEPT] = 2 },
    charGuid = { [GONE] = GONE_GUID, [KEPT] = KEPT_GUID },
    charAsk = { [GONE] = true },
    account = {
        characters = { [GONE_GUID] = { name = "Xxawdqwd Ashfall" }, [KEPT_GUID] = { name = "Kreyn" } },
        profLinks = { [GONE_GUID] = {}, [KEPT_GUID] = {} },
        bisActive = { [GONE] = 3, [KEPT] = 4 },
        alts = {
            ["Realm 7-Horde"] = { ["Xxawdqwd Ashfall"] = { level = 10 } },
            ["Realm 7-Alliance"] = { ["Xxawdqwd Ashfall"] = {}, Kreyn = {} },
            ["Realm 3-Horde"] = { ["Xxawdqwd Ashfall"] = {} },
        },
        scrapItems = { [6948] = true },
        windowScale = 100,
    },
}

local ns = { AccountSettings = function() return sv.account end }
local chunk = assert(loadstring(core:sub(first, last - 1)))
setfenv(chunk, setmetatable({ ns = ns, DB = function() return sv end }, { __index = _G }))
chunk()

ns.ForgetCharacter(GONE)
check("gone from the profile records", sv.charActive[GONE] == nil and sv.charSeen[GONE] == nil
    and sv.charGuid[GONE] == nil and sv.charAsk[GONE] == nil)
check("gone from stores keyed by GUID", sv.account.characters[GONE_GUID] == nil and sv.account.profLinks[GONE_GUID] == nil)
check("gone from stores keyed by name", sv.account.bisActive[GONE] == nil)
check("gone from the Alts roster on its realm, an emptied realm dropped",
    sv.account.alts["Realm 7-Horde"] == nil and sv.account.alts["Realm 7-Alliance"]["Xxawdqwd Ashfall"] == nil)
check("a same name on another realm is kept", sv.account.alts["Realm 3-Horde"]["Xxawdqwd Ashfall"] ~= nil)
check("every other character kept", sv.charActive[KEPT] == "Raid" and sv.charActive[ME] == "Default"
    and sv.charGuid[KEPT] == KEPT_GUID and sv.account.characters[KEPT_GUID] and sv.account.profLinks[KEPT_GUID]
    and sv.account.bisActive[KEPT] == 4 and sv.account.alts["Realm 7-Alliance"].Kreyn)
check("other account data untouched", sv.account.scrapItems[6948] and sv.account.windowScale == 100)

sv.charGuid[KEPT] = nil
ns.ForgetCharacter(KEPT)
check("a character with no GUID recorded is still forgotten by name",
    sv.charActive[KEPT] == nil and sv.account.bisActive[KEPT] == nil and sv.account.alts["Realm 7-Alliance"] == nil)
check("its GUID data stays, as nothing links it", sv.account.characters[KEPT_GUID] ~= nil)

print(checks .. " forget-character checks passed")
