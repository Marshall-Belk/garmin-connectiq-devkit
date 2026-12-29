# scripts/setup.ps1 - bootstrap a Connect IQ / Monkey C dev environment on Windows.
#
# Automates everything that can be automated (Java, developer key, VS Code
# extension, env checks) and prints precise manual steps for the parts Garmin
# gates behind a login (the SDK Manager download + SDK/device installs).
#
# Safe to re-run: it only fills in what is missing. Never replaces an existing key.
. "$PSScriptRoot\..\lib\common.ps1"

function Write-Head([string]$Text) { Write-Host "`n==> $Text" -ForegroundColor Cyan }
function Write-Ok([string]$Text)   { Write-Host "  [ok] $Text" -ForegroundColor Green }
function Write-Warn([string]$Text) { Write-Host "  [!] $Text" -ForegroundColor Yellow }
function Write-Todo([string]$Text) { Write-Host "  -> $Text" }

# Major version of the java the SDK's .bat files would use, or 0 if there is none.
function Get-JavaMajor {
    $java = Get-Command java.exe -ErrorAction SilentlyContinue
    $exe = if ($java) { $java.Source } else { '' }
    if ($env:JAVA_HOME -and (Test-Path -LiteralPath (Join-Path $env:JAVA_HOME 'bin\java.exe'))) {
        $exe = Join-Path $env:JAVA_HOME 'bin\java.exe'
    }
    if (-not $exe) { return 0 }
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'   # java prints its version on stderr
    $text = (& $exe -version 2>&1 | ForEach-Object { [string]$_ }) -join "`n"
    $ErrorActionPreference = $previous
    if ($text -match 'version "1\.(\d+)') { return [int]$Matches[1] }
    if ($text -match 'version "(\d+)')    { return [int]$Matches[1] }
    return 0
}

# --- 1. Java ----------------------------------------------------------------
Write-Head 'Java (monkeyc / monkeydo need version 11 or newer)'
$major = Get-JavaMajor
if ($major -ge 11) {
    Write-Ok "Java $major present"
} elseif (Get-Command winget.exe -ErrorAction SilentlyContinue) {
    Write-Todo 'Installing Microsoft OpenJDK 17 with winget...'
    & winget.exe install --id Microsoft.OpenJDK.17 --exact --source winget
    if ($LASTEXITCODE -eq 0) { Write-Ok 'Installed. Open a NEW terminal so PATH includes it.' }
    else { Write-Warn 'winget could not install it. Install any JDK 11+ and put java on PATH.' }
} else {
    Write-Warn 'winget not found. Install any JDK 11+ (e.g. https://learn.microsoft.com/java/openjdk/download) and put java on PATH.'
}

# --- 2. Connect IQ SDK Manager + SDK ---------------------------------------
Write-Head 'Connect IQ SDK'
$sdkCfg = Join-Path $CiqGarminDir 'current-sdk.cfg'
$sdk = if (Test-Path -LiteralPath $sdkCfg) { ([IO.File]::ReadAllText($sdkCfg)).Trim().TrimEnd('\') } else { '' }
$sdkReady = $sdk -and (Test-Path -LiteralPath (Join-Path $sdk 'bin'))
if ($sdkReady) {
    Write-Ok "Active SDK: $sdk"
} else {
    Write-Warn 'No active Connect IQ SDK found. This step needs a free Garmin account and cannot be fully scripted:'
    Write-Todo '1. Download the Connect IQ SDK Manager for Windows: https://developer.garmin.com/connect-iq/sdk/'
    Write-Todo '2. Unzip and run it, sign in with a Garmin account, accept the license.'
    Write-Todo '3. Install the latest Connect IQ SDK and mark it Active.'
    Write-Todo "4. In the SDK Manager 'Devices' tab, install the device(s) you target"
    Write-Todo "   (e.g. the Venu / Fenix / Forerunner model your project's manifest.xml lists)."
    Write-Todo 'Then re-run: ciqkit setup'
}

# --- 3. Developer key -------------------------------------------------------
Write-Head 'Developer key'
if (Test-Path -LiteralPath $CIQKIT_DEV_KEY) {
    Write-Ok "Key present: $CIQKIT_DEV_KEY"
} else {
    # If you already publish an app, point CIQKIT_DEV_KEY at its key instead of
    # generating a new one: the Store only accepts updates signed with the same key.
    $openssl = Get-Command openssl.exe -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1
    if (-not $openssl) {
        # Git for Windows bundles openssl but does not put it on PATH.
        $openssl = @("$env:ProgramFiles\Git\usr\bin\openssl.exe", "$env:LOCALAPPDATA\Programs\Git\usr\bin\openssl.exe") |
            Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    }
    if ($openssl) {
        Write-Todo "Generating a developer key at $CIQKIT_DEV_KEY (kept outside any repo)..."
        $pem = [IO.Path]::ChangeExtension($CIQKIT_DEV_KEY, '.pem')
        New-Item -ItemType Directory -Force -Path (Split-Path $CIQKIT_DEV_KEY -Parent) | Out-Null
        if (-not (Test-Path -LiteralPath $pem)) { Invoke-CiqTool $openssl @('genrsa', '-out', $pem, '4096') }
        Invoke-CiqTool $openssl @('pkcs8', '-topk8', '-inform', 'PEM', '-outform', 'DER', '-in', $pem, '-out', $CIQKIT_DEV_KEY, '-nocrypt')
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $CIQKIT_DEV_KEY)) { Die 'openssl could not create the key' }
        # Equivalent of chmod 600: drop inherited access, allow only the current user.
        foreach ($f in $pem, $CIQKIT_DEV_KEY) { & icacls.exe $f /inheritance:r /grant:r "$($env:USERDOMAIN)\$($env:USERNAME):F" | Out-Null }
        Write-Ok "Generated $CIQKIT_DEV_KEY  (back this up; Garmin uses it to identify your app's updates)"
    } else {
        Write-Warn 'openssl not found (Git for Windows includes it). Or, in VS Code:'
        Write-Todo "Ctrl+Shift+P -> 'Monkey C: Generate a Developer Key', then set CIQKIT_DEV_KEY to that file."
    }
}

# --- 4. VS Code Monkey C extension -----------------------------------------
Write-Head 'VS Code Monkey C extension (optional but recommended)'
if (Get-Command code.cmd -ErrorAction SilentlyContinue) {
    if (@(& code.cmd --list-extensions) -contains 'garmin.monkey-c') {
        Write-Ok 'garmin.monkey-c already installed'
    } else {
        Write-Todo 'Installing garmin.monkey-c...'
        & code.cmd --install-extension garmin.monkey-c
        if ($LASTEXITCODE -eq 0) { Write-Ok 'Installed' } else { Write-Warn 'Install failed; add it from the VS Code marketplace.' }
    }
} else {
    Write-Warn "'code' not found on PATH. Re-run the VS Code installer with 'Add to PATH' ticked,"
    Write-Warn "or install the 'Monkey C' extension by Garmin from the Marketplace manually."
}

# --- 5. Summary -------------------------------------------------------------
Write-Head 'Summary'
if ($sdkReady -and (Get-JavaMajor) -ge 11 -and (Test-Path -LiteralPath $CIQKIT_DEV_KEY)) {
    Write-Ok 'Ready. Try:  cd <your-project>; ciqkit build'
    Write-Ok 'Then:        ciqkit sim launch'
} else {
    Write-Warn 'Finish the steps marked above, then re-run: ciqkit setup'
}
exit 0
