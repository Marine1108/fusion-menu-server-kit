# 7. In-game settings

Fusion servers have **no config files**. Instead, a script declares a **settings schema** and Fusion builds a page for it in **F10 › Settings**, stores the values in the database, and syncs them to every client. Owners change your script without touching files, and changes apply live.

## Registering a page (server)

```lua
Fusion.Settings.Register('courier', {
    label = 'Courier Job',          -- page title
    icon = 'package',               -- icon name (see below)
    description = 'Parcel deliveries for the courier job.',
    order = 60,                     -- position in the list (lower = higher)
    fields = {
        { key = 'enabled', type = 'toggle', label = 'Enable deliveries', default = true },
        { key = 'pay', type = 'number', label = 'Pay per parcel', default = 120, min = 0, max = 10000, section = 'Pay' },
        { key = 'bonusChance', type = 'slider', label = 'Bonus chance (%)', default = 10, min = 0, max = 100, step = 5, section = 'Pay' },
        { key = 'account', type = 'select', label = 'Pay into', default = 'bank', source = 'moneyTypes', section = 'Pay' },
        { key = 'depot', type = 'vector4', label = 'Depot', default = { x = 78.7, y = 111.9, z = 81.2, w = 160.0 }, section = 'Places' },
        { key = 'apiKey', type = 'text', label = 'Tracking API key', default = '', private = true, section = 'Advanced' },
    },
})
```

The **module name** (`'courier'`) is how you read values. Pick something unique to your script.

Register at the top level of a server file. Changing `fields` in an update is fine: new fields get their defaults, removed ones are ignored. While your resource is stopped its page is hidden; the saved values stay.

## Reading values (server and client)

```lua
local s = Fusion.Settings.Get('courier')            -- whole page: { enabled = true, pay = 120, … }
local pay = Fusion.Settings.Get('courier', 'pay')   -- one value
if Fusion.Settings.Enabled('courier') then … end    -- shortcut for the 'enabled' toggle

Fusion.Settings.OnChange('courier', function(key, value)
    -- called when an owner saves (key/value), or with nil, nil when the page was reset
end)
```

Read values when you use them (they can change any time) rather than copying them once at start. Treat the returned table as read-only: the library keeps it as its cache. `OnChange` also runs with `nil, nil` when the whole page is replaced: reset to defaults, fusion-core finished loading the saved values (server), or the page arrived again (client). `private = true` fields (API keys, webhooks) are **never sent to clients**: `Get` on the client returns `nil` for them.

On the client, settings arrive just after the player connects; `Get` returns `nil` before that. Call `Fusion.Ready()` (or wait with `while not Fusion.Settings.Get('courier') do Wait(250) end`) if you read them at resource start.

Without the library: `exports['fusion-core']:GetSettings(module)`, `GetSetting(module, key)` (server and client), `SetSetting(module, key, value)` (server: checks the value against the field and returns `true, savedValue` or `false, error`). Events on every change: `fusion:settings:changed` (`module, key, value`, server and client; private fields only on the server) and `fusion:settings:reset` (`module`, server).

## Field reference

Every field has `key`, `type`, `label`, and optionally `description` (help text), `default`, `section` (groups fields under a heading) and `private` (kept off clients; a `text` field shows as a password box).

| Type | Value | Extra options |
|---|---|---|
| `toggle` | `true` / `false` | |
| `number` | number | `min`, `max`, `step`, `integer = true` (whole numbers) |
| `slider` | number | `min`, `max`, `step` |
| `text` | string | `multiline = true` for a text box, `placeholder`, `maxLength` (default 8000) |
| `select` | one value | `options = { { value = 'a', label = 'A' }, … }` **or** `source`; `allowEmpty = true` adds "none" (`''`) |
| `multiselect` | list of values | `options` or `source` |
| `color` | `'#rrggbb'` | |
| `list` | list of strings | (owners add and remove entries) |
| `vector3` | `{ x, y, z }` | the editor has a **Use my position** button |
| `vector4` | `{ x, y, z, w }` | position plus heading |
| `collection` | list of objects | `fields = { … }` (sub-fields, any type above), `labelField = 'name'` (which sub-field titles each entry), `addLabel` (text on the Add button), `search = true` and `searchLabel` (a search box above long lists) |
| `image` | URL, file name, or a picture uploaded in the editor (up to about 300 KB) | `placeholder` |
| `json` | any table | raw JSON editor, for advanced data |

