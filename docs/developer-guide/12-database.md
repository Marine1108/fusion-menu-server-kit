# 12. Database

Fusion uses **oxmysql** (`MySQL.query.await`, `MySQL.insert.await`, …; add `server_script '@oxmysql/lib/MySQL.lua'` to your manifest). Fusion creates every table below on its first start (module tables when that module first starts).

**Prefer the API over SQL.** Write money, items, jobs and metadata through the functions in the earlier chapters: they keep online players, the HUD and other scripts in sync, and record transactions. A direct `UPDATE players …` on an online player is overwritten at their next save. Reading is fine.

## QBCore-compatible tables

Same columns as QBCore, so QBCore scripts' SQL keeps working.

| Table | Columns |
|---|---|
| `players` | `id`, `citizenid` (primary key), `cid`, `license`, `name`, `money` (JSON), `charinfo` (JSON), `job` (JSON), `gang` (JSON), `position` (JSON), `metadata` (JSON), `inventory` (JSON), `last_updated` |
| `player_vehicles` | `id`, `license`, `citizenid`, `vehicle` (model), `hash`, `mods` (JSON properties), `plate`, `fakeplate`, `garage`, `fuel`, `engine`, `body`, `state` (0 out, 1 garaged, 2 impounded), `depotprice`, `drivingdistance`, `status`, `balance`, `paymentamount`, `paymentsleft`, `financetime`, `nickname` |
| `playerskins` | `id`, `citizenid`, `model`, `skin` (JSON), `active` |
| `player_outfits` | `id`, `citizenid`, `outfitname`, `model`, `props`, `components`, `outfitId` |
| `bans` | `id`, `name`, `license`, `discord`, `ip`, `fivem`, `reason`, `expire` (unix time), `bannedby` |
| `management_funds` | `id`, `job_name`, `amount`, `type` (`boss` / `gang`) |
| `inventories` | `id`, `identifier` (stash, trunk or glovebox id), `items` (JSON) |

## Fusion tables

| Table | Columns | Holds |
|---|---|---|
| `fusion_registry` | `kind`, `name`, `data` (JSON) | items, jobs, gangs, vehicles |
| `fusion_settings` | `module`, `skey`, `value` (JSON), `updated_by`, `updated_at` | every settings page (only values changed from the default) |
| `fusion_kv` | `owner`, `kkey`, `value` (JSON) | `Fusion.KV` storage |
| `fusion_transactions` | `id`, `citizenid`, `account`, `amount`, `balance`, `reason`, `created_at` | money history |
| `fusion_logs` | `id`, `category`, `message`, `player`, `identifier`, `data`, `created_at` | F10 › Logs |
| `fusion_roles` | `name`, `label`, `color`, `priority`, `inherits`, `is_default` | roles |
| `fusion_role_permissions` | `role`, `node`, `allow` | Allow / Deny rules (no row = Inherit) |
| `fusion_role_members` | `identifier`, `role`, `name`, `added_by`, `added_at` | who has which role (by license) |
| `fusion_custom_permissions` | `node`, `label`, `category`, `description` | nodes owners added by hand |
| `fusion_retired_vehicles` | `model`, `price`, `reason`, `retired_at` | vehicle models taken off the server (their buyers are refunded) |
| `fusion_warnings` | `id`, `identifier`, `name`, `reason`, `issued_by`, `created_at` | staff warnings |
| `fusion_reports` | `id`, `kind`, `reporter`, `reporter_name`, `target`, `target_name`, `message`, `coords`, `status`, `claimed_by`, `note`, `created_at`, `closed_at` | player reports |
| `fusion_phone_contacts` | `id`, `citizenid`, `name`, `number` | phone contacts |
| `fusion_phone_messages` | `id`, `sender`, `receiver` (phone numbers), `body`, `is_read`, `created_at` | texts (deleted after the owner's *days to keep*) |
| `fusion_phone_calls` | `id`, `caller`, `callee`, `status`, `duration`, `created_at` | call history |
| `fusion_phone_alerts` | `id`, `kind`, `title`, `body`, `issued_by`, … | Wireless Emergency Alerts |
| `fusion_ac_detections` | `id`, `detection`, `player`, `identifier`, `details`, `action`, `coords` (JSON), `created_at` | anticheat detections |

## Module tables

| Table | Columns | Holds |
|---|---|---|
| `fusion_properties` | `id`, `label`, `kind` (`apartment` / `house`), `interior`, `x`, `y`, `z`, `w`, `price`, `capacity`, `garage_x/y/z/w`, `door_x/y/z/w`, `agent`, `agent_name`, `pending`, `created_at`, … | housing locations |
| `fusion_property_units` | `id`, `property_id`, `owner` (citizenid), `owner_name`, `locked`, `purchased_at`, `storage_x/y/z`, `wardrobe_x/y/z`, `sale_price`, `sale_agent`, `sale_agent_name` | homes (units) and their owners |
| `fusion_unit_keys` | `unit_id`, `citizenid`, `name`, `given_by`, `created_at` | key holders |
| `fusion_property_entrances`, `fusion_property_exits` | `id`, `property_id`, `label`, `x`, `y`, `z`, `w` | extra ways in and out |
| `fusion_housing_sales` | `id`, `property_id`, `unit_id`, `label`, `kind`, `price`, `buyer`, `buyer_name`, `seller`, `listing_agent`, `selling_agent`, `commission`, `created_at` | sales an agent had a hand in |
| `fusion_housing_payouts` | `id`, `citizenid`, `amount`, `text`, `created_at` | money waiting for someone offline |
| `fusion_vehicle_purchases` | `plate`, `citizenid`, `price`, `source`, `bought_at` | what each buyer paid (for refunds); write it with `RecordVehiclePurchase` |
| `fusion_vehicle_refunds` | `id`, `citizenid`, `amount`, `text`, `created_at` | refunds waiting for someone offline |

Vehicles parked at a home garage have `player_vehicles.garage = 'home_<unit id>'`. Housing stashes are in
`inventories` as `home_<location id>_<owner citizenid>`.

Don't write to `fusion_*` tables directly. Their layout may change between versions; the API won't.

## Your own tables

Create them with `CREATE TABLE IF NOT EXISTS` when your resource starts. Key character data by **`citizenid`** (`varchar(50)`), use `utf8mb4`, and delete rows on `fusion:server:characterDeleted`:

```lua
MySQL.ready(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `courier_stats` (
        `citizenid` varchar(50) NOT NULL,
        `routes` int NOT NULL DEFAULT 0,
        `earned` int NOT NULL DEFAULT 0,
        PRIMARY KEY (`citizenid`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
end)

AddEventHandler('fusion:server:characterDeleted', function(citizenid)
    MySQL.query('DELETE FROM courier_stats WHERE citizenid = ?', { citizenid })
end)
```
