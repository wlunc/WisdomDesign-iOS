#!/usr/bin/env bash
# check-perf.sh — 用入库基线判定本次性能采集是否超容差
#
# **只判定，不采集**（采集在 Scripts/collect-perf.sh）。
#
# 用法：
#   Scripts/check-perf.sh                        # 本次 = .build/perf/<今天>.json
#   Scripts/check-perf.sh .build/perf/x.json
#   Scripts/check-perf.sh --baseline perf/baselines.json
#   Scripts/check-perf.sh --self-test            # 判定逻辑的正反样本自测
#
# 退出码：0 = 无样本超容差；1 = 有样本超容差；2 = 用法或文件错误。
#
# 口径（见 openspec/changes/ios-perf-hardening/design.md D1）：
#   · 判定值 = **中位数**（不是均值），与基线同指标比较；
#   · 只报不拦：基线缺失、容差缺失、以及 reportOnlySamples 里的样本；
#   · 玻璃类与 UIKit 接管类的样本恒只报 —— ImageRenderer 不代表其真实渲染
#     （docs/SPEC.md §1.6 的渲染器清单：玻璃类 6 个 + TextField/Button/IconButton/Slider）。
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

BASELINE="perf/baselines.json"
CURRENT=""
SELFTEST=0

usage() { sed -n '2,18p' "${BASH_SOURCE[0]}"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --baseline)
      BASELINE="${2:?--baseline 需要路径}"
      shift 2
      ;;
    --self-test)
      SELFTEST=1
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    -*)
      printf 'check-perf: 未知选项 %s\n' "$1" >&2
      exit 2
      ;;
    *)
      CURRENT="$1"
      shift
      ;;
  esac
done

if [ "$SELFTEST" = "0" ] && [ -z "$CURRENT" ]; then
  CURRENT=".build/perf/$(date +%Y-%m-%d).json"
fi

if [ "$SELFTEST" = "0" ] && [ ! -f "$CURRENT" ]; then
  printf 'check-perf: 本次采集不存在：%s（先跑 collect-perf.sh）\n' "$CURRENT" >&2
  exit 2
fi
if [ ! -f "$BASELINE" ]; then
  printf 'check-perf: 基线不存在：%s\n' "$BASELINE" >&2
  exit 2
fi

python3 - "$CURRENT" "$BASELINE" "$SELFTEST" <<'PY'
import json, os, sys


def load(path):
    with open(path, encoding='utf-8') as handle:
        return json.load(handle)


def judge(current, baseline):
    """返回 (rows, missing, failed)。rows 里每项是展示用元组。"""
    tolerance_default = baseline.get('tolerance')
    report_only = set(baseline.get('reportOnlySamples') or [])
    base_samples = baseline.get('samples') or {}
    rows = []
    missing = []
    failed = []
    for sample in current.get('samples') or []:
        name = sample['name']
        current_median = sample['metrics']['median']
        if name in report_only:
            rows.append((name, None, current_median, None, '只报（渲染口径不代表真实绘制）'))
            continue
        base = base_samples.get(name)
        if not base or base.get('median') is None:
            missing.append(name)
            rows.append((name, None, current_median, None, '只报（缺基线，待回填）'))
            continue
        tolerance = base.get('tolerance')
        if tolerance is None:
            tolerance = tolerance_default
        if tolerance is None:
            missing.append(name)
            rows.append((name, None, current_median, None, '只报（缺容差，待回填）'))
            continue
        base_median = float(base['median'])
        ratio = current_median / base_median if base_median > 0 else 0.0
        delta = ratio - 1.0
        if ratio > 1.0 + float(tolerance):
            verdict = '超阈：本次比基线慢 %.1f%%（容差 %.0f%%）' % (delta * 100, tolerance * 100)
            failed.append((name, base_median, current_median, delta))
        else:
            verdict = '通过（%+.1f%%，容差 %.0f%%）' % (delta * 100, tolerance * 100)
        rows.append((name, base_median, current_median, delta, verdict))
    return rows, missing, failed


def report(rows, missing, failed):
    print('%-20s %10s %10s %8s  %s' % ('样本', '基线(ms)', '本次(ms)', '偏差', '判定'))
    print('-' * 96)
    for name, base_median, current_median, delta, verdict in rows:
        base_text = '-' if base_median is None else '%.2f' % base_median
        delta_text = '-' if delta is None else '%+.1f%%' % (delta * 100)
        print('%-20s %10s %10.2f %8s  %s'
              % (name, base_text, current_median, delta_text, verdict))
    print('-' * 96)
    if missing:
        print('check-perf: %d 个样本缺基线/容差（只报不拦）：%s'
              % (len(missing), ', '.join(missing)))
        print('check-perf: 回填规则见 perf/baselines.json 的 backfillRule（≥3 次实测，不得填估算值）')
    if failed:
        print('check-perf: %d 个样本超容差' % len(failed))
        return 1
    print('check-perf: 无样本超容差')
    return 0


def selftest():
    baseline = {
        'tolerance': 0.10,
        'reportOnlySamples': ['WDToolbar'],
        'samples': {
            'WDButton': {'median': 5.0, 'tolerance': None},
            'WDAlert': {'median': 2.0, 'tolerance': 0.50},
        },
    }

    def run(medians):
        current = {'samples': [
            {'name': name, 'group': 'T', 'metrics': {'median': value, 'min': value},
             'samples': 12} for name, value in medians.items()]}
        return judge(current, baseline)

    cases = []
    # 正例 1：未超容差
    rows, missing, failed = run({'WDButton': 5.4})
    cases.append(('正例：+8% 在 10% 容差内', not failed and not missing))
    # 反例 1：超容差
    rows, missing, failed = run({'WDButton': 6.0})
    cases.append(('反例：+20% 超出 10% 容差 → 失败', len(failed) == 1))
    # 正例 2：缺基线只报不拦
    rows, missing, failed = run({'WDUnknown': 99.0})
    cases.append(('正例：缺基线只报不拦', not failed and missing == ['WDUnknown']))
    # 正例 3：只报样本即使变慢也不拦
    rows, missing, failed = run({'WDToolbar': 999.0})
    cases.append(('正例：只报样本不拦', not failed))
    # 正例 4：样本级容差覆盖全局
    rows, missing, failed = run({'WDAlert': 2.8})
    cases.append(('正例：样本级容差 50% 覆盖全局 10%', not failed))

    ok = sum(1 for _, passed in cases if passed)
    for label, passed in cases:
        print('  %s %s' % ('✓' if passed else '✗', label))
    print('check-perf 自测：%d 通过 / %d 失败' % (ok, len(cases) - ok))
    return 0 if ok == len(cases) else 1


if sys.argv[3] == '1':
    sys.exit(selftest())

rows, missing, failed = judge(load(sys.argv[1]), load(sys.argv[2]))
sys.exit(report(rows, missing, failed))
PY
