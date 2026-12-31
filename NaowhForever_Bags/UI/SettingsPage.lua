-- SettingsPage.lua: the Bags module's settings page, declared as cards.
local ns = _G.NaowhForever
local B = ns.Bags
local S = B.Settings

local Settings = ns.Shared and ns.Shared.Settings
if not Settings then return end

local OFF = ns.L("Turn on Bags")
local NOT_GROUPED = ns.L("Turn on Group by Type")
local NO_QOL = ns.L("Turn on Quality of Life")
local NO_MASQUE = ns.L("Install Masque to use its skins")
local NO_BANK_VIEW = ns.L("Turn on Separate From Your Bags")
local NO_BAG_MARKS = ns.L("Turn on the BiS List's Bag Marks")
local TEXT_OPEN = "Open Bags"
local TEXT_STEPPED = ns.L("Stepping aside for %s")
local TEXT_STEPPED_DETAIL = ns.L("Turn it off to use the Bags window.")
local TEXT_OFF = ns.L("Bags is off")
local TEXT_OFF_DETAIL = ns.L("Turn it on to use the Bags window.")
local TEXT_ON = ns.L("Opens on your bag keys")
local TEXT_ON_DETAIL = ns.L("Your bags and bank in one style, searchable and grouped by type.")
local TEXT_COLUMNS = ns.L("%d columns")
local GOLD_POSITION = { { bottom = "Bottom Right", header = "Header" }, { "bottom", "header" } }
local BAR_MODES = { { always = "Always", hover = "Mouseover", hidden = "Collapsed" }, { "always", "hover", "hidden" } }
local TEXT_RANGE = { 8, 18, 1 }
local NEW_KEEPS = { { close = "Until You Close Your Bags", ten = "10 More Minutes", hour = "An Hour", clear = "Until You Clear Them" },
    { "close", "ten", "hour", "clear" } }
local LAYOUTS = { { flow = "Flow", columns = "Columns", rows = "Rows" }, { "flow", "columns", "rows" } }
local SORTERS = { { nf = "NF", blizzard = "The Game's" }, { "nf", "blizzard" } }
local MARK_CORNERS = { { TOPLEFT = "Top Left", LEFT = "Left", BOTTOMLEFT = "Bottom Left", TOPRIGHT = "Top Right",
    RIGHT = "Right", BOTTOMRIGHT = "Bottom Right" },
    { "TOPLEFT", "LEFT", "BOTTOMLEFT", "TOPRIGHT", "RIGHT", "BOTTOMRIGHT" } }
local ORDERS = { { type = "Type", quality = "Quality", ilvl = "Item Level", name = "Name", value = "Value" },
    { "type", "quality", "ilvl", "name", "value" } }

local function Follows(key, themed)
    return function()
        local c = themed()
        return c.r, c.g, c.b, 1
    end, function(r, g, b) S.Set(key, { r = r, g = g, b = b }) end
end
local GetGold, SetGold = Follows("goldColor", B.Themes.Gold)
local GetCategory, SetCategory = Follows("categoryColor", B.Themes.Header)

local function OfBank(key, own)
    return function() return B.ViewSetting("bank", key) end, function(value) S.Set(own, value) end
end
local GetBankGroups, SetBankGroups = OfBank("categories", "bankCategories")
local GetBankColumns, SetBankColumns = OfBank("columns", "bankColumns")
local GetBankLayout, SetBankLayout = OfBank("layout", "bankLayout")

local function Enabled()
    return B.On()
end

local function Grouped()
    return B.On() and (S.Get("categories") or B.ViewSetting("bank", "categories"))
end

local function HasMasque()
    return B.On() and C_AddOns.IsAddOnLoaded("Masque")
end

local function WhyNoMasque()
    return B.On() and NO_MASQUE or OFF
end

local function BankApart()
    return B.On() and S.Get("bankView")
end

local function WhyNotApart()
    return B.On() and NO_BANK_VIEW or OFF
end

local function CountsReady()
    return ns.AltList ~= nil and ns.QoLSettings.Get("enabled") == true
end

