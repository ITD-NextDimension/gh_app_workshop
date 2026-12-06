#!/usr/bin/env bash
# GitHub Copilot App workshop - one-step setup for macOS.
#
# Run from the course root (~/Demo-GH/gh_app_workshop):
#     bash scripts/setup.sh
# Options:
#     --china        use mainland-China mirrors for pip, npm and Playwright
#     --skip-skills  do not install the HyperFrames plugin (about 2.5 GB, needed for Lab 2)
#     --no-install   only check; do not run brew / npm for missing tools
# It is safe to run again: finished steps are skipped.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
CHINA=0; SKIP=0; NOINSTALL=0
for a in "$@"; do
  case "$a" in
    --china) CHINA=1 ;; --skip-skills) SKIP=1 ;; --no-install) NOINSTALL=1 ;;
    *) echo "unknown option: $a"; exit 2 ;;
  esac
done
step() { printf '\n== %s\n' "$1"; }
has() { command -v "$1" >/dev/null 2>&1; }
[ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"
[ -x /usr/local/bin/brew ] && eval "$(/usr/local/bin/brew shellenv)"

find_python() {
  for p in python3.12 python3.13 python3.11 python3 /opt/homebrew/bin/python3.12 /usr/local/bin/python3.12; do
    if has "$p" && "$p" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 11) else 1)' 2>/dev/null; then
      command -v "$p"; return 0
    fi
  done
  return 1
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

echo "GitHub Copilot App workshop setup  ·  $ROOT"
case "$ROOT" in *" "*) echo "注意：课程路径里有空格，部分工具可能出错。建议放在 ~/Demo-GH/gh_app_workshop。" ;; esac

step "1/4 系统工具 System tools"
missing=()
find_python >/dev/null || missing+=("python@3.12")
has git || missing+=("git")
has node || missing+=("node")
has ffmpeg || missing+=("ffmpeg")
if [ ${#missing[@]} -gt 0 ]; then
  echo "缺少 Missing: ${missing[*]}"
  if [ "$NOINSTALL" = 1 ] || ! has brew; then
    if ! has brew; then
      if is_admin; then echo '先安装 Homebrew：/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'
      else no_admin_help; exit 1; fi
    fi
    echo "    brew install ${missing[*]}"
    echo "装完后新开一个终端窗口，再运行同一条命令。"
    exit 1
  fi
  brew install "${missing[@]}"
  hash -r
fi
PY="$(find_python)" || { echo "仍然找不到 Python 3.11+。请新开终端窗口再运行同一条命令。"; exit 1; }
for t in git node npm ffmpeg ffprobe; do
  has "$t" || { echo "仍然找不到 $t。请新开终端窗口再运行同一条命令。"; exit 1; }
done
echo "Python: $PY ($("$PY" --version))   Node: $(node --version)"

step "2/4 Copilot CLI"
if ! has copilot; then
  [ "$NOINSTALL" = 1 ] && { echo "缺少 Copilot CLI：npm install -g @github/copilot"; exit 1; }
  if [ "$CHINA" = 1 ]; then npm install -g @github/copilot --registry=https://registry.npmmirror.com
  else npm install -g @github/copilot; fi
  hash -r
fi
has copilot || { echo "Copilot CLI 装好后仍找不到。请新开终端窗口再运行同一条命令。"; exit 1; }
echo "copilot $(copilot --version 2>/dev/null | head -1)"

step "3/4 Python 虚拟环境 .venv"
if [ -d .venv ] && [ ! -x .venv/bin/python ]; then
  echo "发现不完整的 .venv，删除后重建。"; rm -rf .venv
fi
[ -x .venv/bin/python ] || "$PY" -m venv .venv
[ -x .venv/bin/python ] || { echo "创建 .venv 失败。请把上面的报错截图给讲师。"; exit 1; }
echo "OK  $ROOT/.venv/bin/python"

step "4/4 依赖、浏览器、Skills 和模型检查 Packages, browser, Skills, model"
opts=(--fix)
[ "$CHINA" = 1 ] && opts+=(--china)
[ "$SKIP" = 1 ] && opts+=(--skip-skills)
.venv/bin/python tools/doctor.py "${opts[@]}"
code=$?
echo
echo "之后在课程根目录运行 Python，任选其一 / To run course scripts later, either:"
echo "    .venv/bin/python <脚本>"
echo "    或先激活 or activate first:  source .venv/bin/activate"
exit $code
