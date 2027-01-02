# Bags

NF's own bag window: your backpack, bags and reagent bag in one window, searchable, as one grid or in sections
you order, fold, rename, hide and pin items to, with a bag bar, the keyring beside it, its own sort with Undo,
item marks and Lock, and Sell Junk and Move Matches at a vendor, bank, mailbox, trade or guild bank. Your bank and
guild bank in the same style, every character's bags, bank and mail to look through offline and search, and
themes. Opened by the game's bag keys. Off by default, and it steps aside when another bag addon is loaded.

## Bag controls

Alt-right-click an item to change **Protect** and **Pin in Place** independently for that item ID on
all characters. Ctrl-right-click still turns both on or off together. Protect blocks destructive NF
actions and the padlock marks protected items. Pin keeps stacks in place during NF sorting. Pin to
Section controls where the item appears in a grouped view. Existing locks start protected and pinned.

- In **Bag Header and Balances**, hide individual buttons and use More, the cog beside the close button, to
  reach their actions. The cog always shows, because More also holds New Section and the switches of the
  view you are in (`B.ViewOptions`), the same settings as on the settings page.
  Its Header Buttons row opens to the side with a switch for each header button.
  The Quick shortcut toggles the existing Quick Actions row. Right-click an action to choose a slot.
  Compact Header leaves the search field and close button available.
- Turn on **Tarnished Undermine Reals** or enter up to 24 balances including Reals. Separate
  currency IDs with spaces or commas. Use 'item:123' for the carried count of item 123, or Alt-right-click an item
  and tick **Track Beside Gold**. Right-click the gold to stop tracking one.
  Hover over gold for balances that do not fit. Reals use currency 3469 when available and
  fall back to item 226404. NF never adds the two counts together for this toggle.
- **Bag Position** can fix a corner at an inset from the screen edges. Choose Saved Position to
  return to the previous draggable location. Reset restores the default bottom-right placement.
  The keyring opens on the side with space. Docked Bag Space uses its card bounds to fit above,
  below or beside the bags.
- In By Bag, a quiver or ammo pouch sits in its own area under your bags. **Show Ammo Bag** hides or shows that
  area, as Show Reagent Bag does for the reagent bag; click the bag in the bag bar to see it while hidden.
  Its title, such as Ammo (6/8), counts the slots in use. Click it to fold the area away, like any other section. Open,
  it shows every slot, or each kind of ammo once with its total with Combine Stacks on. Drop ammo on the title to stow it in
  an ammo bag, on a stack with room or in the first free slot, with every stack that fits when it was a combined tile. The count covers only the slots left after custom sections.
- **Combine Ammo Separately** (off by default) puts a - beside Ammo, in By Bag and By Type, that shows each kind of ammo
  once, and a + that shows every stack again, whatever Combine Stacks is set to. Your ammo starts as Combine Stacks is, and stays as you
  last set it here in both views.
- Soul shards work the same way. In By Bag a soul bag has its own area, such as Soul Shards (12/20), under any ammo, and **Show Soul Bag**
  hides or shows it. In By Type soul shards have a section of their own, after Ammo. **Combine Soul Shards Separately** (off by
  default) puts a - or + beside both. A warlock has these switches in the More menu; every character has them in the settings.
- **Open With Character Window** (off by default) opens your bags with your character window and closes them with it. Bags
  you had open already stay open.
- **Top Up Bank** in the bank window deposits every item your bank already has some of. Protected items, quest items
  and gear sets stay, and so does what is in a quiver, ammo pouch or soul bag, as those are what you carry to use.
  The account bank has no such button: a bulk deposit goes to your own bank.
- **Alt Item Counts** is Quality of Life's switch, shown here too: item tooltips list your characters and guild banks
  that hold the item. The guild banks come from this module's saved copies (`Inventory.GuildCount`).
- **Quest Items Last** applies to NF sorting within legal bag destinations and to each By Type
  section. Blizzard controls the order when using the game's sorter.
  Opening bags or bank and accepting or removing a quest refreshes quest flags even for unchanged stacks.
- In **Group by Type**, drag a title or right-click for Move Up, Move Down, New Section and Edit Section.
  Section order controls display only. Item assignments and rules control membership.
- **New Section** and **Edit Section** open one window for either view. Start from a ready-made rule, pick
  conditions (Type, Name, Quality, Vendor Price and so on; all, any or none of them), or type the rule: each
  fills in the other. As you go it shows how many stacks fit, what they are, which ones a section checked earlier
  keeps, and lights them up in your bags. **Checked** picks which section gets an item that fits several.
- **Hold Places** (off by default) keeps By Type still while your bags or bank are open: what you sell, use or move
  away leaves a gap, so a quick second click can't land on the item that slid into its place. A new item takes a gap in
  its own section, or goes at its end, not under New. The gaps close when you close the window, sort, change a setting or
  finish a bulk move.
- **Hide Empty Sections** (off by default, also in the More menu) keeps the sections you made out of sight while nothing
  is in them, in either view and in the bank. One comes back when an item its rule or a pin gives it arrives. While you
  hold an item, the hidden ones are on a strip outside the window, to drop it on. **Empty Sections** in the More menu
  has each one's whole menu: edit, rename, move, delete.
- In By Type, right-click a section's title for **Group** and **Split Up**. A group is one title over the sections
  in it, folded and moved as one: drag a section onto the group's title or onto a section in it to add it, and
  onto one outside to take it out. Split Up shows a section as a part for each kind of item, gear slot or quality.
- Right-click a section, part or group's title to move everything under it to whatever is open: **Sell All**,
  **Deposit All**, **Attach All** or **Trade All**, and **Withdraw All** in the bank window. Selling asks first.
