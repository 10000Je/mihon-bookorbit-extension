param(
    [string]$Apk = "app\build\outputs\apk\release\app-release.apk"
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

function Resolve-AndroidSdk {
    if ($env:ANDROID_HOME) { return $env:ANDROID_HOME }
    if ($env:ANDROID_SDK_ROOT) { return $env:ANDROID_SDK_ROOT }
    $localProps = Join-Path $root 'local.properties'
    if (Test-Path $localProps) {
        foreach ($rawLine in Get-Content -Path $localProps -Encoding UTF8) {
            $line = $rawLine.Trim()
            if (-not $line -or $line.StartsWith('#') -or $line.StartsWith('!')) { continue }
            $idx = $line.IndexOf('=')
            if ($idx -gt 0 -and $line.Substring(0, $idx).Trim() -eq 'sdk.dir') {
                $val = $line.Substring($idx + 1).Trim()
                return $val.Replace('\\', '\').Replace('\:', ':').Replace('\=', '=')
            }
        }
    }
    throw 'Set ANDROID_HOME, ANDROID_SDK_ROOT, or sdk.dir in local.properties.'
}

if (-not (Test-Path -Path $Apk -PathType Leaf)) {
    throw "APK not found: $Apk"
}

$sdk = Resolve-AndroidSdk
$apksigner = Join-Path $sdk 'build-tools\36.0.0\apksigner.bat'
$apkanalyzer = Join-Path $sdk 'cmdline-tools\latest\bin\apkanalyzer.bat'
$aapt2 = Join-Path $sdk 'build-tools\36.0.0\aapt2.exe'

foreach ($tool in @($apksigner, $apkanalyzer, $aapt2)) {
    if (-not (Test-Path -Path $tool -PathType Leaf)) {
        throw "Required Android SDK tool not found: $tool"
    }
}

& $apksigner verify --verbose --print-certs $Apk
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

& $apkanalyzer manifest print $Apk
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

& $apkanalyzer dex packages --defined-only $Apk
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$xmlTree = & $aapt2 dump xmltree --file AndroidManifest.xml $Apk
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$extMatch = $xmlTree | Select-String -Pattern 'tachiyomix\.extensionLib' -Context 0,1
if ($extMatch) {
    $extMatch | ForEach-Object { $_.ToString() }
}

$hash = (Get-FileHash -Algorithm SHA256 -Path $Apk).Hash.ToLowerInvariant()
Write-Output "$hash  $Apk"
