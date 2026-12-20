# Posts the newest changelog entry of one or more products to Discord through a webhook.
#
#   install\post-changelog.ps1 -Product FireHose          (every entry not posted yet, oldest first)
#   install\post-changelog.ps1 -Product Menu, Builder, PursuitEquipment
#   install\post-changelog.ps1 -Product Fires -DryRun      (shows what would be posted, sends nothing)
#
#   install\post-changelog.ps1 -Product all                (every product)
#   install\post-changelog.ps1 -Product Lighting -Since 1.0.5   (every entry after 1.0.5, oldest first, to catch a thread up)
#   install\post-changelog.ps1 -Product Menu -Since 245         (Fusion Menu: every build after 245, oldest first)
#   install\post-changelog.ps1 -Product Aerial -MarkPosted -UpTo 1.0.10   (record entries as posted, send nothing)
#   install\post-changelog.ps1 -Product Eyewitness, Overwatch   (partner scripts: dist\changelogs\<Product>.md, posted
#                                                                as Montano Security Systems with the SKK store link)
#
# Changelogs: dist\changelogs\Fusion<Product>.md, newest "## <Product> <version> (<date>)" entry at the top.
# What has been posted: %USERPROFILE%\.fusion-signing\discord-changelog-posted.json ({ "FusionMenu": ["<entry title>", ...] }).
# Each entry is recorded once every part of it is in Discord, so running this again never posts it twice. Without -Since,
# every entry not in that record goes out, oldest first; a product with no record yet posts only its newest entry
# (record the older ones with -MarkPosted). -Since also skips recorded entries unless -Repost is given.
# Webhook URL: %USERPROFILE%\.fusion-signing\discord-changelog-webhook.txt (outside the project, never committed).
# Each product posts into its own thread. Thread IDs: %USERPROFILE%\.fusion-signing\discord-changelog-threads.json
# ({ "FusionMenu": "<thread id>", ... }). A product with no thread gets a new one named after it (the product
# name in dist\changelogs\README.md), and its ID is saved; this works only when the webhook's channel is a forum,
# which the Fusion updates channel is not, so add new threads' IDs by hand.

