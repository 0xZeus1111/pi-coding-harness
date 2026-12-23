#!/usr/bin/env bash
# harness fingerprint —— 工作区内容指纹的**单一实现**（deliver.sh 写缓存、harness-stop.ts 读缓存都调本脚本；
# 两侧各写一份算法靠人肉纪律维持一致 = 漂移源，故收敛为单一实现）
#
#   fp = sha256( domain1: HEAD sha ⊕ git diff HEAD   ← HEAD 进域：提交新内容后干净树指纹也变（防 HEAD 漂移假绿）
#                ⊕ 域分隔符
#                ⊕ domain2: 每个 untracked 文件（LC_ALL=C 排序）name\0len\0content )
#
# 为什么含 name+len：只拼内容会让**空文件/改名/增删**零贡献（字节流不变）——而 required-files.txt
# 的 TDD 闸门恰恰依赖文件存在性，存在性变化必须使指纹失效。
# 排除 .harness/verify-cache* 自身（含逐项缓存 verify-cache.checks 与工作区指纹 verify-cache）：
#   否则缓存文件进入扫描域 → 指纹自指永不稳定。
# 缓存前提：verify 只依赖 git 可见（tracked diff + untracked 内容）文件；若某闸门读
#   gitignored 产物（dist/、生成物），该项目应在 harness-stop 侧禁用缓存或让闸门先重新生成。
#
# 作用域模式（带路径参数，供 checks.tsv 第四字段调用）：fp = sha256( 各路径 HEAD:tree/blob 哈希
#   ⊕ 分隔 ⊕ git diff HEAD -- paths ⊕ 分隔 ⊕ paths 内 untracked name\0len\0content )。
#   失效面跟随声明域：域外改动/域外提交（HEAD 号变但域内树不变）都不换键——全局 HEAD 号
#   不进作用域键，防的是「提交内容绕过验证」的 F1 防线由「域内 HEAD: 树哈希」等价承接
#（提交进域的文件照样换键，见套件 T49 A4b/A7b 对拍）。
# 声明面校验（fail-visible）：目录条目（尾 /）在工作区与 HEAD 树均不存在 → E_SCOPE_PATHS_INVALID
#   exit 2（防 typo 静默按空作用域放行 = 永不失效的假命中通道）；文件条目不校验存在性
#（消费者删除可选输入 = 自然换键，不得误伤清库）。退出码契约：0=有指纹 / 1=非 git 仓（调用方
#   按不走缓存处理）/ 2=目录声明非法。路径以空格分隔，禁 glob 字符（调用方负责关 glob 展开）。
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1

git rev-parse --git-dir >/dev/null 2>&1 || exit 1  # 非 git 仓库 → 无指纹（调用方按"不走缓存"处理）

if [ "$#" -gt 0 ]; then
  for p in "$@"; do
    case "$p" in
      */) q="${p%/}"
          if [ ! -e "$p" ] && ! git rev-parse --quiet --verify "HEAD:$q" >/dev/null 2>&1; then
            echo "E_SCOPE_PATHS_INVALID: scope 声明的目录不存在（工作区/HEAD 皆无）: $p" >&2
            exit 2
          fi ;;
    esac
  done
  {
    for p in "$@"; do
      q="${p%/}"
      [ -n "$q" ] && git rev-parse --quiet --verify "HEAD:$q" 2>/dev/null
      printf 'FINGERPRINT-SCOPE-ENT\0'
    done
    printf 'FINGERPRINT-DOMAIN-SEP\0'
    git diff HEAD -- "$@" 2>/dev/null
    printf 'FINGERPRINT-DIFF-SEP\0'
    git ls-files --others --exclude-standard -- "$@" 2>/dev/null | grep -v '^\.harness/verify-cache' | LC_ALL=C sort \
      | while IFS= read -r f; do
          len=$(wc -c <"$f" 2>/dev/null | tr -d ' '); len=${len:-0}
          printf '%s\0%s\0' "$f" "$len"
          [ -f "$f" ] && cat "$f" 2>/dev/null
        done
  } | { shasum -a 256 2>/dev/null || sha256sum 2>/dev/null; } | cut -d' ' -f1
  exit 0
fi

{
  git rev-parse HEAD 2>/dev/null
  git diff HEAD 2>/dev/null
  printf 'FINGERPRINT-DOMAIN-SEP\0'
  git ls-files --others --exclude-standard 2>/dev/null | grep -v '^\.harness/verify-cache' | LC_ALL=C sort \
    | while IFS= read -r f; do
        len=$(wc -c <"$f" 2>/dev/null | tr -d ' '); len=${len:-0}
        printf '%s\0%s\0' "$f" "$len"
        [ -f "$f" ] && cat "$f" 2>/dev/null
      done
} | { shasum -a 256 2>/dev/null || sha256sum 2>/dev/null; } | cut -d' ' -f1
