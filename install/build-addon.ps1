# Packages a Fusion add-on (sold separately) as its own zip in dist\addons\:
#   powershell -ExecutionPolicy Bypass -File install\build-addon.ps1 [-Name fusion-builder]
#
#   FusionBuilder-asset.zip          Upload to the Cfx.re portal as its OWN asset (not a version of Fusion Menu).
#                                    The name never changes, so the portal takes each upload as a new version of the
#                                    same asset (the version is in fxmanifest.lua). A copy named with the version
#                                    (FusionBuilder-v<ver>-asset.zip) goes to dist\addons\previous as the backup.
#                                    Buyers get it from their keymaster. Holds the resource folder, HOW-TO-INSTALL.txt
#                                    and the guide (README.md). No PDFs or other archives: the portal refuses them.
#
# The add-on's source lives in resources\[fusion-addons]\<name>, so the Fusion Menu build never includes it.
# Its JavaScript is scrambled (tools\js-protect) because Cfx.re escrow only encrypts Lua; -NoProtect skips that.
# -Product names the zip (Fusion<Product>-asset.zip) when the folder name doesn't give a good one, e.g.
#   build-addon.ps1 -Name fh-firehose -Product FireHose   (an add-on kept in resources\[addons])
#
# Partner scripts (sold by our business partner, not Fusion products) live in resources\[fusion-addons]\[skk] and build
# the same way, without the Fusion name or license: build-addon.ps1 -Name eyewitness  ->  dist\addons\Eyewitness-asset.zip,
# changelog dist\changelogs\Eyewitness.md. They get Fusion Menu's updater and permissions through
# shared\fusion-link.lua (master: tools\partner-link\fusion-link.lua, copied in here).
param([string]$Name = 'fusion-builder', [string]$Product, [switch]$NoProtect)
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot

# Node.js for the JavaScript protection step: the one on PATH, or the pinned portable copy build-release.ps1 uses
function Get-Node {
    $node = Get-Command node -ErrorAction SilentlyContinue
    if ($node) { return $node.Source }
    $ver = 'v22.11.0'
    $dir = Join-Path $env:LOCALAPPDATA 'fusion-build'
    $exe = Join-Path $dir "node-$ver-win-x64\node.exe"
    if (Test-Path -LiteralPath $exe) { return $exe }
    Write-Host "Downloading Node.js $ver (one time, for the build only)..."
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $ProgressPreference = 'SilentlyContinue'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $zip = Join-Path $dir "node-$ver-win-x64.zip"
    Invoke-WebRequest "https://nodejs.org/dist/$ver/node-$ver-win-x64.zip" -OutFile $zip -UseBasicParsing
    $sums = (Invoke-WebRequest "https://nodejs.org/dist/$ver/SHASUMS256.txt" -UseBasicParsing).Content
    $want = ($sums -split "`n" | Where-Object { $_ -match "node-$ver-win-x64\.zip$" }) -replace '\s.*$', ''
    if ((Get-FileHash -Algorithm SHA256 $zip).Hash.ToLower() -ne $want.Trim().ToLower()) { Remove-Item $zip; throw 'Node.js download is damaged (checksum mismatch).' }
    Expand-Archive -Path $zip -DestinationPath $dir -Force
    Remove-Item $zip
    return $exe
}

