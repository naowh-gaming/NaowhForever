-- PatchNotes.lua: the Patch Notes page, each release's notes (ReleaseNotes.lua) as a card, newest first.
local ns = _G.NaowhForever

local TITLE_MAX = 60
local SUPPORTERS_SHOWN = ns.FEATURE_BADGES == ns.BADGES_LIVE
local TEXT_CHANGES = ns.L("%d changes")
local TEXT_LATEST = ns.L("Latest, ")

local page = ns.Shared.Settings.Page("Patch Notes")

local function Line(text)
    local head, rest = text:match("^([^:]+):%s+(.+)$")
    if not head or #head > TITLE_MAX then return { text = text } end
    local title, where = head:match("^(.-)%s*%((.+)%)$")
    return { title = title or head, where = where, text = rest }
end

local function Lines(release)
    local lines, count = {}, 0
    for _, line in ipairs(release.lines) do
        if type(line) == "table" and line.group then
            lines[#lines + 1] = line
        elseif type(line) == "string" or SUPPORTERS_SHOWN then
            lines[#lines + 1] = Line(line.supporters or line)
            count = count + 1
        end
    end
    return lines, count
end

for i, release in ipairs(ns.RELEASE_NOTES) do
    local lines, count = Lines(release)
    page:Info({ id = release.title, name = release.title, open = i == 1, lines = lines,
        summary = (i == 1 and TEXT_LATEST or "") .. TEXT_CHANGES:format(count) })
end
