#!/usr/bin/env bash
# install-entry.sh —— npm 一行安装入口（npx 自动解析的同名 bin）
# 用法：npx -y pi-coding-harness /path/to/你的项目
#   升级：发布新版后重跑同一条命令（建议 npx -y pi-coding-harness@latest）即自动进入升级模式
# 定位：薄壳转发 tools/install.sh——安装语义（白名单/不覆盖/幂等/非 git 拒绝）单源在
#   install.sh，本壳不复制逻辑、不改写参数、不吞退出码（tests 对拍钉住）。
# 存在理由：完整闭环此前要求 git clone 后另开终端跑安装器，npm 用户到不了闸门层；
#   tarball 的 files 白名单已含全部机制文件，缺的只是入口。
set -eu

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SELF="$HERE/$(basename "${BASH_SOURCE[0]}")"
# npm 把 bin 链入 node_modules/.bin/：BASH_SOURCE 可能是符号链接，逐层解链再定位包目录
while [ -L "$SELF" ]; do
  TGT="$(readlink "$SELF")"
  case "$TGT" in
    /*) SELF="$TGT" ;;
    *)  SELF="$(cd "$(dirname "$SELF")" && pwd)/$TGT" ;;
  esac
done
HERE="$(cd "$(dirname "$SELF")" && pwd)"
INSTALL="$HERE/install.sh"
if [ "$#" -lt 1 ]; then
  echo "用法: npx -y pi-coding-harness /path/to/你的项目（git 仓库）；升级重跑同一命令即自动同步" >&2
  exit 1
fi
if [ ! -f "$INSTALL" ]; then
  # E_ENTRY_FILES_MISSING：发布物残缺时显式失败，禁止静默半装
  echo "❌ 入口旁缺少 install.sh（发布包不完整，E_ENTRY_FILES_MISSING）" >&2
  exit 1
fi

exec bash "$INSTALL" "$@"
