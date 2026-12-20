# 11. QBCore compatibility

Fusion ships its own `qb-core` resource: a compatibility layer that answers QBCore's API with Fusion's data. **Unmodified QBCore scripts run on Fusion.** Owners put them in `resources/[qb]` and start them.

## What works

```lua
local QBCore = exports['qb-core']:GetCoreObject()
```

### Server: `QBCore.Functions`

`GetPlayer`, `GetPlayerByCitizenId`, `GetOfflinePlayerByCitizenId`, `GetPlayerByLicense`, `GetPlayerByPhone`, `GetPlayerByAccount`, `GetPlayerByCharInfo`, `GetPlayers`, `GetQBPlayers`, `GetSource`, `GetIdentifier`, `GetCoords`, `GetClosestPlayer`, `GetPlayersOnDuty`, `GetDutyCount`, `CreateCallback`, `TriggerCallback`, `TriggerClientCallback`, `CreateUseableItem`, `CanUseItem`, `UseItem`, `HasItem`, `HasPermission`, `GetPermission`, `AddPermission`, `RemovePermission`, `IsWhitelisted`, `IsOptin`, `ToggleOptin`, `IsPlayerBanned`, `IsLicenseInUse`, `Kick`, `Notify`, `SpawnVehicle`, `CreateVehicle`, `SetPlayerBucket`, `SetEntityBucket`, `GetPlayersInBucket`, `GetEntitiesInBucket`, `GetBucketObjects`, `SetDefaultVehicleExtras`, `ChangeVehicleExtra`, `PrepForSQL`, `GetDatabaseInfo`, `Debug`, `ShowError`, `ShowSuccess`, plus the shared helpers (`RandomStr`, `RandomInt`, `SplitStr`, `Trim`, `FirstToUpper`, `Round`). On the server, `GetClosestPlayer` returns `nil` and `GetBucketObjects` returns empty tables.

`QBCore.Commands.Add(name, help, args, argsRequired, cb, permission)`, `QBCore.Commands.Refresh(src)`, `QBCore.Player.Login`, `Logout`, `Save`, `CreatePlayer`, `CheckPlayerData`, `DeleteCharacter`, `GetTotalWeight`, `CreateCitizenId`. `QBCore.Players` holds the loaded players. The old `TriggerEvent('QBCore:GetObject', cb)` works on the server.

### Client: `QBCore.Functions`

`GetPlayerData` (returns the data, or passes it to a callback), `TriggerCallback`, `CreateClientCallback`, `TriggerClientCallback`, `HasItem`, `Notify`, `Progressbar`, `DrawText`, `DrawTextUI`, `GetCoords`, `GetClosestPlayer`, `GetPlayersFromCoords`, `GetClosestVehicle`, `GetClosestVehicleInDirection`, `GetClosestPed`, `GetClosestObject`, `GetClosestBone`, `GetBoneDistance`, `GetPlayers`, `GetPeds`, `GetVehicles`, `GetObjects`, `GetVehicleLabel`, `GetStreetNametAtCoords`, `GetZoneAtCoords`, `GetCardinalDirection`, `GetCurrentTime`, `GetGroundZCoord`, `IsWearingGloves`, `LoadModel`, `LoadAnimSet`, `RequestAnimDict`, `PlayAnim`, `LookAtEntity`, `AttachProp`, `SpawnClear`, `LoadParticleDictionary`, `StartParticleAtCoord`, `StartParticleOnEntity`, `SpawnVehicle`, `DeleteVehicle`, `GetPlate`, `GetVehicleProperties`, `SetVehicleProperties`.

`Progressbar` uses Fusion's bar: `propTwo` is ignored, and the bar always stops when the player dies (`useWhileDead` is ignored).

### The player object

`Player.PlayerData` ([chapter 2](02-players-and-identifiers.md)) and `Player.Functions`:

