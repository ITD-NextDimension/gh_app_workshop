"""Check (and with --fix, repair) everything the four labs need, then print one table.

Run it with the course's virtual-environment Python, from the course root:
    macOS:   .venv/bin/python tools/doctor.py --fix
    Windows: .\\.venv\\Scripts\\python.exe tools\\doctor.py --fix
The setup scripts in scripts/ create .venv and then call this file. It is safe to run again.
"""
import argparse
import importlib.metadata
import json
import os
import re
import shutil
import subprocess
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WIN = os.name == "nt"
LAB2 = ROOT / "Lab2" / "Code"
CAPS = ROOT / "verification" / "capabilities.json"
CN_PYPI = "https://pypi.tuna.tsinghua.edu.cn/simple"
CN_NPM = "https://registry.npmmirror.com"
CN_PLAYWRIGHT = "https://npmmirror.com/mirrors/playwright"
SETUP = r"powershell -ExecutionPolicy Bypass -File scripts\setup.ps1" if WIN else "bash scripts/setup.sh"
LAST_PROBE = {"out": ""}

INSTALL = {  # tool -> (macOS command, Windows command)
    "git": ("brew install git", "winget install -e --id Git.Git"),
    "node": ("brew install node", "winget install -e --id OpenJS.NodeJS.LTS"),
    "npm": ("brew install node", "winget install -e --id OpenJS.NodeJS.LTS"),
    "ffmpeg": ("brew install ffmpeg", "winget install -e --id Gyan.FFmpeg"),
    "ffprobe": ("brew install ffmpeg", "winget install -e --id Gyan.FFmpeg"),
    "copilot": ("npm install -g @github/copilot", "npm install -g @github/copilot"),
}


def pad(text, width):
    """Left-align for a terminal, counting Chinese characters as two columns."""
    used = sum(2 if unicodedata.east_asian_width(ch) in "WF" else 1 for ch in text)
    return text + " " * max(1, width - used)


def say(text):
    print(text, flush=True)


