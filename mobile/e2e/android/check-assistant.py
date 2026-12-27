"""Run on a dedicated offline API 36 emulator with the verified H6 package installed."""
import re
import runpy
import sys
import time
from pathlib import Path

h = runpy.run_path(str(Path(__file__).with_name('check-link.py')))
adb, shell, offline, tap, find, restart, result = (
    h[k] for k in ('adb', 'shell', 'offline', 'tap', 'find', 'restart', 'result'))
out = Path(sys.argv[1])
out.mkdir(exist_ok=True, parents=True)

def capture(name):
    time.sleep(.5)
    (out/(name+'-android.png')).write_bytes(adb('exec-out', 'screencap', '-p'))

def ask():
    tap('assist-ask')
    text = find('assist-answer').get('text')
    assert text and len(text) < 450
    return text

offline()
restart()
tap('tab-settings')
tap('lang-es-419')
assert 'Lista sin internet' in find('assist-state').get('text')
capture('ready-es')
# Leave as soon as the user starts inference, without waiting for a UI dump.
node = find('assist-ask')
l,t,r,b = map(int, re.findall(r'\d+', node.get('bounds')))
shell('input','tap',str((l+r)//2),str((t+b)//2))
time.sleep(.22)
shell('input','keyevent','KEYCODE_HOME')
time.sleep(1)
shell('am','start','-W','-n','com.antinex/.MainActivity')
assert 'detenida' in find('assist-error').get('text')
capture('cancelled-es')
print('PASS foreground cancellation',flush=True)
es = ask()
assert 'familia' in es or 'contacto' in es, es
capture('outage-es')
tap('tab-home')
capture('home-es')
tap('verify')
tap('link-input')
shell('input','text','http://example.invalid/antinex-h6')
tap('analyze')
before = result()
assert 'HTTP' in before[2]
shell('input','swipe','530','1860','530','770','320')
print('ES',ask(),flush=True)
capture('case-es')
restart()
tap('tab-settings')
tap('lang-en-US')
tap('tab-history')
tap('case-')
after = result()
assert before[1].split('#')[1] == after[1].split('#')[1] and 'HTTP' in after[2]
shell('input','swipe','530','1860','530','770','320')
print('EN',ask(),flush=True)
capture('case-en')
offline()
print('PASS offline, two languages, original case ID after restart')