`UpdatePlayerData`, `SetJob`, `SetGang`, `SetJobDuty`, `SetPlayerData`, `SetMetaData`, `GetMetaData`, `AddJobReputation`, `AddRep`, `RemoveRep`, `GetRep`, `AddMoney`, `RemoveMoney`, `SetMoney`, `GetMoney`, `SetCreditCard`, `AddItem`, `RemoveItem`, `SetInventory`, `ClearInventory`, `GetItemByName`, `GetItemsByName`, `GetItemBySlot`, `SetItemInfo`, `GetTotalWeight`, `HasItem`, `GetCardSlot`, `Save`, `Logout`, `AddMethod`, `AddField`.

### Shared data

`QBCore.Shared.Items`, `Jobs`, `Gangs`, `Vehicles`, `VehicleHashes`, `Weapons` and `StarterItems` come from Fusion's registries and settings (editable in F10). When an owner edits them, Fusion fires `QBCore:Server:UpdateObject` / `QBCore:Client:UpdateObject`; get the object again then (below).

### qb-core exports (server)

`GetCoreObject`, `GetCoreVersion`, `AddItem`, `AddItems`, `UpdateItem`, `RemoveItem`, `AddJob`, `AddJobs`, `UpdateJob`, `RemoveJob`, `AddGang`, `AddGangs`, `UpdateGang`, `RemoveGang`, `SetMethod`, `SetField`, `AddPlayerMethod`, `AddPlayerField`, `ExploitBan`. Items, jobs and gangs added this way are **saved** in Fusion's registry and become editable in F10.

### `GetCoreObject`: call it once

```lua
local QBCore = exports['qb-core']:GetCoreObject()   -- at the top of the file, once

RegisterNetEvent('QBCore:Client:UpdateObject', function()   -- QBCore:Server:UpdateObject on the server
    QBCore = exports['qb-core']:GetCoreObject()
end)
```

* **Never call `GetCoreObject` per frame, per player or per item.** Each call builds a new object and copies it across
  to your resource: every item, job, gang, vehicle and weapon, plus (on the client) the whole `PlayerData`. On a big
  server that is megabytes per call, and it shows as hitches.
* What you get is a **copy**. `QBCore.Functions.*` work on live data, but `QBCore.Shared`, `QBCore.Config`,
  `QBCore.Players` and the client's `QBCore.PlayerData` don't change after the call. On the client, read player data
  with `QBCore.Functions.GetPlayerData()` (or keep the copy from `QBCore:Player:SetPlayerData`), never from the
  object you got at start.
* `GetCoreObject({ 'Functions', 'Shared' })` or `GetCoreObject('Functions')` returns only those parts, which is cheaper.
* Player objects from `QBCore.Functions.GetPlayer` are copies too: their `Functions` change the real player, but read
  `Player.PlayerData` again after a change.

### Events

Server: `QBCore:Server:PlayerLoaded`, `QBCore:Server:OnPlayerUnload`, `QBCore:Server:OnJobUpdate`, `QBCore:Server:OnGangUpdate`, `QBCore:Server:SetDuty`, `QBCore:Server:OnMoneyChange`, `QBCore:Server:UpdateObject`, `QBCore:Server:SetMetaData` (from clients: only `hunger`, `thirst`, `stress`, `armor`, `commandbinds`, `phone`, `phonedata`, `isdead`, `inlaststand`, `ishandcuffed`, `status`, `walkstyle`, `fitbit`, `callsign`, `inside`, `tracker`, `currentapartment`), `QBCore:Server:UseItem`, `QBCore:CallCommand`, `QBCore:UpdatePlayer`, `QBCore:Server:TriggerCallback`, `QBCore:Server:TriggerClientCallback`, `QBCore:Server:CloseServer` / `OpenServer` (staff with `admin.settings`).

