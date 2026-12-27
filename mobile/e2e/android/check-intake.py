"""Dedicated API 36 emulator only. Synthetic data, debug build, no Metro or default network."""
import json
import runpy
import time
import uuid
from pathlib import Path

helpers = runpy.run_path(str(Path(__file__).with_name('check-link.py')))
adb, shell, offline = [helpers[k] for k in ('adb', 'shell', 'offline')]
package = 'com.antinex'
listener = package+'/.ingress.ShieldNotificationListener'
permission = 'android.permission.POST_NOTIFICATIONS'
marker = uuid.uuid4().hex


def snapshot():
    raw = adb('exec-out', 'run-as', package, 'cat', 'no_backup/checks-v1.json')
    if b'No such file' in raw:
        return []
    assert marker.encode() not in raw and b'example.invalid' not in raw
    return json.loads(raw)


def post(text):
    shell('cmd', 'notification', 'post', '-t', 'H3', 'test_h3', text)
    time.sleep(1)


def listen(grant):
    shell('cmd', 'notification', 'allow_listener' if grant else 'disallow_listener', listener)
    time.sleep(2)


def alerts(grant):
    shell('pm', 'grant' if grant else 'revoke', package, permission)
    time.sleep(1)


def notices():
    return [line for line in shell('cmd','notification','list').splitlines() if '|com.antinex|' in line]


def share(text):
    shell('am', 'start', '-W', '-n', package+'/.ingress.ShareActivity', '-a',
          'android.intent.action.SEND', '-t', 'text/plain', '--es', 'android.intent.extra.TEXT', text)
    time.sleep(1)
    shell('input', 'keyevent', '4')


if __name__ == '__main__':
    offline()
    allowed = 'com.antinex/' in shell('settings','get','secure','enabled_notification_listeners')
    enabled = permission+': granted=true' in shell('dumpsys','package',package)
    try:
        listen(False)
        alerts(False)
        shell('am','force-stop',package)
        prior = notices()
        listen(True)
        post('http://example.invalid/'+marker)
        row = snapshot()[0]
        assert row['source']=='notification' and row['reason']=='http'
        assert notices()==prior
        post('http://example.invalid/'+marker)
        post('Hidden')
        post('https://example.invalid/'+marker)
        assert snapshot()[0]==row
        post('https://bad'+marker)
        assert snapshot()[0]['reason']=='partial'
        pid = shell('pidof','-s',package)
        trace=adb('logcat','-d','--pid='+pid,'-s','AntinexH0:I')
        assert b'finding_saved' in trace and b'rn_bootstrap' not in trace and b'rn_host_created' not in trace
        print('PASS offline, no React Native, hidden, partial, duplicate, denied alerts',flush=True)
        alerts(True)
        post('http://192.0.2.1/'+marker)
        assert snapshot()[0]['reason']=='ip' and len(notices())>len(prior)
        listen(False)
        previous=snapshot()
        post('http://example.invalid/revoked'+marker)
        assert snapshot()==previous
        print('PASS local alert, access revoked, history retained',flush=True)
        url='https://bit.ly/'+marker
        share(url)
        shared=snapshot()
        assert shared[0]['source']=='share' and shared[0]['reason']=='short'
        shell('am','force-stop',package)
        share(url)
        assert snapshot()==shared
        offline()
        print('PASS repeated native share after process restart',flush=True)
    finally:
        listen(allowed)
        alerts(enabled)
