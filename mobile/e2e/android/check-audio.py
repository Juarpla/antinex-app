"""Dedicated ARM64 API 36 emulator, debug build, no network, disposable QA samples."""
import json
import math
from pathlib import Path
import re
import runpy
import sys
import time
import uuid

h = runpy.run_path(str(Path(__file__).with_name('check-intake.py')))
adb, shell, offline, notices, snapshot = [h[k] for k in ('adb','shell','offline','notices','snapshot')]
pkg = h['package']
corpus = Path(sys.argv[1])
version = json.loads(Path('../shared/models/audio.json').read_text())['version']
offline()
shell('am','force-stop',pkg)
before = notices()
files = {}
samples = [corpus/(language+'-'+sample+'.'+ext)
           for language in ('en_us','es_419') for sample in ('tts-0','tts-2','human-2','human-8')
           for ext in ('wav','opus')]

def upload(path):
    filename = 'Antinex-'+uuid.uuid4().hex+('.ogg' if path.suffix=='.opus' else '.wav')
    remote = '/sdcard/Download/'+filename
    adb('push',str(path),remote)
    files[path]=remote
    shell('am','broadcast','-a','android.intent.action.MEDIA_SCANNER_SCAN_FILE','-d','file://'+remote)
    for _ in range(12):
        rows=shell('content','query','--uri','content://media/external/audio/media','--projection','_id:_display_name')
        match=re.search(r'_id=(\d+), _display_name='+re.escape(filename),rows)
        if match:
            return 'content://media/external/audio/media/'+match.group(1)
        time.sleep(.15)
    raise AssertionError(filename)

try:
    uris={sample: upload(sample) for sample in samples}
    pid=None
    for i,path in enumerate(samples):
        uri=uris[path]
        shell('am','start','-W','-n',pkg+'/.ingress.ShareActivity','-a','android.intent.action.SEND',
              '-t','audio/ogg' if path.suffix=='.opus' else 'audio/wav','--grant-read-uri-permission',
              '-d',uri,'--eu','android.intent.extra.STREAM',uri)
        if pid is None: pid=shell('pidof','-s',pkg)
        for _ in range(48):
            time.sleep(.15)
            trace=adb('logcat','-d','--pid='+pid,'-s','AntinexH0:I','AntinexH5:I').decode()
            if trace.count('total_ms=')==i+1: break
        else: raise AssertionError(trace[-400:])
        time.sleep(.25)
        shell('input','keyevent','4')
        row=snapshot()[0]
        assert row['source']=='audio' and row['version']==version, row
        assert row['reason'] in ('audioHigh','audioLow','audioUnsure'), row
        assert set(row)=={'id','reason','source','version','createdAt','tag'}
        assert shell('pidof','-s',pkg)==pid and notices()==before
        print(path.name,row['reason'],flush=True)
    maps=shell('run-as',pkg,'cat','/proc/'+pid+'/maps')
    assert 'libhermes' not in maps and 'libreactnative' not in maps
    assert 'rn_bootstrap' not in trace and 'rn_host_created' not in trace
    print(re.search('VmHWM:.*', shell('run-as',pkg,'cat','/proc/'+pid+'/status')).group())
    for field in ('decode_ms','inference_ms','total_ms'):
        values=sorted(float(n) for n in re.findall(field+r'=([.\d]+)',trace))
        assert len(values)==len(samples) and min(values)>0
        print(field,'p95',values[math.ceil(.95*len(values))-1])
    offline()
    print('PASS native-only offline sharing, metadata, no OS risk alerts')
finally:
    for name in files.values():
        shell('rm','-f',name)
        shell('am','broadcast','-a','android.intent.action.MEDIA_SCANNER_SCAN_FILE','-d','file://'+name)