# Cfx.re escrow encrypts Lua only, so the add-on's JavaScript (UI, server JS) is scrambled before packaging
function Protect-JavaScript($folder) {
    $tool = Join-Path $Root 'tools\js-protect'
    $node = Get-Node
    if (-not (Test-Path -LiteralPath (Join-Path $tool 'node_modules\javascript-obfuscator'))) {
        Write-Host 'Installing the JavaScript protection tool (one time)...'
        $npm = Join-Path (Split-Path -Parent $node) 'node_modules\npm\bin\npm-cli.js'
        Push-Location $tool
        try { & $node $npm ci --no-audit --no-fund | Out-Host; if ($LASTEXITCODE -ne 0) { throw 'npm ci failed' } } finally { Pop-Location }
    }
    & $node (Join-Path $tool 'protect.js') $folder | Select-Object -Last 1 | Out-Host
    if ($LASTEXITCODE -ne 0) { throw 'JavaScript protection failed - not packaging.' }
    Get-ChildItem -LiteralPath $folder -Recurse -Filter *.js | ForEach-Object {
        & $node --check $_.FullName
        if ($LASTEXITCODE -ne 0) { throw "Protected file does not parse: $($_.FullName)" }
    }
}
$src = Join-Path $Root "resources\[fusion-addons]\$Name"
$partner = $false
if (-not (Test-Path -LiteralPath (Join-Path $src 'fxmanifest.lua'))) { $src = Join-Path $Root "resources\[addons]\$Name" }
if (-not (Test-Path -LiteralPath (Join-Path $src 'fxmanifest.lua'))) { $src = Join-Path $Root "resources\[fusion-addons]\[skk]\$Name"; $partner = $true }
if (-not (Test-Path -LiteralPath (Join-Path $src 'fxmanifest.lua'))) { throw "No add-on named $Name in resources\[fusion-addons], resources\[addons] or resources\[fusion-addons]\[skk]" }
# Fusion products are named Fusion<Product>; partner scripts keep their own name
$brand = if ($partner) { '' } else { 'Fusion' }
# a partner script's link to Fusion Menu (updater, permissions): always the master copy
$linkMaster = Join-Path $Root 'tools\partner-link\fusion-link.lua'
if ((Test-Path -LiteralPath $linkMaster) -and (Test-Path -LiteralPath (Join-Path $src 'shared\fusion-link.lua'))) {
    Copy-Item -LiteralPath $linkMaster -Destination (Join-Path $src 'shared\fusion-link.lua') -Force
}
# the add-on's own updater (for servers without Fusion Menu): always the master copy, so every add-on ships the same one
$updaterMaster = Join-Path $Root 'tools\addon-updater\fusion-updater.js'
if ((Test-Path -LiteralPath $updaterMaster) -and ((Get-Content -Raw -LiteralPath (Join-Path $src 'fxmanifest.lua')) -match 'server/fusion-updater\.js')) {
    Copy-Item -LiteralPath $updaterMaster -Destination (Join-Path $src 'server\fusion-updater.js') -Force
}
# the Fusion Admin Menu link (settings in /fusionadmin): always the master copy, into every add-on that lists it
$adminLinkMaster = Join-Path $Root 'tools\admin-link\fusion-admin-link.lua'
if ((Test-Path -LiteralPath $adminLinkMaster) -and ((Get-Content -Raw -LiteralPath (Join-Path $src 'fxmanifest.lua')) -match 'shared/fusion-admin-link\.lua')) {
    Copy-Item -LiteralPath $adminLinkMaster -Destination (Join-Path $src 'shared\fusion-admin-link.lua') -Force
}
# the shipped config.lua as defaults (shared/config-defaults.lua, in add-ons that list it right after config.lua): an
# owner's edited config.lua is kept through updates, so one from an older version lacks the settings and text added
# since and the new features fail to load. The defaults fill in only what that config.lua is missing.
if ((Test-Path -LiteralPath (Join-Path $src 'config.lua')) -and ((Get-Content -Raw -LiteralPath (Join-Path $src 'fxmanifest.lua')) -match 'shared/config-defaults\.lua')) {
    $cfgBody = Get-Content -Raw -LiteralPath (Join-Path $src 'config.lua')
    $cfgDefaults = @"
-- Generated by install/build-addon.ps1 from config.lua: do not edit (edit config.lua).
-- An owner's config.lua is kept through updates, so a config.lua from an older version lacks the settings and text
-- added since. This fills in only what that config.lua is missing; everything it sets stays as it is.
local Config = {}
do
$cfgBody
end
local function isList(t) return t[1] ~= nil end
-- a missing value gets the default; a section config.lua has is filled in key by key, but a list, and a table the
-- owner emptied on purpose ({}), stay exactly as config.lua has them
local function fill(dst, src)
    for k, v in pairs(src) do
        local have = dst[k]
        if have == nil then
            dst[k] = v
        elseif type(have) == 'table' and type(v) == 'table' and next(have) ~= nil and not isList(have) and not isList(v) then
            fill(have, v)
        end
    end
end
_G.Config = _G.Config or {}
fill(_G.Config, Config)
"@
    [IO.File]::WriteAllText((Join-Path $src 'shared\config-defaults.lua'), $cfgDefaults.Replace("`r`n", "`n"), (New-Object Text.UTF8Encoding($false)))
}
# the shared prompt rules (one prompt at a time across every Fusion add-on): always the master copy too
$promptsMaster = Join-Path $Root 'tools\addon-prompts\fusion-prompts.lua'
if ((Test-Path -LiteralPath $promptsMaster) -and (((Get-Content -Raw -LiteralPath (Join-Path $src 'fxmanifest.lua')) -match 'shared/fusion-prompts\.lua') -or (Test-Path -LiteralPath (Join-Path $src 'shared\fusion-prompts.lua')))) {
    Copy-Item -LiteralPath $promptsMaster -Destination (Join-Path $src 'shared\fusion-prompts.lua') -Force
}
# the shared trailer light sync (Fusion Aerial, Trailers, Lighting: the newest copy in a game runs): always the master copy
$trailerLightsMaster = Join-Path $Root 'tools\trailer-lights\fusion-trailer-lights.lua'
if ((Test-Path -LiteralPath $trailerLightsMaster) -and ((Get-Content -Raw -LiteralPath (Join-Path $src 'fxmanifest.lua')) -match 'shared/fusion-trailer-lights\.lua')) {
    Copy-Item -LiteralPath $trailerLightsMaster -Destination (Join-Path $src 'shared\fusion-trailer-lights.lua') -Force
}
# the recorder, My Clips, the editor and Export to PC (Fusion Video): the same masters as Fusion Menu's recorder
$videoMaster = Join-Path $Root 'tools\video-recorder'
if ((Test-Path -LiteralPath $videoMaster) -and (Test-Path -LiteralPath (Join-Path $src 'server\clip-link.js'))) {
    foreach ($f in 'clipstore.js', 'media.js', 'replay.js', 'video.css') {
        Copy-Item -LiteralPath (Join-Path $videoMaster "html\$f") -Destination (Join-Path $src "html\$f") -Force
    }
    Copy-Item -LiteralPath (Join-Path $videoMaster 'server\clip-link.js') -Destination (Join-Path $src 'server\clip-link.js') -Force
    foreach ($f in 'recorder.lua', 'privacy.lua', 'replay.lua', 'videodemo.lua') { Copy-Item -LiteralPath (Join-Path $videoMaster "client\$f") -Destination (Join-Path $src "client\$f") -Force }
}
# Fusion HUD: the same masters as Fusion Menu's HUD (tools\fusion-hud)
$hudMaster = Join-Path $Root 'tools\fusion-hud'
if ((Test-Path -LiteralPath $hudMaster) -and ((Get-Content -Raw -LiteralPath (Join-Path $src 'fxmanifest.lua')) -match 'client/fhud\.lua')) {
    Copy-Item -LiteralPath (Join-Path $hudMaster 'client\fhud.lua') -Destination (Join-Path $src 'client\fhud.lua') -Force
    Copy-Item -LiteralPath (Join-Path $hudMaster 'shared\fhud-schema.lua') -Destination (Join-Path $src 'shared\fhud-schema.lua') -Force
    Copy-Item -LiteralPath (Join-Path $hudMaster 'shared\fhud-postals.lua') -Destination (Join-Path $src 'shared\fhud-postals.lua') -Force
    foreach ($f in 'fhud.js', 'fhud.css') { Copy-Item -LiteralPath (Join-Path $hudMaster "html\$f") -Destination (Join-Path $src "html\$f") -Force }
}
# Fusion Door Locks: the same masters as Fusion Menu's fusion-doorlock (tools\fusion-doorlocks)
$doorMaster = Join-Path $Root 'tools\fusion-doorlocks'
$doorFiles = @('shared\fdl-schema.lua', 'server\fdl-server.lua', 'server\fdl-import.lua', 'server\fdl-files.js', 'client\fdl-client.lua', 'client\fdl-form.lua', 'html\form.html')
if ((Test-Path -LiteralPath $doorMaster) -and ((Get-Content -Raw -LiteralPath (Join-Path $src 'fxmanifest.lua')) -match 'client/fdl-client\.lua')) {
    foreach ($f in $doorFiles) { New-Item -ItemType Directory -Force -Path (Split-Path (Join-Path $src $f)) | Out-Null; Copy-Item -LiteralPath (Join-Path $doorMaster $f) -Destination (Join-Path $src $f) -Force }
}
# Fusion Banking: the same masters as Fusion Menu's banking (tools\fusion-banking)
$bankMaster = Join-Path $Root 'tools\fusion-banking'
# (every file in the masters' shared, server, client, html and images folders)
$bankFiles = @(foreach ($d in 'shared', 'server', 'client', 'html', 'images') { if (Test-Path -LiteralPath (Join-Path $bankMaster $d)) { Get-ChildItem -LiteralPath (Join-Path $bankMaster $d) -File | ForEach-Object { "$d\$($_.Name)" } } })
if ((Test-Path -LiteralPath $bankMaster) -and ((Get-Content -Raw -LiteralPath (Join-Path $src 'fxmanifest.lua')) -match 'client/fbank\.lua')) {
    foreach ($f in $bankFiles) { Copy-Item -LiteralPath (Join-Path $bankMaster $f) -Destination (Join-Path $src $f) -Force }
}
# Fusion Housing & Garages: the same masters as Fusion Menu's housing (fusion-housing) and garages (fusion-vehicles)
$housingMaster = Join-Path $Root 'tools\fusion-housing'
function Copy-HousingMasters($housing, $vehicles, $addonDir) {
    if ($addonDir) {
        Copy-Item -LiteralPath (Join-Path $housingMaster 'shared\fhousing-data.lua') -Destination (Join-Path $addonDir 'shared\fhousing-data.lua') -Force
        foreach ($f in 'fhousing.lua', 'fgarages.lua', 'fimport.lua', 'frefunds.lua', 'frealestate.lua') {
            Copy-Item -LiteralPath (Join-Path $housingMaster "server\$f") -Destination (Join-Path $addonDir "server\$f") -Force
            if (Test-Path -LiteralPath (Join-Path $housingMaster "client\$f")) { Copy-Item -LiteralPath (Join-Path $housingMaster "client\$f") -Destination (Join-Path $addonDir "client\$f") -Force }
        }
    }
    if ($housing -and (Test-Path -LiteralPath $housing)) {
        Copy-Item -LiteralPath (Join-Path $housingMaster 'shared\fhousing-data.lua') -Destination (Join-Path $housing 'shared\interiors.lua') -Force
        Copy-Item -LiteralPath (Join-Path $housingMaster 'server\fhousing.lua') -Destination (Join-Path $housing 'server\fhousing.lua') -Force
        Copy-Item -LiteralPath (Join-Path $housingMaster 'client\fhousing.lua') -Destination (Join-Path $housing 'client\fhousing.lua') -Force
        Copy-Item -LiteralPath (Join-Path $housingMaster 'server\frealestate.lua') -Destination (Join-Path $housing 'server\frealestate.lua') -Force
        Copy-Item -LiteralPath (Join-Path $housingMaster 'client\frealestate.lua') -Destination (Join-Path $housing 'client\frealestate.lua') -Force
        Copy-Item -LiteralPath (Join-Path $housingMaster 'server\fimport.lua') -Destination (Join-Path $housing 'server\fimport.lua') -Force
    }
    if ($vehicles -and (Test-Path -LiteralPath $vehicles)) {
        Copy-Item -LiteralPath (Join-Path $housingMaster 'server\fgarages.lua') -Destination (Join-Path $vehicles 'server\garages.lua') -Force
        Copy-Item -LiteralPath (Join-Path $housingMaster 'client\fgarages.lua') -Destination (Join-Path $vehicles 'client\garages.lua') -Force
        Copy-Item -LiteralPath (Join-Path $housingMaster 'server\frefunds.lua') -Destination (Join-Path $vehicles 'server\refunds.lua') -Force
        Copy-Item -LiteralPath (Join-Path $housingMaster 'server\fimport.lua') -Destination (Join-Path $vehicles 'server\fimport.lua') -Force
    }
}
if ((Test-Path -LiteralPath $housingMaster) -and ((Get-Content -Raw -LiteralPath (Join-Path $src 'fxmanifest.lua')) -match 'client/fhousing\.lua')) {
    Copy-HousingMasters $null $null $src
}
# Scripts extracted from Fusion Menu (the Standalone version of a part of Fusion Menu) share their masters with
# fusion-core: copy them into this PC's fusion-core too, so the test server runs the same code, and remind that Fusion
# Menu needs its own release for its players to get the change.
$extracted = @{ 'fusion-hud' = 'tools\fusion-hud'; 'fusion-video' = 'tools\video-recorder'; 'fusion-doorlocks' = 'tools\fusion-doorlocks'; 'fusion-housing-garages' = 'tools\fusion-housing' }
if ($extracted.ContainsKey($Name)) {
    $fcore = Join-Path $Root 'resources\[fusion]\fusion-core'
    if ($Name -eq 'fusion-hud') {
        Copy-Item -LiteralPath (Join-Path $hudMaster 'client\fhud.lua') -Destination (Join-Path $fcore 'client\fhud.lua') -Force
        Copy-Item -LiteralPath (Join-Path $hudMaster 'shared\fhud-schema.lua') -Destination (Join-Path $fcore 'shared\fhud-schema.lua') -Force
        Copy-Item -LiteralPath (Join-Path $hudMaster 'shared\fhud-postals.lua') -Destination (Join-Path $fcore 'shared\fhud-postals.lua') -Force
        Copy-Item -LiteralPath (Join-Path $hudMaster 'html\fhud.js') -Destination (Join-Path $fcore 'html\js\fhud.js') -Force
        Copy-Item -LiteralPath (Join-Path $hudMaster 'html\fhud.css') -Destination (Join-Path $fcore 'html\css\fhud.css') -Force
    }
    if ($Name -eq 'fusion-doorlocks') {
        $fdoor = Join-Path $Root 'resources\[fusion]\fusion-doorlock'
        foreach ($f in $doorFiles) { New-Item -ItemType Directory -Force -Path (Split-Path (Join-Path $fdoor $f)) | Out-Null; Copy-Item -LiteralPath (Join-Path $doorMaster $f) -Destination (Join-Path $fdoor $f) -Force }
    }
    if ($Name -eq 'fusion-housing-garages') {
        Copy-HousingMasters (Join-Path $Root 'resources\[fusion]\fusion-housing') (Join-Path $Root 'resources\[fusion]\fusion-vehicles') $null
    }
    Write-Host "$Name is also part of Fusion Menu ($($extracted[$Name])): fusion-core on this PC has the same code now. Release Fusion Menu too (install\build-release.ps1), with the same change in its changelog." -ForegroundColor Yellow
}
$manifest =Get-Content -Raw -LiteralPath (Join-Path $src 'fxmanifest.lua')
$version = if ($manifest -match "(?m)^version\s+'([^']+)'") { $Matches[1] } else { '1.0.0' }
$product = if ($Product) { $Product } else { (Get-Culture).TextInfo.ToTitleCase(($Name -replace '^fusion-', '')) -replace '[\s-]', '' }
$zipName = "$brand$product-asset.zip"
$backupName = "$brand$product-v$version-asset.zip"