local function BagMarks()
    return B.On() and ns.BiS ~= nil and ns.BiS.On() and ns.QoLSettings.Get("bisBagMarks") == true
end

local function WhyNoBagMarks()
    return B.On() and NO_BAG_MARKS or OFF
end

local function WhyNotGrouped()
    return B.On() and NOT_GROUPED or OFF
end

local function ShowsNew()
    return not B.Categories.Hidden("new")
end

local function SetShowsNew(on)
    B.Categories.SetHidden("new", not on)
end

local function Headline()
    local other = B.Other()
    if other then return TEXT_STEPPED:format(other) end
    if not S.Get("enabled") then return TEXT_OFF end
    return TEXT_ON
end

local function Detail()
    if B.Other() then return TEXT_STEPPED_DETAIL end
    if not S.Get("enabled") then return TEXT_OFF_DETAIL end
    return TEXT_ON_DETAIL
end

local function Summary()
    return TEXT_COLUMNS:format(S.Get("columns"))
end

local page = Settings.Page("Bags/Settings", S)

page:Window({
    text = TEXT_OPEN,
    open = function() ns.ToggleBagsWindow() end,
    headline = Headline,
    detail = Detail,
})

page:Card({
    id = "window", name = "Bag Window", order = 10,
    help = "How the bag and bank windows are laid out.",
    summary = Summary,
    rows = {
        { key = "categories", label = "Group by Type", toggle = true, needs = Enabled, why = OFF,
          help = "Drag section titles to reorder them or right-click one to add a section or edit its rule." },
        { key = "splitSets", label = "Separate Gear Sets", toggle = true, needs = Grouped, why = WhyNotGrouped,
          help = "Gives each of your equipment sets its own section." },
        { key = "holdPlaces", label = "Hold Places", toggle = true, needs = Grouped, why = WhyNotGrouped,
          help = "An item you sell or use leaves a gap until you close your bags, so your next click can't hit the wrong one." },
        { key = "catHidden", field = "new", label = "Show New Section", toggle = true, get = ShowsNew, set = SetShowsNew,
          needs = Grouped, why = WhyNotGrouped, help = "Turn it off to put what you pick up straight into its usual section." },
        { key = "newKeep", label = "Keep New Items", choice = NEW_KEEPS, needs = Enabled, why = OFF,
          help = "How long items stay new once you've seen them. Clear beside New ends it early." },
        { key = "newKinds", label = "Only New Kinds", toggle = true, needs = Enabled, why = OFF,
          help = "More of an item you already carry, such as a soul shard, stays out of New; gear always counts." },
        { key = "columns", label = "Columns", slider = { B.C.MIN_COLUMNS, B.C.MAX_COLUMNS, 1 }, needs = Enabled, why = OFF,
          help = "Sets how many slots fit in a row." },
        { key = "barMode", label = "Bag Bar", choice = BAR_MODES, needs = Enabled, why = OFF,
          help = "Use the arrow or free count to toggle the bags, or choose Mouseover to open them on hover." },
        { key = "goldPosition", label = "Gold Position", choice = GOLD_POSITION, needs = Enabled, why = OFF },
        { key = "mainFree", label = "Main Bags Only", toggle = true, needs = Enabled, why = OFF,
          help = "Exclude the reagent bag from the folded Empty count and free space on the bag button." },
        { key = "ammoBag", label = "Show Ammo Bag", toggle = true, needs = Enabled, why = OFF,
          help = "Shows your quiver or ammo pouch below your bags when they are in one grid." },
        { key = "soulBag", label = "Show Soul Bag", toggle = true, needs = Enabled, why = OFF,
          help = "Shows your soul bag below your bags when they are in one grid." },
        { key = "reagentSection", label = "Show Reagent Bag", toggle = true, needs = Enabled, why = OFF,
          help = "Shows your reagent bag below your bags when they are in one grid." },
        { key = "keyringSection", label = "Show Keyring Button", toggle = true, needs = Enabled, why = OFF,
          help = "Adds a keyring button to the bag bar that opens your keys beside the window." },
        { key = "bank", label = "Use for the Bank", toggle = true, needs = Enabled, why = OFF,
          help = "Shows your bank in the same style when you visit a banker." },
        { key = "guildBank", label = "Use for the Guild Bank", toggle = true, needs = Enabled, why = OFF,
          help = "Shows your guild bank in the same style, with search, the money log and a tab sort." },
        { key = "altCounts", label = "Alt Item Counts", toggle = true, store = ns.QoLSettings, needs = CountsReady, why = NO_QOL,
          help = "Item tooltips show which of your characters and guild banks hold the item, and how many." },
        { key = "quickActions", label = "Quick Actions", toggle = true, needs = Enabled, why = OFF,
          help = "Adds a button that disenchants, comprehends or picks the lock of the next item with each click." },
        { key = "withCharacter", label = "Open With Character Window", toggle = true, needs = Enabled, why = OFF,
          help = "Your bags open and close with your character window." },
        { label = "Search Your Bags", binding = "NAOWHFOREVER_BAGSEARCH", needs = Enabled, why = OFF,
          help = "Opens your bags with the search box ready to type in." },
        { key = "dock", label = "Dock Bag Space", toggle = true, needs = Enabled, why = OFF,
          help = "Bag Space sits against the bag window while it is open." },
    },
})

