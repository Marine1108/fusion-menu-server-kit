# 14. Shared standards: prompts, help box and vehicle storage

Fusion Menu, its modules and every Fusion add-on share a few rules so that scripts never fight over the screen or the
player's keys. Follow them in your script too, and it fits in like a built-in feature.

All of this comes from one file in fusion-core: `@fusion-core/shared/fusion-prompts.lua`. Load it as a **shared**
script (client and server), after the library:

```lua
-- fxmanifest.lua
dependency 'fusion-core'
shared_scripts {
    '@fusion-core/lib/init.lua',
    '@fusion-core/shared/fusion-prompts.lua',   -- gives you the global FusionPrompt table
}
```

The file runs inside your resource and gives it a `FusionPrompt` table. It works the same on servers without Fusion
Menu, so a script that also supports QBCore or Standalone servers can load its own copy of the same file.

## One prompt at a time

When the player stands near several things at once (a stash, a garage, your delivery point, a door), only the
**nearest** prompt shows, and only that script answers the key. While the player is **busy** with one script (holding a
tool, at a control station, in a timed task), the other scripts show no prompts at all.

### `FusionPrompt.Offer(distance)` (client)

Call it every time your loop runs while your prompt could show. `distance` is meters from the player to the thing the
prompt is about. Show the prompt and answer the key **only when it returns `true`**. Call `FusionPrompt.Offer(nil)`
(or `FusionPrompt.Clear()`) when you have no prompt.

```lua
CreateThread(function()
    local shown = false
    while true do
        local sleep = 500
        local d = #(GetEntityCoords(PlayerPedId()) - depot)
        if d < 20.0 then sleep = 0 end
        if d < 1.5 and FusionPrompt.Offer(d) then
            if not shown then
                Fusion.TextUI.Show(('[%s] Start a route'):format(Fusion.Key.Label('interact')))
                shown = true
            end
            if Fusion.Key.Pressed('interact') then startRoute() end
        else
            if d >= 1.5 then FusionPrompt.Offer(nil) end
            if shown then Fusion.TextUI.Hide() shown = false end
        end
        Wait(sleep)
    end
end)
```

Rules worth knowing:

* An offer counts for 750 ms. Keep calling `Offer` while the prompt should show, or it lapses.
* A prompt that takes over from another one waits 300 ms before `Offer` returns `true`. A key press meant for the
  previous prompt is then never answered by yours.
* Each resource has **one** offer. If one resource has two loops that offer (say, a garage loop and a shop loop), the
  second loop's `Offer(nil)` clears the first one's claim and the prompt flickers. Combine them: let each loop store
  its distance, and offer the nearest one from a single place.
* `FusionPrompt.Reach` (1.5) is the distance to report when your prompt has no exact point.
* A ladder's climb prompt passes `FusionPrompt.Offer(d, { climb = true })`.

### `FusionPrompt.Busy(on)` (client)

Call `FusionPrompt.Busy(true)` while the player's hands or attention are on your script: something carried or held, a
tool or weapon drawn, a seat or control station, a timed task. Call `FusionPrompt.Busy(false)` when that ends. While
you are busy, your own prompts keep working and everyone else's go quiet.

A tool that can go up a ladder in one hand uses `FusionPrompt.Busy(true, { climb = true })`: climb prompts still show.

### Asking about the others (client)

| Function | Returns `true` while |
|---|---|
| `FusionPrompt.Blocked()` | the player is busy with another script (and not with yours) |
| `FusionPrompt.OthersBusy()` | another script has the player, even while yours is busy too |
| `FusionPrompt.OtherShowing()` | another script's prompt is on screen (leave your own help line off) |
| `FusionPrompt.ClimbOnly()` | the player carries something from another script that may go up a ladder, and nothing that may not |

## The help box

