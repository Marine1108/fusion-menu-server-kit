# 13. Best practices and release checklist

## Security

* **The server decides.** Clients can be modified and can trigger any event with any arguments. Every reward, payment, item, job change or permission check happens on the server, inside a callback or server event, after checking:
  * the player has a character (`Fusion.GetPlayerData(src)` isn't `nil`),
  * the permission (`Fusion.Perms.Has(src, node)`) or job (`pd.job.name`, `pd.job.onduty`),
  * the player is where they should be (`#(GetEntityCoords(GetPlayerPed(src)) - expected) < 10.0`),
  * amounts and item names are ones **you** chose (look them up from your settings; never take a price or reward from the client),
  * cooldowns (a client can call your event 100 times a second).
* Report impossible requests with `exports['fusion-anticheat']:Flag(src, 'yourscript_reason', details)` instead of silently ignoring them, so staff see who is probing your events.
* Never trigger Fusion's internal events (`fusion:*:client:*`, `fusion:internal:*`) and never write Fusion's state bags or `fusion_*` tables.
* Keep secrets (API keys, webhooks) in `private = true` settings fields: they never reach clients.

## Integration

* Use **permissions and settings** instead of config files and admin identifier lists. Owners expect to configure everything in F10.
* Let owners choose jobs, items, accounts and places through settings (`source = 'jobs'`, `'items'`, `'moneyTypes'`; `vector3` fields with "Use my position").
* Don't hard-code job names or labels: owners rename and delete jobs. Use job **types** (`leo`, `ems`) where you mean a group.
* Add your items and jobs **only if they're missing**, so owners' edits survive.
* Give every money change a clear `reason`.
* Use Fusion's UI (notifications, menus, progress, input, third eye) so your script matches the server's theme and the player's key bindings.
* Build prompts with `Fusion.Key.Label('interact')`, never a hard-coded "E".
* Follow the shared standards: show walk-up prompts only when `FusionPrompt.Offer` allows it, call `FusionPrompt.Busy` while the player is busy with your script, and keep gear in vehicles through vehicle storage ([chapter 14](14-prompts-and-vehicle-storage.md)).
* Check that an optional module runs before relying on it (`IsModuleEnabled` on the server, `GetResourceState` on the client).
* Clean up on `fusion:client:playerUnloaded` (character switch) as well as `onResourceStop`.

## Performance

Test on a busy server, not an empty one: what costs nothing with five players and ten doors can drop frames or time
players out with two hundred players and a thousand doors.

* **No idle per-frame loops.** No `while true do Wait(0)` while your feature isn't in use. Sleep 250–1000 ms when
  idle or far away, and run every frame only while something is active and near (or use the third eye / zones).
* **No exports every frame.** Each cross-resource export call copies its whole result (all of `PlayerData`, a whole
  registry). Use the library, which caches: `Fusion.GetPlayerData()`, `Fusion.IsLoaded()` and `Fusion.Perms.Has()`
  on the client keep their answer for a second, and `Fusion.Settings.Get` is cached until a setting changes. Turn
  settings lists into lookup sets once, and rebuild them in `Fusion.Settings.OnChange`.
* **`GetCoreObject` once**, at the top of the file ([chapter 11](11-qbcore-compatibility.md#getcoreobject-call-it-once)).
* **Distance first.** Check distance (or a model hash set) before you read a state bag or call an export. Keep
  `GetGamePool` results for 250–500 ms instead of calling it every frame, and never run synchronous raycasts in a loop
  over many entities.
* **State bag handlers, not polling.** Never read `GlobalState.x` every frame or per entity: keep a copy updated with
  `AddStateBagChangeHandler(key, 'global', function(_, _, value) … end)`. Prefer change handlers to polling every
  player or vehicle.
* **Keep `GlobalState` small.** Every `GlobalState` key goes to every joining player at once, even one set with
  replication off. A big list there (hundreds of doors, homes or places) can time joining players out on a large
  server. Put a version number in `GlobalState` and let clients fetch the list, or send big data with
  `TriggerLatentClientEvent`.
* **Joining players.** Send per-player data only after that player's client asks for it (a server event your client
  triggers once it's loaded), never from a loop over `GetPlayers()`: that includes players still on the loading
  screen.
* **Server.** Don't resend unchanged data on a timer. When many players get the same data, build it once.
* **NUI.** Send a message only when something changed, and update the page in place.
* Cache `Fusion.KV` and database reads; don't query per frame or per player per second.

## Naming

* Don't name your resource `fusion-*`. That prefix is Fusion's, and Fusion's installers and update tools treat `fusion-*` folders as part of the framework.
* Prefix everything global: events (`courier:server:start`), callbacks (`courier:getRoute`), permission nodes (`courier.use`), settings modules (`courier`), metadata keys (`courier_level`), KV owners (`courier`).

## Linux servers

Many servers run Linux, where file names are **case-sensitive**: `Parcel.png` and `parcel.png` are different files, and so are `Client.lua` and `client.lua`. Match the case in `fxmanifest.lua`, `LoadResourceFile`, NUI paths and item `image` names exactly. Use lowercase file names to be safe.

## Paid scripts and Cfx.re escrow

Fusion itself is escrowed. If you sell your script with Asset Escrow too:

* `lua54 'yes'` is required.
* Files other resources load with `@yourscript/...`, and anything owners must read, go in `escrow_ignore`.
* Fusion's settings pages replace config files, so you usually don't need an editable `config.lua` at all.

## Where owners put your script

Owners install third-party scripts in `resources/[addons]` (or `[qb]` for QBCore scripts), optionally in sub-folders, and Fusion starts them automatically.

**Start order.** `server.cfg` starts `[qb]` and `[addons]` as whole folders (`ensure [qb]`), in no guaranteed order. If your script needs another resource running first:

* best: list it as a `dependency` in your `fxmanifest.lua`, and FiveM starts it first wherever it sits;
* otherwise tell owners to put your script in `resources/[standalone]` and add `ensure yourscript` above `ensure [qb]` in `server.cfg`.

**screenshot-basic is always there.** Every Fusion server has it (`resources/[standalone]/screenshot-basic`), started before `[qb]` and `[addons]`. Use its exports directly (`exports['screenshot-basic']:requestScreenshotUpload(...)` on the client, `requestClientScreenshot(...)` on the server), and don't ship or tell owners to install another copy. Their `install-script` tool installs a zipped script and keeps their configs across updates. In your readme, list:

1. requirements (`fusion-core`, or QBCore, plus anything else),
2. item pictures to copy to `fusion-inventory/html/images/`,
3. what to configure in **F10 › Settings › Your Script** and which permissions to grant in **F10 › Roles & Permissions**.

## Release checklist

- [ ] Works on a fresh Fusion server with no extra config, using the defaults of your settings page
- [ ] Every server event and callback checks the player, permission or job, distance, amounts and cooldowns
- [ ] Permission nodes registered with labels, descriptions and sensible default roles
- [ ] Settings page has descriptions; private fields marked `private`
- [ ] Items and jobs added only when missing; pictures included and lowercase
- [ ] Money changes have reasons; purchases take money before handing out goods
- [ ] Works with the economy turned off
- [ ] No permanent `Wait(0)` loops; no exports, `GetCoreObject` or `GlobalState` reads every frame; resmon below 0.05 ms idle
- [ ] Prompts go through `FusionPrompt.Offer`, busy states through `FusionPrompt.Busy`
- [ ] Large data reaches players on request, not in `GlobalState` or a sweep over every player
- [ ] Cleans up on resource stop and character switch
- [ ] Tested on Linux (or at least: all file names lowercase and matching)
- [ ] No resource name or global names starting with `fusion`

## Fusion updates and your code

`fusion-updater` replaces Fusion's files while the server runs: it stops every Fusion module (and so every
resource that depends on them), installs, and starts them again. Your resources get a normal stop and start, so
handle `onResourceStop` / `onResourceStart` like for any restart. Never keep a modified copy of a Fusion file:
the updater keeps your edited version and puts Fusion's new one beside it as `.new`, so the edited file stops
getting fixes.

## Shipping updates of your own script

* Keep settings in Fusion (F10 › Settings) or in a `config.lua` with simple `Config.X = value` lines: owners update
  your script with `install-script.bat` / `install-script.sh`, which keeps their edited `config.lua` and puts yours
  beside it as `config.lua.new`.
* Add new config keys with safe defaults, so an owner's old `config.lua` keeps working.
* Bump `version` in your `fxmanifest.lua`: the Fusion support file and F10 › Script Configs show it.
* Never rename your resource folder in an update: owners' `ensure` lines and saved settings use the name.