page:Card({
    id = "bankView", name = "Bank View", order = 11,
    rows = {
        { key = "bankView", label = "Separate From Your Bags", toggle = true, needs = Enabled, why = OFF,
          help = "Your bank gets its own view and By Type button, following your bags until you change it." },
        { key = "bankCategories", label = "Group by Type", toggle = true, needs = BankApart, why = WhyNotApart,
          get = GetBankGroups, set = SetBankGroups },
        { key = "bankColumns", label = "Columns", slider = { B.C.MIN_COLUMNS, B.C.MAX_COLUMNS, 1 }, needs = BankApart,
          why = WhyNotApart, get = GetBankColumns, set = SetBankColumns },
        { key = "bankLayout", label = "Sections", choice = LAYOUTS, needs = BankApart, why = WhyNotApart,
          get = GetBankLayout, set = SetBankLayout },
    },
})

local CORNERS = { { auto = "Saved Position", TOPLEFT = "Top Left", TOPRIGHT = "Top Right",
    BOTTOMLEFT = "Bottom Left", BOTTOMRIGHT = "Bottom Right" },
    { "auto", "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" } }

local function ResetCorner()
    ns.AccountSettings().bagsWindow = nil
    S.Set("bagX", 90)
    S.Set("bagY", 110)
    S.Set("bagCorner", "auto")
    B.Window.ResetCorner()
end

page:Card({
    id = "header", name = "Bag Header and Balances", order = 12,
    rows = {
        { key = "compactHeader", label = "Compact Header", toggle = true, needs = Enabled, why = OFF },
        { key = "quickShortcut", label = "Quick Actions Shortcut", toggle = true, needs = Enabled, why = OFF,
          help = "Add a header button to show or hide Quick Actions." },
        { key = "showCharacters", label = "Characters Button", toggle = true, needs = Enabled, why = OFF },
        { key = "showView", label = "By Type Button", toggle = true, needs = Enabled, why = OFF },
        { key = "showSort", label = "Sort Button", toggle = true, needs = Enabled, why = OFF,
          help = "Hidden header buttons are available from the More menu." },
        { key = "showReals", label = "Tarnished Undermine Reals", toggle = true, needs = Enabled, why = OFF },
        { key = "balanceIDs", label = "Other Balances", text = true, wide = true, needs = Enabled, why = OFF,
          help = "Separate currency IDs with spaces or use item:123 to track a carried item." },
    },
})

page:Card({
    id = "corner", name = "Bag Position", order = 14,
    rows = {
        { key = "bagCorner", label = "Fixed Corner", choice = CORNERS, needs = Enabled, why = OFF,
          help = "Keep one corner in place as the window grows or choose Saved Position to drag freely." },
        { key = "bagX", label = "Horizontal Inset", slider = { 0, 1600, 1 }, needs = Enabled, why = OFF },
        { key = "bagY", label = "Vertical Inset", slider = { 0, 1000, 1 }, needs = Enabled, why = OFF },
        { key = "bagCorner", label = "Reset Position", button = ResetCorner, buttonText = "Reset" },
    },
})

