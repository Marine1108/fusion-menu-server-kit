# 10. Modules and the world

Fusion's features are separate resources ("modules"). Owners can switch any of them off and use another script instead (**F10 › Settings › Modules**); a module turned off is stopped. Check before calling a module you depend on:

```lua
if exports['fusion-core']:IsModuleEnabled('fusion-phone') then … end   -- server
if GetResourceState('fusion-phone') == 'started' then … end              -- client (or server)
```

Calling an export of a stopped resource throws an error: check first, or wrap the call in `pcall`.

| Module | Does |
|---|---|
| `fusion-inventory` | inventory, stashes, shops, drops, item use |
| `fusion-vehicles` | vehicle menu, garages, impound, keys, seatbelt |
| `fusion-fuel` | fuel and gas stations |
| `fusion-target` | third eye (qb-target and ox_target APIs) |
| `fusion-voice` | proximity voice, radio, phone call audio (pma-voice API) |
| `fusion-phone` | phone: calls, texts, contacts, 911, bank, alerts, weather, web |
| `fusion-emergency` | siren controller, police radar, BOLOs |
| `fusion-hospital` | death, last stand, revives, hospital beds |
| `fusion-jail` | jail sentences |
| `fusion-weather` | weather, time, severe weather events, road conditions |
| `fusion-appearance` | character creator, clothing, outfits, uniforms, EUP |
| `fusion-weapons` | weapon spawner, attachments, loadouts |
| `fusion-stores` | stores and their stock |
| `fusion-postalmap` | the pause map with postal codes |
| `fusion-vinewood` | the hillside sign |
| `fusion-housing` | apartments and houses, keys, doorbells, storage, real estate |
| `fusion-doorlock` | door locks by building, badge entry, imports other door lock scripts' doors |
| `fusion-loadscreen` | the loading screen |
| `fusion-updater` | automatic Fusion updates (no dependency on fusion-core; starts before it) |
| `fusion-anticheat` | server-side anticheat |

**Also on every Fusion server:** `screenshot-basic` (screenshots of the game view, started before `[qb]` / `[addons]`), `oxmysql` (database) and the standard FiveM resources (`chat`, `spawnmanager`, `mapmanager`, …).

## Vehicles

### The vehicle catalog

`exports['fusion-core']:GetRegistry('vehicles')` (server) lists every vanilla and addon vehicle (discovered automatically), keyed by model. On the client, `GetRegistry` holds only `items`, `jobs` and `gangs`; read vehicles there from `QBCore.Shared.Vehicles`.

```lua
adder = {
    model = 'adder', hash = 3078201489, name = 'Adder', brand = 'Truffade',
    price = 600000, category = 'super', categoryLabel = 'Super', shop = 'pdm',
    hidden = false,                  -- hidden from menus and shops
    perm = nil,                      -- extra permission needed to spawn it
    jobs = nil,                      -- { 'police' } = only these jobs
    addon = false, resource = nil,   -- addon vehicles: the resource that streams it
}
```

Same data as `QBCore.Shared.Vehicles`. Categories follow GTA's vehicle classes (`compacts`, `sedans`, `suvs`, …, `emergency`, `military`).

### Owned vehicles and garages

Owned vehicles are rows in `player_vehicles` (QBCore layout, see [chapter 12](12-database.md)). `state`: `0` out in the world, `1` in a garage, `2` impounded. To give a player a car:

```lua
local pd = Fusion.GetPlayerData(src)
local plate = 'FUS' .. math.random(10000, 99999)
MySQL.insert.await('INSERT INTO player_vehicles (license, citizenid, vehicle, hash, mods, plate, garage, state) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
    { pd.license, pd.citizenid, 'sultan', joaat('sultan'), '{}', plate, 'pillboxgarage', 1 })
```

Server event when a vehicle changes owner: `fusion:vehicles:server:ownerChanged` (`plate`). Fire it yourself (`TriggerEvent`) after changing `player_vehicles` with your own SQL, so the keys cache forgets the old owner.

### Impound

| Server export (`fusion-vehicles`) | |
|---|---|
| `ImpoundVehicle(plate, fee, reason)` | sends an owned vehicle to the impound (a copy out in the world is removed). `false` when the plate isn't found or someone is in the vehicle |
| `GetImpounds()` | the impound lots: `{ { id, label, coords }, … }` |

### Keys

Keys belong to characters, per plate. Owners of a `player_vehicles` row always have keys.

