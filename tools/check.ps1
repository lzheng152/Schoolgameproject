<#
.SYNOPSIS
Deterministic repo guardrail for Echoes of the Wild (Godot 4.7.2).

.DESCRIPTION
Runs three checks:
  1. Verifies every `class_name` in `scripts/` and `tests/` is registered in
     `.godot/global_script_class_cache.cfg` (and bans `class_name` in `scripts/ui/` and `tests/`).
  2. Verifies every `tests/test_*.gd` suite is registered in `tests/test_runner.gd`.
  3. Runs the full headless Godot test suite (`res://tests/test_runner.gd`).

.PARAMETER Screenshots
Also runs `res://tests/capture_screenshots.gd` into `./screenshots`.
#>
param(
    [switch]$Screenshots,
    [string]$Suite = ""
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
Push-Location $repoRoot

try {
    $failed = $false

    Write-Host "=== 1. Checking GDScript class_name safety ==="
    $cachePath = Join-Path $repoRoot ".godot\global_script_class_cache.cfg"
    $cacheText = if (Test-Path $cachePath) { Get-Content -Raw $cachePath } else { "" }

    $uiAndTestFiles = Get-ChildItem -Path "scripts\ui", "tests" -Filter "*.gd" -Recurse -ErrorAction SilentlyContinue
    foreach ($f in $uiAndTestFiles) {
        $hits = Select-String -Path $f.FullName -Pattern '^\s*class_name\s+(\w+)'
        foreach ($h in $hits) {
            Write-Error "Disallowed class_name in $($f.FullName):$($h.LineNumber) — use preload() instead." -ErrorAction Continue
            $failed = $true
        }
    }

    $simFiles = Get-ChildItem -Path "scripts\sim" -Filter "*.gd" -Recurse -ErrorAction SilentlyContinue
    foreach ($f in $simFiles) {
        $hits = Select-String -Path $f.FullName -Pattern '^\s*class_name\s+(\w+)'
        foreach ($h in $hits) {
            $cls = $h.Matches[0].Groups[1].Value
            if ($cacheText -notmatch ("`"class`":\s*&`"" + [regex]::Escape($cls) + "`"")) {
                Write-Error "Unregistered class_name '$cls' in $($f.FullName):$($h.LineNumber) — refresh Godot cache or use preload()." -ErrorAction Continue
                $failed = $true
            }
        }
    }

    Write-Host "=== 2. Checking test suite registration & UI naming ==="
    $runnerText = Get-Content -Raw (Join-Path $repoRoot "tests\test_runner.gd")
    $testFiles = Get-ChildItem -Path "tests" -Filter "test_*.gd" | Where-Object { $_.Name -ne "test_runner.gd" }
    foreach ($tf in $testFiles) {
        $expectedRef = "res://tests/$($tf.Name)"
        if ($runnerText -notmatch [regex]::Escape($expectedRef)) {
            Write-Error "Unregistered test suite: $expectedRef is missing from tests/test_runner.gd" -ErrorAction Continue
            $failed = $true
        }
    }

    $legacyModals = @(
        "BuildModal.gd",
        "CharacterSheetModal.gd",
        "ChestModal.gd",
        "CookingModal.gd",
        "CraftingModal.gd",
        "InventoryModal.gd",
        "PauseMenuModal.gd"
    )
    $modalFiles = Get-ChildItem -Path "scripts\ui" -Filter "*Modal.gd" -Recurse -ErrorAction SilentlyContinue
    foreach ($mf in $modalFiles) {
        if ($legacyModals -notcontains $mf.Name) {
            Write-Error "Disallowed new '*Modal.gd' filename: $($mf.FullName) — name new Floating Windows '*Window.gd' (see GLOSSARY.md)." -ErrorAction Continue
            $failed = $true
        }
    }

    $missingCtex = @()
    $pngImports = Get-ChildItem -Path "assets" -Filter "*.png.import" -Recurse -ErrorAction SilentlyContinue
    foreach ($imp in $pngImports) {
        $impText = Get-Content -Raw $imp.FullName
        if ($impText -match 'path="res://(\.godot/imported/[^"]+)"') {
            $ctexRel = $Matches[1] -replace '/', '\'
            $ctexAbs = Join-Path $repoRoot $ctexRel
            if (-not (Test-Path $ctexAbs)) {
                $missingCtex += $imp.Name
            }
        }
    }
    if ($missingCtex.Count -gt 0) {
        Write-Warning "Missing $($missingCtex.Count) imported .ctex cache file(s) ($($missingCtex[0])...). Run 'godot --headless --path . --import' to refresh local .godot/imported/."
    }

    if ($failed) {
        Write-Host "STATIC CHECKS FAILED" -ForegroundColor Red
        exit 1
    }
    Write-Host "Static checks passed ($($testFiles.Count) test suites registered)."

    Write-Host "=== 3. Running headless Godot test suite ==="
    $godotBin = $env:GODOT_BIN
    if ([string]::IsNullOrWhiteSpace($godotBin)) {
        $candidates = @(
            "D:\Godot\Godot_v4.7.2-stable_win64_console.exe",
            "C:\Godot\Godot_v4.7.2-stable_win64_console.exe"
        )
        foreach ($c in $candidates) {
            if (Test-Path $c) { $godotBin = $c; break }
        }
    }
    if ([string]::IsNullOrWhiteSpace($godotBin) -or -not (Test-Path $godotBin)) {
        Write-Error "Godot console binary not found. Set `$env:GODOT_BIN to Godot_v4.7.2-stable_win64_console.exe." -ErrorAction Continue
        exit 1
    }

    $prevEAP = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        if ([string]::IsNullOrWhiteSpace($Suite)) {
            $godotOutput = & $godotBin --headless --path . --script res://tests/test_runner.gd 2>&1
        } else {
            Write-Host "Filtering test suites matching: $Suite"
            $godotOutput = & $godotBin --headless --path . --script res://tests/test_runner.gd -- "--suite=$Suite" 2>&1
        }
        $godotExit = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $prevEAP
    }

    $scriptErrors = @()
    foreach ($line in $godotOutput) {
        $text = $line.ToString()
        Write-Host $text
        if ($text -match 'SCRIPT ERROR:') {
            $scriptErrors += $text
        }
    }
    if ($godotExit -ne 0) {
        exit $godotExit
    }
    if ($scriptErrors.Count -gt 0) {
        Write-Error "Headless test run emitted $($scriptErrors.Count) GDScript SCRIPT ERROR(s): $($scriptErrors[0])" -ErrorAction Continue
        exit 1
    }

    if ($Screenshots) {
        Write-Host "=== 4. Capturing visual screenshots ==="
        $env:SCREENSHOT_OUT_DIR = "./screenshots"
        & $godotBin --path . --script res://tests/capture_screenshots.gd
        if ($LASTEXITCODE -ne 0) {
            exit $LASTEXITCODE
        }
    }

    Write-Host "ALL CHECKS PASSED" -ForegroundColor Green
    exit 0
}
finally {
    Pop-Location
}
