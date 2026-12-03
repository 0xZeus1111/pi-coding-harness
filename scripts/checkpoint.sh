#!/usr/bin/env bash
# checkpoint —— 回合级工作区快照/恢复（快照机制的单一实现；harness-checkpoint 扩展与 /restore 薄封装引用本脚本）
#
# 契约（tests/harness_test.sh T21 钉住）：
#   snap [label]         临时索引全量快照（含未跟踪新建文件、遵 .gitignore）；树与末行快照相同 → skip 零新对象（AC2 字面=只比末行，评审 P1-2）
#                        输出含 "turn=N"；N=脚本自持单调序号——pi turnIndex 每 prompt 归零（评审 P1-1），只配当 label，索引键禁用它
#   mark-fail <msg>      记录失败状态（fail-visible：list/status 可见，不冒充正常）
#   list                 可用快照表 + 上次快照状态
#   restore N [--yes]    无 --yes：呈报影响面（恢复计数 + 快照后新建文件清单）零改动；
#                        --yes：树驱动精确还原——ls-tree 清单 → git restore --source --worktree；
#                        索引已无的路径（git rm 双删）用 checkout 连索引登记找回（恢复到删除前态）。
#                        严禁 `-- .` 全径 pathspec：按索引解析会删"索引有、树无"的文件=快照后已 staged
#                        新文件被静默删除（QA+评审双实证 P0）。commit 历史零影响；快照后新建只列不删（HC 保守裁决）。
#   status               最近快照 ok/fail
# 保留：CHECKPOINT_KEEP（默认 20）超限截尾；prune 仅删不再被保留行引用的 ref（P3-6 一致性）；
#   refs 命名空间 refs/harness-checkpoint/* 零侵入用户分支；产物目录相对项目根，子目录手跑会建错位置（评审 P3-5：在项目根执行）
# 失败纪律（评审 P2）：链上任一步（write-tree/commit-tree/update-ref）失败即 rc≠0 + 不 mark_ok——禁"中段失败报 ok"假绿
# 依赖：git 仓库（B4，非 git 明确报错）；产物 .harness/checkpoints/ 已入 .gitignore（B5）
set -u
D=".harness/checkpoints"
REVS="$D/revs.tsv"
ST="$D/last-status"
KEEP="${CHECKPOINT_KEEP:-20}"
REFNS="refs/harness-checkpoint"

git rev-parse --git-dir >/dev/null 2>&1 || { echo "checkpoint: 当前目录不是 git 仓库（快照机制仅支持 git 项目）" >&2; exit 1; }
mkdir -p "$D"; [ -f "$REVS" ] || : > "$REVS"

cmd="${1:-}"; shift || true
now=$(date '+%Y-%m-%d %H:%M:%S')

mark_ok() { printf 'ok %s %s\n' "$1" "$now" > "$ST"; }

