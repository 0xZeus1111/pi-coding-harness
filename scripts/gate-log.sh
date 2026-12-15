#!/usr/bin/env bash
# gate-log —— 拦截账本追加原语（格式与容错的唯一来源；deliver 各阻塞出口与 harness-guard 命中点共用）
#
# 用法：bash scripts/gate-log.sh <source> <gate> <code> <target> <result>
#   账本行 = UTC秒级时间 <TAB> 来源(deliver|guard) <TAB> 门名 <TAB> reason code <TAB> 涉及对象 <TAB> 结果
#   列数恒 6 是格式硬契约（T52 钉）：后五列入栈前清洗 TAB/换行→空格，聚合面 cut/awk 无歧义列。
#
# fail-open 契约（观测面不得影响判定面——判定与退出码永远住调用方）：
#   本脚本任何形态都 exit 0：参数不足静默不落行（调用方误用不把阻塞变崩溃）、
#   目录/文件不可写静默失败、无输出噪音。写失败即观测缺口，由「绿批零行 + 拦截必有行」
#   的恒等关系在事后暴露，不在当轮制造新失败面。
# 关联：reason code 封闭集合注册表见任务规格 Diagnostics 节；本票设计只记拦截事件（deliver
#   每轮至多 1 行——六环节 fail-fast 串行；guard 逐事件记），不记 PASS。
# 存储定位：本地遥测（.gitignore 件，不入库不共享）——历史约束靠行数封顶而非 append-only：
#   超过 GATE_LOG_MAX（默认 1000 行，拦截低频远够审计窗口）保留最新尾部；旧行被新事件顶替
#   是设计行为，聚合面读的是近期形态不是全量史。
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
F="$ROOT/.harness/gate-log.tsv"

[ $# -ge 5 ] || exit 0
src="$1" gate="$2" code="$3" target="$4" result="$5"

# 观测面硬承诺「零输出噪音」的统一封堆：bash 重定向失败（如 >> 的 open 被拒）的诊断打在
# 该重定向生效之前的 stderr 上，尾随 2>/dev/null 罩不住自己建立前的错误；guard 经
# execFileSync 默认 inherit stdio，泄漏直达宿主终端——故本脚本入口处即弃 stderr
#（本脚本无任何合法 stderr 输出面，判定与文案全在调用方）。
exec 2>/dev/null

# 清洗：TAB/换行/回车→空格（字段内禁分隔符，列数恒 6 的构造性保证）
clean() { printf '%s' "$1" | tr '\t\n\r' '   '; }

{
  mkdir -p "$ROOT/.harness" 2>/dev/null || exit 0
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$(date -u +%FT%TZ)" "$(clean "$src")" "$(clean "$gate")" "$(clean "$code")" "$(clean "$target")" "$(clean "$result")"
} >> "$F" 2>/dev/null || true

# 行数封顶轮转：超限保留最新 MAX 行（tail 重建，失败静默——观测面无新失败态）
# 非数字 MAX 会毁掉比较且静默失封——case 验形，非法回退默认值（封顶是契约不是愿望）
MAX="${GATE_LOG_MAX:-1000}"
case "$MAX" in
  ''|*[!0-9]*) MAX=1000 ;;
esac
n=$(wc -l < "$F" 2>/dev/null || echo 0)
if [ "${n:-0}" -gt "$MAX" ]; then
  tail -n "$MAX" "$F" > "$F.rot.$$" 2>/dev/null && mv "$F.rot.$$" "$F" 2>/dev/null || rm -f "$F.rot.$$"
fi
exit 0