Client: `QBCore:Client:OnPlayerLoaded`, `QBCore:Client:OnPlayerUnload`, `QBCore:Client:OnJobUpdate`, `QBCore:Client:OnGangUpdate`, `QBCore:Client:SetDuty`, `QBCore:Client:OnMoneyChange`, `QBCore:Player:SetPlayerData`, `QBCore:Client:UpdateObject`, `QBCore:Client:OnSharedUpdate`, `QBCore:Client:OnSharedUpdateMultiple`, `QBCore:Notify`, `QBCore:Client:EnteringVehicle`, `QBCore:Client:EnteredVehicle`, `QBCore:Client:LeftVehicle`, `QBCore:Command:SpawnVehicle`, `DeleteVehicle`, `TeleportToPlayer`, `TeleportToCoords`, `GoToMarker`, `QBCore:Client:UseItem`, `hud:client:UpdateNeeds`, `hud:client:OnMoneyChange`.

### Other resources Fusion answers for

| Resource | Answered by |
|---|---|
| `qb-inventory` | fusion-inventory (exports, `inventory:server:OpenInventory`, `inventory:client:ItemBox`, `inventory:client:requiredItems`, stashes, shops) |
| `qb-target` | fusion-target (full API, [chapter 8](08-ui.md#third-eye-targeting)) |
| `ox_target` | fusion-target (ox_target API, [chapter 8](08-ui.md#ox_target-api)) |
| `qb-menu`, `qb-input`, `progressbar` | fusion-core UI (small resources by those names in `[fusion]/[compat]`, so their resource state is `started`) |
| `qb-vehiclekeys` | fusion-vehicles |
| `qb-management`, `qb-banking` | fusion-core society accounts |
| `qb-weathersync` | fusion-weather |
| `qb-clothing`, `illenium-appearance` (main events) | fusion-appearance |
| `qb-vehicleshop` (purchase events are watched for refunds) | fusion-vehicles |
| `qb-ambulancejob` (`hospital:*` events), `qb-prison` (`prison:*`, `police:server:JailPlayer`) | fusion-hospital, fusion-jail |
| `pma-voice` | fusion-voice |
| `LegacyFuel`, `cdn-fuel`, `ps-fuel`, `lj-fuel`, `qb-fuel` | fusion-fuel |
| `nearest-postal` | fusion-core postals |

### Database

QBCore's tables keep QBCore's columns: `players`, `player_vehicles`, `playerskins`, `player_outfits`, `bans`, `management_funds`, `inventories` ([chapter 12](12-database.md)). Scripts that query them directly keep working.

## Don't depend on these (they're replaced)

Owners don't install these on Fusion, because Fusion does their job: `qb-core` (the real one), `qb-inventory`, `qb-target`, `qb-menu`, `qb-input`, `progressbar`, `qb-multicharacter`, `qb-spawn`, `qb-apartments` (spawn), `qb-garages`, `qb-shops`, `qb-clothing`, `illenium-appearance`, `qb-vehiclekeys`, `qb-weathersync`, `qb-ambulancejob`, `qb-prison`, `qb-management`, `qb-banking`, `LegacyFuel`, `qb-hud`. Calling their **exports and events** is fine (Fusion answers); requiring their **files** (`@qb-inventory/...`) is not. `qb-core`, `qb-menu`, `qb-input` and `progressbar` are real (compatibility) resources, and Fusion's modules `provide` `qb-inventory`, `qb-target`, `ox_target`, `qb-vehiclekeys`, `qb-weathersync` and `LegacyFuel`, so `dependency` lines on those names are satisfied while the module runs.

`@qb-core/shared/locale.lua` is provided, so `Locale:new{ … }` translations work.

## Known differences

* `PlayerData.money` contains every money type the owner configured, not just `cash`, `bank`, `crypto`.
* With the economy off, `RemoveMoney` succeeds without charging ([chapter 4](04-economy.md#economy-off-servers)).
* `QBCore.Config` reflects Fusion's settings; editing it at runtime has no effect. Use settings instead.
* Scripts that read files or internal state of a specific QB resource may need small changes.
* PolyZone isn't bundled: scripts that use PolyZone directly need it installed.
* `QBCore.Functions.HasPermission` checks Fusion permission nodes first (`'admin'` → `qbcore.admin`), then ACE ([chapter 6](06-permissions-and-roles.md#qbcore-permission-levels)).
* `exports['qb-core']:AddItem` / `AddJob` / `AddGang` return `false, 'item_exists'` (and so on) for a name already there, so owners' edits survive. `UpdateItem` / `UpdateJob` / `UpdateGang` overwrite.

## Porting a QBCore script

Most need no changes. Check these:

1. **Item pictures**: copy them to `fusion-inventory/html/images/` ([chapter 5](05-items-and-inventory.md#item-pictures)).
2. **Items and jobs** the script adds in `qb-core/shared/*.lua`: add them with `exports['qb-core']:AddItem` / `AddJob`
   at start, or ask owners to add them in F10 › Items / Jobs.
3. **Config keys** like `Config.Framework`, `Config.Inventory`, `Config.Target`: F10 › Script Configs sets them
   ([chapter 7](07-settings.md#your-config-file-in-f10--script-configs)).
4. **`GetCoreObject` in a loop**: move it to the top of the file.
5. **Prompts** drawn with `DrawText3D` or `exports['qb-core']:DrawText`: gate them with `FusionPrompt.Offer`
   ([chapter 14](14-prompts-and-vehicle-storage.md)) so they don't fight Fusion's own prompts.
6. Optional extras: a settings page and permission nodes behind `GetResourceState('fusion-core') == 'started'`.

## Porting an ESX script

Fusion has no ESX layer: `es_extended` exports and `esx:*` events are not answered. Port the script to the Fusion API
(or the QBCore API). The usual replacements:

| ESX | Fusion |
|---|---|
| `ESX.GetPlayerFromId(src)` | `Fusion.GetPlayer(src)` (player object) or `Fusion.GetPlayerData(src)` |
| `xPlayer.identifier` | `PlayerData.citizenid` (per character) |
| `xPlayer.getMoney()` / `addMoney` / `removeMoney` | `Fusion.GetMoney(src, 'cash')` / `Fusion.AddMoney(src, 'cash', n, reason)` / `Fusion.RemoveMoney(...)` |
| `xPlayer.getAccount('bank')`, `addAccountMoney('bank', n)` | `Fusion.GetMoney(src, 'bank')`, `Fusion.AddMoney(src, 'bank', n, reason)` |
| `black_money` account | ask owners to add a money type and pick it with a `source = 'moneyTypes'` setting |
| `xPlayer.addInventoryItem` / `removeInventoryItem` / `getInventoryItem(name).count` | `Fusion.AddItem` / `Fusion.RemoveItem` / `Player.Functions.GetItemByName(name)` (`.amount`) |
| `xPlayer.job.name`, `xPlayer.job.grade` | `PlayerData.job.name`, `PlayerData.job.grade.level` |
| `xPlayer.setJob(name, grade)` | `exports['fusion-core']:SetJob(src, name, grade)` |
| `ESX.RegisterServerCallback` / `ESX.TriggerServerCallback` | `Fusion.Callback.Register` / `Fusion.Callback.Trigger` (or `Await`) |
| `ESX.RegisterUsableItem` | `exports['fusion-core']:CreateUseableItem` |
| `ESX.ShowNotification` / `xPlayer.showNotification` | `Fusion.Notify` (client) / `Fusion.Notify(src, …)` |
| `ESX.GetPlayerData()` (client) | `Fusion.GetPlayerData()` |
| `esx:playerLoaded` / `esx:onPlayerLogout` | `fusion:server:playerLoaded` / `fusion:server:playerUnloaded` (client: `fusion:client:playerLoaded` / `playerUnloaded`) |
| `esx:setJob` | `QBCore:Server:OnJobUpdate` / `QBCore:Client:OnJobUpdate` |
| `esx_addonaccount` `society_<job>` | `exports['fusion-core']:GetSocietyMoney` / `AddSocietyMoney` / `RemoveSocietyMoney` |
| `users` table | `players` (one row per character, JSON columns, [chapter 12](12-database.md)) |
| `owned_vehicles` | `player_vehicles` |