`source` fills a `select` / `multiselect` from live data: `'jobs'`, `'gangs'`, `'items'`, `'roles'`, `'weapons'`, `'vehicles'`, `'moneyTypes'`, `'vehicleClasses'`, `'storeCatalogs'` (Settings › Stores catalogs) or `'vehicleGear'` (gear declared with `FusionPrompt.Gear`).

Numbers outside `min` / `max` are clamped. Any table with numeric `x` and `y` is kept with decimal coordinates, so you can pass it to natives directly.

### Collections

Lists of things owners can add to: locations, shops, rewards.

```lua
{ key = 'dropoffs', type = 'collection', label = 'Drop-off points', labelField = 'label', section = 'Places',
  default = {
      { label = 'Vinewood Hills', coords = { x = -174.5, y = 502.9, z = 137.4 }, tip = 25 },
  },
  fields = {
      { key = 'label', type = 'text', label = 'Name', default = 'Drop-off' },
      { key = 'coords', type = 'vector3', label = 'Location', default = { x = 0, y = 0, z = 0 } },
      { key = 'tip', type = 'number', label = 'Tip', default = 0, min = 0 },
  } },
```

Coordinates come back as plain tables; turn them into vectors when you use them: `vector3(c.x, c.y, c.z)`.

## Icons

Use one of Fusion's icon names for `icon` (menus use the same set): `user`, `users`, `user-plus`, `briefcase`, `sliders`, `shield`, `repeat`, `car`, `crosshair`, `shirt`, `store`, `fuel`, `cross`, `lock`, `cloud`, `phone`, `map`, `map-pin`, `heart`, `film`, `dollar`, `message`, `crown`, `send`, `search`, `check`, `server`, `palette`, `gamepad`, `scroll`, `wallet`, `wrench`, `box`, `cog`, `power`, `trash`, `plus`, `edit`, `save`, `refresh`, `eye`, `ban`, `alert`, `info`, `star`, `key`, `home`, `play`, `pause`, `clock`, `gauge`, `package`, `layers`, `log-out`, `log-in`, `zap`, `download`, `upload`, `copy`, `image`, `hand`, `sun`, `flag`, plus arrows and chevrons. Unknown names show the `info` icon.

## Your config file in F10 › Script Configs

Owners can open the config file of any script on their server in **F10 › Script Configs**. Simple lines are
listed as settings they can change without opening the file, with the comment on (or just above) the line as the
description:

```lua
Config = {}
Config.UseTarget = true      -- use the third eye instead of [E] prompts
-- What a delivery pays
Config.Pay = 250
Config.Truck = {
    Model = 'boxville2',     -- shown as Config.Truck.Model
}
```

Values that are strings, numbers or `true` / `false` are editable this way. Lists, math and function calls are
left to the text editor in the same page. Files are found by name: `config.lua`, `shared/config.lua`,
`config/*.lua`, `settings.json`, `sh_config.lua` and the like.

**Auto-configure** sets the usual framework keys to the values that make a script use Fusion. Keep these names
and your script configures itself:

| Key (any capitalization) | Fusion sets it to |
|---|---|
| `Framework`, `Core`, `FrameworkType` | the QBCore word your own code compares with (`'qb'`, `'qbcore'` …) |
| `CoreName`, `CoreResource` | `'qb-core'` |
| `Inventory`, `InventoryType` | `'qb-inventory'` (or `'qb'` for short values) |
| `Target`, `TargetType` / `UseTarget` | `'qb-target'` / `true` |
| `Fuel`, `FuelScript` | `'LegacyFuel'` |
| `Notify`, `NotifyType` | `'qb'` |
| `Voice` | `'pma-voice'` |
| `VehicleKeys`, `Keys` | `'qb-vehiclekeys'` |

## Letting owners replace your script

If your script replaces a Fusion module (your own phone, inventory…), tell owners to turn Fusion's version off in **F10 › Settings › Modules**: the module is then stopped. Check from server code with `exports['fusion-core']:IsModuleEnabled('fusion-phone')`, and on the client with `GetResourceState('fusion-phone') == 'started'`.

Fusion starts any `fusion-*` module in `resources/[fusion]` that server.cfg doesn't start (Settings › Server ›
Resources), and adds its `ensure` line to server.cfg where the server allows a resource to edit that file (most
don't; FiveM keeps resources out of files outside their folders). That is only for Fusion's own modules: your scripts in `[qb]`
and `[addons]` start through `ensure [qb]` / `ensure [addons]`.
