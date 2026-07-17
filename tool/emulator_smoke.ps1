param(
    [string]$AdbPath = "$env:LOCALAPPDATA\Android\sdk\platform-tools\adb.exe",
    [string]$ApkPath = "artifacts\SpendLens-v0.2.0.apk",
    [string]$Device
)

$ErrorActionPreference = "Stop"
$Package = "com.naveenneog.spend_lens"
$Activity = "$Package/.MainActivity"
$RemoteFixture = "/sdcard/Download/SpendLensSynthetic.pdf"
$OutputDirectory = Join-Path (Get-Location) "build\emulator-smoke"
$UiDumpRemote = "/sdcard/spendlens-smoke.xml"
$UiDumpLocal = Join-Path $env:TEMP "spendlens-smoke.xml"

if (-not (Test-Path $AdbPath)) {
    throw "adb not found at $AdbPath"
}
if (-not (Test-Path $ApkPath)) {
    throw "APK not found at $ApkPath"
}

New-Item -ItemType Directory -Force $OutputDirectory | Out-Null

function Invoke-Adb {
    $Arguments = $args
    $prefix = @()
    if ($Device) {
        $prefix = @("-s", $Device)
    }
    & $AdbPath @prefix @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "adb failed: $($Arguments -join ' ')"
    }
}

function Get-UiNodes {
    for ($attempt = 0; $attempt -lt 20; $attempt++) {
        try {
            Invoke-Adb shell rm -f $UiDumpRemote | Out-Null
            $dumpOutput = Invoke-Adb shell uiautomator dump $UiDumpRemote 2>&1
            if ("$dumpOutput" -notmatch "dumped to") {
                throw "UI hierarchy is not ready."
            }
            Invoke-Adb pull $UiDumpRemote $UiDumpLocal | Out-Null
            [xml]$xml = Get-Content -Raw $UiDumpLocal
            return $xml.SelectNodes("//node")
        } catch {
            Start-Sleep -Seconds 1
        }
    }
    throw "Unable to read the current Android UI hierarchy."
}

function Find-UiNode {
    param(
        [string]$Pattern,
        [switch]$Clickable
    )
    $nodes = Get-UiNodes
    return $nodes | Where-Object {
        $label = "$($_.text) $($_.'content-desc')".Trim()
        $matches = $label -match $Pattern
        if ($Clickable) {
            $matches = $matches -and $_.clickable -eq "true"
        }
        $matches
    } | Select-Object -First 1
}

function Wait-UiNode {
    param(
        [string]$Pattern,
        [int]$TimeoutSeconds = 60,
        [switch]$Clickable
    )
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    do {
        $node = Find-UiNode -Pattern $Pattern -Clickable:$Clickable
        if ($node) {
            return $node
        }
        $filesAnr = Find-UiNode -Pattern "Files isn't responding"
        if ($filesAnr) {
            $closeFiles = Find-UiNode -Pattern "^Close app$" -Clickable
            if ($closeFiles) {
                Tap-UiNode $closeFiles
                Start-Sleep -Seconds 1
                Invoke-Adb shell am start -n $Activity | Out-Null
            }
        }
        Start-Sleep -Seconds 1
    } while ((Get-Date) -lt $deadline)
    throw "Timed out waiting for UI node: $Pattern"
}

function Tap-UiNode {
    param([System.Xml.XmlElement]$Node)
    $match = [regex]::Match($Node.bounds, "\[(\d+),(\d+)\]\[(\d+),(\d+)\]")
    if (-not $match.Success) {
        throw "Invalid UI bounds: $($Node.bounds)"
    }
    $x = [math]::Floor(([int]$match.Groups[1].Value + [int]$match.Groups[3].Value) / 2)
    $y = [math]::Floor(([int]$match.Groups[2].Value + [int]$match.Groups[4].Value) / 2)
    Invoke-Adb shell input tap $x $y | Out-Null
}

function Tap-Pattern {
    param(
        [string]$Pattern,
        [int]$TimeoutSeconds = 60
    )
    $node = Wait-UiNode -Pattern $Pattern -TimeoutSeconds $TimeoutSeconds -Clickable
    Tap-UiNode $node
}