| Call | Side |
|---|---|
| `exports['fusion-vehicles']:GiveKeys(src, plate)` | server |
| `exports['fusion-vehicles']:RemoveKeys(src, plate)` | server |
| `exports['fusion-vehicles']:HasKeys(src, plate)` | server |
| `exports['fusion-vehicles']:HasKeys(plate)` | client |
| `exports['fusion-vehicles']:GiveKeys(src, plate)` returns `true`; keys given this way last until the server restarts | server |
| `exports['fusion-vehicles']:RecordVehiclePurchase(plate, citizenid, price)` | server: for another dealership script. If the model is later taken off the server, that buyer gets `price` back (Fusion's dealerships, JG Dealerships, qb-vehicleshop and esx_vehicleshop are covered already) |

`exports['qb-vehiclekeys']:*`, `TriggerEvent('vehiclekeys:client:SetOwner', plate)` and `qb-vehiclekeys:client:AddKeys` / `RemoveKeys` work too. Plates are compared trimmed and upper-case. Client event `fusion:vehicles:client:spawned` (`vehicle, model`) fires when the player spawns a vehicle with Fusion's vehicle menu; such vehicles have `Entity(veh).state.fusionSpawnedBy` (citizen ID) and `.fusionModel`.

### Fuel and seatbelt

| Call | Side |
|---|---|
| `exports['fusion-fuel']:GetFuel(vehicle)` / `SetFuel(vehicle, 0–100)` | client and server (the server's `GetFuel` reads the state bag and returns 100 when it isn't set) |
| `Entity(vehicle).state.fuel` | read anywhere |
| `exports['fusion-vehicles']:IsSeatbeltOn()` | client (event `seatbelt:client:ToggleSeatbelt`, `belted`) |

Unbelted, Fusion turns on GTA's own windshield fly-through (ped config flag 32 and `SetFlyThroughWindscreenParams`
at the *Ejection speed*); belted, it is off. If GTA doesn't throw the ped on a hard crash, Fusion does: windshield
out, ped placed above the dash, ragdoll, pre-crash velocity plus lift, damage scaled by speed (*Ejection hurts*).

`exports['LegacyFuel']`, `cdn-fuel`, `ps-fuel`, `lj-fuel` and `qb-fuel` `GetFuel` / `SetFuel` are answered by fusion-fuel.

### Spawning and properties

Client helpers on `fusion-core`: `GetVehicleProperties(vehicle)`, `SetVehicleProperties(vehicle, props)` (QBCore format), `LoadModel(model)`, `GetVehicleInFront(distance)`, `GetClosestPlayer(coords, maxDistance)`, `Teleport(coords)`. QBCore's `QBCore.Functions.SpawnVehicle` (client) and `CreateVehicle` (server) work.

**Anticheat and spawning:** entities created **on the server** (`CreateVehicleServerSetter`, `CreateVehicle` server-side) are never checked. Entities created by a player's **client** count toward the owner's spam limit (default 20 of a type per 10 seconds) and are blocked if their model is on the owner's blacklist. To let a player spawn one blacklisted model from your client code, approve it from the server first (valid for 20 seconds):

```lua
TriggerEvent('fusion:anticheat:allowModel', src, 'rhino')   -- server, before the client spawns it
```

## Voice and radio (`fusion-voice`)

Fusion Voice implements the **pma-voice API**; calls to `exports['pma-voice']:*` work. It switches itself off if pma-voice is installed.

| Client export | |
|---|---|
| `setRadioChannel(ch)` / `addPlayerToRadio(ch)` / `removePlayerFromRadio()` | join or leave a radio channel |
| `setCallChannel(ch)` / `addPlayerToCall(ch)` / `removePlayerFromCall()` | phone calls (same number on both phones = connected) |
| `setRadioVolume(v)`, `setCallVolume(v)`, `getRadioVolume()`, `getCallVolume()` | 0–1 (or 0–100) |
| `setVoiceProperty(...)`, `toggleMutePlayer(...)` | accepted and ignored, so pma-voice scripts don't error |

| Server export | |
|---|---|
| `setPlayerRadio(src, ch)`, `setPlayerCall(src, ch)` | move a player |
| `getPlayersInRadioChannel(ch)` | `{ [src] = false, … }` |

`LocalPlayer.state.disableRadio` (a number other than 0) keeps the player off the radio, as in pma-voice.

Restricted radio channels (police/EMS) are configured by owners; `setRadioChannel` respects them. `setPlayerRadio` (server) skips them, for radio scripts that make their own checks.

**Talking on the radio from a script.** `ExecuteCommand('+fusion_radio')` / `ExecuteCommand('-fusion_radio')` on the client start and stop a transmission on the player's channel, like pma-voice's `+radiotalk` / `-radiotalk`. These commands have no key; the player's own key is `+fusion_radiokey` (Caps Lock by default). With Fusion's radio turned off, that key stands aside while a known radio script with its own talk key runs.

