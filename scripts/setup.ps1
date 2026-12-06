<#
GitHub Copilot App workshop - one-step setup for Windows (PowerShell 5.1 or 7).

Run from the course root (Demo-GH\gh_app_workshop):
    powershell -ExecutionPolicy Bypass -File scripts\setup.ps1
Options:
    -China       use mainland-China mirrors for pip, npm and Playwright
    -SkipSkills  do not install the HyperFrames plugin (about 2.5 GB, needed for Lab 2)
    -NoInstall   only check; do not run winget / npm for missing tools
    -NoAdmin     install everything for this user only, without administrator rights
                 (chosen automatically when the account is not an administrator)
It is safe to run again: finished steps are skipped.
#>
param([switch]$China, [switch]$SkipSkills, [switch]$NoInstall, [switch]$NoAdmin)

# Native tools write progress to stderr; with "Stop", Windows PowerShell 5.1 would treat that as fatal.
$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$env:PYTHONIOENCODING = "utf-8"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

function Say($text) { Write-Host $text }
function Step($text) { Write-Host ""; Write-Host "== $text" -ForegroundColor Cyan }
function Has($name) { [bool](Get-Command $name -ErrorAction SilentlyContinue) }

# winget and npm change PATH in the registry only; reload it so this window sees new tools.
function Update-SessionPath {
    $machine = [Environment]::GetEnvironmentVariable("Path", "Machine")
    $user = [Environment]::GetEnvironmentVariable("Path", "User")
    $env:Path = "$machine;$user"
}

# Accounts outside the Administrators group (SID S-1-5-32-544) cannot approve a UAC prompt,
# so machine-wide installers would fail. Then everything goes into the user's own folders.
function Test-CanElevate { return [bool]((whoami /groups) -match "S-1-5-32-544") }

function Add-UserPath($dir) {
    $user = [Environment]::GetEnvironmentVariable("Path", "User")
    if (-not $user) { $user = "" }
    if (($user -split ";") -notcontains $dir) {
        [Environment]::SetEnvironmentVariable("Path", (($user.TrimEnd(";") + ";" + $dir).TrimStart(";")), "User")
    }
}

function Get-File($url, $out) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $ProgressPreference = "SilentlyContinue"  # the progress bar makes downloads very slow in PowerShell 5.1
    Invoke-WebRequest $url -OutFile $out -UseBasicParsing
}

# Node.js has no per-user installer: unzip the official build into %LOCALAPPDATA%\Programs\nodejs.
function Install-NodeForUser {
    $base = if ($China) { "https://npmmirror.com/mirrors/node" } else { "https://nodejs.org/dist" }
    $rel = Invoke-RestMethod "$base/index.json" | Where-Object { $_.lts -and [int]$_.version.TrimStart("v").Split(".")[0] -ge 22 } | Select-Object -First 1
    $arch = if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64") { "arm64" } else { "x64" }
    $name = "node-$($rel.version)-win-$arch"
    $zip = Join-Path $env:TEMP "$name.zip"
    Say "→ Node.js $($rel.version) → $env:LOCALAPPDATA\Programs\nodejs（不需要管理员 / no admin needed）"
    Get-File "$base/$($rel.version)/$name.zip" $zip
    $programs = Join-Path $env:LOCALAPPDATA "Programs"
    New-Item -ItemType Directory -Force $programs | Out-Null
    Expand-Archive $zip -DestinationPath $programs -Force
    $nodeDir = Join-Path $programs "nodejs"
    if (Test-Path $nodeDir) { Remove-Item $nodeDir -Recurse -Force }
    Rename-Item (Join-Path $programs $name) "nodejs"
    New-Item -ItemType Directory -Force "$env:APPDATA\npm" | Out-Null  # where "npm install -g" puts copilot
    Add-UserPath $nodeDir
    Add-UserPath "$env:APPDATA\npm"
}

