-- Names.lua: quest titles and creature and object names in the game client's language (Completo.Names).
local ns = _G.NaowhForever

local ENGLISH = { enUS = true, enGB = true }

local N = {}
ns.Completo.Names = N

local client = GetLocale and GetLocale() or "enUS"
N.localized = not ENGLISH[client]

local lowerTitle, lowerName = {}, {}

local function Lower(text)
    return ns.Lower and ns.Lower(text) or text:lower()
end
N.Lower = Lower

local function Translation()
    local data = ns.CompletoQuestData.Localized
    return data and data.locale == client and data or nil
end

function N.Quest(id)
    if not N.localized then return nil end
    local data = Translation()
    local title = data and data.Quests and data.Quests[id]
    if title then return title end
    title = C_QuestLog.GetTitleForQuestID(id)
    if title and title ~= "" then return title end
end

function N.Name(english)
    if not (N.localized and english) then return nil end
    local data = Translation()
    return data and data.Names and data.Names[english] or nil
end

function N.QuestLower(id)
    local text = lowerTitle[id]
    if text then return text end
    local title = N.Quest(id)
    if not title then return nil end
    text = Lower(title)
    lowerTitle[id] = text
    return text
end

function N.NameLower(english)
    local text = lowerName[english]
    if text ~= nil then return text or nil end
    local name = N.Name(english)
    text = name and Lower(name) or false
    lowerName[english] = text
    return text or nil
end