- **Share** on a section or group, or **Share Sections** in the More menu, makes a code of the sections you made.
  **Import Sections** adds a code's sections beside yours, after showing their names. Item types and slots in a rule
  arrive in the reader's own language.
- **Looks to Collect** (off by default) puts a transmog icon on gear whose look you don't have. Bright, this character
  can learn it; faded, only another one can, and it isn't bound to you yet. `newlook` finds the same items in a search or a rule.
- **Items You Can't Use** (off by default) gives a red icon to recipes you can't learn or already know, and to items
  that need a higher level or skill. Gear you can't wear is always red.
- **Search Your Bags** is a key you can set, on the settings page or in the game's Key Bindings: it opens your bags if they are
  closed and puts the cursor in the search box, with the last search selected to type over.
- **Bank View** (off by default) gives the bank its own grouping, columns and section layout, and a By Type button in its
  title. Each one follows the bags' until you change it for the bank. The bank also gets its own By Type sections, which
  start as a copy of your bags': right-click a title in the bank to add or change one there. Switched off, the bank
  shows your bags' sections again, and its own are kept for when you switch it back on.
- **Masque Skins** (off by default) lets Masque skin the items in the bag, bank and guild bank windows, under Naowh Forever in
  its own options. It takes the place of Square Icons. Turning it off asks for a reload.
- **Mark Corners** puts each mark in the corner or on the side you pick: item level, BoE, junk coin, padlock, looks, and the
  BiS List's star and upgrade arrow. Marks in the same place stack.
- `upgrade` in a search or a rule finds gear that is an upgrade by your Stat Weights, as the arrow in Bag Marks does, and
  `!upgrade` leaves it out. The ready-made rule **Soulbound, Not an Upgrade** collects old gear to sell.
- Items you pick up stay in **New** until you close your bags, or for as long as **Keep New Items** says. **Clear**
  beside the New title empties it now, Clear New Items in the More menu does it in any view, and Not New in an item's
  Alt-right-click menu takes out one. **Show New Section** off, or Hide in the title's right-click menu, does without
  the section: new items go straight to their usual one.
- **Only New Kinds** (off by default) keeps more of an item you already carry out of New, whether it joins a stack or, as a
  soul shard does, takes a slot of its own. Gear always counts as new.
- Hover a section's title to read its rule in words. Alt-right-click an item to see why it is in its section;
  click that line to open the rule that put it there.

## Layout

```
NaowhForever_Bags/
  NaowhForever_Bags.toc   its metadata, and one file line: Bags.xml
  Bags.xml                every file, in load order
  Bags.lua                its settings (UI.ModuleSettings "bags"), the module table (ns.Bags), and whether it runs
  Constants.lua           the sizes and bag IDs its files share (Bags.C)
  Rules/
    Lock.lua              the items you lock, account-wide (Bags.Lock, ns.ItemLocked for QoL)
    Guard.lua             keeps a click from selling, trading, mailing, auctioning, disenchanting or deleting a
                          locked item, and covers the vendor's Sell All Junk (Bags.Guard,
                          ns.LockedJunk for QoL)
    News.lua              which items count as new, for how long, and clearing them (Bags.News)
    Items.lua             one slot's item facts for search and categories, read once per item (Bags.Items)
    Unusable.lua          recipes you can't learn and items you can't use, read from their tooltips (Bags.Unusable)
    Checks.lua            the order your sections' rules are checked in, kept apart from the order they show in
                          (Bags.Checks)
    Groups.lua            the groups By Type sections sit in, and which section is in which (Bags.Groups)
    Splits.lua            a By Type section shown as a part per kind, gear slot or quality (Bags.Splits)
    Categories.lua        the sections: built-in, your own by search rule, pins; order, names, folds; one set for both
                          windows, or one each (Bags.Categories)
    Sections.lua          your own By Bag sections, one set for the bags and one for the bank: order, rules, pins,
                          folds, Ignore Sort (Bags.Sections)
    Rule.lua              a section's rule as conditions you pick: read from its text, written back to it, put in
                          words, and tried on your bags (Bags.Rule)
    Sorter.lua            NF's sort: merges stacks, special bags first, ignored bags, Undo (Bags.Sorter)
    Haul.lua              a combined item dragged to another bag: the rest of its stacks after the one you dropped
                          (Bags.Haul)
    Mover.lua             many items moved at a pace: Sell Junk, Move Matches, deposit and withdraw, into a trade or
                          the guild bank (Bags.Mover)
    Quick.lua             the bag items Comprehend Scroll, Disenchant and Pick Lock can take, and the next one
                          (Bags.Quick)
    Saved.lua             each character's slots, gold and guild banks in the inventory store (Bags.Saved)
    Themes.lua            the looks, NF, Blizzard-like, Flat Dark and paid ones locked (Bags.Themes)
    Takeover.lua          the game's bag keys open the window; the game's bag and bank frames are faded and let
                          clicks through
  View/
    Skins.lua             Masque's skins on the item buttons (Bags.Skins)
    Button.lua            one item button on the game's bag button template, drawing it, its free-slots count
    Grid.lua              every bag's buttons, made once per slot, placed by the layouts, and the free slots any
                          item fits in (Bags.Grid)
    Layout.lua            a set of bags drawn as one grid under your By Bag sections or as category sections, and
                          dimmed by search
    Tray.lua              the titles of your hidden empty sections, on a strip outside the window while you hold an item
    BuySlots.lua          Buy Slots passed to the game's own purchase button, and its question in the NF look
    BagBar.lua            the bag row: how full each bag is, hover lights it, click shows only it, drag to swap
    WorthBar.lua          The Market's Bag Worth as a line along the bottom, details on hover (Bags.WorthBar)
    QuickBar.lua          Quick Actions: the row of spell buttons, and choosing items one by one (Bags.QuickBar)
  UI/
    Window.lua            the bag window: search, bag bar, the grid or sections, the keyring flyout, Sort (right-click undoes),
                          vendor, bank and mail actions, gold
    BankWindow.lua        the bank window over the game's faded bank, its tools, and the account bank when open
    RuleEditor.lua        the New Section and Edit Section window (Bags.RuleEditor)
    Share.lua             your sections as a code, and a pasted code read and added beside yours (Bags.Share)
    Menus.lua             the view's part of the More menu, the group menu, the section menu (right-click a section's name) and item menu (Alt-right-click)
    Dock.lua              Bag Space against the bag window while it is open
    Alts.lua              the Characters window: any character or guild bank offline, search everything, gold
    GuildBank.lua         the guild bank window over the game's faded one: tabs, search, log, paced tab sort,
                          Take Matches, and room for a deposit (Bags.GuildBank)
    SettingsPage.lua      its settings page, declared as cards
  README.md               Layout and Why
```

