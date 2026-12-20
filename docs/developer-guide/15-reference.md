# 15. Export and event reference

Every export of Fusion Menu's resources that other scripts may call, and the events and state bags meant for them, on
one page. Details are in the chapter linked on each row. Anything not listed here (net events named
`fusion:*:client:*`, `fusion:internal:*`, `fusion:cb:*`, exports used only between Fusion's own resources) is internal
and may change.

## The `Fusion` library (`@fusion-core/lib/init.lua`)

| Server | Client | Chapter |
|---|---|---|
| `Fusion.Ready()` | `Fusion.Ready()`, `Fusion.IsLoaded()` | [1](01-getting-started.md) |
| `Fusion.GetPlayer(src)`, `Fusion.GetPlayerData(src)`, `Fusion.GetPlayers()` | `Fusion.GetPlayerData()` | [2](02-players-and-identifiers.md) |
| `Fusion.AddMoney`, `Fusion.RemoveMoney`, `Fusion.GetMoney` | | [4](04-economy.md) |
| `Fusion.AddItem`, `Fusion.RemoveItem`, `Fusion.HasItem`, `Fusion.GetItem` | | [5](05-items-and-inventory.md) |
| `Fusion.Perms.Register`, `Fusion.Perms.Has(src, node)` | `Fusion.Perms.Has(node)` | [6](06-permissions-and-roles.md) |
| `Fusion.Settings.Register`, `Get`, `Enabled`, `OnChange` | `Fusion.Settings.Get`, `Enabled`, `OnChange` | [7](07-settings.md) |
| `Fusion.Notify(src, msg, type, ms, title)` | `Fusion.Notify`, `Fusion.Menu.Register` / `Open` / `Refresh` / `Back` / `Close` / `IsOpen` / `AddRootEntry`, `Fusion.Input`, `Fusion.Confirm`, `Fusion.Progress`, `Fusion.TextUI.Show` / `Hide`, `Fusion.Radial`, `Fusion.SetHud`, `Fusion.Key.Pressed` / `Held` / `Label` | [8](08-ui.md) |
| `Fusion.Callback.Register` | `Fusion.Callback.Await`, `Fusion.Callback.Trigger` | [9](09-callbacks-and-events.md) |
| `Fusion.Log`, `Fusion.KV(owner)` | | [9](09-callbacks-and-events.md) |
| `Fusion.ProvideExport(resource, name, fn)` | `Fusion.ProvideExport` | [9](09-callbacks-and-events.md#answering-another-scripts-exports) |
| `Fusion.Resource`, `Fusion.IsServer` | same | [1](01-getting-started.md) |

## `FusionPrompt` (`@fusion-core/shared/fusion-prompts.lua`)

Client: `Offer(distance, gear)`, `Clear()`, `Busy(on, opts)`, `Blocked()`, `OthersBusy()`, `OtherShowing()`,
`ClimbOnly()`, `HelpBox(rows)`, `HelpText(text)`, `GearAt(veh, pos, ids, legacyKey, slack)`, `HasLayout(veh)`,
`Layout(model)`, `SpotDistance(veh, pos, key)`, `Reach`. Server: `Gear(list)`. Both: `Spots(key, command, label, ids)`.
See [chapter 14](14-prompts-and-vehicle-storage.md).

## fusion-core exports

### Server

| Export | Chapter |
|---|---|
| `IsReady()` | [1](01-getting-started.md) |
| `GetPlayer(src)`, `GetPlayerData(src)`, `GetLoadedPlayers()`, `GetPlayerByCitizenId(cid)`, `GetOfflinePlayer(cid)`, `SavePlayer(src)`, `SetPlayerMetadata(src, key, value)`, `SetJob(src, job, grade)`, `GetIdentifiers(src)`, `BanPlayer(src, reason, seconds, by)` | [2](02-players-and-identifiers.md) |
| `GetRegistry(kind)`, `SaveRegistry(kind, name, data)` | [3](03-jobs-and-gangs.md), [5](05-items-and-inventory.md) |
| `GetSocietyMoney(name)`, `AddSocietyMoney(name, amount)`, `RemoveSocietyMoney(name, amount)` | [3](03-jobs-and-gangs.md) |
| `AddMoney(src, account, amount, reason)`, `RemoveMoney(...)`, `GetMoney(src, account)` | [4](04-economy.md) |
| `AddItem(src, name, amount, info, slot, reason)`, `RemoveItem(src, name, amount, slot, reason)`, `HasItem(src, items, amount)`, `GetItemDefinition(name)`, `GetPlayerItems(src)`, `SetPlayerItems(src, items)`, `GetInventoryLimits()`, `CreateUseableItem(name, cb)`, `GetUsableItem(name)` | [5](05-items-and-inventory.md) |
| `RegisterPermission(node, label, category, description, defaultRoles)`, `HasPermission(src, node)`, `GetPlayerRoles(src)`, `CanTarget(src, target)` | [6](06-permissions-and-roles.md) |
| `RegisterSettings(module, schema)`, `GetSettings(module)`, `GetSetting(module, key)`, `SetSetting(module, key, value)`, `IsModuleEnabled(resource)` | [7](07-settings.md) |
| `Log(category, message, src, data)`, `KVGet(owner, key, default)`, `KVSet(owner, key, value)`, `ProvideExport(resource, name, fn)` | [9](09-callbacks-and-events.md) |
| `GetPostal(coords)` | [10](10-modules-and-world.md#postal-codes) |
| `GetCoreObject(filters)` | [11](11-qbcore-compatibility.md) |

### Client

| Export | Chapter |
|---|---|
| `IsReady()`, `IsLoggedIn()`, `GetPlayerData()` | [1](01-getting-started.md), [2](02-players-and-identifiers.md) |
| `HasItem(items, amount)`, `GetRegistry(kind)` (`items`, `jobs`, `gangs`) | [5](05-items-and-inventory.md) |
| `HasPermission(node)` | [6](06-permissions-and-roles.md) |
| `GetSettings(module)`, `GetSetting(module, key)` | [7](07-settings.md) |
| `Notify`, `Input`, `Confirm`, `Progress`, `IsProgressActive`, `ShowTextUI`, `HideTextUI`, `Radial`, `SetHud`, `OpenContext`, `CloseContext`, `HasUIFocus`, `KeyPressed`, `KeyHeld`, `KeyLabel`, `AddRootEntry` | [8](08-ui.md) |
| `HideHud(on, reason)`, `IsHudHidden()`, `GetSpeedLimit(coords)` | [8](08-ui.md#hiding-the-hud) |
| `IsStreamerHidden(key)`, `IsStreamerMode()`, `IsVideoMode()`, `IsRecording()` | [8](08-ui.md#streamer-mode-video-mode-and-recording) |
| `GetVehicleProperties(veh)`, `SetVehicleProperties(veh, props)`, `LoadModel(model)`, `GetVehicleInFront(distance)`, `GetClosestPlayer(coords, maxDistance)`, `Teleport(coords)` | [10](10-modules-and-world.md#spawning-and-properties) |
| `GetPostal(coords)`, `GetLoadedMapPieces()` | [10](10-modules-and-world.md) |
| `GetCoreObject()` | [11](11-qbcore-compatibility.md) |

## Module exports

| Resource | Server | Client |
|---|---|---|
| `fusion-inventory` | `OpenStash`, `OpenShop`, `GetContainer`, `UseItem`, plus every `qb-inventory` export | `OpenInventory`, `CloseInventory`, `IsOpen`, `IsInventoryOpen`, `HasItem`, `CurrentWeapon` |
| `fusion-vehicles` | `GiveKeys`, `RemoveKeys`, `HasKeys(src, plate)`, `RecordVehiclePurchase`, `ImpoundVehicle`, `GetImpounds` | `HasKeys(plate)`, `IsSeatbeltOn` |
| `fusion-fuel` | `GetFuel`, `SetFuel` | `GetFuel`, `SetFuel` |
| `fusion-voice` | `setPlayerRadio`, `setPlayerCall`, `getPlayersInRadioChannel` | `setRadioChannel`, `addPlayerToRadio`, `removePlayerFromRadio`, `setCallChannel`, `addPlayerToCall`, `removePlayerFromCall`, `setRadioVolume`, `setCallVolume`, `getRadioVolume`, `getCallVolume` |
| `fusion-phone` | `SendDispatch`, `SendEmergencyAlert` | `IsOpen` |
| `fusion-emergency` | `AddBolo` | |
| `fusion-hospital` | `RevivePlayer` | `IsDead`, `IsDowned` |
| `fusion-jail` | `JailPlayer`, `ReleasePlayer` | `IsJailed`, `GetJailTime` |
| `fusion-weather` | `StartWeatherEvent`, `StopWeatherEvent`, `GetWeatherEvent` | `DisableSync`, `EnableSync` |
| `fusion-appearance` | | `GetSkin`, `ApplySkin`, `ApplyClothing`, `LoadSkin`, `SaveSkin`, `OpenEditor` |
| `fusion-weapons` | | `SpawnWeapon`, `OpenWheel`, `GetWeaponComponents` |
| `fusion-housing` | `GetProperty`, `GetUnit`, `Homes`, `GetOwnedProperties`, `GetOwnedUnits`, `GetSpawnHomes`, `HasKey`, `GetInside`, `GetGarage`, `CanUseGarage`, `IsRealEstateAgent`, `ForecloseHome` | `Homes`, `MyGarages` |
| `fusion-doorlock` | `SetDoorState`, `GetDoorState`, `Doors`, `SetReleased` | |
| `fusion-vinewood` | `GetSign`, `SetSign`, `IsTextAllowed` | |
| `fusion-anticheat` | `Flag` | |
| `fusion-target` | | the qb-target and ox_target APIs ([chapter 8](08-ui.md#third-eye-targeting)) |

See [chapter 10](10-modules-and-world.md) for arguments and returns.

## Events for other scripts

| Event | Side | Arguments |
|---|---|---|
| `fusion:server:ready` | server | — |
| `fusion:server:playerLoaded` | server | `src, PlayerData, isNew` |
| `fusion:server:playerSpawned` | server | `src, PlayerData` |
| `fusion:server:playerUnloaded` | server | `src, citizenid` |
| `fusion:server:characterDeleted` | server | `citizenid` |
| `fusion:server:inventoryUpdated` | server | `src` |
| `fusion:settings:changed` / `fusion:settings:reset` | server (`changed` also client) | `module, key, value` / `module` |
| `fusion:permissions:changed` | server | — |
| `fusion:registry:updated` | server | `kind, name, data` |
| `fusion:inventory:server:purchased` | server | `src, itemName, amount, cost, shopLabel` |
| `fusion:vehicles:server:ownerChanged` | server | `plate` |
| `fusion:weather:alertIssued` | server | `kind, label, alertText` |
| `fusion:doorlock:changed` | server | `doorId, locked` |
| `fusion:client:ready` | client | — |
| `fusion:client:playerLoaded` | client | `PlayerData, isNew` |
| `fusion:client:spawned` | client | `isNew, home` |
| `fusion:client:playerDataUpdated` | client | `PlayerData` |
| `fusion:client:playerUnloaded` | client | — |
| `fusion:client:moneyChanged` | client | `account, amount, 'add'/'remove', newBalance` |
| `fusion:client:inventoryUpdated` | client | `items` |
| `fusion:client:permissionsUpdated` | client | — |
| `fusion:client:registryUpdated` | client | `kind, name, data` |
| `fusion:client:privacyChanged` | client | `hidden, videoMode` |
| `fusion:client:densityChanged` | client | — |
| `fusion:vehicles:client:spawned` | client | `vehicle, model` |
| `seatbelt:client:ToggleSeatbelt` | client | `belted` |
| `fusion:appearance:client:saved` / `changed` | client | `skin` / — |

Events you may trigger and the QBCore events are listed in [chapter 9](09-callbacks-and-events.md#events-you-can-trigger)
and [chapter 11](11-qbcore-compatibility.md#events).

## State bags

| State bag | Set by |
|---|---|
| `Player(src).state.citizenid`, `.isLoggedIn` | fusion-core |
| `Player(src).state.isDown` | fusion-hospital |
| `Player(src).state.radioChannel`, `.callChannel`, `.voiceBucket`; `LocalPlayer.state.proximity` | fusion-voice |
| `Player(src).state.fusionNoSavePosition` | fusion-housing |
| `Entity(veh).state.fuel` | fusion-fuel, fusion-vehicles |
| `Entity(veh).state.fusionLocked`, `.fusionSpawnedBy`, `.fusionModel` | fusion-vehicles |
| `Entity(veh).state.fusionEls` | fusion-emergency |
| `GlobalState.fusionBuild` | fusion-core |
| `GlobalState.fusionWeather`, `.fusionClock`, `.fusionWeatherEvent` | fusion-weather |
| `GlobalState.fusionVinewood` | fusion-vinewood |
| `GlobalState.fusionVoice` | fusion-voice |
| `GlobalState.fusionDoors`, `.fusionDoorsReleased`, `.fusionDoorsHeld` | fusion-doorlock |
| `GlobalState.fusionHousingV` | fusion-housing (a version number; fetch the list with `Homes()`) |
| `LocalPlayer.state.blind`, `.disableRadio` | **your script** ([chapter 9](09-callbacks-and-events.md#state-bags)) |

Read them; never write the ones Fusion sets.
