# Run from Windows PowerShell 5.1 or PowerShell 7. No elevation is required.
& {
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$version='0.3.0'
if ($env:OS -ne 'Windows_NT') { throw 'Use install.sh on macOS or Linux.' }

# Prefer the OS architecture when PowerShell runs under emulation.
$arch = $env:PROCESSOR_ARCHITEW6432
if (-not $arch) { $arch = $env:PROCESSOR_ARCHITECTURE }
try {
    $native = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
    if ($native -in @('Arm64','X64')) { $arch = $native }
} catch {
    # Older Windows PowerShell uses the environment values above.
}
switch ($arch) {
    'Arm64' { $asset = 'pulsecli-windows-arm64.exe' }
    'AMD64' { $asset = 'pulsecli-windows-amd64.exe' }
    'X64'   { $asset = 'pulsecli-windows-amd64.exe' }
    default { throw "Unsupported Windows architecture $arch." }
}
$digests = @{
    'pulsecli-windows-amd64.exe' = 'ec2993604f82978b7b0a93b9d189b2793599fde24c8f9515b9fbcedd00b88bb7'
    'pulsecli-windows-arm64.exe' = 'd0f257821cbed4e5cabc8db4b0a8763cc8e0f71eb0011cb14f641510fd6d8d1b'
}
$expected = $digests[$asset]
if (-not $env:LOCALAPPDATA) { throw 'LOCALAPPDATA is missing.' }
$bin = Join-Path $env:LOCALAPPDATA 'Programs\PulseCLI'
$null = New-Item -ItemType Directory -Path $bin -Force
$target = Join-Path $bin 'pulsecli.exe'
$receipt = Join-Path $bin '.pulsecli.sha256'
$current = ''
foreach ($file in @($target, $receipt)) {
    if (Test-Path -LiteralPath $file) {
        $entry = Get-Item -LiteralPath $file -Force
        if ($entry.PSIsContainer -or ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Refusing to replace $file."
        }
    }
}
if (Test-Path -LiteralPath $target) {
    $current = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
    if ($current -ne $expected -and
        (-not (Test-Path -LiteralPath $receipt) -or (Get-Content -LiteralPath $receipt -Raw).Trim() -ne $current)) {
        throw "Refusing to replace an unmanaged or modified file at $target."
    }
}
if ($current -ne $expected) {
    $tmp = Join-Path $bin ([IO.Path]::GetRandomFileName())
    try {
        $url = "https://github.com/sushiramenboi/PulseCLI/releases/download/v$version/$asset"
        Write-Host "Downloading PulseCLI $version for Windows $arch"
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $tmp
        if ((Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash -ne $expected) {
            throw 'SHA-256 mismatch. Installation stopped.'
        }
        if (Test-Path -LiteralPath $target) {
            $backup = Join-Path $bin ([IO.Path]::GetRandomFileName())
            [IO.File]::Replace($tmp, $target, $backup)
            Remove-Item -LiteralPath $backup -Force
        } else {
            [IO.File]::Move($tmp, $target)
        }
    } finally {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force }
    }
}
[IO.File]::WriteAllText($receipt, $expected, [Text.Encoding]::ASCII)
if ($env:PULSECLI_NO_PATH -ne '1') {
    $path = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (($path -split ';') -notcontains $bin) {
        $updated = if ($path) { "$path;$bin" } else { $bin }
        [Environment]::SetEnvironmentVariable('Path', $updated, 'User')
    }
}
if (($env:Path -split ';') -notcontains $bin) { $env:Path = "$bin;$env:Path" }
Write-Host "Installed PulseCLI $version at $target"
Write-Host 'Try: pulsecli lab'
}
