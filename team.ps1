# Launch one standing roblox-game team session with Remote Control.
# Usage (from the project folder): .\team.ps1 max|dana|bob|quinn|ari
param([Parameter(Mandatory=$true)][ValidateSet('max','dana','bob','quinn','ari')][string]$Role)
Set-Location $PSScriptRoot
# Terminals opened before an install keep an old PATH: reload it from the registry.
$env:Path = [Environment]::GetEnvironmentVariable('Path','User') + ';' + [Environment]::GetEnvironmentVariable('Path','Machine')
# A terminal inside a Claude-hosted VS Code inherits a child-session marker that turns transcript saving off.
Remove-Item Env:CLAUDE_CODE_CHILD_SESSION -ErrorAction SilentlyContinue
if (-not (Get-Command claude -ErrorAction SilentlyContinue)) { Write-Error "Claude Code (claude) not found on PATH."; exit 1 }
claude --remote-control ($Role.ToUpper()) --append-system-prompt-file ".claude/team/$Role.md"
