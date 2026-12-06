#!/usr/bin/env bash
# GitHub Copilot App workshop - install everything from zero on macOS, in one go.
#
# Paste into Terminal (no Git, no clone needed first):
#     curl -fsSL https://raw.githubusercontent.com/ITD-NextDimension/gh_app_workshop/main/scripts/bootstrap.sh | bash
# With options:
#     curl -fsSL https://raw.githubusercontent.com/ITD-NextDimension/gh_app_workshop/main/scripts/bootstrap.sh | bash -s -- --china --skip-skills
#
# It installs Homebrew if needed, then Git, Python 3.12, Node.js and FFmpeg in one
# brew command, clones (or updates) the course into ~/Demo-GH/gh_app_workshop and
# runs scripts/setup.sh for the rest. Safe to run again.
set -u
REPO="https://github.com/ITD-NextDimension/gh_app_workshop"
DIR="${HOME}/Demo-GH"
BRANCH="main"
PASS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --china|--skip-skills) PASS+=("$1") ;;
    --dir) DIR="$2"; shift ;;
    --branch) BRANCH="$2"; shift ;;
    *) echo "unknown option: $1"; exit 2 ;;
  esac
  shift
done
COURSE="$DIR/gh_app_workshop"
step() { printf '\n== %s\n' "$1"; }
has() { command -v "$1" >/dev/null 2>&1; }
load_brew() {
  [ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"
  [ -x /usr/local/bin/brew ] && eval "$(/usr/local/bin/brew shellenv)"
  return 0
}

no_admin_help() {
  # Homebrew needs an administrator account the first time (it creates /opt/homebrew).
  echo "这个 Mac 账号不是管理员，无法安装 Homebrew。/ This Mac account is not an administrator, so Homebrew can't be installed."
  echo "请 IT 或有管理员权限的同事在这台 Mac 上运行下面两行，然后你再运行同一条命令："
  echo "Ask IT (or anyone with an admin account on this Mac) to run these two lines, then run the same command again:"
  echo '    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'
  echo '    brew install git python@3.12 node ffmpeg'
}
is_admin() { id -Gn | tr ' ' '\n' | grep -qx admin; }

echo "GitHub Copilot App workshop · 一次装好 / bootstrap"
echo "课程会放在 Course folder: $COURSE"

step "1/3 批量安装系统工具 Install system tools (Homebrew)"
load_brew
if ! has brew; then
  is_admin || { no_admin_help; exit 1; }
  echo "安装 Homebrew（会要求输入这台 Mac 的登录密码，输入时不显示字符）/ installing Homebrew (asks for your Mac password)"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" </dev/tty || {
    echo "Homebrew 安装失败。请把上面的报错截图给讲师。"; exit 1; }
  load_brew
fi
want=()
has git || want+=(git)
{ has python3.12 || has python3.13; } || want+=(python@3.12)
has node || want+=(node)
has ffmpeg || want+=(ffmpeg)
if [ ${#want[@]} -gt 0 ]; then
  echo "→ brew install ${want[*]}"
  brew install "${want[@]}"
  hash -r
else
  echo "已有 already installed: git python node ffmpeg"
fi
has git || { echo "Git 装好后仍找不到。请新开终端窗口再运行同一条命令。"; exit 1; }

step "2/3 获取课程 Get the course"
mkdir -p "$DIR"
if [ -d "$COURSE/.git" ]; then
  echo "已克隆，更新到最新 Already cloned, updating: $COURSE"
  git -C "$COURSE" fetch origin "$BRANCH" && git -C "$COURSE" checkout "$BRANCH" && git -C "$COURSE" pull --ff-only origin "$BRANCH"
elif [ -e "$COURSE" ]; then
  echo "$COURSE 已存在但不是 Git 仓库。请改名或删除这个文件夹后重新运行。"; exit 1
else
  git clone --branch "$BRANCH" "$REPO" "$COURSE"
fi
[ -f "$COURSE/scripts/setup.sh" ] || { echo "克隆失败，请检查网络后重新运行。"; exit 1; }

step "3/3 安装其余部分 Install the rest (scripts/setup.sh)"
cd "$COURSE"
# stdin is this piped script, so give setup the keyboard (for "copilot login") when there is one.
if { : </dev/tty; } 2>/dev/null; then
    bash scripts/setup.sh ${PASS[@]+"${PASS[@]}"} </dev/tty
else
    bash scripts/setup.sh ${PASS[@]+"${PASS[@]}"} </dev/null
fi
code=$?
echo
echo "课程根目录 Course root: $COURSE   （之后的命令都在这里运行 / run later commands here）"
exit $code
