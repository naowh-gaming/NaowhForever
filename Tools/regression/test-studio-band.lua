-- Run with Lua 5.1 from the repository root: a settings card's pinned preview. While the stage
-- follows the scroll on the Forever skin, a solid band fills the strip its tabs sit in, so the
-- settings scrolling under it do not show around the tabs (issue #400).
local function Read(path)
    local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close(); return s
end
local harness = Read("Tools/regression/test-forever-skin.lua")
local head = assert(harness:match("^(.-)%-%- Naowh: nothing"))
local Load, New = assert(loadstring(head .. "\nreturn Load, New"))()
local ns = Load({}, {}, {}, { "Shared/Settings/Studio.lua" })
local Settings = ns.Shared.Settings
local checks = 0
local function Check(ok, text) assert(ok, text); checks = checks + 1 end

local scroll = New("ScrollFrame")
local viewTop = 800
function scroll:GetTop() return viewTop end
local row = Settings.kinds.studio.New(New("Frame"))
local rowTop = 700
function row:GetTop() return rowTop end
row.scroll, row.natural, row.stageH, row.top, row.cardBottom = scroll, 34, 300, 0, 900

local function Pinned(tabsAbove, top)
    row.tabsAbove, row.offset, rowTop = tabsAbove, nil, top
    Settings.PinStudio(row)
    return row.band
end

local band = Pinned(22, 700)
Check(not band:IsShown(), "the band stays hidden while the stage sits at its own place in the card")
band = Pinned(22, 1000)
Check(row.offset > row.natural, "the stage follows the scroll")
Check(band:IsShown() and band.h == 22, "a band as tall as the tabs fills the strip above the pinned stage")
Check(band.mouse == true, "the band takes the clicks meant for settings under it")
Check(band.level < row.stage.level, "the band sits under the stage and its tabs")
band = Pinned(0, 1000)
Check(not band:IsShown(), "without tabs above the stage there is no band")

print(("test-studio-band: %d checks passed"):format(checks))