def run(argv, *, env=None, timeout=1800, quiet=False):
    """Run a command; return (exit code, combined output). Never raises for a missing program."""
    exe = shutil.which(argv[0]) or argv[0]
    try:
        proc = subprocess.run([exe, *argv[1:]], cwd=ROOT, env=env, timeout=timeout, text=True,
                              encoding="utf-8", errors="replace",
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    except (OSError, subprocess.TimeoutExpired) as exc:
        return 1, str(exc)
    if not quiet and proc.stdout:
        for line in proc.stdout.splitlines()[-12:]:
            say("    " + line)
    return proc.returncode, proc.stdout or ""


def version_of(tool):
    path = shutil.which(tool)
    if not path:
        return None
    flag = "-version" if tool in ("ffmpeg", "ffprobe") else "--version"
    code, out = run([tool, flag], timeout=60, quiet=True)
    if code != 0:
        return None
    for line in out.splitlines():
        if line.strip() and not line.startswith("ERROR"):
            return line.strip().split(" Copyright")[0].rstrip(".")[:60]
    return "ok"


# ------------------------------------------------------------------ checks
def check_python():
    ok = sys.version_info >= (3, 11)
    in_venv = sys.prefix != sys.base_prefix and Path(sys.prefix).resolve() == (ROOT / ".venv").resolve()
    detail = f"{sys.version.split()[0]} · {'.venv' if in_venv else sys.executable}"
    if not ok:
        return False, detail, "需要 Python 3.11 或更高版本 / Python 3.11+ is required"
    if not in_venv:
        return False, detail, "请用 .venv 里的 Python 运行本脚本 / run this with the .venv Python (see scripts/setup.*)"
    return True, detail, ""


def requirements():
    pins = {}
    for line in (ROOT / "requirements.txt").read_text().splitlines():
        m = re.match(r"\s*([A-Za-z0-9_.-]+)==([^\s;#]+)", line)
        if m:
            pins[m.group(1)] = m.group(2)
    return pins


def check_packages():
    wrong = []
    for name, want in requirements().items():
        try:
            have = importlib.metadata.version(name)
        except importlib.metadata.PackageNotFoundError:
            have = None
        if have != want:
            wrong.append(f"{name} {have or '缺失/missing'} → {want}")
    if wrong:
        return False, "; ".join(wrong[:3]), "pip install -r requirements.txt"
    return True, f"{len(requirements())} 个包与 requirements.txt 一致 / match requirements.txt", ""


def check_chromium():
    try:
        from playwright.sync_api import sync_playwright
        with sync_playwright() as p:
            path = Path(p.chromium.executable_path)
    except Exception as exc:  # noqa: BLE001 - report, don't crash
        return False, str(exc).splitlines()[0][:80], "python -m playwright install chromium"
    if not path.exists():
        return False, "未下载 / not downloaded", "python -m playwright install chromium"
    return True, "已安装 / installed", ""


def check_tool(tool):
    ver = version_of(tool)
    if not ver:
        mac, win = INSTALL[tool]
        return False, "找不到 / not found", (win if WIN else mac) + "，装完重开终端 / then open a new terminal"
    if tool == "node":
        m = re.search(r"v?(\d+)\.", ver)
        if m and int(m.group(1)) < 22:
            return False, ver, "需要 Node.js 22+ / Node.js 22 or newer: " + (INSTALL["node"][1] if WIN else INSTALL["node"][0])
    return True, ver, ""


def check_lab2_modules():
    if (LAB2 / "node_modules" / "hyperframes").is_dir():
        return True, "Lab2/Code/node_modules 已就绪 / ready", ""
    return False, "未安装 / not installed", "npm ci --prefix Lab2/Code --ignore-scripts --no-audit --no-fund"


def check_skills():
    if not shutil.which("copilot"):
        return False, "需要先装 Copilot CLI / needs Copilot CLI", INSTALL["copilot"][0]
    code, out = run(["copilot", "plugin", "list"], timeout=120, quiet=True)
    m = re.search(r"hyperframes@hyperframes\s*\(v?([\d.]+)\)", out)
    if m:
        return True, f"hyperframes v{m.group(1)}", ""
    return False, "未安装 / not installed", ("copilot plugin marketplace add heygen-com/hyperframes ; "
                                            "copilot plugin install hyperframes@hyperframes")


def check_model():
    if signed_out():
        return False, "Copilot 未登录 / not signed in", f"运行 copilot login 登录 0.0 登记的账号，然后重新运行 {SETUP}"
    if not CAPS.exists():
        return False, "还没有探测 / not probed yet", f"重新运行 {SETUP}（或 python tools/probe.py）"
    try:
        ids = [m.get("id") for m in json.loads(CAPS.read_text(encoding="utf-8")).get("models", [])]
    except (ValueError, AttributeError):
        ids = []
    if "gpt-6-luna" in ids:
        return True, "SDK 已登录，能调用 gpt-6-luna / SDK signed in, gpt-6-luna available", ""
    return False, "模型列表里没有 gpt-6-luna / gpt-6-luna missing", "copilot login，然后回到第 0.0 步确认账号已加入组织"


# ------------------------------------------------------------------ fixes
def fix_packages(args):
    cmd = [sys.executable, "-m", "pip", "install", "-r", "requirements.txt"]
    if args.china:
        cmd += ["-i", CN_PYPI]
    run([sys.executable, "-m", "pip", "install", "--upgrade", "pip"] + (["-i", CN_PYPI] if args.china else []), quiet=True)
    run(cmd)


def fix_chromium(args):
    env = dict(os.environ)
    if args.china:
        env["PLAYWRIGHT_DOWNLOAD_HOST"] = CN_PLAYWRIGHT
    run([sys.executable, "-m", "playwright", "install", "chromium"], env=env)


def fix_lab2_modules(args):
    cmd = ["npm", "ci", "--prefix", str(LAB2), "--ignore-scripts", "--no-audit", "--no-fund"]
    if args.china:
        cmd += ["--registry", CN_NPM]
    run(cmd)


def fix_skills(args):
    _, out = run(["copilot", "plugin", "marketplace", "list"], timeout=120, quiet=True)
    if "heygen-com/hyperframes" not in out:
        say("    首次登记 HyperFrames 市场会下载约 2.5 GB，需要几分钟 / first download is about 2.5 GB")
        run(["copilot", "plugin", "marketplace", "add", "heygen-com/hyperframes"], timeout=3600)
    run(["copilot", "plugin", "install", "hyperframes@hyperframes"], timeout=1800)


def signed_out():
    return "not authenticated" in LAST_PROBE["out"].lower()


def fix_model(args):
    if CAPS.exists():
        CAPS.unlink()  # a stale file from an earlier account must not pass the check
    _, LAST_PROBE["out"] = run([sys.executable, str(ROOT / "tools" / "probe.py")], timeout=600)
    if signed_out() and sys.stdin.isatty() and shutil.which("copilot"):
        say("    Copilot CLI 还没登录，现在登录：按提示在浏览器里用 0.0 登记的账号完成")
        say("    Copilot CLI is not signed in. Follow the prompts to sign in with your course account.")
        try:  # interactive: the learner's terminal, not captured
            subprocess.run([shutil.which("copilot"), "login"], cwd=ROOT, timeout=900)
        except (OSError, subprocess.TimeoutExpired) as exc:
            say(f"    {exc}")
        _, LAST_PROBE["out"] = run([sys.executable, str(ROOT / "tools" / "probe.py")], timeout=600)


CHECKS = [  # key, label, check, fix (None = must be installed by the learner or by scripts/setup.*)
    ("python", "Python (.venv)", check_python, None),
    ("git", "Git", lambda: check_tool("git"), None),
    ("node", "Node.js 22+", lambda: check_tool("node"), None),
    ("npm", "npm", lambda: check_tool("npm"), None),
    ("ffmpeg", "FFmpeg", lambda: check_tool("ffmpeg"), None),
    ("ffprobe", "ffprobe", lambda: check_tool("ffprobe"), None),
    ("copilot", "Copilot CLI", lambda: check_tool("copilot"), None),
    ("packages", "Python 依赖 / packages", check_packages, fix_packages),
    ("chromium", "Playwright Chromium", check_chromium, fix_chromium),
    ("lab2", "Lab 2 npm 依赖 / packages", check_lab2_modules, fix_lab2_modules),
    ("skills", "HyperFrames Skills", check_skills, fix_skills),
    ("model", "Copilot 登录 + gpt-6-luna", check_model, fix_model),
]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--fix", action="store_true", help="install what is missing (packages, Chromium, Lab 2 npm, Skills) and probe the model")
    ap.add_argument("--china", action="store_true", help="use mainland-China mirrors for pip, npm and Playwright")
    ap.add_argument("--skip-skills", action="store_true", help="do not install the HyperFrames plugin (about 2.5 GB)")
    args = ap.parse_args()

    results = {}
    for key, label, check, fix in CHECKS:
        if key == "skills" and args.skip_skills:
            results[key] = (label, None, "已跳过 / skipped (--skip-skills)", "")
            continue
        ok, detail, hint = check()
        if not ok and args.fix and fix and results.get("python", (None, True))[1] is not False:
            say(f"→ 正在处理 / fixing: {label}")
            fix(args)
            ok, detail, hint = check()
        results[key] = (label, ok, detail, hint)

    say("")
    say("=" * 72)
    bad = 0
    for label, ok, detail, hint in results.values():
        mark = "跳过" if ok is None else ("通过" if ok else "缺少")
        mark_en = "SKIP" if ok is None else ("OK  " if ok else "FAIL")
        say(f"[{mark_en}] {mark}  {pad(label, 28)}{detail}")
        if ok is False:
            bad += 1
            say(f"              怎么办 / fix: {hint}")
    say("=" * 72)
    if bad:
        say(f"还有 {bad} 项没通过。按“怎么办”处理后，重新运行 {SETUP}（已完成的会跳过）。")
        say(f"{bad} item(s) failed. Fix them as shown, then run {SETUP} again; finished steps are skipped.")
        return 1
    say("全部通过，可以开始 Lab 1。 / All checks passed. You are ready for Lab 1.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
