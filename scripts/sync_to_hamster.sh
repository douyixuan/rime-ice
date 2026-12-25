#!/usr/bin/env bash
# sync_to_hamster.sh
# 将本机 Rime（小鹤双拼 + 个人词库 + 万象语法模型）与用户词频同步到 iCloud 仓输入法（Hamster）目录。
# 用法：
#   ./scripts/sync_to_hamster.sh               # 全量同步（含 userdb + 配置 + 词库 + .gram）
#   ./scripts/sync_to_hamster.sh --no-gram     # 不同步 384MB .gram 模型
#   ./scripts/sync_to_hamster.sh doctor [--json] # 只读检查（绝不触发 Squirrel --sync 或 rsync）

set -euo pipefail

RIME_DIR="${HOME}/Library/Rime"
ICLOUD_HAMSTER_DOCS="${HOME}/Library/Mobile Documents/iCloud~dev~fuxiao~app~hamsterapp/Documents"
TARGET_RIME_DIR="${ICLOUD_HAMSTER_DOCS}/Rime"
TARGET_SYNC_DIR="${ICLOUD_HAMSTER_DOCS}/sync"
SQUIRREL_BIN="/Library/Input Methods/Squirrel.app/Contents/MacOS/Squirrel"

START_MS="$(python3 -c 'import time; print(int(time.monotonic()*1000))' 2>/dev/null || echo 0)"
PROFILE_SUBCMD="_"

record_profile() {
  local rc="$1"
  if [[ "${TOOL_PROFILE_DISABLE:-}" == "1" || "${TOOL_PROFILE_DISABLE_RIME_SYNC:-}" == "1" ]]; then
    return 0
  fi
  python3 - "$PROFILE_SUBCMD" "$rc" "$START_MS" <<'PY' 2>/dev/null || true
import datetime as dt, json, os, sys, time
from pathlib import Path

sub = sys.argv[1] if sys.argv[1] in {"sync", "sync-no-gram", "doctor"} else "_"
rc = int(sys.argv[2])
start_ms = int(sys.argv[3]) if sys.argv[3].isdigit() else 0
dur_ms = max(0, int(time.monotonic() * 1000) - start_ms) if start_ms else 0

custom = os.environ.get("TOOL_PROFILE_DIR", "").strip()
if custom:
    d = Path(custom)
    if not d.is_absolute():
        raise SystemExit(0)
elif os.environ.get("XDG_STATE_HOME", "").strip():
    d = Path(os.environ["XDG_STATE_HOME"].strip())
    if not d.is_absolute():
        raise SystemExit(0)
    d = d / "tool-profile"
else:
    d = Path.home() / ".local" / "state" / "tool-profile"

if d.exists() or d.is_symlink():
    lst = os.lstat(d)
    if not os.path.isdir(d) or os.path.islink(d) or lst.st_uid != os.getuid():
        raise SystemExit(0)
    if lst.st_mode & 0o077:
        os.chmod(d, 0o700)
else:
    d.mkdir(parents=True, mode=0o700, exist_ok=True)
    os.chmod(d, 0o700)

now = dt.datetime.now(dt.timezone.utc)
caller = os.environ.get("TOOL_PROFILE_CALLER", "").strip().lower()
if caller not in {"ci", "launchd", "agent", "cli", "unknown"}:
    if os.environ.get("CI") or os.environ.get("GITLAB_CI") or os.environ.get("GITHUB_ACTIONS"):
        caller = "ci"
    elif os.environ.get("CODEX_THREAD_ID") or os.environ.get("ANTIGRAVITY_CONVERSATION_ID") or os.environ.get("CLAUDECODE"):
        caller = "agent"
    elif sys.stdin.isatty():
        caller = "cli"
    else:
        caller = "unknown"

ev = {
    "ts": now.strftime("%Y-%m-%dT%H:%M:%SZ"),
    "tool": "rime-sync",
    "subcmd": sub,
    "exit_code": rc,
    "duration_ms": dur_ms,
    "caller": caller,
}
fp = d / f"{now.strftime('%Y-%m')}.jsonl"
flags = os.O_APPEND | os.O_CREAT | os.O_WRONLY | getattr(os, "O_NOFOLLOW", 0)
fd = os.open(str(fp), flags, 0o600)
try:
    st = os.fstat(fd)
    if st.st_uid != os.getuid():
        raise SystemExit(0)
    if st.st_mode & 0o077:
        os.fchmod(fd, 0o600)
    os.write(fd, (json.dumps(ev, separators=(",", ":"), ensure_ascii=True) + "\n").encode("utf-8"))
finally:
    os.close(fd)
PY
}