$out = Join-Path $Root 'dist\addons'
$work = Join-Path $out '.build'
if (Test-Path -LiteralPath $work) { Remove-Item -Recurse -Force -LiteralPath $work }
New-Item -ItemType Directory -Force -Path (Join-Path $work $Name) | Out-Null
# the resource itself (its guide stays inside it too, so owners always have it)
robocopy $src (Join-Path $work $Name) /E /XD .git node_modules .fusion-update /XF *.log /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "Copy failed (robocopy $LASTEXITCODE)" }
# .addonignore: files that stay on the owner's server (e.g. configs for trucks we don't own), one path per line;
# a line with * matches files in that folder (configs/*.json)
$ignore = Join-Path $src '.addonignore'
if (Test-Path -LiteralPath $ignore) {
    Get-Content -LiteralPath $ignore | Where-Object { $_.Trim() -and -not $_.Trim().StartsWith('#') } | ForEach-Object {
        $p = Join-Path (Join-Path $work $Name) $_.Trim()
        if ($p.Contains('*')) {
            Get-ChildItem -Path $p -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force
        } elseif (Test-Path -LiteralPath $p) { Remove-Item -Recurse -Force -LiteralPath $p }
    }
    Remove-Item -Force -LiteralPath (Join-Path (Join-Path $work $Name) '.addonignore')
}
if (-not $NoProtect) { Protect-JavaScript (Join-Path $work $Name) }
# .addonbundle: other resources the add-on needs and ships with (e.g. Water Rescue's rescueboat), one folder per line,
# relative to resources\ ([standalone]/rescueboat). Each goes in the zip next to the add-on, as its own folder.
$bundle = Join-Path $src '.addonbundle'
if (Test-Path -LiteralPath $bundle) {
    Get-Content -LiteralPath $bundle | Where-Object { $_.Trim() -and -not $_.Trim().StartsWith('#') } | ForEach-Object {
        $rel = $_.Trim() -replace '/', '\'
        $from = Join-Path (Join-Path $Root 'resources') $rel
        if (-not (Test-Path -LiteralPath (Join-Path $from 'fxmanifest.lua'))) { throw ".addonbundle: no resource at resources\$rel" }
        $leaf = Split-Path -Leaf $from
        robocopy $from (Join-Path $work $leaf) /E /XD .git node_modules .fusion-update /XF *.log /NFL /NDL /NJH /NJS /NP | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "Copy of $leaf failed (robocopy $LASTEXITCODE)" }
        # the bundled resource's own .addonignore too (e.g. fusion-gear-custom: owners' EUP pieces in its Bags spaces)
        $bIgnore = Join-Path (Join-Path $work $leaf) '.addonignore'
        if (Test-Path -LiteralPath $bIgnore) {
            Get-Content -LiteralPath $bIgnore | Where-Object { $_.Trim() -and -not $_.Trim().StartsWith('#') } | ForEach-Object {
                $p = Join-Path (Join-Path $work $leaf) $_.Trim()
                if ($p.Contains('*')) {
                    Get-ChildItem -Path $p -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force
                } elseif (Test-Path -LiteralPath $p) { Remove-Item -Recurse -Force -LiteralPath $p }
            }
            Remove-Item -Force -LiteralPath $bIgnore
        }
        Write-Host "Bundled resources\$rel as $leaf"
    }
    $copied = Join-Path (Join-Path $work $Name) '.addonbundle'
    if (Test-Path -LiteralPath $copied) { Remove-Item -Force -LiteralPath $copied }
}
# .addonrecord (12-13, Fusion Fire Station: an update must keep the textures a server changed): ship the list of what
# we shipped (.fusion-shipped.sha256), so the updater knows it even on a server that installed from the portal and never
# updated: a file the owner changed (an edited .ytd) is kept, not written over. It lists only files escrow leaves as they
# are (not the escrowed .lua files; escrow_ignore ones are listed). Its own name: older updaters ignore it.
$recMark = Join-Path (Join-Path $work $Name) '.addonrecord'
if (Test-Path -LiteralPath $recMark) {
    Remove-Item -Force -LiteralPath $recMark
    $resDir = (Resolve-Path -LiteralPath (Join-Path $work $Name)).Path.TrimEnd('\') + '\'
    $plain = @()
    $mf = Get-Content -Raw -LiteralPath (Join-Path $resDir 'fxmanifest.lua')
    if ($mf -match 'escrow_ignore\s*\{([\s\S]*?)\}') { $plain = [regex]::Matches($Matches[1], "['""]([^'""]+)['""]") | ForEach-Object { $_.Groups[1].Value -replace '\\', '/' } }
    $lines = Get-ChildItem -LiteralPath $resDir -Recurse -File -Force | ForEach-Object {
        $rel = $_.FullName.Substring($resDir.Length).Replace('\', '/')
        if ($rel -eq '.fusion-shipped.sha256' -or $rel -eq '.fusion-install.sha256' -or ($rel -like '*.lua' -and $plain -notcontains $rel)) { return }
        '{0}  {1}' -f (Get-FileHash -Algorithm SHA256 -LiteralPath $_.FullName).Hash.ToLower(), $rel
    } | Sort-Object { $_.Substring(66) }
    [IO.File]::WriteAllText((Join-Path $resDir '.fusion-shipped.sha256'), (($lines -join "`n") + "`n"))
    Write-Host "Shipped list (.fusion-shipped.sha256): $($lines.Count) files"
}
# every install guide (HOW-TO-INSTALL.txt, and e.g. HOW-TO-INSTALL-STANDALONE.txt) also goes at the top of the zip
Get-ChildItem -LiteralPath $src -Filter 'HOW-TO-INSTALL*.txt' | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $work }
Copy-Item -LiteralPath (Join-Path $src 'README.md') -Destination (Join-Path $work 'GUIDE.md')
# a developer guide (DEVELOPER.md), when the add-on has one, also goes at the top
$dev = Join-Path $src 'DEVELOPER.md'
if (Test-Path -LiteralPath $dev) { Copy-Item -LiteralPath $dev -Destination (Join-Path $work 'DEVELOPER-GUIDE.md') }
# Fusion's license is for Fusion products only; a partner script ships its own (LICENSE in its folder), if any
if (-not $partner) { Copy-Item -LiteralPath (Join-Path $Root 'LICENSE') -Destination $work }
elseif (Test-Path -LiteralPath (Join-Path $src 'LICENSE')) { Copy-Item -LiteralPath (Join-Path $src 'LICENSE') -Destination $work }
# the add-on's changelog (dist\changelogs\<Fusion><Product>.md), so owners can see what changed in the version they got
$changelog = Join-Path $Root "dist\changelogs\$brand$product.md"
if (Test-Path -LiteralPath $changelog) { Copy-Item -LiteralPath $changelog -Destination (Join-Path $work 'CHANGELOG.md') }

# nothing the portal refuses
$bad = Get-ChildItem -LiteralPath $work -Recurse -File | Where-Object { $_.Extension -match '^\.(pdf|zip|rar|7z|gz|tar)$' }
if ($bad) { throw "The portal refuses these files: $($bad.FullName -join ', ')" }

$zip = Join-Path $out $zipName
# Only the newest copy of each add-on stays in dist\addons: the zip this build replaces, older versions of the same
# add-on and their unpacked folders go to dist\addons\previous as backups (nothing is deleted)
$prevDir = Join-Path $out 'previous'
New-Item -ItemType Directory -Force -Path $prevDir | Out-Null
Get-ChildItem -LiteralPath $out -Force | Where-Object { $_.Name -like "$brand$product-v*-asset*" -and $_.Name -ne '.build' } | ForEach-Object {
    $dest = Join-Path $prevDir $_.Name
    if (Test-Path -LiteralPath $dest) { Remove-Item -Recurse -Force -LiteralPath $dest }
    Move-Item -Force -LiteralPath $_.FullName -Destination $dest
}
# entries with forward slashes (Windows PowerShell's CreateFromDirectory writes backslashes, which Linux and the
# portal read as part of the file name), and never a license key
$leak = Get-ChildItem -LiteralPath $work -Recurse -File | Select-String -Pattern 'cfxk_[A-Za-z0-9]{6,}' -List
if ($leak) { throw "Refusing to package a license key: $($leak.Path -join ', ')" }
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
# the last build's upload zip (its versioned copy is already in previous)
if (Test-Path -LiteralPath $zip) { Remove-Item -Force -LiteralPath $zip }
$archive = [IO.Compression.ZipFile]::Open($zip, [IO.Compression.ZipArchiveMode]::Create)
try {
    $base = (Resolve-Path -LiteralPath $work).Path.TrimEnd('\') + '\'
    Get-ChildItem -LiteralPath $work -Recurse -File -Force | ForEach-Object {
        $entry = $_.FullName.Substring($base.Length).Replace('\', '/')
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $_.FullName, $entry, [IO.Compression.CompressionLevel]::Optimal)
    }
} finally { $archive.Dispose() }
# a rebuild of the same version keeps the earlier backup too, under the time it was made (nothing is deleted)
$backup = Join-Path $prevDir $backupName
if (Test-Path -LiteralPath $backup) {
    $old = Get-Item -LiteralPath $backup
    $kept = $old.BaseName + '-' + $old.LastWriteTime.ToString('yyyyMMdd-HHmm') + $old.Extension
    if (-not (Test-Path -LiteralPath (Join-Path $prevDir $kept))) { Move-Item -LiteralPath $backup -Destination (Join-Path $prevDir $kept) }
}
Copy-Item -Force -LiteralPath $zip -Destination $backup
Remove-Item -Recurse -Force -LiteralPath $work
Write-Host ("Built {0} ({1:N1} KB)" -f $zip, ((Get-Item -LiteralPath $zip).Length / 1KB)) -ForegroundColor Green
Write-Host "Version $version. Upload $zipName to the Cfx.re portal under the same asset as before (same name), so it updates that asset."
Write-Host "Backup with the version in its name: dist\addons\previous\$backupName"
