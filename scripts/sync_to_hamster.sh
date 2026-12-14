#!/usr/bin/env bash
# sync_to_hamster.sh
# 将本机 Rime（小鹤双拼 + 个人词库 + 万象语法模型）与用户词频同步到 iCloud 仓输入法（Hamster）目录。
# 用法：
#   ./scripts/sync_to_hamster.sh           # 全量同步（含 userdb + 配置 + 词库 + .gram）
#   ./scripts/sync_to_hamster.sh --no-gram # 不同步 384MB .gram 模型（若手机端仅用词库时）

set -euo pipefail

RIME_DIR="${HOME}/Library/Rime"
ICLOUD_HAMSTER_DOCS="${HOME}/Library/Mobile Documents/iCloud~dev~fuxiao~app~hamsterapp/Documents"
TARGET_RIME_DIR="${ICLOUD_HAMSTER_DOCS}/Rime"
TARGET_SYNC_DIR="${ICLOUD_HAMSTER_DOCS}/sync"
SQUIRREL_BIN="/Library/Input Methods/Squirrel.app/Contents/MacOS/Squirrel"

INCLUDE_GRAM=true
if [[ "${1:-}" == "--no-gram" ]]; then
  INCLUDE_GRAM=false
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