# Portable Git from the official Git for Windows release, unpacked into %LOCALAPPDATA%\Programs\Git.
function Install-GitForUser {
    $arch = if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64") { "arm64" } else { "64-bit" }
    $rel = Invoke-RestMethod "https://api.github.com/repos/git-for-windows/git/releases/latest"
    $asset = $rel.assets | Where-Object { $_.name -like "PortableGit-*-$arch.7z.exe" } | Select-Object -First 1
    $exe = Join-Path $env:TEMP $asset.name
    $gitDir = Join-Path $env:LOCALAPPDATA "Programs\Git"
    Say "→ $($asset.name) → $gitDir（不需要管理员 / no admin needed）"
    Get-File $asset.browser_download_url $exe
    & $exe "-o$gitDir" -y | Out-Null
    Add-UserPath (Join-Path $gitDir "cmd")
}

function Test-Python($exe, [string[]]$pre) {
    & $exe @pre -c "import sys; sys.exit(0 if sys.version_info >= (3, 11) else 1)" *> $null
    return ($LASTEXITCODE -eq 0)
}

# Returns @(exe, args...) for a Python 3.11+, or $null. Skips the Microsoft Store "python" stub.
function Find-Python {
    if (Has "py") {
        foreach ($v in @("-3.12", "-3.13", "-3.11", "-3")) {
            if (Test-Python "py" @($v)) { return @("py", $v) }
        }
    }
    $candidates = @()
    foreach ($c in @(Get-Command python, python3 -All -ErrorAction SilentlyContinue)) {
        if ($c.Source -and $c.Source -notlike "*\WindowsApps\*") { $candidates += $c.Source }
    }
    foreach ($dir in @("$env:LOCALAPPDATA\Programs\Python", "$env:ProgramFiles")) {
        $candidates += @(Get-ChildItem "$dir\Python3*\python.exe" -ErrorAction SilentlyContinue |
            Sort-Object FullName -Descending | ForEach-Object { $_.FullName })
    }
    foreach ($p in $candidates) { if (Test-Python $p @()) { return @($p) } }
    return $null
}

Say "GitHub Copilot App workshop setup  ·  $Root"
if ($Root -match "[^\x00-\x7F ]" -or $Root -match " ") {
    Say "注意：课程路径里有空格或中文，部分工具可能出错。建议放在 C:\Users\<你>\Demo-GH\gh_app_workshop。"
}

Step "1/4 系统工具 System tools"
$winget = @{ "python" = "Python.Python.3.12"; "git" = "Git.Git"; "node" = "OpenJS.NodeJS.LTS"; "ffmpeg" = "Gyan.FFmpeg" }
$missing = @()
if (-not (Find-Python)) { $missing += "python" }
foreach ($t in @("git", "node", "ffmpeg")) { if (-not (Has $t)) { $missing += $t } }
if ($missing.Count -gt 0) {
    Say ("缺少 Missing: " + ($missing -join ", "))
    if ($NoInstall -or -not (Has "winget")) {
        if (-not (Has "winget")) { Say "这台电脑没有 winget。请按手册 0.2 的“winget 不可用时”手动安装。" }
        foreach ($t in $missing) { Say "    winget install -e --id $($winget[$t])" }
        Say "装完后关掉这个窗口，新开 PowerShell，再运行同一条命令。"
        exit 1
    }
    $forUser = $NoAdmin -or -not (Test-CanElevate)
    if ($forUser) { Say "这个账号没有管理员权限：全部装到当前用户目录，不会弹管理员确认。/ No admin rights: installing for this user only." }
    $wg = @("--accept-package-agreements", "--accept-source-agreements", "--silent")
    foreach ($t in $missing) {
        if ($forUser -and $t -eq "node") { Install-NodeForUser; continue }
        if ($forUser -and $t -eq "git") {
            winget install -e --id Git.Git --scope user @wg
            Update-SessionPath
            if (-not (Has "git")) { Install-GitForUser }
            continue
        }
        # Python's installer and FFmpeg (a portable zip) install per user without admin rights.
        if ($t -eq "python") { Say "→ winget install Python.Python.3.12 (当前用户 / this user)"; winget install -e --id Python.Python.3.12 --scope user @wg; continue }
        Say "→ winget install $($winget[$t])  (可能弹出管理员确认 / may ask for admin approval)"
        winget install -e --id $winget[$t] @wg
    }
    Update-SessionPath
}
$py = @(Find-Python)
foreach ($t in @("git", "node", "npm", "ffmpeg", "ffprobe")) {
    if (-not (Has $t)) { Say "仍然找不到 $t。请关掉这个窗口，新开 PowerShell 再运行同一条命令。"; exit 1 }
}
if ($py.Count -eq 0) { Say "仍然找不到 Python 3.11+。请关掉这个窗口，新开 PowerShell 再运行同一条命令。"; exit 1 }
Say ("Python: " + ($py -join " ") + "   Node: " + (node --version))

