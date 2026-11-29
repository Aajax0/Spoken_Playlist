<#
.SYNOPSIS
    Puts this add-on into your World of Warcraft AddOns folder for development.

.DESCRIPTION
    Default: creates a directory junction
        <WoW>\<flavor>\Interface\AddOns\Spoken_Playlist  ->  this repo
    so the game reads the files straight from the repo. Edit, then /reload in game.
    A junction needs no administrator rights (a symbolic link does).

    -Copy    copies the add-on files instead of linking. Use it if a game update
             keeps removing the link, or to test what players will actually get.
    -Remove  removes the link or the copy from the game.

.EXAMPLE
    .\tools\dev-install.ps1
.EXAMPLE
    .\tools\dev-install.ps1 -Copy
.EXAMPLE
    .\tools\dev-install.ps1 -Flavor _classic_era_
.EXAMPLE
    .\tools\dev-install.ps1 -WowPath 'E:\Games\World of Warcraft'
#>
[CmdletBinding()]
param(
    # Game flavor folder: _forever_, _classic_era_, _anniversary_, _retail_ ...
    [string]$Flavor = '_forever_',
    # World of Warcraft install folder. Found automatically if omitted (or set $env:WOW_PATH).
    [string]$WowPath = $env:WOW_PATH,
    [switch]$Copy,
    [switch]$Remove,
    # Replace an existing real folder (a copy) with the link without asking.
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

$AddonName = 'Spoken_Playlist'
$Repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path.TrimEnd('\')

# Files and folders that are part of the repo but not part of the add-on.
$ExcludeDirs  = @('.git', '.github', '.claude', '.vscode', 'tools', 'tests', '.release')
$ExcludeFiles = @('CLAUDE.md', '.gitignore', '.gitattributes', '.pkgmeta', '.editorconfig')

function Find-WowPath {
    $keys = @(
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    foreach ($key in $keys) {
        $hit = Get-ItemProperty $key -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -eq 'World of Warcraft' -and $_.InstallLocation } |
            Select-Object -First 1
        if ($hit -and (Test-Path $hit.InstallLocation)) { return $hit.InstallLocation }
    }
    foreach ($guess in @(
            'C:\Program Files (x86)\World of Warcraft',
            'C:\Program Files\World of Warcraft',
            'D:\World of Warcraft', 'D:\Games\World of Warcraft', 'D:\Blizzard\World of Warcraft')) {
        if (Test-Path $guess) { return $guess }
    }
    return $null
}

function Test-Link([string]$Path) {
    $item = Get-Item -LiteralPath $Path -Force
    return [bool]($item.Attributes -band [IO.FileAttributes]::ReparsePoint)
}

function Get-LinkTarget([string]$Path) {
    $target = (Get-Item -LiteralPath $Path -Force).Target
    if ($target -is [array]) { $target = $target[0] }
    if (-not $target) { return $null }
    return ([string]$target).TrimEnd('\')
}

function Remove-Link([string]$Path) {
    # Non-recursive delete: removes the link itself and never the files it points to.
    [IO.Directory]::Delete($Path, $false)
}

if (-not $WowPath) { $WowPath = Find-WowPath }
if (-not $WowPath -or -not (Test-Path $WowPath)) {
    throw "Could not find World of Warcraft. Pass -WowPath 'X:\...\World of Warcraft' or set `$env:WOW_PATH."
}

$FlavorDir = Join-Path $WowPath $Flavor
if (-not (Test-Path $FlavorDir)) {
    $have = (Get-ChildItem $WowPath -Directory -Filter '_*_' | ForEach-Object Name) -join ', '
    throw "No '$Flavor' folder in $WowPath. Found: $have"
}

$AddOns = Join-Path $FlavorDir 'Interface\AddOns'
if (-not (Test-Path $AddOns)) { New-Item -ItemType Directory -Path $AddOns | Out-Null }
$Target = Join-Path $AddOns $AddonName

$exists = Test-Path -LiteralPath $Target
$isLink = $exists -and (Test-Link $Target)

# ---- remove -----------------------------------------------------------------
if ($Remove) {
    if (-not $exists) { Write-Host "Nothing to remove: $Target"; return }
    if ($isLink) { Remove-Link $Target } else { Remove-Item -LiteralPath $Target -Recurse -Force }
    Write-Host "Removed $Target"
    return
}

# ---- copy -------------------------------------------------------------------
if ($Copy) {
    # Never mirror into a link: that would write through into the repo itself.
    if ($isLink) { Remove-Link $Target; Write-Host "Removed the existing link." }

    $robo = @($Repo, $Target, '/MIR', '/NJH', '/NJS', '/NDL', '/NP', '/R:1', '/W:1', '/XD') +
        ($ExcludeDirs | ForEach-Object { Join-Path $Repo $_ }) + @('/XF') + $ExcludeFiles
    & robocopy @robo | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed with exit code $LASTEXITCODE" }
    $global:LASTEXITCODE = 0
    Write-Host "Copied  $Repo"
    Write-Host "    ->  $Target"
}
# ---- link (default) ---------------------------------------------------------
else {
    if ($isLink -and (Get-LinkTarget $Target) -ieq $Repo) {
        Write-Host "Already linked: $Target -> $Repo"
    }
    else {
        if ($isLink) {
            Remove-Link $Target
        }
        elseif ($exists) {
            if (-not $Force) {
                throw "$Target is a real folder (a copy), not a link. Run again with -Force to replace it with a link, or -Remove to delete it."
            }
            Remove-Item -LiteralPath $Target -Recurse -Force
        }
        New-Item -ItemType Junction -Path $Target -Target $Repo | Out-Null
        Write-Host "Linked  $Target"
        Write-Host "    ->  $Repo"
    }
}

if (-not (Test-Path (Join-Path $AddOns 'Spoken'))) {
    Write-Warning "The Spoken add-on is not in $AddOns. Spoken: Playlist will not load without it."
}

Write-Host ''
Write-Host 'Lua changes:            /reload in game.'
Write-Host 'New files, TOC changes: restart the game client.'
