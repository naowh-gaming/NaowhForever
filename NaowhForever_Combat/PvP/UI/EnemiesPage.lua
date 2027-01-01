-- EnemiesPage.lua: the Nearby Enemies card on the PvP/Nearby Enemies settings page.
local ns = _G.NaowhForever

local P = ns.PvP
local S = P.Settings
local Enemies = P.Enemies
local Settings = ns.Shared.Settings

local MENU_HEIGHT = 320
local TEXT_LIST = ns.L("Kill on Sight List")
local TEXT_CLEAR = ns.L("Clear")
local TEXT_EMPTY = ns.L("No one is on your Kill on Sight list")
local TEXT_CLEAR_ASK = ns.L("Clear your Kill on Sight list (%d)?")

local function HasKills()
    return Enemies.KillCount() > 0
end

local function AskClear()
    ns.Confirm(TEXT_CLEAR_ASK:format(Enemies.KillCount()), Enemies.ClearKills)
end

local function Toggle(enemy)
    Enemies.SetKill(enemy, not Enemies.IsKill(enemy))
end

local function ListMenu(_, root)
    root:SetScrollMode(MENU_HEIGHT)
    root:CreateTitle(TEXT_LIST)
    for _, enemy in ipairs(Enemies.KillList()) do
        root:CreateCheckbox(enemy.name, Enemies.IsKill, Toggle, enemy)
    end
    root:CreateDivider()
    root:CreateButton(TEXT_CLEAR, AskClear)
end

local function OpenList()
    ns.ContextMenu(UIParent, ListMenu)
end

if P.OLD_COPY then return end

Settings.Page("PvP/Nearby Enemies", S):Card({
    id = "nearbyEnemies", name = "Nearby Enemies", order = 10, switch = "nearbyEnemies",
    help = "Enemy players seen on their nameplates around you, in a small list with Kill on Sight alerts.",
    rows = {
        { key = "enemiesAlert", label = "Alert on New Enemies", toggle = true,
          help = "Pings and flashes the game's icon when an enemy player first shows up." },
        { key = "enemiesKillAlert", label = "Kill on Sight Alert", toggle = true,
          help = "A raid warning and a line in chat when someone on your Kill on Sight list shows up." },
        { label = "Kill on Sight List", buttonText = "Edit List", button = OpenList, needs = HasKills, why = TEXT_EMPTY,
          help = "Shows everyone on the list; click a name to take it off. Right-click a name in the Nearby Enemies list to add it." },
    },
})