param(
    [Parameter(Mandatory = $true)][string[]]$Product,
    [string]$Since,
    [string]$UpTo,          # with -MarkPosted: record entries up to this version (or Fusion Menu build) only
    [switch]$MarkPosted,    # record entries as posted without sending anything
    [switch]$Repost,        # with -Since: post entries again even if already recorded
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$folder = Join-Path $root 'dist\changelogs'
$hookFile = Join-Path $env:USERPROFILE '.fusion-signing\discord-changelog-webhook.txt'
$threadFile = Join-Path $env:USERPROFILE '.fusion-signing\discord-changelog-threads.json'
$postedFile = Join-Path $env:USERPROFILE '.fusion-signing\discord-changelog-posted.json'

$posted = @{}
if (Test-Path -LiteralPath $postedFile) {
    (Get-Content -LiteralPath $postedFile -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $posted[$_.Name] = @($_.Value) }
}
function Save-Posted {
    $o = [ordered]@{}
    foreach ($k in ($posted.Keys | Sort-Object)) { $o[$k] = @($posted[$k]) }
    [IO.File]::WriteAllText($postedFile, ($o | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding($false)))
}
function Test-Posted($name, $title) { $posted.ContainsKey($name) -and ($posted[$name] -contains $title) }
function Add-Posted($name, $title) {
    if (Test-Posted $name $title) { return }
    $posted[$name] = @(@($posted[$name]) + $title | Where-Object { $_ })
    Save-Posted
}
# an entry's place in order: Fusion Menu by build, everything else by version
function Get-EntryKey($title, [switch]$Build) {
    if ($title -match 'build (\d+)') { return [int]$Matches[1] }
    if ($Build) { return 0 }   # Fusion Menu's first entries have no build number: older than any build
    if ($title -match ' (\d+\.\d+(\.\d+)?)\b') { return [version]$Matches[1] }
    return $null
}

$webhook = $null
if (-not $DryRun -and -not $MarkPosted) {
    if (-not (Test-Path -LiteralPath $hookFile)) { throw "No webhook yet: put the Discord webhook URL in $hookFile" }
    $webhook = (Get-Content -LiteralPath $hookFile -Raw).Trim()
    if ($webhook -notmatch '^https://(canary\.|ptb\.)?discord(app)?\.com/api/webhooks/\d+/[\w-]+$') { throw "$hookFile does not hold a Discord webhook URL" }
}

# thread names come from the README table: "| FusionFireHose.md | Fire Hose |"
$names = @{}
foreach ($line in [IO.File]::ReadAllLines((Join-Path $folder 'README.md'), [Text.Encoding]::UTF8)) {
    if ($line -match '^\|\s*(Fusion\w+)\.md\s*\|\s*([^|]+?)\s*\|') { $names[$Matches[1]] = $Matches[2] -replace '\s*\(.*\)$', '' }
}

$threads = @{}
if (Test-Path -LiteralPath $threadFile) {
    (Get-Content -LiteralPath $threadFile -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $threads[$_.Name] = [string]$_.Value }
}

if ($Product -contains 'all') { $Product = @(Get-ChildItem -LiteralPath $folder -Filter 'Fusion*.md' | ForEach-Object { $_.BaseName }) }

# Partner scripts (Montano Security Systems, sold on the SKK store): their own changelog names (Eyewitness.md) and
# threads, posted under their maker's name and store, never Fusion's
$PartnerProducts = @('Eyewitness', 'Overwatch')

foreach ($p in $Product) {
    $partner = [bool]($PartnerProducts | Where-Object { $_ -ieq $p })
    $name = if ($partner) { @($PartnerProducts | Where-Object { $_ -ieq $p })[0] } elseif ($p -like 'Fusion*') { $p } elseif ($p -eq 'Menu') { 'FusionMenu' } else { "Fusion$p" }
    $file = Join-Path $folder "$name.md"
    if (-not (Test-Path -LiteralPath $file)) { throw "No changelog: $file" }
    $threadName = if ($names[$name]) { $names[$name] } else { $name }

    # every entry: its "## " heading and every line up to the next "## ", newest first
    $entries = @(); $entry = $null
    foreach ($line in [IO.File]::ReadAllLines($file, [Text.Encoding]::UTF8)) {
        if ($line -match '^## (.+)$') {
            $entry = @{ title = $Matches[1].Trim(); body = @() }
            $entries += $entry
        } elseif ($entry) {
            $entry.body += $line
        }
    }
    if (-not $entries) { throw "No '## ' entry in $file" }
    # an entry still marked "(unreleased)" is work in progress: never posted (it posts once its heading has a date)
    $entries = @($entries | Where-Object { $_.title -notmatch '\(unreleased\)|, unreleased\)' })
    if (-not $entries) { Write-Host "$name has only unreleased entries" -ForegroundColor Yellow; continue }

    if ($MarkPosted) {
        $mark = @($entries)
        if ($UpTo) {
            $limit = if ($UpTo -match '^\d+$') { [int]$UpTo } else { [version]$UpTo }
            $mark = @($mark | Where-Object { $k = Get-EntryKey $_.title -Build:($limit -is [int]); $k -ne $null -and $k.GetType() -eq $limit.GetType() -and $k -le $limit })
        }
        [array]::Reverse($mark)
        foreach ($e in $mark) {
            if ($DryRun) { Write-Host "Would record as posted: $($e.title)" } else { Add-Posted $name $e.title; Write-Host "Recorded as posted: $($e.title)" -ForegroundColor DarkGray }
        }
        continue
    }

    # every entry not posted yet (oldest first), or with -Since every entry newer than that version
    if ($Since -match '^\d+$') {
        # a build number (Fusion Menu's entries share a version: "1.0.1 (build 260, ...)"): every build after it
        $build = [int]$Since
        $entries = @($entries | Where-Object { $_.title -match 'build (\d+)' -and [int]$Matches[1] -gt $build })
        [array]::Reverse($entries)
        if (-not $entries) { Write-Host "$name has nothing newer than build $Since" -ForegroundColor Yellow; continue }
    } elseif ($Since) {
        $since = [version]$Since
        $entries = @($entries | Where-Object { $_.title -match ' (\d+\.\d+(\.\d+)?)\b' -and [version]$Matches[1] -gt $since })
        [array]::Reverse($entries)
        if (-not $entries) { Write-Host "$name has nothing newer than $Since" -ForegroundColor Yellow; continue }
    } elseif ($posted.ContainsKey($name)) {
        $entries = @($entries | Where-Object { -not (Test-Posted $name $_.title) })
        [array]::Reverse($entries)
        if (-not $entries) { Write-Host "$name`: everything is already posted" -ForegroundColor Yellow; continue }
    } else {
        Write-Host "$name has no posted record yet: posting its newest entry only (record older ones with -MarkPosted)" -ForegroundColor Yellow
        $entries = @($entries[0])
    }
    if ($Since -and -not $Repost) {
        $skip = @($entries | Where-Object { Test-Posted $name $_.title })
        foreach ($e in $skip) { Write-Host "Already posted, skipped: $($e.title)" -ForegroundColor Yellow }
        $entries = @($entries | Where-Object { -not (Test-Posted $name $_.title) })
        if (-not $entries) { continue }
    }

    foreach ($e in $entries) {
        $text = ($e.body -join "`n").Trim()

        # a Discord embed holds 4000 characters: a longer entry goes out as several posts, split between its lines
        # (each bullet is one line), titled "(part 1 of 2)" and so on
        $parts = @(); $cur = ''
        foreach ($l in ($text -split "`n")) {
            if ($l.Length -gt 4000) { throw "A line of $($e.title) is longer than a Discord post allows (4000 characters)" }
            if ($cur.Length -and ($cur.Length + 1 + $l.Length) -gt 4000) { $parts += $cur.Trim(); $cur = '' }
            $cur = if ($cur.Length) { "$cur`n$l" } else { $l }
        }
        if ($cur.Trim()) { $parts += $cur.Trim() }

      for ($p = 0; $p -lt $parts.Count; $p++) {
        $title = if ($parts.Count -gt 1) { "$($e.title) (part $($p + 1) of $($parts.Count))" } else { $e.title }
        $text = $parts[$p]

        $thread = $threads[$name]
        if ($DryRun) {
            $where = if ($thread) { "thread $thread" } else { "new thread '$threadName'" }
            Write-Host "== $title  ->  $where  ($($text.Length) characters)" -ForegroundColor Cyan
            Write-Host $text
            continue
        }

        $by = if ($partner) {
            @{ user = 'Montano Security Systems'; color = 0x2F6FDE; footer = "Montano Security Systems  $([char]0xB7)  salskewlkorner.tebex.io" }
        } else {
            # [char] keeps the file ASCII: PowerShell 5.1 misreads UTF-8 without a BOM
            @{ user = 'Fusion Platform Technologies'; color = 0xE8590C; footer = "Fusion Platform Technologies LLC  $([char]0xB7)  fusion-platform-technologies.tebex.store" }
        }
        $payload = [ordered]@{
            username         = $by.user
            allowed_mentions = @{ parse = @() }   # never pings anyone
            embeds           = @(@{
                title       = $title
                description = $text
                color       = $by.color
                footer      = @{ text = $by.footer }
            })
        }
        # wait=true returns the message, whose channel_id is the thread it landed in
        $uri = "$webhook`?wait=true"
        if ($thread) { $uri += "&thread_id=$thread" } else { $payload.thread_name = $threadName }
        $msg = Invoke-RestMethod -Method Post -Uri $uri -ContentType 'application/json; charset=utf-8' `
            -Body ([Text.Encoding]::UTF8.GetBytes(($payload | ConvertTo-Json -Depth 6)))

        if (-not $thread) {
            $hook = Invoke-RestMethod -Uri $webhook
            if ($msg.channel_id -eq $hook.channel_id) {
                throw "Posted $title, but Discord made no thread: the webhook's channel is not a forum. Point the webhook at a forum channel, or put existing thread IDs in $threadFile"
            }
            $threads[$name] = [string]$msg.channel_id
            $threads | ConvertTo-Json | Set-Content -LiteralPath $threadFile -Encoding UTF8
            Write-Host "Created thread '$threadName' ($($msg.channel_id))" -ForegroundColor Yellow
        }
        Write-Host "Posted: $title" -ForegroundColor Green
        if ($p -lt $parts.Count - 1) { Start-Sleep -Milliseconds 700 }   # keep the parts in order, clear of the rate limit
      }
        if (-not $DryRun) { Add-Posted $name $e.title; Start-Sleep -Milliseconds 700 }
    }
}
