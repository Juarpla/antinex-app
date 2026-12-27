"""Run against a dedicated, empty test vault with a disposable emulator passcode."""
import os
import runpy
import time
from pathlib import Path

helpers = runpy.run_path(str(Path(__file__).with_name('check-link.py')))
shell, tap, find, restart, offline = [helpers[key] for key in ('shell','tap','find','restart','offline')]


def unlock():
    tap('vault-unlock')
    time.sleep(.8)
    find('com.android.systemui:id/lockPassword')
    shell('input','text',os.environ['ANTINEX_TEST_PIN'])
    shell('input','keyevent','66')
    time.sleep(1)
    find('vault-lock')


def add(kind, title, value):
    tap('vault-'+kind)
    tap('entry-add')
    if title:
        tap('entry-title')
        shell('input','text',title)
    tap('entry-body')
    shell('input','text',value)
    time.sleep(.5)
    shell('input','keyevent','4')
    time.sleep(.5)
    tap('entry-save')
    find('entry-0')
    tap('vault-back')
    print('Saved',kind,flush=True)


def exercise():
    offline()
    for step in ['contact','phrase','documents','power','test']:
        if step=='test':
            shell('input','swipe','650','1820','650','820','400')
        tap('task-'+step)
    assert find('plan-count').get('text').startswith('5/5')
    shell('input','swipe','650','820','650','1820','400')
    add('incident','OfflineH2','TestIncident26')
    add('contact','TestPerson','2025550100')
    add('document','PlanH2','TestMeetingPoint')
    add('word',None,'TestPhrase26')
    tap('vault-lock')
    find('vault-unlock')
    restart()
    tap('tab-vault')
    unlock()
    assert find('plan-count').get('text').startswith('5/5')
    for kind, expected in [('incident','TestIncident26'),('contact','2025550100'),
                           ('document','TestMeetingPoint'),('word','TestPhrase26')]:
        tap('vault-'+kind)
        tap('entry-0')
        if kind == 'word':
            tap('toggle-word')
        assert find('entry-detail').get('text')==expected
        tap('vault-back')
        tap('vault-back')
        print('Restored',kind,flush=True)
    shell('input','keyevent','3')
    time.sleep(1)
    shell('am','start','-W','com.antinex/.MainActivity')
    find('vault-unlock')
    offline()
    print('PASS background lock and offline recovery')


if __name__ == '__main__':
    offline()
    restart()
    tap('tab-vault')
    tap('vault-unlock')
    time.sleep(1)
    shell('input','keyevent','4')
    find('vault-error')
    unlock()
    exercise()
