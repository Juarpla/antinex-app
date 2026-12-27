"""Summarize a local verify.sh run. Only synthetic reason codes reach this report."""
from pathlib import Path
import json
import math
import sys

lines = Path(sys.argv[1]).read_text().splitlines()
assert len(lines)==49 and lines[-1].startswith('PASS')
measurements=[]
for line in lines[:-1]:
    es, reason, first, total, count, rss, answer = line.split(maxsplit=6)
    measurements.append(dict(locale='es-419' if int(es) else 'en-US', reason=reason,
        firstMs=float(first),totalMs=float(total),tokens=int(count),rssIncreaseBytes=int(rss),answer=answer))
assert len({(m['locale'],m['reason']) for m in measurements})==48
def p95(field):
    return sorted(m[field] for m in measurements)[math.ceil(.95*len(measurements))-1]
report=dict(platform='macOS arm64 CPU, network denied',model='LFM2.5-350M-QAD-Q4_0',runtime='llama.cpp b8980',
    p95FirstMs=p95('firstMs'),p95TotalMs=p95('totalMs'),
    maxRssIncreaseBytes=max(m['rssIncreaseBytes'] for m in measurements),
    maxTokens=max(m['tokens'] for m in measurements),measurements=measurements)
print(json.dumps(report,ensure_ascii=False,indent=2))