## Why

- What is new is kept by item GUID in the character's inventory record (`News`), not read from the game each time: the
  game forgets an item is new as soon as you point at it, which moved it out of New under your mouse. The game's mark
  is still what adds an item, and its glow still goes when you point at it. An item in a folded section wasn't seen, so
  closing the bags doesn't end it. A time you pick counts from when the bags close on the item, and is checked only as
  they open, so nothing moves while you look. The Clear link clears what its title shows, not a new item pinned elsewhere.
  Nothing is new in the bank, so what you deposit goes straight to its section there.
- Gear that can't be judged counts as an upgrade: with the BiS module off, while planning for another character, or before
  an item's stats are loaded. A section of what isn't one has Sell All, so a wrong guess must keep the item.
- Only New Kinds goes by the item IDs that weren't new when the bags last closed (`carried`, beside the list of new
  items), as the game marks a stack new again each time it grows and doesn't say what you had before.
- It steps aside for another bag addon (`Shared.Bags.OtherAddon`): with one loaded the window never builds and the
  bag keys are left alone, and NF's marks keep drawing on that addon as before.
- The bag keys are followed, not replaced: `ToggleAllBags`, `OpenAllBags`, `CloseAllBags`, `ToggleBackpack`,
  `OpenBackpack`, `ToggleBag` and `OpenBag` are post-hooked with `hooksecurefunc`. The game calls some of these
  from inside others (the Gamepad UI's `ToggleAllBags` opens through `OpenBackpack`), and the outermost call's
  hook runs last, so each hook only notes what it asks for and the last ask is carried out a frame later.
- The window keeps its own record of which frame opened it: `CloseAllBags(frame)` from a vendor, bank or
  mailbox closes it only when that frame opened it, as the game's own bags behave. It never reads or writes the
  game's `FRAME_THAT_OPENED_BAGS`.
- The game's bag frames are faded with `SetAlpha(0)`, never hidden or closed (CONTRIBUTING). A faded frame still
  takes clicks and tooltips, so its frames and buttons have their mouse turned off as they show and after each
  `UpdateItems`, and turned back on when the module goes off. None of them are protected frames, so this works
  in combat. The game's bags are never closed from this addon's code: `CloseAllBags()` called by an addon writes
  the game's `FRAME_THAT_OPENED_BAGS` tainted, the bank frame reads it as it opens, and its free purchase of the
  first bank tab (`C_Bank.PurchaseBankTab`, allowed only untainted) then fails, leaving the bank with no slots.
- Item buttons are made from the game's `ContainerFrameItemButtonTemplate`, parented to one holder frame per
  bag. The bag is the holder's ID and the slot the button's ID, both kept on the C side, so the game's own click
  code reads nothing this addon wrote and an item used from the window is used as from the game's own bags, in
  combat too. The module never sets `bagID` or any other field that click code reads.
- The window and a button for every slot are made at login (`Window.Apply`, `Grid.Ready`), and for a bigger bag
  once you are out of combat. On a button an addon makes in combat the game forbids using items
  (`UseContainerItem`) until a reload, so a window first opened in a fight could not use any. Only a slot first
  drawn during a fight, such as a bigger bag equipped with the window open, still has that.
- `ICON_ZOOM` is 0.08: the frame drawn into the game's 64px icons, its quest border and the empty slot's art ends 5px
  in at the rounded corners (5/64), so this takes it off and no more of the picture.
  With the quest border's frame gone, a quest item's own border is gold instead.
- With Square Icons on, the game's `IconBorder` is hidden after each `SetItemButtonQuality`, which shows it. Setting
  its alpha doesn't last: an item button's own `SetAlpha` sets the border's alpha too.
- That `SetAlpha` replaces the frame's and reaches only the game's own parts of the button. `Button.Fade`, which dims
  items in a search, calls the frame's, so the item level and every other mark on the button fades with it.
- The keyring's bar icon is a solid black square with no frame, so it is drawn with `ADD`, which drops the black,
  and is never zoomed.
- The bag button beside the keyring shows total free space. Clicking it or the arrow expands the
  individual bags to the left and shortens search. Collapsed starts closed and Mouseover opens on hover.
- Gold Position defaults to Bottom Right. Header puts the same money tooltip beside Characters
  and removes the footer. The main grid and search use an eight-pixel inset.
- Gear above the player's level or outside their class restrictions has a red icon and item level. Compare
  the required level and keep the displayed item level unchanged. Use `ClassCanWear` so lighter armor works.
  The game resets the icon color on cooldown updates, so apply the warning after each update.
- Items You Can't Use goes by the red lines of the item's tooltip, as `C_Item.IsUsableItem` calls recipes you can learn
  unusable on Forever. A recipe's tooltip shows the item it makes first, whose own red lines don't count, then its
  "Use:" line and what the recipe needs, so only red after the last "Use:" line counts. A book makes no item, so all of
  its red lines count. An "Already known" inside the made item's nested block is about that item, like a pet you have; any
  other is the recipe's own. That order comes from Retail's tooltips and hasn't been checked on Forever.
- Gear's level, class and armor type are `Items.Unwearable`'s, setting or not. Its tooltip only adds the skill it needs
  (`ITEM_MIN_SKILL`), as other red lines there, like a durability of 0, don't stop you from using it.
- A red line is found by its color. The game's red is 1, 0.13, 0.13, and `RED_FROM` and `OTHERS_TO` leave room for
  rounding. Whether Forever gives these lines a type of their own hasn't been checked in the client.
- Lockboxes are left alone: "Locked" is red for everyone, and the tooltip is read from the item's link, which can't
  tell that yours is already picked.
- An item's tooltip is read once, until your level or what you've learned changes. Reputation changes with every kill,
  so that only has the red ones read again. A slot out of sight, in a folded section or behind a combined stack,
  forgets it was drawn, so the next layout draws it.
- A tooltip still loading may have no requirement lines yet, so for `LOADING_FOR` seconds after a read
  `TOOLTIP_DATA_UPDATE` has it read again; one without an ID can mean any tooltip, as in the game's own, so it has
  them all read again. One that says it's still loading, or isn't there, is never remembered, so the next draw reads
  it. `REREAD_DELAY` groups a burst of them, and the marks are drawn again only if an answer changed.
- The events are dropped at the first one after the setting, the module or the profile turns it off.
- The BiS List's Bag Marks draw the item level when they are on. The window passes them the text size and
  the same warning color through `LevelFont` on the frame given to `Shared.Bags.AddOwn`.
- Bag Marks and the Junk Marker paint a frame after the window draws, so they hand their marks to `PlaceMarks` on that same
  frame, and `Arrange` places everyone's together. It always goes through them in the same order: a mark is only ever
  anchored to one before it, as the game refuses two regions anchored to each other. With the level and star in their usual
  corners, Bag Marks' own placement stands, since it lifts one above the other on slots too narrow for both. The one
  lifted leaves its corner (`raised`) free, so the next icon there goes under it: above it, it would leave the slot. BoE
  is too wide to share the bottom line with the level, so it still goes above.
- Under a Masque skin (`View/Skins.lua`) a button drops the rounded mask the game puts on its art and NF's slot color, which
  would show around a skin of another shape. The game resets an icon's crop with every new texture, so the skin's is
  kept and set again. Masque sizes its art once, so a button is skinned again only when Slot Size changes. What a skin
  moved isn't put back piece by piece: its own Disable and NF's switch both ask for a reload.
- Masque only calls back for a change made in its options, not for a switch of its profile. So its `ReSkin` is hooked, which
  runs for both: the crop is read there, when every icon has just been given it. A profile with the skin off skins nothing,
  so the next draw notices. Masque hides an empty slot's icon and stops showing it again once off, so all are shown then.
- The search key moves to the box a frame later. A box focused while the key is still going down types that key's letter.
- None of the window's frames are protected, so it opens, lays out and grows in combat.
- Main Bags Only is on by default: the reagent bag takes only reagents, so counting its slots as free made a
  full backpack look like it had room.
- The footer's brand in the bag and bank windows and the gold, wherever Gold Position puts it, are sized by Gold Size
  and colored by `Themes.FooterColors`: the theme's text, accent and muted colors, moved toward
  white (or black) just enough to reach 7:1 against the bag theme's background, so every letter is readable on every
  theme. A textured theme is measured against its tint darkened by the texture (`TEXTURE_SHADE`), an estimate of
  what shows. A Gold Color you pick is used as it is, for the gold, tracked balances and Bag Worth but not the brand.
- Gold Color and Category Color are `false` until you pick one, so they follow the theme (`Themes.Gold`,
  `Themes.Header`). Picking one repaints the open windows without laying them out again.
- Category Size sizes the section titles. Above its default a title's row grows with it, Flow leaves room for the
  whole title before the next section, and Columns cuts it at its column. At the default nothing is measured, so the
  layout is the one it always was. The line that closes a group keeps its height, as a taller one would
  catch clicks on the title below it.
- The free count on the bag bar button, in the bank and on the folded Empty slot counts only bags any item fits
  in, and the reagent bag unless Main Bags Only is on. A profession, ammo or soul bag's empty slots don't count, as
  in the Top Bar's Bag Slots, since a looted or mailed item can't go in them, and that holds for one in the reagent
  bag's slot too. With one bag picked on the bar, the
  folded Empty slot counts that bag's own, whatever it is.
- Combine Stacks (off by default) shows a stackable item, or soul shards, which the game never stacks, once in every bag window layout, with the count of all its
  stacks, on one of its stacks in that section: the first to begin with, and then the same one until it is used up
  or you sort (`leads`), so a split dropped in another slot doesn't move the tile. Dragging the tile moves it to the
  slot it was dropped on, once the bags show the move (`Land`). The other stacks' buttons are hidden, not merged, and
  the rest close up behind it. When the tile's stack is used up or leaves, the next one takes its place on screen, and
  a stack that joins a tile or leaves it moves nothing else you can see while an empty slot after your items can make
  up for it (`seats`, which slot's place each button stands in, until you sort). When the tile's stack is locked, as one put in a mail or a trade is, the tile stands on the next
  unlocked one (`stands`) in the same place, so another click uses that, and goes back if the first is taken out. It
  stays put while its stack is on the cursor or on its way to another slot, and during a sort. A stack dragged into a
  mail was locked all along, so CURSOR_CHANGED, registered only with this on or your ammo combined, lays
  the window out when you let go.
  Closing the bags clears New on the stacks behind a tile too (`Layout.EachBehind`), and Bag Worth's number shows on
  the tile when the stack it belongs to is behind it (`Layout.Fronts`). Every tile is still a real slot,
  so a click uses that one stack, as in the game's bags, but between bags a tile moves as the one stack it looks like.
  Dragged to another area (your bags, the ammo bags, the reagent bag, a bank, or a bag on the bar), the stack you
  dropped is followed by every other one that fits (`Haul`), and those that don't stay where the tile was. By Type
  shows all your bags as one, so there it moves only the stack you dragged; so does holding a modifier key. The game
  swaps two stacks that don't fit in one, so while you carry an item, a button over its tile (`Layout.Catch`) takes
  the drop and puts it on a stack with room or in an empty slot. That button isn't there for the tile you picked up.
  It is only for the bag window: in the bank you pick stacks to withdraw. While it is on, the window lays out again on
  every bag change, as By Type always does, so the total is never stale.
- `ammoStacks` and `soulStacks` are what the sign on Ammo and on Soul Shards last said: `joined`, `apart`, or empty to follow Combine
  Stacks. `Once` reads them, and ignores one while its switch is off. `POUCHES` in `Layout.lua` holds what differs between the two.
- A folded By Type section counts kinds of item, a stackable one once however many stacks you carry, so the number is the
  same with Combine Stacks on or off. Soul shards count one each, as Soul Shards (1) would look like you had one left. By Bag's titles count slots.
- A section order saved before there was a Soul Shards section gets it after Ammo (`after` in `BUILT_IN`), not under Junk.
- Sort is NF's own (`Rules/Sorter.lua`): it merges part stacks (splitting off just enough when two won't fit in
  one, as the game swaps them otherwise), then fills each special bag with what
  its type takes (`C_Item.GetItemFamily` against the bag's family; the reagent bag takes crafting reagents) and the
  plain bags with the rest in order (from the last slot back with Start From the Last Bag on). What is in the reagent bag stays there, sorted among itself, even an item
  the game doesn't flag as a crafting reagent (soul shards); from outside, only crafting reagents fill its free slots.
  Forever's reagent bag slot also holds profession, ammo and soul bags. Those report a family there and a reagent
  bag reports 0, so one with a family is filled by its type like any other special bag.
  `GetItemFamily` on a bag gives what it holds, so a spare one is kept out by its item class. Each pass sends every move whose slots no other move touches, then waits for
  `BAG_UPDATE_DELAYED` and the locks to clear before reading the bags again, as the bags still show the old
  layout until then. Each wait is most of a sort's time, so it takes as few passes as it can: the items out of place
  form loops, each belonging in the next one's slot (`Loops`), and moving a whole loop on by one is the same as
  flipping it twice, each flip trading pairs of slots that don't touch each other. So full stacks are in order in two
  passes however many there are (`Arrange`, then `Finish`). When a special bag refuses an item one of the flips would
  put there, `Turn` tries the loop's other flips, and if none fits, each item that can goes straight to its place (`Straight`).
  The plan is by position in the list of slots, so it is made again whenever that list or its locks change, as when you loot
  an item you pinned or a bank closes. An item still landing as the sort starts gets a moment to do so first (`Landing`), or its slot would be left empty. A pass that changes nothing three times running stops it and names the item. It never moves an item into a bag that refuses it,
  never moves an item you pinned in place (its slot is left out, like an ignored bag's), skips bags you set to Ignore in
  Sort, and stops on combat, a vendor, mailbox or trade window, or something on the cursor. Before each sort it
  keeps where every item was, per character and by bag and slot, and right-clicking Sort moves them back;
  merged stacks stay merged. The setting "The Game's" uses `C_Container.SortBags` and `SortBank` instead, still
  with undo, and the game's sort can move pinned items. The account bank always uses the game's sort.
- While NF's sort runs, the window it sorts is dimmed, takes no clicks and isn't drawn again until the end
  (`Layout.Freeze`): each pass updates nearly every slot, and drawing them all each time was most of the sort's work.
  A bag update in between only marks its bag, and the sort's end draws the lot. The game's sort doesn't say when it is
  done, so it isn't held.
- Sections: the order, names, folds, hidden ones, your own sections and pins are profile settings
  (`catOrder`, `catNames`, `catFolded`, `catHidden`, `catCustom`, `catPins`, `catBreak`). A pin beats your
  rules, your rules beat the built-ins, and a hidden section's items go to the next section that fits, so an
  item is never out of sight. Dragging a section's name onto another moves it there; dropping an item on a
  section's name pins it; one dropped from the other window (bank or bags) also moves into the first free slot
  there that takes it. Inside a section, items follow the Sort Order setting, as Sort does in your bags;
  ties fall back to type, then name, so stacks of one item sit together. Value is the price of one item, not the
  stack, for the same reason.
  Built-in sections show only with items in them; your own show even when empty, as "Name (0)", so you can
  still edit or delete them; Hide Empty Sections changes that.
- While Separate From Your Bags is on, the bank's By Type settings are in `catBank`, under the same names
  (`catBank.catOrder` and so on). `B.SplitTypes` makes it once, as a copy of your bags', when the switch goes on, and at
  login or a profile change for a profile that had it on before the bank had its own. It is made then and not at the
  first visit to the bank, or a section you add to your bags on the way there would be in the copy.
  `B.Categories`, `B.Groups` and `B.Splits` are the bags' set. `Categories.For(kind)` gives the set a window shows, with
  its `Groups` and `Splits`; ask for it at each draw, click or menu, as the switch or the profile can change in between.
  The bank's set falls back to the bags' in a profile without a `catBank`, so a question left open over a profile change
  still has one to change.
  Show New Section stays the bags' alone, as nothing is new in the bank.
- Hide Empty Sections (`hideEmpty`) only ever hides your own sections, never a built-in one, and nothing about it is
  saved per section. The strip of titles (`View/Tray.lua`) is outside the window, above it, or below or beside it
  when there is no room, because putting the titles back among the items would move every tile as you pick one up. It is
  laid out once per hold and pinned to the screen, so what you aim at stays put while loot arrives, and moves only when
  something grows over it. It keeps clear of what is drawn past a window's own edges (the Forever skin's title bar and
  logo, which the window's size leaves out), the keyring, Bag Space and the other windows given to `Tray.Avoid`. Its lines
  are as wide as the room beside the logo, so with no room anywhere it lies over the header with the logo still in sight,
  and its `DIALOG` strata draws it above the windows, which a frame level can't once one is raised.
  A section that empties while the window is open keeps its title until the mouse is off the window and nothing is held
  or being sorted (`Layout.Leave`, one timer, only while such a section waits): a moved item can be in no slot for a
  second, and a title that went at once would shift the tiles under your next click. A section you make, import or unhide
  while the window is open shows until it closes (`v.made`), or New Section would seem to do nothing.
- Your sections' rules are checked in their own order (`catChecks`, and `bagChecks` per window), so moving a section
  never changes what it holds. Until that order is saved it is the order the sections show in, which is what
  decided before the two were split; the first move, or the first pick in Checked, saves it. A new section is
  checked first, so it gets the items you saw light up.
- A rule is saved as its text (`catCustom[n].rule`), never as conditions, so one typed by hand and one picked from
  lists are the same rule, and sections from an older profile open in the editor as they are. A rule the lists
  can't show, such as one with brackets inside brackets, stays text only.
- A rule the search can't read fits nothing, even inside a `!`, so a typo never sweeps every item into a section.
  The editor names the word it can't read and holds Save back until it is fixed.
- Groups (`catGroups`, and `catGroup` for which section is in which) are only about where sections show, never what
  they hold. The saved order stays one flat list with a group's sections next to each other, so a profile opened
  without groups still reads. Move Up and Move Down stay inside a group; a group's own moves take all of it. A group
  goes away with its last section, and gear set sections follow Gear Sets until they are moved on their own.
- Hold Places (`holdPlaces`) remembers each section's order as last drawn (`v.places`), by slot and item, and never what
  was in it. An item is matched to its place by its slot, then by its ID, so one that only moved, or that you bought
  back, returns to it, as does the next stack of a combined item. A place nothing matches is a gap: nothing is drawn
  there, and its slot shows under Empty as always. An item that changed section, as one you mark as junk does, leaves
  one too. A split's gap keeps its part's number and title, since the slot it stood for may hold another item by then.
  After anything that closes the gaps (`Layout.Settle`), none are made until no item is locked, as the last ones of
  a bulk move are still on their way when it ends. An item whose data comes late is put in order only until
  something leaves or arrives (`Layout.Loaded`), as that moves the rest. An item that arrives while places are held skips
  New (`f.arrived`, which a title's menu goes by too):
  New comes first, so its title would push everything down. Empty keeps the room it had (`v.cells`), and has room for
  one from the start in full bags: the window grows up from its bottom corner, so a title added below the items moves
  them all. The first item of a type you had none of still adds its section.
- A split (`catSplit`) makes parts as it draws, so nothing about them is saved but their folds (`catFolded["trade>709"]`).
  An item dropped on a part is pinned to the whole section, and a part's menu is the section's but for its move row,
  which moves that part.
- A look counts as yours when you have it from any item (`appearanceIsCollected`), not only from that one. An item is
  looked up once, as something asks (`Items.Look`, which the search reaches through `Search.Derive`), and again
  after you learn or lose a look or open the window. The icon starts mid-edge, as the corners belong to the level, BoE, junk, lock and
  Bag Marks.
- A shared code (`NFBAGS1:`) holds names, rules, check order, group names and splits, and is read as plain data with
  `Shared.Decode`. Types and slots travel as IDs (`#7:9`, `#invtype_chest`), looked up in the lists the rule editor
  offers and never passed to the game. Importing only ever adds, and leaves out a section you already have. A rule
  with a term it can't read travels as it is, since without that term it would take more.
- Separate Gear Sets (`splitSets`, off by default) gives each equipment set a section, placed before Gear Sets until
  you move it. An item in more than one set stays in Gear Sets, and so does one whose own set's section is hidden.
  Sets are matched by item ID, so a spare copy of a set piece lands with the set. The section's ID is the set's
  name (`set:Tank`), since set IDs belong to one character and these settings to a profile; renaming a set in the
  game therefore starts a new section. Saving the order keeps the sections of sets this character doesn't have, so
  moving one on an alt doesn't lose your main's order.
- The bag and bank windows hear about set changes only while they are open, so each reads the sets again when it
  opens, and so does the Characters window. The search word `set` asks whether an item is in a set, not what its
  section is called, so `gear & !set` leaves set pieces out whichever section they are in.
- By Bag sections are a separate store from By Type's (`bagSections` and `bagPins`, each split into `bags` and
  `bank`), so pinning an item in one view, or in one window, never moves it in another. A pin beats the rules, and
  the rules go in the order they are checked; anything left over stays in the main grid. Dragging a pinned item out of its
  section, into another or onto the main grid, drops the pin, so it lands wherever its rules put it. Sections
  claim items from every bag the window shows except the keyring, the reagent bag included, so an item Sort moves
  to another bag stays in its section; the reagent bag, under its own name below the main grid, shows only what no
  section claimed. With no
  sections, By Bag is the one grid it always was. While the window is open the layout stays still: a used-up item
  leaves its slot where it is, and the layout is placed again only when a changed slot's item belongs to a
  different section than the one it is drawn in, or when you drag an item out of its section, so no empty slot
  is left behind. A slot that joins the main grid then goes at its end, or, when it holds another stack of an item
  already there, in the first empty slot after that item, so nothing already there moves, whichever way it fills;
  opening the window or sorting puts it back in bag order.
- Ignore Sort on a By Bag section leaves its slots out of NF's sort the way a pinned item's are, and Undo works
  around them. The game's sort (the Sort setting "The Game's", and always the account bank) can't leave slots out,
  so there the option is greyed out and says why.
- Panels are placed by three layouts, Flow, Columns and Rows, plus a per-section "Start a New Row" (offered in
  Flow only, the one layout where sections share a row), rather than dragged and sized freely on a grid.
- Protect is account-wide (`bagsLocked` in the account settings). Shared reads saved locks for QoL and
  The Market even when Bags is unloaded. The first Pin read or edit copies existing locks to
  `bagsPinned` only if that table is absent. An empty table means migration has already run.
  Bags provides the lock editor and guards its own buttons.
  EllesmereUI sells independently. NF warns when its Auto Sell Junk could sell locked greys.
- A locked item's button stops taking the click that would lose the item (`RegisterForClicks`): right-clicks while a
  vendor, trade, mailbox or auction house is open, and every click while Disenchant waits for its target. The
  game's click code then never runs, so nothing covers the button or replaces its script, and it works in combat.
  Dragging still picks the item up: that is the way to sell or mail one on purpose. While Disenchant waits it is
  off too (`RegisterForDrag`), as the game runs a drag as a left-click. `OnMouseUp` still comes, so the
  menu, Ctrl-right-click and the chat line work on a blocked button. It unlocks a frame later, or the same release
  would reach `OnClick`, by then allowed again, and lock the item back.
- Quick Actions (`quickActions`, off by default) adds a button above the vendor row for each of Comprehend Scroll,
  Disenchant and Pick Lock you know, once your bags hold something for it. One click does one item, as the game casts
  only on a click. The next item is the one tried least, then the lowest quality, so one the game refuses doesn't
  hold up the rest. While the mouse is on the row the window doesn't get shorter (`QuickBar.Hold`), and a
  button that ran out stays until the window closes, and one that turns up later goes to the right, so the next
  click never lands on a bag item or another spell.
- Its buttons are `InsecureActionButtonTemplate`, as Buy Slots is, so the window stays unprotected. The template
  targets `target-bag1` and `target-slot1` only while the spell can take an item, so a cast that didn't start never
  uses or equips one. Without the 1 a right-click would aim a spell that is already waiting at the last slot. When
  the game refuses an item its cursor stays up and only the player can cancel it, so the chat says so. Right-clicking a
  button lets you choose an item. The overlay remembers the item GUID and checks it again on refresh and
  click. If that slot changes, point at the new item to select it.
- Bag Worth is The Market's (`Market.BagWorth`), and so are its switches, which the More menu writes to. The window
  draws it as a line just above the footer instead of The Market's card, which sits on the game's bags and so was as
  faded as they are. The line keeps its place when the vendor row or Quick Actions come and go, as they go above it.
  Hovering it lists the five most valuable items and how old the scan is. With Include Bank on the line is your bags
  and bank together, and hovering it starts with what each is worth. A bank not seen yet is left out of the total.
  The numbers on your most valuable items show only while you point at it, and its tooltip opens beside the
  window, on the side with more room, so it doesn't cover them.
- Locked items are left out, and Disenchant follows the Disenchant window's kept items, gear sets and BiS list
  (`P.Disenchant`). Scrolls and lockboxes above your Comprehension or Lockpicking are left out. A lockbox counts
  only while its tooltip has the game's `LOCKED` line, the one place that says so.
- Deleting is stopped at `DELETE_ITEM_CONFIRM` by emptying the cursor: the game's dialogs close themselves
  once it is empty, except in the Gamepad UI, where they are hidden a frame later.
- The vendor's Sell All Junk (`C_MerchantFrame.SellAllJunkItems`) sells every grey item and can't leave one
  out, so while your bags hold a locked grey item a button of NF's covers it and sells the rest one by one. QoL's
  Auto Sell Junk does the same through `ns.LockedJunk`. Both leave out the bags the game's own bag menu leaves out.
  The Gamepad UI picks buttons without looking at what covers them, so there the game's button is marked as
  ignored, outside combat, as the game refuses that mark in combat.
- In sections, a pinned item dragged onto another item in the same section keeps that spot (`catSpots`, item ID
  to its place in the section) as other items come and go; the rest fill around it by quality. The drag itself
  is the game's: the two items swap slots in your bags. Which button it came from is noted by post-hooks on the
  button's `OnClick`, `OnDragStart` and `OnReceiveDrag`. Unpinning an item forgets its spot.
- NF's other bag marks (BiS Bag Marks, the Junk Marker, Bag Worth) paint the window's buttons through
  `Shared.Bags.AddOwn`. The window's own item level and junk coin step back when those modules already draw
  them. The game's own junk coin shows only at a vendor, so the window draws its own.
- Escape: while the game's faded bag frame counts as open, the window lets Escape through, so the game closes
  its bags and the `CloseAllBags` hook closes the window with them in one press. Otherwise the window closes
  on its own. The close button closes only the window; the game's faded frame may still count as open, and the
  next bag key then closes it and opens the window, which is what the key should do. On a gamepad B does as
  Escape does (`padPassBack`).
- Sell Junk, Move Matches and the bank's deposit and withdraw tools use the game's `C_Container.UseContainerItem`,
  six slots every quarter second. The click records each eligible stack's bag, slot, GUID and count.
  A later batch skips changed or locked stacks and checks the filter again. Closing the service,
  disabling Bags or applying a profile cancels the remaining work. Chat totals count requests,
  since the game can refuse a move.
- Search your bags with a trade or the guild bank open, and **Trade Matches** or **Deposit Matches** puts in what the
  search finds; bound and protected items stay. These two pick a stack up and put it in a slot they chose
  (`PLACED`), never by using the item, so a full trade or tab can't turn a click into a use. One stack goes at a
  time, and in the guild bank only once the last one left your bags and shows in the tab. A stack the game refuses
  comes back off the cursor, and a slot that never answered isn't tried again, as a slow stack may still be on its
  way there.
- A guild bank deposit goes on a stack of the same item with room for all of it, or else in the first empty slot. It
  waits until the tab's items have come from the server (`loaded`), as a tab that hasn't loaded looks empty. The
  game doesn't say which tab an answer is for, so while another tab's may still come (`asked`), one that looks empty
  counts as loaded only after two seconds of staying so.
  **Take Matches** in the guild bank window does the reverse for the tab you see, a stack at a time, and stops when one
  stays put. While either runs its button says Stop.
- A title's move row takes what the title shows, by working out each item's section again as it goes (`Categories.Under`),
  so an item that changed section since the click stays. Sell All leaves gear set items as well as protected ones, since
  a set piece in your bags looks like any other gear, and asks first, since a vendor sells back only the last few.
  Nothing moves out of an ammo bag you've hidden, as its items never show under a title.
- Mail skips soulbound items, which the game refuses one error at a time; items bound to the account can be mailed.
- Hovering a bulk action shows how many items and slots match across its source bags. Mail and
  a trade count only what fits in their free slots. Selling skips items with no vendor value. The counts are estimates
  because the game can refuse a move. Keeping the Matches button in place keeps the grid still during search.
- Saved copies (`Rules/Saved.lua`) are kept only while Bags is on, in the shared inventory store's records
  (`slots`, `money`, `guild`) and its `guilds`, as item strings with counts. The Characters window reads them
  with `Items.FromLink`, so offline items land in the same sections.
- The guild bank opens on the game's guild banker interaction, fades `GuildBankFrame` like the bank, and
  closes it through `CloseGuildBankFrame`. Its tab sort moves one item every 0.4 seconds with
  `PickupGuildBankItem`, needs unlimited withdrawals on the tab (or guild leader), and stops on combat, a
  tab change or the Stop button. The title shows the tab's name and the withdrawals left today, as the game's
  window does. Deposit and Withdraw ask for gold in NF's own prompt and call `DepositGuildBankMoney` and
  `WithdrawGuildBankMoney`, never the game's money popups; Withdraw offers at most what `CanTake` allows (the
  rank's daily limit and the bank's money). The Log shows the tab's item log, then the money log.
- Themes only set colours and textures (`Rules/Themes.lua`), never layout. A theme with `paid = true` can't be
  used until `ns.BagsThemeUnlocked(id)` says so; that rule is the maintainer's to write, and until it is, paid
  themes stay locked for everyone.
- Only the bags that changed are redrawn: `BAG_UPDATE` notes the bag, `BAG_UPDATE_DELAYED` redraws a frame
  later. In categories the layout is placed again, but only changed bags' buttons are read. The game's faded
  frames are walked for their mouse once per frame, not on every update.
- The bank opens on `BANKFRAME_OPENED` and closes on `BANKFRAME_CLOSED`. The game's `BankFrame` must stay shown
  or the game closes the bank (`BankFrameTemplates.lua`), so it is faded like the bags, and this window's close
  button and Escape close the bank through `C_Bank.CloseBankFrame`. Right-click deposits and withdraws through
  the game's own item click. The account bank button shows only while `C_Bank.CanViewBank` says it is open.
- The bank opens with a single bag showing free slots over total capacity. The white arrow or
  the count expands the row to the left, keeping the search and the window width. Collapsing
  clears a single-bag filter. Buy Slots sits next to Sort when Account is unavailable.
- Bank bag slots on the bar drag and drop through the game's bank bag container
  (`Enum.BagIndex.Characterbanktab`), as the game's bank does; unbought ones show grey.
  `C_Bank.PurchaseBankTab` is refused from addon code, so Buy Slots and a click on a grey slot are
  `InsecureActionButtonTemplate` buttons whose secure click presses the game's own purchase button in the faded
  bank. The game then asks its own question (`CONFIRM_BUY_BANK_TAB`) with the price, and its Yes buys the slot.
  Their `useOnKeyDown` is off, or the game's cast-on-key-down setting would drop the click. The template is not a
  protected frame, so the window still opens and grows in combat. That question is drawn in the NF look while the
  bank window is open: the game's art is faded and NF's parts sit on its `BG` and buttons, never on the dialog,
  whose layout reads its children; both are put back as it hides, as the game reuses the dialog. The Forever look
  leaves it as the game's. When the game's bank is on the other bank type than the window (the account bank), the
  click hands the visit back to the game's bank, as buying there would buy for the wrong bank. It does the same while
  the game hides its purchase button. The bank and bag searches share one filter.
- Items get `padSecure`, so under the Gamepad interface style A picks up or places and X uses, as real presses
  (`Shared/UI/GamepadNav.lua`). Y opens the item menu (`padMenu`), and LB and RB step the window through each
  bag and back to all of them, or the guild bank through the tabs you can see (`padPage`). The search box takes
  A to start typing. LT and RT switch between the bank and the bags, and to one of the game's windows open as
  well (a mailbox, a vendor), so an item picked up with A in one can be put down in another. Guild bank slots
  get `padSecure` too and a global name, so A picks up and X takes to your bags as real presses.
- Search and categories read each slot's facts once and keep them until the slot's item or count changes
  (`Rules/Items.lua`), using `Shared.Search` for the language.
- `GET_ITEM_INFO_RECEIVED` comes for every item any window or addon asks about, a stream of them while you
  browse the auction house. Only one a bag slot was drawn without (`Items.Waiting`) redraws the open window.
