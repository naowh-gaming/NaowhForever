# Bags

NF's own bag window: your backpack, bags and reagent bag in one window, searchable, as one grid or grouped by
type, with a bag bar and the keyring beside it, and your bank in the same style. Opened by the game's bag keys.
Off by default, and it steps aside when another bag addon is loaded.

## Layout

```
NaowhForever_Bags/
  NaowhForever_Bags.toc   its metadata, and one file line: Bags.xml
  Bags.xml                every file, in load order
  Bags.lua                its settings (UI.ModuleSettings "bags"), the module table (ns.Bags), and whether it runs
  Constants.lua           the sizes and bag IDs its files share (Bags.C)
  Rules/
    Items.lua             one slot's item facts for search and categories, read once per item (Bags.Items)
    Categories.lua        which built-in category an item lands in, and their order (Bags.Categories)
    Takeover.lua          the game's bag keys open the window; the game's bag and bank frames are faded and let
                          clicks through
  View/
    Button.lua            one item button on the game's bag button template, drawing it, its free-slots count
    Grid.lua              every bag's buttons, made once per slot, placed by the layouts (Bags.Grid)
    Layout.lua            a set of bags drawn as one grid or as category sections, and dimmed by search
    BagBar.lua            the bag row: how full each bag is, hover lights it, click shows only it, drag to swap
  UI/
    Window.lua            the bag window: search, bag bar, the grid or categories, the keyring flyout, Sort, gold
    BankWindow.lua        the bank window over the game's faded bank, and the account bank when it is open
    SettingsPage.lua      its settings page, declared as cards
  README.md               Layout and Why
```

## Why

- It steps aside for Baganator, Bagnon, EllesmereUI Bags, BetterBags, AdiBags and ArkInventory
  (`Shared.Bags.OtherAddon`): with one loaded the window never builds and the bag keys are left alone, and
  NF's marks keep drawing on that addon as before.
- The bag keys are followed, not replaced: `ToggleAllBags`, `OpenAllBags`, `CloseAllBags`, `ToggleBackpack`,
  `OpenBackpack`, `ToggleBag` and `OpenBag` are post-hooked with `hooksecurefunc`. The game calls some of these
  from inside others (the Gamepad UI's `ToggleAllBags` opens through `OpenBackpack`), and the outermost call's
  hook runs last, so each hook only notes what it asks for and the last ask is carried out a frame later.
- The window keeps its own record of which frame opened it: `CloseAllBags(frame)` from a vendor, bank or
  mailbox closes it only when that frame opened it, as the game's own bags behave. It never reads or writes the
  game's `FRAME_THAT_OPENED_BAGS`.
- The game's bag frames are faded with `SetAlpha(0)`, never hidden (CONTRIBUTING). A faded frame still takes
  clicks and tooltips, so its frames and buttons have their mouse turned off as they show and after each
  `UpdateItems`, and turned back on when the module goes off. None of them are protected frames, so this works
  in combat.
- The window's Escape and close button close only this window. The game's faded frame may still count as open;
  the next bag key then closes it and opens this window, which is what the key should do.
- Item buttons are made from the game's `ContainerFrameItemButtonTemplate`, parented to one holder frame per
  bag. The bag is the holder's ID and the slot the button's ID, both kept on the C side, so the game's own click
  code reads nothing this addon wrote and an item used from the window is used as from the game's own bags, in
  combat too. The module never sets `bagID` or any other field that click code reads.
- None of the window's frames are protected, so it opens, lays out and grows in combat.
- Sort uses the game's `C_Container.SortBags` (and `SortBank` in the bank) for now, and waits out combat and an
  open vendor, mailbox or trade window.
- Only the bags that changed are redrawn: `BAG_UPDATE` notes the bag, `BAG_UPDATE_DELAYED` redraws a frame
  later. In categories the layout is placed again, but only changed bags' buttons are read. The game's faded
  frames are walked for their mouse once per frame, not on every update.
- The bank opens on `BANKFRAME_OPENED` and closes on `BANKFRAME_CLOSED`. The game's `BankFrame` must stay shown
  or the game closes the bank (`BankFrameTemplates.lua`), so it is faded like the bags, and this window's close
  button and Escape close the bank through `C_Bank.CloseBankFrame`. Right-click deposits and withdraws through
  the game's own item click. The account bank button shows only while `C_Bank.CanViewBank` says it is open.
- Bank bag slots on the bar drag and drop through the game's bank bag container
  (`Enum.BagIndex.Characterbanktab`), as the game's bank does; unbought ones show grey and are not sold here.
- Items get `padSecure`, so under the Gamepad interface style A picks up or places and X uses, as real presses
  (`Shared/UI/GamepadNav.lua`).
- Search and categories read each slot's facts once and keep them until the slot's item or count changes
  (`Rules/Items.lua`), using `Shared.Search` for the language.