case "$cmd" in
  snap)
    label="${*:-manual}"
    IXH="$D/index.tmp"          # 固定路径复用（评审 P3-1）：超时被杀也自愈（本行先清）
    rm -f "$IXH"
    GIT_INDEX_FILE="$IXH" git read-tree --empty
    # 条件 exclude（P2-N1 修正）：$D 已被 ignore 时 add 本就跳过它，且 exclude 指向被忽略路径会让 git add 报错；
    # 仅在未 ignore 时挂 exclude——两种环下快照产物都不入树（AC2 增量双保险）
    if git check-ignore -q "$D/revs.tsv" 2>/dev/null; then
      GIT_INDEX_FILE="$IXH" git add -A -- . || { rm -f "$IXH"; echo "checkpoint: 临时索引构建失败" >&2; exit 1; }
    else
      GIT_INDEX_FILE="$IXH" git add -A -- . ":(exclude)$D" || { rm -f "$IXH"; echo "checkpoint: 临时索引构建失败" >&2; exit 1; }
    fi
    tree=$(GIT_INDEX_FILE="$IXH" git write-tree)
    rm -f "$IXH"
    [ -n "$tree" ] || { echo "checkpoint: write-tree 失败（对象库异常？）" >&2; exit 1; }
    last=$(awk -F'\t' 'END{if (NF>=3) print $1"\t"$3; else print ""}' "$REVS")
    last_turn="${last%%$(printf '\t')*}"; last_tree="${last#*$(printf '\t')}"
    if [ -z "$last_turn" ]; then turn=0; else turn=$((last_turn + 1)); fi
    if [ -n "$last_tree" ] && [ "$tree" = "$last_tree" ]; then
      mark_ok "skip"
      echo "snap skip（工作区与末行快照 turn=${last_turn} 一致，零新对象）"
      exit 0
    fi
    head=$(git rev-parse -q --verify HEAD)
    if [ -n "$head" ]; then
      commit=$(printf 'harness checkpoint turn %s (%s)' "$turn" "$label" | git commit-tree "$tree" -p "$head")
    else
      commit=$(printf 'harness checkpoint turn %s (%s)' "$turn" "$label" | git commit-tree "$tree")
    fi
    [ -n "$commit" ] || { echo "checkpoint: commit-tree 失败" >&2; exit 1; }
    git update-ref "$REFNS/$turn" "$commit" || { echo "checkpoint: update-ref 失败" >&2; exit 1; }
    printf '%s\t%s\t%s\t%s\t%s\n' "$turn" "$commit" "$tree" "$now" "$label" >> "$REVS"
    total=$(wc -l < "$REVS" | tr -d ' ')
    if [ "$total" -gt "$KEEP" ]; then
      tail -n "$KEEP" "$REVS" > "$REVS.tmp" && mv "$REVS.tmp" "$REVS"
      # 存活集合外的 ref 才删（revs 现行为唯一真相）
      for old in $(git for-each-ref --format='%(refname)' "$REFNS" | sed "s|^$REFNS/||"); do
        awk -F'\t' -v t="$old" '$1==t{found=1} END{exit !found}' "$REVS" || git update-ref -d "$REFNS/$old" 2>/dev/null || true
      done
    fi
    mark_ok "turn $turn"
    echo "snap ok turn=$turn commit=$commit label=$label"
    ;;
  mark-fail)
    printf 'fail %s %s\n' "${1:-unknown}" "$now" > "$ST"
    echo "status: 已记录失败（fail-visible）"
    ;;
  list)
    if [ -s "$REVS" ]; then
      awk -F'\t' '{printf "  turn %-4s %s  %-20s %s\n", $1, $4, substr($2, 1, 8), $5}' "$REVS"
    else
      echo "  （无快照：turn_end 未触发或全被保留上限裁剪）"
    fi
    bash "$0" status
    ;;
  restore)
    n="${1:-}"
    [ -n "$n" ] || { echo "usage: checkpoint.sh restore <turn> [--yes]" >&2; exit 1; }
    commit=$(git rev-parse -q --verify "$REFNS/$n") || {
      echo "checkpoint: 快照 ${n} 不存在或已被保留上限裁剪" >&2
      echo "可用回合: $(awk -F'\t' '{printf "%s ", $1}' "$REVS")（详见 list）" >&2
      exit 1
    }
    st=$(git diff --name-status "$commit")
    # 快照后新建 = diff 的 A（已跟踪但树内无）+ 未跟踪（diff 不列，ls-files --others 补；遵 .gitignore）
    added=$( { printf '%s\n' "$st" | awk -F'\t' '$1 ~ /^A/ {print $2}'; git ls-files --others --exclude-standard; } | sort -u | grep -v '^$' || true )
    nadd=$(printf '%s\n' "$added" | grep -c . || true)
    nres=$(printf '%s\n' "$st" | grep -cE '^(M|D|T|R)' || true)
    if [ "${2:-}" != "--yes" ]; then
      echo "restore 预览 turn=${n}：${nres} 处改动/删失将还原；${nadd} 个快照后新建文件（含已 staged/已 commit）不会被删除："
      [ -n "$added" ] && printf '%s\n' "$added" | head -20 | sed 's/^/  保留 /'
      [ "$nadd" -gt 20 ] && echo "  …（仅列前 20，共 ${nadd} 个）"
      echo "确认后加 --yes 执行（不影响 commit 历史；索引仅用于找回被 git 移除的文件）"
      exit 0
    fi
    git ls-tree -r --name-only -z "$commit" | git restore --source="$commit" --worktree --pathspec-from-file=- --pathspec-file-nul || { echo "checkpoint: restore 执行失败（零半程承诺：请检查后重试）" >&2; exit 1; }
    MISS="$D/.revive.tmp"
    git ls-tree -r --name-only "$commit" | while IFS= read -r p; do
      git ls-files --error-unmatch "$p" >/dev/null 2>&1 || printf '%s\n' "$p"
    done > "$MISS"
    nrevive=$(grep -c . "$MISS" || true)
    if [ "$nrevive" -gt 0 ]; then
      git checkout "$commit" --pathspec-from-file="$MISS" || { rm -f "$MISS"; echo "checkpoint: 找回被删文件失败" >&2; exit 1; }
    fi
    rm -f "$MISS"
    echo "✅ 已恢复到快照 ${n}：还原 ${nres} 处改动/删失；保留快照后新建 ${nadd} 个（未删除）；重新登记被 git 移除的 ${nrevive} 个（含索引）"
    ;;
  status)
    if [ -f "$ST" ]; then
      case "$(head -c 3 "$ST")" in
        ok\ ) echo "最近快照: 正常（$(cat "$ST")，无失败）" ;;
        *)    echo "最近快照: $(cat "$ST")" ;;
      esac
    else
      echo "最近快照: 无记录（视为无失败）"
    fi
    echo "保留上限: ${KEEP}（现存 $(wc -l < "$REVS" | tr -d ' ') 个快照）"
    ;;
  *)
    echo "usage: checkpoint.sh <snap|list|restore|status|mark-fail> [args]" >&2
    exit 1
    ;;
esac
