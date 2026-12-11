-- Constants.lua: the numbers the Bags module's files share.
local ns = _G.NaowhForever

local Bag = Enum.BagIndex

ns.Bags.C = {
    SLOT = 37,
    SLOT_GAP = 4,
    PAD = 12,
    SECTION_GAP = 10,
    LABEL_H = 18,
    MIN_COLUMNS = 6,
    MAX_COLUMNS = 24,
    KEYRING_COLUMNS = 4,
    BAR_SLOT = 30,
    BAR_GAP = 4,
    TOOL_H = 30,
    TOOL_GAP = 8,
    SEARCH_MIN_W = 140,
    DIM_ALPHA = 0.25,
    BAGS = { Bag.Backpack, Bag.Bag_1, Bag.Bag_2, Bag.Bag_3, Bag.Bag_4 },
    REAGENT_BAG = Bag.ReagentBag,
    KEYRING = Bag.Keyring,
    BANK_BAGS = { Bag.CharacterBankTab_1, Bag.CharacterBankTab_2, Bag.CharacterBankTab_3, Bag.CharacterBankTab_4,
        Bag.CharacterBankTab_5, Bag.CharacterBankTab_6, Bag.CharacterBankTab_7, Bag.CharacterBankTab_8,
        Bag.CharacterBankTab_9 },
    ACCOUNT_BAGS = { Bag.AccountBankTab_1, Bag.AccountBankTab_2, Bag.AccountBankTab_3, Bag.AccountBankTab_4,
        Bag.AccountBankTab_5, Bag.AccountBankTab_6, Bag.AccountBankTab_7, Bag.AccountBankTab_8, Bag.AccountBankTab_9 },
    BACKPACK_ICON = "Interface\\Buttons\\Button-Backpack-Up",
    EMPTY_BAG_ICON = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag",
    KEYRING_ICON = "Interface\\ContainerFrame\\KeyRing-Bag-Icon",
    BANK_ICON = "Interface\\Icons\\INV_Misc_Bag_10_Blue",
}
