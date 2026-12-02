<#
No BOM on purpose: 'irm | iex' keeps a BOM as a character in front of param(), and PowerShell then fails with 'InvalidLeftHandSide'. raw.githubusercontent.com sends charset=utf-8, so the Chinese messages still decode correctly.
#>
<#
GitHub Copilot App workshop - install everything from zero on Windows, in one go.

Paste into PowerShell (no Git, no clone needed first):
    irm https://raw.githubusercontent.com/ITD-NextDimension/gh_app_workshop/main/scripts/bootstrap.ps1 | iex
With options:
    & ([scriptblock]::Create((irm https://raw.githubusercontent.com/ITD-NextDimension/gh_app_workshop/main/scripts/bootstrap.ps1))) -China -SkipSkills

It installs Git, Python 3.12, Node.js LTS and FFmpeg with winget in one batch,
clones (or updates) the course into $HOME\Demo-GH\gh_app_workshop, then runs
scripts\setup.ps1 for the rest. Safe to run again.
#>
param(
    [switch]$China,
    [switch]$SkipSkills,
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

Say "GitHub Copilot App workshop · 一次装好 / bootstrap"
Say "课程会放在 Course folder: $Course"

Step "1/3 批量安装系统工具 Install system tools (winget)"
if (-not (Has "winget")) {
    Say "这台电脑没有 winget（较旧的 Windows 10 常见）。请先在 Microsoft Store 安装“应用安装程序 / App Installer”，"
    Say "或按学员手册 0.4 的“winget 不可用时”手动安装 Git、Python、Node.js、FFmpeg，然后重新运行本命令。"
    return
}
$packages = [ordered]@{
    "Git.Git"            = "git"
    "Python.Python.3.12" = "py"
    "OpenJS.NodeJS.LTS"  = "node"
    "Gyan.FFmpeg"        = "ffmpeg"
}
foreach ($id in $packages.Keys) {
    if (Has $packages[$id]) { Say "已有 already installed: $id"; continue }
    Say "→ winget install $id  (可能弹出管理员确认，请点“是” / approve the admin prompt)"
    winget install -e --id $id --accept-package-agreements --accept-source-agreements --silent
}
Update-SessionPath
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
Set-Location $Course
& powershell @args2
Say ""
Say "课程根目录 Course root: $Course   （之后的命令都在这里运行 / run later commands here）"
