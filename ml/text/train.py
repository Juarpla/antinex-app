"""Run from the repository root. Only explicitly approved synthetic TSVs are read."""
import csv
import hashlib
import json
import math
from pathlib import Path
import random
import subprocess
import sys

out = Path(sys.argv[1]).resolve()
train_file = Path('ml/text/train.tsv')
test_file = Path('ml/evaluation/heldout.tsv')
languages = ('en', 'es')
base = out / 'antinex'
model = base.with_suffix('.ftz')
original = base.with_suffix('.bin')


def read(path):
    with path.open(encoding='utf-8') as f:
        rows = list(csv.DictReader(f, delimiter='\t'))
    if not all(r['label'] in ('ok', 'risk') and r['campaign'] and all(r[k] for k in languages) for r in rows):
        raise ValueError('Incomplete dataset')
    return [(lang, r['campaign'], r['label'], r[lang]) for lang in languages for r in rows]


def probe(rows, *args):
    text = ''.join(row[3] + '\n' for row in rows)
    result = subprocess.run([out/'probe', *args], input=text, text=True, check=True,
                            stdout=subprocess.PIPE).stdout.splitlines()
    if len(result) != len(rows):
        raise ValueError('Missing predictions')
    return result


def metric(n, total):
    p = n / total
    z = 1.96
    center = (p + z*z/(2*total)) / (1 + z*z/total)
    delta = z * math.sqrt(p*(1-p)/total + z*z/(4*total*total)) / (1 + z*z/total)
    return dict(n=n, total=total, percent=round(100*p, 2),
                wilson95=[round(max(0, min(100, 100*x)), 2) for x in (center-delta, center+delta)])


def metrics(rows, predictions, lang):
    pairs = [(r[2], pred) for r, pred in zip(rows, predictions) if r[0] == lang]
    fraud = [pred for label, pred in pairs if label == 'risk']
    legitimate = [pred for label, pred in pairs if label == 'ok']
    # All positives are in the denominator, including unsupported/uncertain positives.
    return dict(detection=metric(fraud.count('textHigh'), len(fraud)),
                false_positive=metric(legitimate.count('textHigh'), len(legitimate)),
                abstention=metric(sum(p in ('textUnsure', 'textLimited') for _, p in pairs), len(pairs)))


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


train, test = read(train_file), read(test_file)
if {x[1] for x in train} & {x[1] for x in test} or set(probe(train)) & set(probe(test)):
    raise ValueError('Campaign or normalized message crosses the split')
samples = ['__label__'+row[2]+' '+line for row, line in zip(train, probe(train))]
random.Random(404).shuffle(samples)
data = out/'train.txt'
data.write_text('\n'.join(samples)+'\n', encoding='utf-8')
train_args = '-epoch 65 -dim 24 -wordNgrams 2 -minn 3 -maxn 5 -bucket 8192 -minCount 1 -lr 0.45 -thread 1 -loss softmax'
quant_args = '-dsub 2 -qnorm -thread 1'
for command, options in [('supervised', train_args), ('quantize', quant_args)]:
    subprocess.run([out/'fasttext', command, '-input', data, '-output', base,
                    '-verbose', '0', *options.split()], check=True)
report = dict(channel='synthetic plain text', training=len(train), test=len(test),
              source_sha256={str(f): digest(f) for f in [train_file, test_file]},
              train_args=train_args, quant_args=quant_args, models={})
runs = []
for path in (original, model):
    predicted = [line.split() for line in probe(test, path)]
    reasons = [r for r, _ in predicted]
    if 'textUnavailable' in reasons:
        raise ValueError('Inference unavailable')
    report['models'][path.name] = dict(bytes=path.stat().st_size, sha256=digest(path),
                                       metrics={lang: metrics(test, reasons, lang) for lang in languages})
    runs.append(predicted)
comparison = [a == b for (a, _), (b, _) in zip(*runs)]
report['agreement'] = metric(sum(comparison), len(test))
report['changed_decisions'] = [idx for idx, equal in enumerate(comparison) if not equal]
report['mean_score_delta'] = round(sum(abs(float(a[1])-float(b[1])) for a, b in zip(*runs))/len(test), 6)
report['conclusive_alerts_enabled'] = False
print(json.dumps(report, indent=2))
# Engineering parity check. This does not authorize security alerts.
if sum(comparison)/len(test) < .95:
    raise ValueError('Quantization changed more than 5% of decisions')
for lang in languages:
    before, after = [entry['metrics'][lang] for entry in report['models'].values()]
    if (after['false_positive']['n'] > before['false_positive']['n'] or
            after['detection']['percent'] < before['detection']['percent'] - 5):
        raise ValueError('Quantization regression in '+lang)
if '--publish' in sys.argv:
    Path('ml/evaluation/results.json').write_text(json.dumps(report, indent=2)+'\n')
    Path('shared/models/antinex.ftz').write_bytes(model.read_bytes())
    manifest = dict(version='ft1-'+digest(model)[:8], sha256=digest(model), bytes=model.stat().st_size)
    Path('shared/models/text.json').write_text(json.dumps(manifest, indent=2)+'\n')