function Find-WithScroll {
    param(
        [string]$Pattern,
        [int]$Attempts = 6
    )
    for ($attempt = 0; $attempt -lt $Attempts; $attempt++) {
        $node = Find-UiNode -Pattern $Pattern -Clickable
        if ($node) {
            return $node
        }
        Invoke-Adb shell input swipe 540 1850 540 650 450 | Out-Null
        Start-Sleep -Seconds 1
    }
    throw "Unable to find UI node after scrolling: $Pattern"
}

function Save-Screenshot {
    param([string]$Name)
    $remote = "/sdcard/$Name.png"
    $local = Join-Path $OutputDirectory "$Name.png"
    Invoke-Adb shell screencap -p $remote | Out-Null
    Invoke-Adb pull $remote $local | Out-Null
}

Write-Host "Installing release APK..."
Invoke-Adb install -r $ApkPath | Out-Null
Invoke-Adb shell input keyevent 4 | Out-Null
Invoke-Adb shell pm clear com.google.android.documentsui | Out-Null
Invoke-Adb shell pm clear $Package | Out-Null
Invoke-Adb push "test\fixtures\synthetic_axis_statement.pdf" $RemoteFixture | Out-Null
Invoke-Adb shell am broadcast `
    -a android.intent.action.MEDIA_SCANNER_SCAN_FILE `
    -d "file://$RemoteFixture" | Out-Null
Invoke-Adb shell am start -n $Activity | Out-Null

$continue = Wait-UiNode -Pattern "Continue privately" -TimeoutSeconds 180 -Clickable
Save-Screenshot "01-onboarding"
Tap-UiNode $continue

Tap-Pattern -Pattern "Choose statement PDF" -TimeoutSeconds 30
Start-Sleep -Seconds 2

$fixture = Find-UiNode -Pattern "SpendLensSynthetic\.pdf"
if (-not $fixture) {
    $roots = Find-UiNode -Pattern "Show roots" -Clickable
    if ($roots) {
        Tap-UiNode $roots
    } else {
        Invoke-Adb shell input tap 70 180 | Out-Null
    }
    $downloads = Wait-UiNode -Pattern "\bDownloads\b" -TimeoutSeconds 20
    Tap-UiNode $downloads
    $fixture = Wait-UiNode -Pattern "SpendLensSynthetic\.pdf" -TimeoutSeconds 90
}
Tap-UiNode $fixture

Wait-UiNode -Pattern "Review import" -TimeoutSeconds 90 | Out-Null
Wait-UiNode -Pattern "Verified" -TimeoutSeconds 20 | Out-Null
Save-Screenshot "02-import-review"

$save = Find-WithScroll -Pattern "Save and view analysis"
Tap-UiNode $save
Wait-UiNode -Pattern "Total spent" -TimeoutSeconds 30 | Out-Null
Wait-UiNode -Pattern "26,200\.00" -TimeoutSeconds 20 | Out-Null
Save-Screenshot "03-dashboard"

Tap-Pattern -Pattern "^Transactions" -TimeoutSeconds 20
Wait-UiNode -Pattern "8 transactions" -TimeoutSeconds 20 | Out-Null
Save-Screenshot "04-transactions"

Tap-Pattern -Pattern "^Settings" -TimeoutSeconds 20
Wait-UiNode -Pattern "Preferences" -TimeoutSeconds 20 | Out-Null
$delete = Find-WithScroll -Pattern "Delete statements and rules"
Tap-UiNode $delete
Tap-Pattern -Pattern "^Delete data$" -TimeoutSeconds 20

Tap-Pattern -Pattern "^Overview" -TimeoutSeconds 20
Wait-UiNode -Pattern "Import your first statement" -TimeoutSeconds 20 | Out-Null
Save-Screenshot "05-cleared"

Invoke-Adb shell am start -n $Activity | Out-Null
Wait-UiNode -Pattern "Import your first statement" -TimeoutSeconds 20 | Out-Null

Write-Host "SpendLens emulator smoke passed."
Write-Host "Screenshots: $OutputDirectory"