page:Card({
    id = "look", name = "Look", order = 20,
    help = "Sizes, sections and the theme of the bag windows.",
    rows = {
        { key = "theme", label = "Theme", choice = B.Themes.Choice(), needs = Enabled, why = OFF,
          help = "The look of the bag, bank and guild bank windows; locked themes can't be used yet." },
        { key = "layout", label = "Sections", choice = LAYOUTS, needs = Enabled, why = OFF,
          help = "Flow packs sections side by side, Columns stacks them in two columns, Rows gives each its own row." },
        { key = "scale", label = "Scale", slider = B.C.SCALE_RANGE, unit = "x", needs = Enabled, why = OFF,
          help = "Sizes the bag windows apart from the rest of the UI." },
        { key = "squareIcons", label = "Square Icons", toggle = true, needs = Enabled, why = OFF,
          help = "Square, zoomed icons in your bags and on the bag bar." },
        { key = "masque", label = "Masque Skins", toggle = true, needs = HasMasque, why = WhyNoMasque,
          help = "Masque skins the items in your bags and banks, in place of Square Icons." },
        { key = "font", label = "Font", font = true, needs = Enabled, why = OFF },
        { key = "stackSize", label = "Stack Size", slider = { 0, 22, 1 }, needs = Enabled, why = OFF,
          help = "Set to zero for the default stack text size." },
        { key = "markSize", label = "Item Level and BoE Size", slider = TEXT_RANGE, needs = Enabled, why = OFF },
        { key = "cooldownSize", label = "Cooldown Text Size", slider = TEXT_RANGE, needs = Enabled, why = OFF },
        { key = "goldSize", label = "Gold Size", slider = TEXT_RANGE, needs = Enabled, why = OFF },
        { key = "goldColor", label = "Gold Color", colour = true, needs = Enabled, why = OFF,
          get = GetGold, set = SetGold, help = "Colors your gold, tracked balances and Bag Worth; follows your bag theme until you pick one." },
        { key = "categorySize", label = "Category Size", slider = TEXT_RANGE, needs = Enabled, why = OFF,
          help = "Sizes the section titles in your bags and bank." },
        { key = "categoryColor", label = "Category Color", colour = true, needs = Enabled, why = OFF,
          get = GetCategory, set = SetCategory, help = "Follows your bag theme until you pick one." },
        { key = "freeSize", label = "Empty Count Size", slider = TEXT_RANGE, needs = Enabled, why = OFF },
        { key = "bagCountSize", label = "Bag Bar Count Size", slider = TEXT_RANGE, needs = Enabled, why = OFF },
        { key = "specialtyColors", label = "Color Special Bag Slots", toggle = true, needs = Enabled, why = OFF },
        { key = "reagentColor", label = "Reagent Bag", colour = true, needs = "specialtyColors" },
        { key = "ammoColor", label = "Quivers and Ammo Pouches", colour = true, needs = "specialtyColors" },
        { key = "soulColor", label = "Soul Bags", colour = true, needs = "specialtyColors" },
        { key = "otherColor", label = "Other Special Bags", colour = true, needs = "specialtyColors" },
        { key = "slotSize", label = "Slot Size", slider = B.C.SLOT_RANGE, needs = Enabled, why = OFF,
          help = "Sets how big each item slot is." },
        { key = "spacing", label = "Spacing", slider = B.C.SPACING_RANGE, needs = Enabled, why = OFF,
          help = "Sets the gap between slots." },
        { key = "foldEmpty", label = "Fold Empty Slots", toggle = true, needs = Enabled, why = OFF,
          help = "Shows your empty slots as one tile with a count instead of every slot." },
        { key = "hideEmpty", label = "Hide Empty Sections", toggle = true, needs = Enabled, why = OFF,
          help = "The sections you made stay out of sight until something goes in them." },
        { key = "combineStacks", label = "Combine Stacks", toggle = true, needs = Enabled, why = OFF,
          help = "The bag window shows each item once with the count of all its stacks, and soul shards as one." },
        { key = "ammoSign", label = "Combine Ammo Separately", toggle = true, needs = Enabled, why = OFF,
          help = "Adds a + or - beside Ammo that splits or combines just your ammo, whatever Combine Stacks is set to." },
        { key = "soulSign", label = "Combine Soul Shards Separately", toggle = true, needs = Enabled, why = OFF,
          help = "Adds a + or - beside Soul Shards that splits or combines just them, whatever Combine Stacks is set to." },
        { key = "fillTopDown", label = "Fill From the Top", toggle = true, needs = Enabled, why = OFF,
          help = "In one grid, your first slot is top left; off, it is bottom right." },
    },
})

