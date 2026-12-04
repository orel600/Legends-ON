# Installs the self-hosted GitHub Actions runner for this repo on Nir's PC, as a Windows service
# (starts by itself after a reboot, works with nobody logged in).
# Run once in an ADMINISTRATOR PowerShell. It asks for the registration token, which only the repo owner
# can create (valid 1 hour): https://github.com/orel600/Legends-ON/settings/actions/runners/new
#
# SECURITY: anyone who can push to the repo can run code on this PC through a workflow. So: private repo
# only. Remove the runner BEFORE ever making the repo public. The service runs as NETWORK SERVICE (a
# limited account: no access to Nir's user folder) and is blocked from C:\Nir below.
#
# Remove it: C:\actions-runner\config.cmd remove   (needs a removal token from the owner)
# Pause it:  Stop-Service actions.runner.*         (jobs wait up to 24 hours)
param([string]$Dir = "C:\actions-runner", [switch]$PrepareOnly)
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$repo = "https://github.com/orel600/Legends-ON"
$version = "2.338.2" # first install only; the runner then updates itself
$sha256 = "a1f17aa987fc8158bc7521d284912267a0d01b7c2c4684b33c86783b5e8221cc"
$git = "C:\Program Files\Git"
$python = "C:\Python314"

foreach ($need in "$git\bin\bash.exe", "$git\usr\bin\unzip.exe", "$python\python.exe") {
	if (-not (Test-Path $need)) { throw "Missing: $need" }
}

if (-not (Test-Path "$Dir\config.cmd")) {
	New-Item -ItemType Directory -Force $Dir | Out-Null
	$zip = Join-Path $env:TEMP "actions-runner-$version.zip"
	[Net.ServicePointManager]::SecurityProtocol = "Tls12"
	Invoke-WebRequest -UseBasicParsing -OutFile $zip `
		"https://github.com/actions/runner/releases/download/v$version/actions-runner-win-x64-$version.zip"
	if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $sha256) { throw "The download does not match GitHub's checksum" }
	Expand-Archive $zip $Dir -Force
}

# The workflows call "python3"; Windows Python is only "python". Git Bash runs this small script instead.
New-Item -ItemType Directory -Force "$Dir\shims" | Out-Null
[IO.File]::WriteAllText("$Dir\shims\python3", "#!/bin/sh`nexec '$($python.Replace('\', '/'))/python.exe' `"`$@`"`n")

# The runner loads .env at start: Git Bash and Python first, UTF-8 output from Python.
$path = "$Dir\shims;$git\bin;$git\cmd;$git\usr\bin;$git\mingw64\bin;$python;" +
	"C:\Windows\system32;C:\Windows;C:\Windows\System32\WindowsPowerShell\v1.0"
[IO.File]::WriteAllText("$Dir\.env", "PATH=$path`r`nPYTHONUTF8=1`r`nLANG=C.UTF-8`r`n")

if ($PrepareOnly) { Write-Host "Prepared in $Dir (not registered yet)."; return }

$me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
	throw "Open PowerShell with 'Run as administrator' and run this again"
}

# CI jobs never need Nir's own project folders. S-1-5-20 = NETWORK SERVICE.
if (Test-Path "C:\Nir") {
	icacls "C:\Nir" /deny "*S-1-5-20:(OI)(CI)(F)" /Q | Out-Null
	if ($LASTEXITCODE -ne 0) { throw "Could not block the runner from C:\Nir; nothing was registered" }
}

$secure = Read-Host "Paste the registration token" -AsSecureString
$env:ACTIONS_RUNNER_INPUT_TOKEN = [Net.NetworkCredential]::new("", $secure).Password
try {
	& "$Dir\config.cmd" --unattended --url $repo --name $env:COMPUTERNAME --labels legends --replace --runasservice
	if ($LASTEXITCODE -ne 0) { throw "Registration failed (is the token older than 1 hour?)" }
} finally {
	Remove-Item Env:ACTIONS_RUNNER_INPUT_TOKEN -ErrorAction SilentlyContinue
}
Get-Service "actions.runner.*" | Format-Table Name, Status, StartType