Step "2/4 Copilot CLI"
if (-not (Has "copilot")) {
    if ($NoInstall) { Say "缺少 Copilot CLI：npm install -g @github/copilot"; exit 1 }
    $reg = @(); if ($China) { $reg = @("--registry", "https://registry.npmmirror.com") }
    npm install -g @github/copilot @reg
    Update-SessionPath
}
if (-not (Has "copilot")) { Say "Copilot CLI 装好后仍找不到。请新开 PowerShell 再运行同一条命令。"; exit 1 }
Say ("copilot " + (copilot --version | Select-Object -First 1))

# npm installs copilot as copilot.ps1. Windows blocks .ps1 files by default (Restricted), so
# "copilot login" in a normal PowerShell window would fail. RemoteSigned for this user only
# allows local scripts and still requires a signature for downloaded ones.
# This script itself runs with -ExecutionPolicy Bypass (Process scope), so work out what a
# new window will get: the first scope that is set, skipping Process. Windows default: Restricted.
$policy = "Restricted"
foreach ($scope in "MachinePolicy", "UserPolicy", "CurrentUser", "LocalMachine") {
    $p = Get-ExecutionPolicy -Scope $scope
    if ($p -ne "Undefined") { $policy = "$p"; break }
}
if ($policy -in @("Restricted", "AllSigned")) {
    if ($NoInstall) {
        Say "PowerShell 不允许运行 copilot：Set-ExecutionPolicy -Scope CurrentUser RemoteSigned"
    } else {
        Say "允许当前用户运行本地脚本（copilot 命令需要）/ Set-ExecutionPolicy -Scope CurrentUser RemoteSigned"
        try { Set-ExecutionPolicy -Scope CurrentUser RemoteSigned -Force -ErrorAction Stop }
        catch { Say "组织策略不允许修改。之后把 copilot 写成 copilot.cmd，例如 copilot.cmd login" }
    }
}

Step "3/4 Python 虚拟环境 .venv"
$venvPy = Join-Path $Root ".venv\Scripts\python.exe"
if ((Test-Path ".venv") -and -not (Test-Path $venvPy)) {
    Say "发现不完整的 .venv（没有 python.exe），删除后重建。"
    Remove-Item ".venv" -Recurse -Force
}
if (-not (Test-Path $venvPy)) {
    $exe = $py[0]; $pre = @(); if ($py.Count -gt 1) { $pre = $py[1..($py.Count - 1)] }
    & $exe @pre -m venv .venv
}
if (-not (Test-Path $venvPy)) {
    Say "创建 .venv 失败：找不到 $venvPy。请把上面的报错截图给讲师。"
    exit 1
}
Say "OK  $venvPy"

Step "4/4 依赖、浏览器、Skills 和模型检查 Packages, browser, Skills, model"
$opts = @("--fix")
if ($China) { $opts += "--china" }
if ($SkipSkills) { $opts += "--skip-skills" }
& $venvPy (Join-Path $Root "tools\doctor.py") @opts
$code = $LASTEXITCODE
Say ""
Say "之后在课程根目录运行 Python，任选其一 / To run course scripts later, either:"
Say "    .\.venv\Scripts\python.exe <脚本>"
Say "    或先激活 or activate first:  .\.venv\Scripts\Activate.ps1"
exit $code