page:Card({
    id = "sort", name = "Sorting", order = 30,
    help = "How Sort puts your bags and bank in order. Right-click Sort to undo the last sort.",
    rows = {
        { key = "sorter", label = "Sorter", choice = SORTERS, needs = Enabled, why = OFF,
          help = "NF's sort merges stacks and fills special bags first; the game's uses Blizzard's order." },
        { key = "sortOrder", label = "Order", choice = ORDERS, needs = Enabled, why = OFF,
          help = "What NF's sort orders items by." },
        { key = "questLast", label = "Quest Items Last", toggle = true, needs = Enabled, why = OFF,
          help = "Sort quest items last in NF sort and within each By Type section." },
        { key = "sortFromEnd", label = "Start From the Last Bag", toggle = true, needs = Enabled, why = OFF,
          help = "NF's sort fills your last bag first, so the empty slots end up in your first bags." },
        { key = "autoSort", label = "Sort on Close", toggle = true, needs = Enabled, why = OFF,
          help = "Sorts your bags each time you close the window, out of combat." },
    },
})

page:Card({
    id = "marks", name = "Item Marks", order = 40,
    help = "Marks on your items. Ctrl-right-click an item to lock it. Alt-right-click (Option on a Mac) for its menu.",
    rows = {
        { key = "markLevel", label = "Item Level", toggle = true, needs = Enabled, why = OFF,
          help = "Item level on gear, unless the BiS List's Bag Marks already show it." },
        { key = "markBound", label = "Bind on Equip", toggle = true, needs = Enabled, why = OFF,
          help = "BoE on gear that binds when you wear it." },
        { key = "markJunk", label = "Junk Coin", toggle = true, needs = Enabled, why = OFF,
          help = "A coin on junk, unless the Junk Marker already shows one." },
        { key = "markLock", label = "Padlock", toggle = true, needs = Enabled, why = OFF,
          help = "Mark protected items and use Alt-right-click to set Protect and Pin separately." },
        { key = "markLook", label = "Looks to Collect", toggle = true, needs = Enabled, why = OFF,
          help = "A transmog icon on gear whose look you don't have. Faded means only another character can learn it." },
        { key = "markUnusable", label = "Items You Can't Use", toggle = true, needs = Enabled, why = OFF,
          help = "Red icon on recipes you can't learn or already know, and items you lack the level or skill for." },
    },
})

page:Card({
    id = "markCorners", name = "Mark Corners", order = 45,
    help = "Where each mark sits on an item. Marks in the same corner stack instead of covering each other.",
    rows = {
        { key = "levelCorner", label = "Item Level", choice = MARK_CORNERS, needs = Enabled, why = OFF },
        { key = "boundCorner", label = "Bind on Equip", choice = MARK_CORNERS, needs = Enabled, why = OFF },
        { key = "junkCorner", label = "Junk Coin", choice = MARK_CORNERS, needs = Enabled, why = OFF },
        { key = "lockCorner", label = "Padlock", choice = MARK_CORNERS, needs = Enabled, why = OFF },
        { key = "lookCorner", label = "Looks to Collect", choice = MARK_CORNERS, needs = Enabled, why = OFF },
        { key = "starCorner", label = "BiS Star", choice = MARK_CORNERS, needs = BagMarks, why = WhyNoBagMarks },
        { key = "upgradeCorner", label = "Upgrade Arrow", choice = MARK_CORNERS, needs = BagMarks, why = WhyNoBagMarks },
    },
})
