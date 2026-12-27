"""Dedicated emulator only. ANTINEX_REVIEW_HOST=localhost, local QA server and adb reverse."""
import re
import runpy
import sys
import time
from pathlib import Path

h = runpy.run_path(str(Path(__file__).with_name('check-link.py')))
adb, shell, offline, tap, find, restart, result = (
    h[k] for k in ('adb','shell','offline','tap','find','restart','result'))
out, traffic = map(Path,sys.argv[1:3])
out.mkdir(exist_ok=True,parents=True)
def count():
    return traffic.read_text().count('request ')

def capture(name):
    time.sleep(.6)
    (out/(name+'-android.png')).write_bytes(adb('exec-out','screencap','-p'))

def bottom():
    shell('input','swipe','525','1870','525','530','325')
    time.sleep(.5)

def airplane():
    shell('cmd','connectivity','airplane-mode','enable')
    shell('svc','wifi','disable')
    shell('svc','data','disable')
    time.sleep(3)
    offline()

assert shell('cmd','connectivity','airplane-mode')=='disabled'
start=count()
restart()
tap('tab-settings')
tap('lang-es-419')
tap('tab-home')
capture('home-es')
tap('verify')
tap('link-input')
shell('input','text','http://example.invalid/h7-privacy-marker')
tap('analyze')
before=result()
assert 'HTTP' in before[2]
bottom()
capture('local-es')
tap('review-preview')
assert find('review-signal').get('text')=='HTTP sin cifrar'
capture('preview-es')
tap('review-cancel')
tap('review-preview')
button=find('review-send')
assert count()==start
x,y,r,b=map(int,re.findall(r'\d+',button.get('bounds')))
tapcmd='input tap %d %d'%((x+r)//2,(y+b)//2)
shell(tapcmd+' && '+tapcmd)
time.sleep(2)
capture('opinion-es')
assert find('review-assessment').get('text')=='Actúa con cautela'
assert count()==start+1
print('PASS explicit preview, cancel, double tap, one POST',flush=True)
restart()
tap('tab-history')
tap('case-')
assert before==result()
bottom()
tap('review-preview')
airplane()
tap('review-send')
assert 'internet' in find('review-status').get('text')
capture('offline-es')
assert count()==start+1
restart()
tap('tab-history')
tap('case-')
assert before==result()
bottom()
assert 'internet' in find('review-status').get('text')
capture('offline-es')
assert count()==start+1
print('PASS airplane mode, no replay after restart, same saved result')

# Optional additional checks when the fixture was launched with a mode file.
if len(sys.argv) == 4:
    mode = Path(sys.argv[3])
    shell('cmd','connectivity','airplane-mode','disable')
    shell('svc','wifi','enable')
    shell('svc','data','enable')
    time.sleep(6)
    assert count()==start+1
    tap('review-refresh')
    tap('review-preview')
    assert count()==start+1
    try:
        for i,case in enumerate(('timeout','error','invalid'),2):
            mode.write_text(case)
            tap('review-send')
            time.sleep(2.5)
            assert 'local' in find('review-error').get('text')
            assert count()==start+i
            capture(case+'-es')
            print('PASS',case,'no retry')
    finally:
        mode.write_text('ok')
    restart()
    tap('tab-history')
    tap('case-')
    assert before==result()
    assert count()==start+4