trap 'record_profile $?' EXIT

INCLUDE_GRAM=true
MODE="sync"
AS_JSON=false
for arg in "$@"; do
  case "$arg" in
    doctor)
      MODE="doctor"
      ;;
    --json)
      AS_JSON=true
      ;;
    --no-gram)
      INCLUDE_GRAM=false
      ;;
    -h|--help)
      echo "Usage: sync_to_hamster.sh [--no-gram | doctor [--json]]"
      exit 0
      ;;
    *)
      echo "ERROR: unknown argument: $arg (use --no-gram or doctor [--json])" >&2
      exit 2
      ;;
  esac
done

if [[ "$MODE" == "doctor" ]]; then
  PROFILE_SUBCMD="doctor"
  rime_ok=false; [[ -d "${RIME_DIR}" ]] && rime_ok=true
  hamster_ok=false; [[ -d "${ICLOUD_HAMSTER_DOCS}" ]] && hamster_ok=true
  squirrel_ok=false; [[ -x "${SQUIRREL_BIN}" ]] && squirrel_ok=true
  rsync_ok=false; command -v rsync >/dev/null 2>&1 && rsync_ok=true
  overall=false
  if [[ "$rime_ok" == "true" && "$hamster_ok" == "true" && "$squirrel_ok" == "true" && "$rsync_ok" == "true" ]]; then
    overall=true
  fi
  if [[ "$AS_JSON" == "true" ]]; then
    printf '{"tool":"rime-sync","rime_dir":%s,"hamster_icloud":%s,"squirrel_bin":%s,"rsync":%s,"ok":%s}\n' "$rime_ok" "$hamster_ok" "$squirrel_ok" "$rsync_ok" "$overall"
  else
    echo "rime-sync doctor: ok=${overall} rime_dir=${rime_ok} hamster_icloud=${hamster_ok} squirrel=${squirrel_ok} rsync=${rsync_ok}"
  fi
  if [[ "$overall" == "true" ]]; then exit 0; else exit 1; fi
fi

if [[ "$INCLUDE_GRAM" == "false" ]]; then
  PROFILE_SUBCMD="sync-no-gram"
else
  PROFILE_SUBCMD="sync"
fi

if [[ ! -d "${ICLOUD_HAMSTER_DOCS}" ]]; then
  echo "ERROR: 未找到仓输入法 iCloud 目录: ${ICLOUD_HAMSTER_DOCS}" >&2
  exit 1
fi

mkdir -p "${TARGET_RIME_DIR}" "${TARGET_SYNC_DIR}"

echo "[1/2] 同步 Mac 端用户词频 (Squirrel --sync) -> ${TARGET_SYNC_DIR}"
"${SQUIRREL_BIN}" --sync

echo "[2/2] 镜像配置与词库 -> ${TARGET_RIME_DIR}"
RSYNC_ARGS=(
  -av
  --delete
  --exclude='.git/'
  --exclude='.github/'
  --exclude='.gitignore'
  --exclude='.DS_Store'
  --exclude='build/'
  --exclude='sync/'
  --exclude='backups/'
  --exclude='rime-ice/'
  --exclude='scripts/'
  --exclude='*.userdb/'
  --exclude='installation.yaml'
  --exclude='user.yaml'
  --exclude='AGENTS.md'
  --exclude='README.md'
  --exclude='LICENSE'
  --exclude='go.work'
)

if [[ "${INCLUDE_GRAM}" == "false" ]]; then
  RSYNC_ARGS+=(--exclude='*.gram')
  echo "      (--no-gram 已启用，跳过 *.gram)"
fi

rsync "${RSYNC_ARGS[@]}" "${RIME_DIR}/" "${TARGET_RIME_DIR}/"

echo "同步完成。请在 iPhone 仓输入法中："
echo "  1) 导入/覆盖 Rime 目录配置并执行「重新部署」"
echo "  2) 在「Rime -> 同步」中开启 iCloud 同步以合并用户词频"
