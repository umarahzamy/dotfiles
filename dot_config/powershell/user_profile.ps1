$env:PI_FFF_MODE = "override"
$env:XDG_CONFIG_HOME = "$HOME\.config"

$env:FFF_FRECENCY_DB = "$HOME\.cache\fff\pi\frecency.mdb"
$env:FFF_HISTORY_DB = "$HOME\.cache\fff\pi\history.mdb"

$env:FFF_ENABLE_ROOT_SCAN = "0"
$env:FFF_ENABLE_HOME_SCAN = "0"

$env:CC = "gcc"
$env:CFLAGS = "--target=x86_64-w64-windows-gnu"

$env:PGPASSFILE = "$HOME\.pgpass"

$env:EDITOR = "nvim"

$env:Path = "$HOME\go\bin;$env:Path"
$env:Path = "$HOME\.cargo\bin;$env:Path"

if (Get-Command gh -ErrorAction SilentlyContinue) {
  $__githubToken = & gh auth token 2>$null
  if ($LASTEXITCODE -eq 0 -and $__githubToken) {
    $env:GITHUB_TOKEN = "$__githubToken"
  }
  Remove-Variable -Name '__githubToken' -ErrorAction SilentlyContinue
}

# untracked local env vars
$exportsFile = "$HOME\.exports.ps1"
if (Test-Path $exportsFile) {
  . $exportsFile
}

# Git
$env:Path = "$HOME\scoop\apps\git\current\bin;$env:Path"
# mise
$env:Path = "$HOME\.local\bin;$env:Path"

if (Get-Command mise -ErrorAction SilentlyContinue) {
  (&mise activate pwsh) | Out-String | Invoke-Expression
}

Import-Module PSReadLine -ErrorAction SilentlyContinue

# --- sshd-on-windows: drop PSReadLine in SSH sessions (ConPTY input quirks) ---
if ($env:SSH_CLIENT -or $env:SSH_TTY -or $env:SSH_CONNECTION) {
    Remove-Module PSReadLine -ErrorAction SilentlyContinue
}

function rpi { pi --resume @args }
function cpi { pi --continue @args }
function nspi { pi --no-session @args }
