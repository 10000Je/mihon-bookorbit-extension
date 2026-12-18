$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$script:Failures = 0

function Report-Check {
    param(
        [ValidateSet('PASS', 'WARN', 'FAIL')]
        [string]$Status,
        [string]$Label,
        [string]$Detail
    )
    Write-Output "[$Status] $Label - $Detail"
    if ($Status -eq 'FAIL') { $script:Failures++ }
}

function Resolve-SdkFromLocalProperties {
    $localProps = Join-Path $root 'local.properties'
    if (-not (Test-Path $localProps)) { return $null }
    foreach ($rawLine in Get-Content -Path $localProps -Encoding UTF8) {
        $line = $rawLine.Trim()
        if (-not $line -or $line.StartsWith('#') -or $line.StartsWith('!')) { continue }
        $idx = $line.IndexOf('=')
        if ($idx -gt 0 -and $line.Substring(0, $idx).Trim() -eq 'sdk.dir') {
            $val = $line.Substring($idx + 1).Trim()
            return $val.Replace('\\', '\').Replace('\:', ':').Replace('\=', '=')
        }
    }
    return $null
}

# 1. Java (JDK 17+)
$javaCmd = Get-Command java -ErrorAction SilentlyContinue
if (-not $javaCmd) {
    Report-Check 'FAIL' 'Java' 'java not found on PATH'
} else {
    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $javaVerOutput = (& java -version 2>&1 | Out-String).Trim()
    $ErrorActionPreference = $prevPref
    if ($javaVerOutput -match 'version "(\d+)') {
        $major = [int]$Matches[1]
        if ($major -ge 17) {
            Report-Check 'PASS' 'Java' "JDK $major ($($javaCmd.Source)), JAVA_HOME=$env:JAVA_HOME"
        } else {
            Report-Check 'FAIL' 'Java' "JDK 17+ required, found major $major"
        }
    } else {
        Report-Check 'WARN' 'Java' "Could not parse java -version output"
    }
}

# 2. Git core.filemode
$gitCmd = Get-Command git -ErrorAction SilentlyContinue
if (-not $gitCmd) {
    Report-Check 'FAIL' 'Git' 'git not found on PATH'
} else {
    $filemode = (& git -C $root config --local --get core.filemode 2>$null)
    if ($filemode -eq 'false') {
        Report-Check 'PASS' 'Git filemode' 'local core.filemode=false'
    } else {
        Report-Check 'WARN' 'Git filemode' "local core.filemode='$filemode' (recommended: false on Windows)"
    }
}

# 3. Gradle Wrapper properties
$wrapperPropsPath = Join-Path $root 'gradle\wrapper\gradle-wrapper.properties'
$expectedUrl = 'gradle-8.14.4-bin.zip'
$expectedSha = 'distributionSha256Sum=f1771298a70f6db5a29daf62378c4e18a17fc33c9ba6b14362e0cdf40610380d'
if (-not (Test-Path $wrapperPropsPath)) {
    Report-Check 'FAIL' 'Gradle wrapper' 'gradle-wrapper.properties missing'
} else {
    $propsText = Get-Content -Path $wrapperPropsPath -Raw -Encoding UTF8
    if ($propsText.Contains($expectedUrl) -and $propsText.Contains($expectedSha)) {
        Report-Check 'PASS' 'Gradle wrapper' 'Pinned Gradle 8.14.4 URL and SHA-256 verified'
    } else {
        Report-Check 'FAIL' 'Gradle wrapper' 'gradle-wrapper.properties does not match pinned Gradle 8.14.4 URL/SHA-256'
    }
}

# 4. Android SDK
$sdk = $env:ANDROID_HOME
$sdkSource = 'ANDROID_HOME'
if (-not $sdk) {
    $sdk = $env:ANDROID_SDK_ROOT
    $sdkSource = 'ANDROID_SDK_ROOT'
}
if (-not $sdk) {
    $sdk = Resolve-SdkFromLocalProperties
    $sdkSource = 'local.properties'
}

if (-not $sdk -or -not (Test-Path -Path $sdk -PathType Container)) {
    Report-Check 'FAIL' 'Android SDK' "SDK directory not found (checked ANDROID_HOME, ANDROID_SDK_ROOT, local.properties)"
} else {
    Report-Check 'PASS' 'Android SDK' "$sdk (from $sdkSource)"
    $requiredTools = @(
        @{ Label = 'Platform android-36'; Rel = 'platforms\android-36\android.jar' },
        @{ Label = 'Build-Tools apksigner'; Rel = 'build-tools\36.0.0\apksigner.bat' },
        @{ Label = 'Build-Tools aapt2'; Rel = 'build-tools\36.0.0\aapt2.exe' },
        @{ Label = 'Cmdline-Tools apkanalyzer'; Rel = 'cmdline-tools\latest\bin\apkanalyzer.bat' }
    )
    foreach ($item in $requiredTools) {
        $full = Join-Path $sdk $item.Rel
        if (Test-Path -Path $full -PathType Leaf) {
            Report-Check 'PASS' $item.Label $full
        } else {
            Report-Check 'FAIL' $item.Label "Missing $full"
        }
    }
}

# 5. Python 3
$pyCmd = Get-Command python -ErrorAction SilentlyContinue
if (-not $pyCmd) {
    Report-Check 'FAIL' 'Python 3' 'python not found on PATH'
} else {
    $pyVer = (& python --version 2>&1 | Out-String).Trim()
    if ($LASTEXITCODE -eq 0 -and $pyVer -match '^Python 3\.') {
        Report-Check 'PASS' 'Python 3' "$pyVer ($($pyCmd.Source))"
    } else {
        Report-Check 'FAIL' 'Python 3' "Expected Python 3.x, got: $pyVer"
    }
}

# 6. GitHub CLI (optional for local tests, needed for releases)
$ghCmd = Get-Command gh -ErrorAction SilentlyContinue
if ($ghCmd) {
    $ghVer = (& gh --version 2>&1 | Select-Object -First 1).ToString().Trim()
    Report-Check 'PASS' 'GitHub CLI' "$ghVer ($($ghCmd.Source))"
} else {
    Report-Check 'WARN' 'GitHub CLI' 'gh not found on PATH (optional; needed only for GitHub releases)'
}

if ($script:Failures -gt 0) {
    Write-Output "Environment check failed with $script:Failures failure(s)."
    exit 1
}
Write-Output 'All required environment checks passed.'
exit 0
