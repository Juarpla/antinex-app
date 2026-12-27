"""Debug API 36, dedicated emulator. Verify native sharing and a cold offline notification batch."""
import json
import math
from pathlib import Path
import re
import runpy
import shlex
import time

h = runpy.run_path(str(Path(__file__).with_name('check-intake.py')))
adb, shell, offline, listen, alerts, notices, snapshot = (
    h[k] for k in ('adb','shell','offline','listen','alerts','notices','snapshot'))
pkg = h['package']
offline()
allowed = 'com.antinex/' in shell('settings','get','secure','enabled_notification_listeners')
enabled = h['permission']+': granted=true' in shell('dumpsys','package',pkg)
version = json.loads(Path('../shared/models/text.json').read_text())['version']
items = json.loads(Path('../shared/fixtures/text.json').read_text())
seed = str(int(time.time()))
try:
    listen(False)
    alerts(True)
    shell('am','force-stop',pkg)
    listen(True)
    pid = shell('pidof','-s',pkg)
    before = notices()
    old = {row['id'] for row in snapshot()}
    for i in range(12):
        body = items[i%2][0] + ' ' + seed + str(i)
        shell('cmd','notification','post','-t','H4','antinex_h4',shlex.quote(body))
        time.sleep(.25)
    time.sleep(1)
    offline()
    changes = [row for row in snapshot() if row['id'] not in old]
    trace = adb('logcat','-d','--pid='+pid,'-s','AntinexH0:I','AntinexH4:I').decode()
    assert 'rn_bootstrap' not in trace and 'rn_host_created' not in trace
    assert 'text_unavailable' not in trace
    maps = shell('run-as',pkg,'cat','/proc/'+pid+'/maps')
    assert 'libhermes' not in maps and 'libreactnative' not in maps
    timing = sorted(int(v) for v in re.findall(r'text_local_us=(\d+)',trace))
    assert len(timing)>=12, timing
    assert len(changes)==12 and all(row['reason']=='textHigh' and row['source']=='notification'
                                    and version in row['version'] for row in changes), len(changes)
    assert before==notices(), 'Experimental signals must not trigger system alerts'
    assert shell('pidof','-s',pkg)==pid
    assert 'payment' not in json.dumps(changes) and seed not in json.dumps(changes)
    print('PASS 12 bilingual messages, no Hermes bootstrap or alerts, reload p95 ms',
          timing[math.ceil(.95*len(timing))-1]/1000, flush=True)
    listen(False)
    alerts(False)
    for index, (message, expected) in enumerate(items):
        # Give each share a fresh numeric marker. It is removed by the normalizer.
        nonce = seed + str(index)
        message = message + '/'+nonce if expected == 'none' else nonce + ' ' + message
        previous = {row['id'] for row in snapshot()}
        shell('am','start','-W','-n',pkg+'/.ingress.ShareActivity','-a','android.intent.action.SEND',
              '-t','text/plain','--es','android.intent.extra.TEXT',shlex.quote(message))
        time.sleep(.65)
        shell('input','keyevent','4')
        row = snapshot()[0]
        assert row['id'] not in previous and row['source']=='share' and row['reason']==expected, (index,row['reason'])
    offline()
    print('PASS',len(items),'Android share fixtures',flush=True)
finally:
    listen(allowed)
    alerts(enabled)
