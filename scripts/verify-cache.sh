#!/usr/bin/env bash
# harness verify-cache —— 验证全绿指纹缓存（.harness/verify-cache）的格式与读写**单一实现**。
# deliver 写、harness-stop 读都调本脚本——两侧各内联一份格式解析 = 两处漂移源（fingerprint.sh/tasklist.sh 同判例）。
#
# v3 格式（一行一键）：
#   fp=<工作区内容指纹 64hex>   ← scripts/fingerprint.sh 产出；唯一参与短路判定的要素
#   head=<写入时 HEAD sha>      ← 审计锚点：验证↔提交绑定，归档/对账用，不参与判定
#   at=<UTC ISO 时间戳>         ← 审计：何时全绿
#   tier=<full|fast>            ← 档位：full=无参全量绿；fast=快档绿（慢声明项未跑）。
#     隔离规则：要求 full 的消费者只认 tier=full；缺 tier 行的存量 v2 一律视为 full（保守超集，不改义）。
# 旧格式（单行裸指纹，无键前缀）一律视为「无缓存」——存量全部作废、升级后强制全量重跑一次，
# 单一格式保持干净（用户裁决 2026-12-13），不做双格式兼容解析。
#
# 用法：
#   write [fp] [tier]   写缓存；fp 省略时自算；tier 省略默认 full；tier 非 full|fast 拒写（fail-visible）。
#                       三要素任一缺失 → 拒写并报 CACHE-WRITE-DEGRADED（宁可不缓存也不写残缺）。
#   match <fp> [req]    缓存 fp= 行与参数全等且档位满足 req → exit 0（可短路）；否则 exit 1。
#     req 省略=fast（settle 消费方语义：fast/full 缓存均可短路其快档重验——既有调用方零变化）；
#     req=full 仅 tier=full（或缺 tier 的存量 v2）命中——快档绿永不满足全量要求（结论隔离机械化）。
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1
CACHE=".harness/verify-cache"

case "${1:-}" in
  write)
    fp="${2:-}"
    tier="${3:-full}"
    case "$tier" in full|fast) ;; *)
      echo "CACHE-WRITE-DEGRADED: 非法档位 '$tier'（只允许 full|fast），拒写——下次老实全量验证" >&2
      exit 1 ;;
    esac
    [ -n "$fp" ] || fp=$(bash "$ROOT/scripts/fingerprint.sh" 2>/dev/null || true)
    # fp 形状校验（64hex）：外部传入调用方传错内容不落缓存
    case "$fp" in
      "" | *[!0-9a-f]*) fp="" ;;
    esac
    [ "${#fp}" -eq 64 ] || fp=""
    head_sha=$(git rev-parse HEAD 2>/dev/null || true)
    at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    if [ -z "$fp" ] || [ -z "$head_sha" ]; then
      echo "CACHE-WRITE-DEGRADED: 指纹或 HEAD 不可得，拒写缓存——下次老实全量验证（不影响本次交付结论）" >&2
      exit 1
    fi
    {
      printf 'fp=%s\n' "$fp"
      printf 'head=%s\n' "$head_sha"
      printf 'at=%s\n' "$at"
      printf 'tier=%s\n' "$tier"
    } > "$CACHE"
    ;;
  match)
    fp="${2:-}"
    req="${3:-fast}"   # 缺省=fast：既有调用方（settle 短路）语义零变化
    case "$req" in full|fast) ;; *) exit 1 ;; esac
    [ -n "$fp" ] || exit 1
    [ -f "$CACHE" ] || exit 1
    grep -q "^fp=${fp}\$" "$CACHE" 2>/dev/null || exit 1
    if [ "$req" = "full" ]; then
      # 全量要求：tier=fast 拒绝；缺 tier 行的存量 v2 视为 full（保守超集）；末命令恒定成功防误短路
      if grep -q '^tier=' "$CACHE" 2>/dev/null; then
        grep -q '^tier=full$' "$CACHE" 2>/dev/null || exit 1
      fi
    fi
    ;;
  *)
    echo "用法: verify-cache.sh write [fp] [full|fast] | match <fp> [fast|full]" >&2
    exit 2
    ;;
esac
