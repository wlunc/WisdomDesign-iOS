#!/usr/bin/env bash
# collect-perf.sh — 把 xcodebuild 日志里的 WDPERF 行采集为 .build/perf/<YYYY-MM-DD>.json
#
# **只做解析与归档，不做阈值判定**（判定在 Scripts/check-perf.sh）。
#
# 用法：
#   Scripts/collect-perf.sh <日志文件>
#   xcodebuild test ... | Scripts/collect-perf.sh -        # 读 stdin
#   PERF_OUT=/tmp/x.json Scripts/collect-perf.sh <日志>    # 指定输出
#   Scripts/collect-perf.sh --self-test                    # 正反样本自测
#
# 退出码：0 = 已写出 JSON；1 = 采集失败（**不写出半成品**）；2 = 用法错误。
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

collect() {
  # stdin 先落临时文件：`python3 - <<'PY'` 的 heredoc 会占住 stdin，日志必须走路径传进去。
  local log rc=0
  log="$(mktemp)"
  cat >"$log"
  if python3 - "$log" <<'PY'
import datetime, json, os, re, sys

# 先按宽松形状取字段，再做数值转换 —— 这样"字段非数值"能与"字段缺失"分开报。
SHAPE = re.compile(r'^WDPERF (\S+) (\S+) median=(\S+) min=(\S+) n=(\S+)$')


def collect(lines):
    """返回 (samples, errors)。errors 非空时调用方必须失败且不写文件。"""
    samples = {}
    errors = []
    for raw in lines:
        line = raw.rstrip('\n')
        if not line.startswith('WDPERF '):
            continue
        match = SHAPE.match(line)
        if not match:
            errors.append(('字段缺失', line))
            continue
        group, name, median_raw, min_raw, count_raw = match.groups()
        try:
            median = float(median_raw)
            minimum = float(min_raw)
            count = int(count_raw)
        except ValueError:
            errors.append(('字段非数值', line))
            continue
        if count <= 0:
            errors.append(('样本数为 0', line))
            continue
        if name in samples:
            errors.append(
                ('样本重名', '%s（%s 与 %s 重复）' % (name, samples[name]['group'], group)))
            continue
        samples[name] = {
            'group': group,
            'name': name,
            'metrics': {'median': round(median, 2), 'min': round(minimum, 2)},
            'samples': count,
        }
    if not samples and not errors:
        errors.append(('未采集到指标', '日志里没有任何 WDPERF 行'))
    return samples, errors


def main():
    with open(sys.argv[1], encoding='utf-8', errors='replace') as handle:
        samples, errors = collect(handle)
    if errors:
        for kind, detail in errors:
            print('collect-perf: %s —— %s' % (kind, detail), file=sys.stderr)
        print(
            'collect-perf: 失败（%d 条问题），未写出 JSON' % len(errors), file=sys.stderr)
        return 1
    document = {
        'generatedAt': datetime.datetime.now().astimezone().isoformat(timespec='seconds'),
        'sampleCount': len(samples),
        'samples': list(samples.values()),
    }
    out = os.environ.get('PERF_OUT') or os.path.join(
        '.build', 'perf', '%s.json' % datetime.date.today().isoformat())
    directory = os.path.dirname(out)
    if directory:
        os.makedirs(directory, exist_ok=True)
    # 先写临时文件再原子替换：任何中途失败都不会留下半成品 JSON。
    temporary = out + '.tmp'
    with open(temporary, 'w', encoding='utf-8') as handle:
        json.dump(document, handle, ensure_ascii=False, indent=1)
        handle.write('\n')
    os.replace(temporary, out)
    print('collect-perf: %d 个样本 → %s' % (len(samples), out))
    return 0


sys.exit(main())
PY
  then
    rc=0
  else
    rc=1
  fi
  rm -f "$log"
  return "$rc"
}

selftest() {
  local tmp
  tmp="$(mktemp -d)"
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp'" EXIT
  local ok=0 fail=0

  printf 'noise line\nWDPERF M5 WDButton median=2.50 min=2.10 n=12\nWDPERF M4 WDAlert median=3.10 min=2.90 n=12\n' >"$tmp/good.log"
  if PERF_OUT="$tmp/good.json" "$0" "$tmp/good.log" >/dev/null 2>&1 && [ -f "$tmp/good.json" ] \
    && python3 -c "import json,sys; d=json.load(open(sys.argv[1])); assert d['sampleCount']==2" "$tmp/good.json" 2>/dev/null; then
    printf '  ✓ 正例：两个样本被采集，且噪声行不影响\n'
    ok=$((ok + 1))
  else
    printf '  ✗ 正例应当成功却没成功\n'
    fail=$((fail + 1))
  fi

  printf 'just noise\n' >"$tmp/none.log"
  if PERF_OUT="$tmp/none.json" "$0" "$tmp/none.log" >/dev/null 2>&1; then
    printf '  ✗ 无指标行应当失败\n'
    fail=$((fail + 1))
  elif [ -f "$tmp/none.json" ]; then
    printf '  ✗ 无指标行不得写出 JSON\n'
    fail=$((fail + 1))
  else
    printf '  ✓ 反例：无指标行 → 非零退出且不写 JSON\n'
    ok=$((ok + 1))
  fi

  printf 'WDPERF M5 WDButton median=abc min=2.10 n=12\n' >"$tmp/nan.log"
  if PERF_OUT="$tmp/nan.json" "$0" "$tmp/nan.log" >/dev/null 2>&1; then
    printf '  ✗ 字段非数值应当失败\n'
    fail=$((fail + 1))
  elif [ -f "$tmp/nan.json" ]; then
    printf '  ✗ 字段非数值不得写出 JSON\n'
    fail=$((fail + 1))
  else
    printf '  ✓ 反例：字段非数值 → 非零退出且不写 JSON\n'
    ok=$((ok + 1))
  fi

  printf 'WDPERF M5 WDButton median=2.5 min=2.1 n=12\nWDPERF M4 WDButton median=2.5 min=2.1 n=12\n' >"$tmp/dup.log"
  if PERF_OUT="$tmp/dup.json" "$0" "$tmp/dup.log" >/dev/null 2>&1; then
    printf '  ✗ 样本重名应当失败\n'
    fail=$((fail + 1))
  elif [ -f "$tmp/dup.json" ]; then
    printf '  ✗ 样本重名不得写出 JSON\n'
    fail=$((fail + 1))
  else
    printf '  ✓ 反例：样本重名 → 非零退出且不写 JSON\n'
    ok=$((ok + 1))
  fi

  printf 'collect-perf 自测：%d 通过 / %d 失败\n' "$ok" "$fail"
  [ "$fail" -eq 0 ]
}

case "${1:---stdin}" in
  --self-test)
    selftest
    ;;
  -h | --help)
    sed -n '2,14p' "${BASH_SOURCE[0]}"
    ;;
  -)
    collect
    ;;
  *)
    if [ ! -f "$1" ]; then
      printf 'collect-perf: 日志文件不存在：%s\n' "$1" >&2
      exit 2
    fi
    collect <"$1"
    ;;
esac
