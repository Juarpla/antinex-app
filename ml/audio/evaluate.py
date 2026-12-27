"""Compare mobile C++ outputs with the upstream model using identical PCM windows."""
import hashlib
import json
import math
import os
from pathlib import Path
import subprocess
import sys
import wave
from collections import Counter

import numpy as np
import torch
from export import model  # args: pinned checkout, scratch directory

scratch = Path(sys.argv[2]).resolve()
bench = scratch/'build/bench'
corpus = scratch/'corpus'
graph = Path('shared/models/aasist-l.onnx')

def run(paths, weights=graph):
    output = subprocess.check_output([bench,weights,*paths],env={**os.environ,'ANTINEX_PARITY':'1'},text=True)
    return [row.rsplit(' ',6) for row in output.splitlines()]

def edges():
    inputs = {}
    for name,secs,label in [('short',3,'audioShort'),('quiet',5,'audioQuiet'),('long',31,'audioLong')]:
        f = scratch/(name+'.wav')
        with wave.open(str(f),'wb') as audio:
            audio.setparams((1,2,16000,0,'NONE',''))
            audio.writeframes(bytes(32000*secs))
        inputs[f]=label
    for name,content,label in [
        ('invalid',b'RIFF'+bytes(19),'audioCorrupt'),
        ('other',bytes(20),'audioUnsupported'),
        ('empty',b'','audioCorrupt'),
        ('oversize',bytes(8388609),'audioLong'),
        ('truncated',(corpus/'en_us-tts-0.opus').read_bytes()[:-3],'audioCorrupt'),
        ('half',(corpus/'en_us-tts-1.wav').read_bytes()[:-1],'audioCorrupt')]:
        f=scratch/name
        f.write_bytes(content)
        inputs[f]=label
    for path,label,*_ in run(inputs):
        assert label==inputs[Path(path)],(path,label)
    assert run([corpus/'es_419-tts-0.wav'],scratch/'invalid')[0][1]=='audioUnavailable'
    # Both inclusive duration boundaries, stereo PCM and the 48 kHz path.
    with wave.open(str(corpus/'es_419-tts-0.wav'),'rb') as wav:
        speech=np.frombuffer(wav.readframes(wav.getnframes()),dtype='<i2')
    for rate,channels,seconds in [(16000,1,4),(48000,2,4),(16000,1,30)]:
        data=np.resize(speech,16000*seconds).repeat(channels*(rate//16000))
        f=scratch/f'boundary-{rate}-{seconds}.wav'
        with wave.open(str(f),'wb') as wav:
            wav.setparams((channels,2,rate,0,'NONE',''))
            wav.writeframes(data.tobytes())
        assert run([f])[0][1] in ('audioHigh','audioLow','audioUnsure')
    print('PASS',len(inputs)+4,'edge cases',flush=True)

def interval(x,n):
    z=1.96
    p=x/n
    center=(p+z*z/(2*n))/(1+z*z/n)
    d=z*math.sqrt((p*(1-p)+z*z/(4*n))/n)/(1+z*z/n)
    return [x,n,round((center-d)*100,1),round((center+d)*100,1)]

meta=json.loads(graph.with_name('audio.json').read_text())
assert graph.stat().st_size==meta['bytes'] and hashlib.sha256(graph.read_bytes()).hexdigest()==meta['sha256']
edges()
results = {}
timings = []
diff=[]
mismatches=[]
rows = run(sorted([*corpus.glob('*.wav'),*corpus.glob('*.opus')]))
for path,label,a,b,decode,infer,rss in rows:
    f=Path(path)
    locale,kind,_=f.stem.split('-')
    row=results.setdefault(locale+f.suffix,{'human':Counter(),'tts':Counter()})
    row[kind][label]+=1
    if float(infer)==0:
        assert label in ('audioShort','audioQuiet','audioLong'),(path,label)
        continue
    assert label in ('audioHigh','audioLow','audioUnsure')
    pcm=np.fromfile(path+'.f32',dtype=np.float32).reshape(1,64600)
    with torch.no_grad():
        old=model(torch.from_numpy(pcm))[0].numpy()
    delta=old[0]-old[1]
    expected='audioHigh' if delta>=3 else 'audioLow' if delta<=-3 else 'audioUnsure'
    if expected!=label or np.argmax(old)!=np.argmax([float(a),float(b)]):
        mismatches.append(f.name)
    diff.append(float(np.max(np.abs(old-[float(a),float(b)]))))
    timings.append([float(decode),float(infer),float(decode)+float(infer)])
for v in results.values():
    h,t=v['human'],v['tts']
    both=h+t
    v['falseHigh']=interval(h['audioHigh'],h.total())
    v['hit']=interval(t['audioHigh'],t.total())
    v['abstain']=interval(both.total()-both['audioHigh']-both['audioLow'],both.total())
report=dict(model=meta,results=results,windows=len(diff),mismatches=mismatches,max_absolute_error=max(diff),
            p95_ms=np.percentile(timings,95,axis=0).round(2).tolist(),
            peak_rss_bytes=max(int(r[-1]) for r in rows),
            sources={p.stem:json.loads(p.read_text()) for p in corpus.glob('*-files.json')})
(scratch/'report.json').write_text(json.dumps(report,indent=2)+'\n')
print('Windows',len(diff),'mismatches', mismatches,'max error',max(diff))
assert len(results)==4 and not mismatches and max(diff)<1e-3
assert all(v['human'].total()==10 and v['tts'].total()==4 for v in results.values())
