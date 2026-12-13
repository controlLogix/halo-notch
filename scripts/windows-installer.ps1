# Build from the same packaged directory as the portable ZIP.
[CmdletBinding()]
param([switch]$SmokeTest)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$version = (Get-Content -Raw "$root/Desktop/package.json" | ConvertFrom-Json).version
if ($version -notmatch '^\d+\.\d+\.\d+$') { throw 'Invalid Halo version' }
$source = "$root/build/desktop/Halo-win32-x64"
$setup = "$root/Halo-Windows-x64-Setup.exe"
if (!(Test-Path "$source/Halo.exe") -or !(Test-Path "$source/resources/app.asar")) {
    throw 'Package the Windows app before building the installer.'
}
$compiler = Get-Command ISCC.exe -ErrorAction SilentlyContinue
if ($compiler) { $compiler = $compiler.Source }
else { $compiler = "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" }
if (!(Test-Path $compiler)) { throw 'Install Inno Setup 6 or put ISCC.exe on PATH.' }
& $compiler /Qp "/DHaloVersion=$version" "$PSScriptRoot/windows.iss"
if ($LASTEXITCODE -ne 0 -or !(Test-Path $setup)) { throw 'Installer compilation failed' }

if (!$SmokeTest) { return }
if ($env:GITHUB_ACTIONS -ne 'true') { throw 'The install test is for a disposable CI runner only.' }

function Invoke-HaloCheck([string]$File, [string[]]$Arguments) {
    $process = Start-Process -FilePath $File -ArgumentList $Arguments -PassThru -WindowStyle Hidden
    try {
        if (!$process.WaitForExit(120000)) {
            $process.Kill($true)
            throw "Timed out running $File"
        }
        if ($process.ExitCode -ne 0) { throw "$File exited with code $($process.ExitCode)" }
    } finally { $process.Dispose() }
}

$install = Join-Path $env:RUNNER_TEMP "Halo test $([guid]::NewGuid())"
$silent = @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART')
try {
    Invoke-HaloCheck $setup ($silent + @("/DIR=`"$install`""))
    $files = Get-ChildItem -Recurse -File $source
    foreach ($file in $files) {
        $relative = [IO.Path]::GetRelativePath($source, $file.FullName)
        $installed = Join-Path $install $relative
        if ((Get-FileHash $file.FullName).Hash -ne (Get-FileHash $installed).Hash) {
            throw "Installed file differs from build: $relative"
        }
    }
    Write-Host "Verified $($files.Count) installed files against Windows package."
    Invoke-HaloCheck "$install/Halo.exe" @('--smoke')
} finally {
    if (Test-Path "$install/unins000.exe") {
        Invoke-HaloCheck "$install/unins000.exe" $silent
    }
}
if (Test-Path "$install/Halo.exe") { throw 'Uninstall left the application behind' }
Write-Host 'Halo install, launch and uninstall checks passed.'
