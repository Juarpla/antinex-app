"""Exercise the installed app on a dedicated, disconnected API 36 emulator."""
import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path

serial = os.environ['ANDROID_SERIAL']
if not serial.startswith('emulator-'):
    sys.exit('Use a dedicated emulator')
if __name__ == '__main__':
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)


def adb(*args):
    return subprocess.check_output(['adb', '-s', serial, *args])


def shell(*args):
    return adb('shell', *args).decode().strip()


def offline():
    assert shell('cmd', 'connectivity', 'airplane-mode') == 'enabled'
    assert 'Active default network: none' in shell('dumpsys', 'connectivity')


def find(key):
    for _ in range(5):
        shell('uiautomator', 'dump', '/sdcard/antinex-h1.xml')
        xml = adb('exec-out', 'cat', '/sdcard/antinex-h1.xml')
        shell('rm', '-f', '/sdcard/antinex-h1.xml')
        for node in ET.fromstring(xml).iter('node'):
            if node.get('resource-id', '').startswith(key):
                return node
    raise AssertionError('Missing '+key)


def tap(key):
    node = find(key)
    x, y, right, bottom = map(int, re.findall(r'\d+', node.get('bounds')))
    shell('input', 'tap', str((x+right)//2), str((y+bottom)//2))
    time.sleep(.45)
    return node


def capture(name):
    (out / (name+'.png')).write_bytes(adb('exec-out', 'screencap', '-p'))


def restart():
    shell('am', 'force-stop', 'com.antinex')
    shell('am', 'start', '-W', '-n', 'com.antinex/.MainActivity')
    time.sleep(1)
    return shell('pidof', 'com.antinex')


def result():
    return [find(name).get('text') for name in ('result-title', 'result-time', 'result-reason')]


if __name__ == '__main__':
    offline()
    first = restart()
    tap('tab-settings')
    tap('lang-es-419')
    capture('settings-android')
    tap('tab-vault')
    capture('vault-android')
    tap('tab-home')
    capture('home-es-android')
    tap('verify')
    tap('link-input')
    sample = 'http://example.invalid/h1-private'
    shell('input', 'text', sample)
    assert find('link-input').get('text') == sample
    capture('input-android')
    tap('analyze')
    before = result()
    assert before[0] == 'Riesgo detectado' and 'HTTP' in before[2] and '#' in before[1], before
    capture('result-android')
    second = restart()
    assert first and second and first != second
    assert tap('tab-history').get('content-desc') == 'Historial'
    capture('history-android')
    row = tap('case-')
    assert row.get('resource-id')[5:11].upper() in before[1]
    assert result() == before
    offline()
    print('PASS', first, second, before, flush=True)
