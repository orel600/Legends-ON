# Launch one standing roblox-game team session with Remote Control.
# Usage (from the project folder): .\team.ps1 max|dana|bob|quinn|ari|tutor
param([Parameter(Mandatory=$true)][ValidateSet('max','dana','bob','quinn','ari','tutor')][string]$Role)
Set-Location $PSScriptRoot
# Terminals opened before an install keep an old PATH: reload it from the registry.
$env:Path = [Environment]::GetEnvironmentVariable('Path','User') + ';' + [Environment]::GetEnvironmentVariable('Path','Machine')
# The planning-with-files plugin declares every hook as the bare command "sh". sh.exe ships with
# Git but only Git\cmd is on the persisted PATH, so each hook failed to start: "Executable not
# found in $PATH: sh", then ENOENT on every prompt, turn end and Bash call. Non-blocking noise,
# but it made a recorded session look broken. Appended, never prepended, so git and everything
# else keep resolving exactly as before (Orel approved, 24.11.2026).
$shDir = 'C:\Program Files\Git\bin'
if ((Test-Path (Join-Path $shDir 'sh.exe')) -and ($env:Path -split ';' -notcontains $shDir)) {
    $env:Path = $env:Path.TrimEnd(';') + ';' + $shDir
}
# A terminal inside a Claude-hosted VS Code inherits a child-session marker that turns transcript saving off.
Remove-Item Env:CLAUDE_CODE_CHILD_SESSION -ErrorAction SilentlyContinue
if (-not (Get-Command claude -ErrorAction SilentlyContinue)) { Write-Error "Claude Code (claude) not found on PATH."; exit 1 }
# Each role keeps one fixed conversation: the first launch creates it, later launches resume it.
# Never run the same role in two terminals at once (the transcripts would interleave).
$name = $Role.ToUpper()
$common = @('--remote-control', $name, '--append-system-prompt-file', ".claude/team/$Role.md", '--system-prompt-snapshot', 'off')
$dir = Join-Path $PSScriptRoot '.claude/team/.sessions'
New-Item -ItemType Directory -Force $dir | Out-Null
$idFile = Join-Path $dir "$Role.txt"
if (Test-Path $idFile) {
    claude --resume ((Get-Content $idFile -Raw).Trim()) @common
} else {
    $id = [guid]::NewGuid().ToString()
    Set-Content -Path $idFile -Value $id -NoNewline -Encoding ascii
    claude --session-id $id -n $name @common
}
