# Polestar

Two small things for Polestar players: the Waypoint Pin's feed from Polestar's guide target, and the
Naowh theme's colors for Polestar's own windows.

## The guide feed

The Waypoint Pin's optional feed from Polestar's guide target: QoL > Interface > Waypoint Pin >
Follow Polestar (`waypointPolestar`, off by default), with Polestar's Next Stop (`waypointPolestarStops`,
on). Works only with Polestar loaded and new enough to have `Polestar.Nav.API` minor 1. Loads through
`Polestar.xml`, after `Core/Core.xml`.

## Layout

```
Core/Integrations/Polestar/
  Polestar.xml   what loads
  Waypoint.lua   the feed: follows Polestar's target and hands it to ns.SetGuideWaypoint
  Skin.lua       the Naowh theme's colors as a Polestar skin
```

## The colors

Settings > Colors > Naowh Colors for Polestar (there while Polestar is loaded and takes skins with colors
of their own). `Skin.lua` adds a Polestar skin, "Naowh Forever" (`naowh`, Polestar's Skin API 2), which
Polestar's own skin picker lists too. Its colors are the theme's; fonts, shapes and layout stay Polestar's.
The switch keeps the skin Polestar wore (`polestarSkinWas`) and puts it back when it is turned off. It reads
and writes Polestar only through `Polestar.Theme.RegisterSkin`, `Polestar.Theme.HasCapability` and
`Polestar.Get`/`Set("ui.skin")`.

## Why

- It reads Polestar only through its public API (`Polestar.Nav.API`: `Target`, `Follow`, `Unfollow`,
  `Dismiss`, version 1 minor 1), never Polestar's internals. `Target()` gives the point in C_Map's terms
  (0-1 of the map's live frame); Polestar's own points can be in another frame, so they are not read.
- Polestar calls the feed back the frame after its target or route changes, many changes in one frame
  as one call, so the feed polls nothing while it follows.
- It says nothing when a waypoint or tracked quest of yours comes or goes, so while it follows the feed also
  listens for those and for a death, and looks once the frame after. Off, it listens for nothing.
- A quest you click, or a pin you place, keeps the way (`ns.GuideWaypointTaken`) until you clear it or
  Polestar's goal changes. Polestar plans again as you walk, and its next stop and an area's spot move with it,
  so the goal is the target's quest and kind (its title when it has no quest), not its place. Polestar tracks
  no quest itself while the feed follows with `pin`, so any tracked quest but the target's own is yours.
- As you die the pin rests so the game can point at your corpse. Polestar's death helper (on unless turned
  off) then makes the corpse or the Spirit Healer its target, which is pinned like any other. On a quest of
  yours that is left to the game: pinning it would end the journey waiting to resume.
- With the helper off, Polestar's target stays its goal for the living, so while you are dead only a target of
  the helper's kind (`manual`) is pinned. That holds when you log in as a ghost or the goal changes too; the goal
  is pinned once you are alive.
- `Follow` says the feed sets the game's waypoint (`pin`), so Polestar's own Blizzard waypoint steps
  aside, and whether it shows the target on screen (`shows`: the Navigator Bar is on), so Polestar may
  hide its arrow (Polestar's own option). Direct Navigator Bar changes and profile switches refresh
  the existing follower's `shows` option while Follow Polestar stays on. Unchanged options do not
  register the follower again; both option tables are reused.
- The same target again is not placed again: once the game clears it on arrival, the pin waits for
  Polestar's next target instead of placing it over and over. Turning Follow RestedXP off places ours
  again, as that feed's destination may have taken the pin.
- Turned off, the feed clears its own pin before it lets go of Polestar: unfollowed, Polestar may set
  its own game waypoint at the same spot, which the clear would take with it.
- Each successful placement owns its `details` table by identity. A replacement keeps the previous
  token until placement succeeds: an unsupported map releases the previous pin and journey, rather
  than leaving them behind when Follow Polestar is turned off.
- The Navigator Bar dismisses Polestar only when its current super-tracked target is a user waypoint
  whose coordinates match the placed guide pin. Journey steps carry the same token, so clearing a
  genuine guide journey still dismisses it. Stale placed-pin or journey metadata cannot turn a clear
  of a native replacement pin or tracked quest into a Polestar dismissal.
- Logged in without a Polestar to follow (not loaded, or too old), it stops waiting: none comes later.
- `ns.PolestarFollowable()` says whether Polestar can be followed and why not, for the settings row.
- The window, panel, text, accent and border are the theme's as they are; the controls, sidebar, footer, header
  band and secondary text are made of them.
- The controls' lift (0.04) and the header band's accent (0.08) are as far as they go: at 0.06 and 0.14, Cotton
  Candy and Forever fail Polestar's contrast rules (7:1 for text, 4.5:1 for secondary text), and Polestar then
  darkens a ground or refuses the skin.
- The skin names Polestar's `dusk` scheme, so the player's scheme (EllesmereUI's panel among them) does not paint
  over the theme. A color the player set in Polestar still wins.
- Polestar takes the colors as the skin is added, so it is added once Naowh's saved settings are in and Polestar
  has loaded; a change of theme shows after a /reload.
- The skin is added whether or not the switch is on, so Polestar's own skin picker lists it; the boot frame
  drops its events once it has added it, or at login when Polestar isn't loaded.
- A skin Polestar refuses (a Custom theme that fails its contrast rules) leaves the switch off: turning it on
  would save a skin Polestar can't show.
