<#
No BOM on purpose: 'irm | iex' keeps a BOM as a character in front of param(), and PowerShell then fails with 'InvalidLeftHandSide'. raw.githubusercontent.com sends charset=utf-8, so the Chinese messages still decode correctly.
#>
<#
GitHub Copilot App workshop - install everything from zero on Windows, in one go.

Paste into PowerShell (no Git, no clone needed first):
    irm https://raw.githubusercontent.com/ITD-NextDimension/gh_app_workshop/main/scripts/bootstrap.ps1 | iex
With options:
    & ([scriptblock]::Create((irm https://raw.githubusercontent.com/ITD-NextDimension/gh_app_workshop/main/scripts/bootstrap.ps1))) -China -SkipSkills

It installs Git, clones (or updates) the course into $HOME\Demo-GH\gh_app_workshop,
then runs scripts\setup.ps1, which installs Python 3.12, Node.js LTS and FFmpeg in one
batch and everything else. Without administrator rights (or with -NoAdmin) every tool
goes into the user's own folders. Safe to run again.
#>
param(
    [switch]$China,
    [switch]$SkipSkills,
    [switch]$NoAdmin,
    [string]$Dir = (Join-Path $HOME "Demo-GH"),
    [string]$Branch = "main"
)

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Repo = "https://github.com/ITD-NextDimension/gh_app_workshop"
$Course = Join-Path $Dir "gh_app_workshop"

function Say($text) { Write-Host $text }
function Step($text) { Write-Host ""; Write-Host "== $text" -ForegroundColor Cyan }
function Has($name) { [bool](Get-Command $name -ErrorAction SilentlyContinue) }
function Update-SessionPath {
    $env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [Environment]::GetEnvironmentVariable("Path", "User")
}

function Add-UserPath($dir) {
    $user = [Environment]::GetEnvironmentVariable("Path", "User")
    if (-not $user) { $user = "" }
    if (($user -split ";") -notcontains $dir) {
        [Environment]::SetEnvironmentVariable("Path", (($user.TrimEnd(";") + ";" + $dir).TrimStart(";")), "User")
    }
}
# Portable Git from the official Git for Windows release; needs no administrator rights.
function Install-GitForUser {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $ProgressPreference = "SilentlyContinue"
    $arch = if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64") { "arm64" } else { "64-bit" }
    $rel = Invoke-RestMethod "https://api.github.com/repos/git-for-windows/git/releases/latest"
    $asset = $rel.assets | Where-Object { $_.name -like "PortableGit-*-$arch.7z.exe" } | Select-Object -First 1
    $exe = Join-Path $env:TEMP $asset.name
    $gitDir = Join-Path $env:LOCALAPPDATA "Programs\Git"
    Say "→ $($asset.name) → $gitDir（不需要管理员 / no admin needed）"
    Invoke-WebRequest $asset.browser_download_url -OutFile $exe -UseBasicParsing
    & $exe "-o$gitDir" -y | Out-Null
    Add-UserPath (Join-Path $gitDir "cmd")
}

Say "GitHub Copilot App workshop · 一次装好 / bootstrap"
Say "课程会放在 Course folder: $Course"

Step "1/3 安装 Git Install Git"
# Accounts outside the Administrators group (SID S-1-5-32-544) cannot approve a UAC prompt.
$forUser = $NoAdmin -or -not [bool]((whoami /groups) -match "S-1-5-32-544")
if ($forUser) { Say "这个账号没有管理员权限：工具都装到当前用户目录，不会弹管理员确认。/ No admin rights: installing for this user only." }
if (Has "git") {
    Say "已有 already installed: Git"
} elseif (Has "winget") {
    $wg = @("--accept-package-agreements", "--accept-source-agreements", "--silent")
    if ($forUser) { winget install -e --id Git.Git --scope user @wg }
    else { Say "→ winget install Git.Git  (可能弹出管理员确认，请点“是” / approve the admin prompt)"; winget install -e --id Git.Git @wg }
    Update-SessionPath
}
if (-not (Has "git") -and ($forUser -or -not (Has "winget"))) { Install-GitForUser; Update-SessionPath }
if (-not (Has "git")) { Say "Git 装好后仍找不到。请关掉 PowerShell，新开一个再运行同一条命令。"; return }

Step "2/3 获取课程 Get the course"
New-Item -ItemType Directory -Force $Dir | Out-Null
if (Test-Path (Join-Path $Course ".git")) {
    Say "已克隆，更新到最新 Already cloned, updating: $Course"
    git -C $Course fetch origin $Branch
    git -C $Course checkout $Branch
    git -C $Course pull --ff-only origin $Branch
} elseif (Test-Path $Course) {
    Say "$Course 已存在但不是 Git 仓库。请改名或删除这个文件夹后重新运行。"; return
} else {
    git clone --branch $Branch $Repo $Course
}
if (-not (Test-Path (Join-Path $Course "scripts\setup.ps1"))) { Say "克隆失败，请检查网络后重新运行。"; return }

Step "3/3 安装其余部分 Install the rest (scripts\setup.ps1)"
$args2 = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", (Join-Path $Course "scripts\setup.ps1"))
if ($China) { $args2 += "-China" }
if ($SkipSkills) { $args2 += "-SkipSkills" }
if ($forUser) { $args2 += "-NoAdmin" }
Set-Location $Course
& powershell @args2
Say ""
Say "课程根目录 Course root: $Course   （之后的命令都在这里运行 / run later commands here）"