Radio channels and calls survive a restart of `fusion-voice`: they're rebuilt from `Player(src).state.radioChannel` / `.callChannel`. `/voicecheck` prints a player's voice state to F8.

## Phone (`fusion-phone`)

| Call | Side | |
|---|---|---|
| `exports['fusion-phone']:SendDispatch({ title, message, coords, jobs, types, onDuty, blipSeconds })` | server | **Alert on-duty units** (alarms, robberies, panic buttons): a flashing map blip plus a notification with the postal. `jobs = { 'police' }` or `types = { 'leo', 'ems' }` (default: the owner's 911 jobs), `onDuty` defaults to `true`. Returns how many players were reached |
| `exports['fusion-phone']:SendEmergencyAlert(kind, title, body, by)` | server | Wireless Emergency Alert to **every phone**, with the alert tone. `kind`: `emergency`, `weather`, `amber`, `info` |
| `exports['fusion-phone']:IsOpen()` | client | phone open |

```lua
exports['fusion-phone']:SendDispatch({
    title = 'Store alarm', message = '24/7, Innocence Blvd',
    coords = GetEntityCoords(GetPlayerPed(src)), types = { 'leo' },
})
```

Phone numbers are `PlayerData.charinfo.phone`.

## Emergency services (`fusion-emergency`)

`exports['fusion-emergency']:AddBolo(plate, reason)` (server) adds a plate to the radar BOLO list; police radars flag it. Returns `ok, message`. Siren and light state is in `Entity(vehicle).state.fusionEls`. PIT rules are the `emergency.pitRules` setting: a list of `{ job, enabled, authorizeAfter (seconds), maxSpeed (0 = none, server speed unit), commandGrade }`, changed in game through the `fusion:emergency:setPitRule` callback (department command only). Emergency vehicles are recognized by GTA vehicle class 18 plus owner settings.

## Hospital (`fusion-hospital`)

| Call | Side |
|---|---|
| `exports['fusion-hospital']:IsDead()` / `IsDowned()` | client |
| `exports['fusion-hospital']:RevivePlayer(src)` (or `TriggerEvent('fusion:hospital:server:revive', src)`) | server |
| `Player(src).state.isDown` | anywhere |

QBCore events work: `hospital:client:Revive`, `hospital:client:HealInjuries`, `hospital:server:RevivePlayer`, `hospital:server:SetDeathStatus`, `hospital:server:SetLaststandStatus`, `hospital:server:SetArmor`. Metadata `isdead` / `inlaststand` stay in sync.

## Jail (`fusion-jail`)

| Call | Side |
|---|---|
| `exports['fusion-jail']:JailPlayer(src, minutes, reason)` / `ReleasePlayer(src)` | server (`ReleasePlayer` gives back the items taken at the door) |
| `exports['fusion-jail']:IsJailed()` / `GetJailTime()` | client (minutes left) |

`police:server:JailPlayer`, `police:client:SendToJail` and `prison:server:SetJailStatus` work. `metadata.injail` holds the minutes left.

## Weather and time (`fusion-weather`)

| Call | Side |
|---|---|
| `exports['fusion-weather']:DisableSync()` / `EnableSync()` | client: pause weather/time sync (e.g. inside an interior or a cutscene) |
| `exports['fusion-weather']:StartWeatherEvent(kind)` / `StopWeatherEvent()` / `GetWeatherEvent()` | server: severe weather (`thunderstorm`, `flood`, `hurricane`, `tornado`, `blizzard`). Start and stop return `ok, error` |
| `GlobalState.fusionWeather`, `GlobalState.fusionClock`, `GlobalState.fusionWeatherEvent` | anywhere ([chapter 9](09-callbacks-and-events.md#state-bags)) |

`qb-weathersync:client:DisableSync` / `EnableSync` work.

## Postal codes

```lua
local code, distance = exports['fusion-core']:GetPostal(coords)   -- client (coords optional: player's position) or server
```

`GetPostal` returns `nil` while postals are turned off. `exports['nearest-postal']:getPostal()` (client) and `getPostalServer(coords)` (server, returns `{ code, dist }`) are answered too, so CAD/MDT scripts work. The set (New, OCRP, Old, the owner's own edited postals, or the codes of the server's own postal script) follows the owner's settings.

## World map pieces (IPLs)

`fusion-core/shared/data/mappieces.lua` lists GTA's optional map pieces (`FusionMapPieces`: `id`, `label`, `kind`, `on` = IPL names to load, `unless` = the other versions of the same place) in their GTA Online state. `client/world.lua` loads them for every player, except the ids in the `world.off` setting, plus the `world.load` list, and removes the `world.remove` list. A piece is skipped while one of its `unless` IPLs is active and Fusion didn't load it, so another IPL script's choice wins. Unticking a piece removes only the IPLs Fusion loaded.

```lua
local names = exports['fusion-core']:GetLoadedMapPieces()   -- client: IPL names Fusion loaded, sorted
```

## Appearance (`fusion-appearance`)

| Client export | |
|---|---|
| `GetSkin(ped)` | the current appearance table |
| `ApplySkin(skin, ped)` | apply a full appearance |
| `ApplyClothing(components, props)` | apply clothing only (outfits, uniforms), keeping the face |
| `LoadSkin()` | reload the saved appearance |
| `SaveSkin()` | save the current look |
| `OpenEditor(ctx)` | open the editor: `{ store = 'clothing', storeLabel = 'Suburban' }` (paid store), `{ free = true }`, `{ creator = true }` |

Events: `fusion:appearance:client:saved` (`skin`), `fusion:appearance:client:changed` (an outfit was put on); trigger `fusion:appearance:client:reload` to reload the saved look. QBCore and illenium events that work: `qb-clothing:client:openMenu`, `qb-clothes:client:CreateFirstCharacter`, `qb-clothing:client:openOutfitMenu`, `qb-clothing:client:loadOutfit`, `qb-clothing:client:loadPlayerClothing`, `qb-clothes:loadPlayerSkin`, `illenium-appearance:client:openClothingShopMenu`, `illenium-appearance:client:reloadSkin`.

## Weapons (`fusion-weapons`)

Client: `SpawnWeapon(name)` (respects the owner's permissions), `OpenWheel()`, `GetWeaponComponents(weapon)`. Weapons as items: see [chapter 5](05-items-and-inventory.md#weapons).

## Stores (`fusion-stores`)

Owners create stores in game. To open a store-like list from your script, use `exports['fusion-inventory']:OpenShop(...)` ([chapter 5](05-items-and-inventory.md)). `exports['qb-inventory']:OpenShop(src, name)` opens a store an owner created with that name.

## Housing (`fusion-housing`)

A **location** (placed in F10 › Housing) is a house or an apartment building. A **unit** is one home in it: a
house has at most one, a building as many as its limit. Units have the owner, keys, lock and garage.

| Server export | |
|---|---|
| `GetProperty(id)` | a location: `{ id, label, kind = 'apartment'/'house', interior, coords = {x,y,z,w} (main entrance), extra = { {id, label, coords} } (more entrances), price, capacity, garage = {x,y,z,w} or nil }` |
| `GetUnit(unitId)` | `{ id, property, owner (citizenid), ownerName, locked }` |
| `GetOwnedProperties(citizenid)` | that character's homes: `{ unit, id, label, kind, coords, locked, garage, mlo }` (`mlo` = a home in a real building) |
| `GetOwnedUnits()` | every owned home: `{ unit, owner, ownerName, property, label, kind, price }` (for property taxes) |
| `GetSpawnHomes(citizenid)` | the homes that character can spawn at: `{ id (unit), label, kind, coords }` |
| `ForecloseHome(citizenid, propertyId, unitId)` | the bank takes the home back (key holders lose their keys, cars in its garage move to a public garage). `true` when a home was taken |
| `HasKey(src, unitId)` | the player owns the unit or holds a key |
| `GetInside(src)` | the unit the player is in, or `nil` |
| `GetGarage('home_<unitId>')` / `CanUseGarage(src, 'home_<unitId>')` | a home's garage, as fusion-vehicles uses it |
| `IsRealEstateAgent(src)` | the player is a real estate agent (the Real Estate job on duty, the `housing.agent` permission, or staff) |

**Real estate.** Agents (Settings › Housing › Real estate: jobs, commission, brokerage cut, price limits, approval) list
locations themselves (`fusion_properties.agent`, `agent_name`, `pending` = waiting for a broker), and owners sell their
unit through an agent (`fusion_property_units.sale_price`, `sale_agent`, `sale_agent_name`). Every sale an agent had a
hand in is logged in `fusion_housing_sales`; commission and sale money for someone offline waits in
`fusion_housing_payouts` until they load in. Permissions `housing.agent` and `housing.broker` make someone an agent or
broker whatever their job; in the job, Broker grade and up and the boss are brokers.

Each location has its own ways out: its front door inside (`fusion_properties.door_x/y/z/w`, or the interior
style's `coords` from Settings › Housing when not set) plus extra exits in `fusion_property_exits` (property_id,
label, x, y, z, w). Exits from the older per-style table `fusion_interior_exits` are copied to every location using
that style on start. Client export `MyGarages()` lists the garages of the player's homes. Client and server export `Homes()` lists every location
(`id, label, kind, coords, entrances = every entrance's coords, price, owned = nothing left for sale, taken, capacity`) without owners. Don't read the list from `GlobalState`: clients fetch it, and `GlobalState.fusionHousingV` only goes up when it changes. Inside a home the
player is in routing bucket `50000 + unit id`. Stashes are `home_<location id>_<owner citizenid>`. Vehicles parked in
a home garage have `player_vehicles.garage = 'home_<unit id>'`.

## Door locks (`fusion-doorlock`)

Doors are grouped by building. A building's people walk up and its doors unlock for them (badge entry); restricted
doors (cells, staff rooms) open by hand only. Staff add doors in game (M › Door Locks); settings are in F10 › Settings ›
Door Locks. The same code runs as the Standalone add-on `fusion-doorlocks` on other frameworks, with the same exports
and events, so a script that supports both checks `fusion-doorlock` first:

```lua
local function doorRes()
    for _, r in ipairs({ 'fusion-doorlock', 'fusion-doorlocks' }) do
        if GetResourceState(r) == 'started' then return r end
    end
end
```

| Server export | |
|---|---|
| `SetDoorState(idOrName, locked)` | `locked = true` locks, anything else unlocks. `true` when the door was found. Fires `fusion:doorlock:changed`; starts no auto-lock |
| `GetDoorState(idOrName)` | the door's own lock: `true` / `false`, `nil` for an unknown door |
| `Doors()` | `{ { id, label, building, restricted, coords, coords2 }, … }` (`coords2` is `{ x = 0, y = 0, z = 0 }` on a single door) |
| `SetReleased(owner, doors)` | holds doors unlocked without touching their own lock (a fire alarm). `owner` = your resource name; `doors` = `{ [id] = true }` or a list of ids; `{}` lets go. Replaces what that owner held before; let go by itself when your resource stops |

* A door's **id** is its position, `'x:y:z'` with two decimals (`'1705.32:2653.39:45.74'`); a double door uses its
  first leaf. Use ids, not names: owners rename doors, and a name finds the first match.
* Server event `fusion:doorlock:changed` (`doorId, locked`) fires whenever a door's own lock changes (a key press, an
  auto-lock, `SetDoorState`), not for badge entry holds or releases.
* `GlobalState.fusionDoors` (door id → its lock, only for doors whose lock differs from their *Locked after a server
  restart* setting), `.fusionDoorsReleased` (door id → the resource holding it open) and `.fusionDoorsHeld` (door id →
  `true` while badge entry holds it). Read them with `AddStateBagChangeHandler`; never write them.
* Lock states aren't saved: every door starts at its *Locked after a server restart* setting. A script that runs doors
  on its own clock (a prison schedule) sends its states again a few seconds after `fusion-doorlock` starts
  (`onResourceStart`).
* Every listed door is in GTA's door system as `joaat('fusion_door_<id>_a')` (`_b` for a double door's second leaf).
  Don't add the same door with `AddDoorToSystem` yourself: while Door Locks runs, a map or script that locks its own
  doors should remove its registrations and hand the doors over with `SetDoorState`. Staff can't add a door another
  script still registers ("Another door lock script still runs this door").
* Badge entry counts an escorted person: a ped attached to the escort with `AttachEntityToEntity`, within 4 m.
* Permissions: `doorlock.manage` (settings, adding doors), `doorlock.all` (lock and unlock any door by hand).

## Vinewood sign (`fusion-vinewood`)

Server: `GetSign()` (current text and colors), `SetSign(data)` (same shape; passes the word filter, returns `ok, message`), `IsTextAllowed(row1, row2)`. Read it anywhere from `GlobalState.fusionVinewood`.

## Anticheat (`fusion-anticheat`)

Report suspicious behavior your script detects (e.g. a client asking for a reward it can't have earned):

```lua
exports['fusion-anticheat']:Flag(src, 'courier_exploit', 'Claimed 50 parcels in 10 seconds')
```

It is logged in F10 › Anticheat with the player's position. Custom detection names are logged only; they never kick or ban on their own. Players with `anticheat.bypass` are never flagged. `Flag` returns the action taken (`'log'`; `'cooldown'` for the same detection again within 20 seconds; `'exempt'`; `'none'`).
