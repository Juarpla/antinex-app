"""Release APK installed on a dedicated offline emulator, no Metro."""
import runpy
import sys
import time
from pathlib import Path

h = runpy.run_path(str(Path(__file__).with_name('check-link.py')))
adb, shell, offline, tap, find, restart, result = (
    h[k] for k in ('adb','shell','offline','tap','find','restart','result'))
out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)


def capture(name):
    time.sleep(.5)
    (out/(name+'-android.png')).write_bytes(adb('exec-out','screencap','-p'))


def check(text):
    tap('verify')
    tap('mode-message')
    tap('message-input')
    shell('input','text',text.replace(' ', '%s'))
    assert find('message-input').get('text') == text
    time.sleep(.5)
    capture('draft-es' if text.startswith('Se ') else 'draft-en')
    tap('analyze')
    return result()


offline()
first = restart()
tap('tab-settings')
tap('lang-es-419')
tap('tab-home')
capture('home-es')
before = check('Se requiere pago urgente hoy')
assert before[0]=='Posible estafa' and 'preliminar' in before[2], before
capture('high-es')
second = restart()
assert first != second
tap('tab-settings')
tap('lang-en-US')
tap('tab-history')
row = tap('case-')
after = result()
assert after[0]=='Possible scam' and 'preliminary' in after[2], after
assert after[1].split('#')[1]==before[1].split('#')[1]
capture('high-en')
tap('close')
tap('tab-home')
low = check('We will meet tomorrow at noon')
assert low[0]=='Weak signal', low
capture('low-en')
offline()
print('PASS manual ES, saved ID across restart in EN, low signal, offline')