Help text that stays on screen while the player is busy with your script (placing something, a task's keys) goes in
the shared help box, so every script's help shows in the same spot. Players move it with **`/helpbox`**, and every
script keeps the spot they chose. Call these **every frame** while the help shows:

```lua
-- rows of controls and words: numbers are GTA control ids, strings are words, '#Text' is a key cap of its own
FusionPrompt.HelpBox({ { 38, 'Place it here', 177, 'Cancel' }, { 'Scroll to turn it' } })

-- or text written for GTA's help box: ~INPUT_...~ keys, ~n~ line breaks (color codes are dropped)
FusionPrompt.HelpText('~INPUT_CONTEXT~ Place it here~n~~INPUT_FRONTEND_RRIGHT~ Cancel')
```

Each key is drawn as a key cap with the name of the key the player has bound. Key mappings work too:
`~INPUT_<8 hex digits>~` of `joaat('+yourcommand')`.

## Vehicle storage

Gear kept in vehicles (tools, cartridges, equipment) is found the same way by every script. Staff set **places** on a
vehicle model: a **Trunk** or a **Compartment**, where it is on the vehicle and how close players must be, and the gear
kept in each. One layout per model is shared by every script.

Staff set it up in any of these, which all edit the same places:

* **F10 › Settings › Vehicle storage** on Fusion Menu,
* `/fusionadmin` › Admin Menu when Fusion Admin Menu runs,
* chat commands at the vehicle: `/storagespot [trunk|compartment|remove|clear] [radius]` (add a place where you stand),
  `/storagegear [numbers|all]` (the gear kept there), `/storagename <name|clear>` (the name players see),
  `/storagelist`,
* each script's own spot command (below).

The commands need the Fusion permission `vehiclestorage.admin` (admins by default), or the ACE
`fusionvehiclestorage.admin` or `fusionadminmenu.admin`.

### Declaring your gear: `FusionPrompt.Gear(list)` (shared)

```lua
-- shared script: run on the server (the call does nothing on the client)
FusionPrompt.Gear({
    { id = 'scanner', label = 'Parcel scanner' },
    { id = 'dolly', label = 'Hand truck' },
})
```

Your gear then appears in every vehicle storage editor, and staff can tick it for a place.

### Finding it: `FusionPrompt.GearAt(veh, pos, ids, legacyKey, slack)` (client)

```lua
local d, place, allowed = FusionPrompt.GearAt(veh, GetEntityCoords(PlayerPedId()), { 'scanner', 'dolly' })
```

Returns `nil` when the player is at no place that keeps any of `ids`. Otherwise:

* `d`: the distance to the place,
* `place`: `{ key, kind = 'trunk' | 'compartment', name, label, set }` (`set = true` for a place staff set up),
* `allowed`: a set of the `ids` kept there, or `nil` for all of them.

It checks, in order: the layout staff set up for this model; your own spots (the setting named by `legacyKey`, if you
have one); else the rear of the vehicle (behind a car with a trunk, or the back of a truck), within 1.5 m. `slack`
(meters, optional) widens every place, for a player putting gear back from a step further out.

`FusionPrompt.HasLayout(veh)` is `true` when staff set up places on that model. `FusionPrompt.Layout(model)` returns its
places (or `nil`). Never read the layout from `GlobalState`: it is sent to each player once their game asks for it.

### The trunk menu: `FusionPrompt.Offer(d, gear)` (client)

Pass the vehicle and what's kept there to `Offer`:

```lua
local d, place = FusionPrompt.GearAt(veh, pos, { 'scanner' })
if d and FusionPrompt.Offer(d, { veh = veh, place = place, items = {
    { label = 'Take a parcel scanner', run = function() takeScanner(veh) end },
} }) then
    -- you alone are here: show your own prompt and answer the key
end
```

When two or more scripts keep gear at the same place, or at any place staff set up, `Offer` returns `false` and one
**"Open trunk"** / **"Open compartment"** prompt shows instead. It opens the trunk and lists every script's items;
picking one runs that item's `run` in a new thread of its own script. Never draw a trunk list of your own.

| `gear` field | Meaning |
|---|---|
| `veh` | the vehicle |
| `items` | `{ { label = '…', run = function() … end }, … }` |
| `place` | the place from `GearAt` (keeps different places apart) |
| `menuOnly = true` | the items only ever show in a trunk menu; alone, `Offer` returns `false` |
| `menu = true` | show the menu even when yours is the only script there |
| `doors = { 2, 3 }` | doors the menu opens instead of the trunk lid (a van's back doors) |

At a place staff set up, list every item you keep there, also when the player needs none right now: picking it then
says why.

### Your own spot command: `FusionPrompt.Spots(key, command, label, ids)` (client and server)

```lua
FusionPrompt.Spots('courierSpots', 'courierspot', 'Courier gear', { 'scanner', 'dolly' })
```

Call it in a shared script. It registers `/courierspot [trunk|compartment] [radius]`, `/courierspot remove` and
`/courierspot clear`: staff stand at the vehicle and your gear joins the place where they stand, in the same shared
layout. Only gear you declared with `FusionPrompt.Gear` is added.

## Settings, permissions and names

* **Settings** go on a page in **F10 › Settings** ([chapter 7](07-settings.md)), never in a config file owners have to
  edit.
* **Permissions** are registered nodes ([chapter 6](06-permissions-and-roles.md)) named `<script>.<action>`:
  `courier.use`, `courier.admin`, `courier.spawn.van`. Use `.admin` for staff setup, so owners recognize it.
* **Keys** are FiveM key mappings: `Fusion.Key.*` for Fusion's own keys, `RegisterKeyMapping` for yours. Show the
  player's bound key with `Fusion.Key.Label`, never a hard-coded letter.
* **Prefix everything global** with your script's name: events, callbacks, settings modules, metadata keys, KV owners
  and state bag keys ([chapter 13](13-best-practices.md#naming)).
