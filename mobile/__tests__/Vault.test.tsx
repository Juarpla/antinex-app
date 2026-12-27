import React from 'react';
import { act, create, type ReactTestRenderer } from 'react-test-renderer';
import { Vault } from '../src/features/vault/Vault';
import { decode } from '../src/features/vault/schema';
import { Language, strings } from '../src/i18n';
import native from '../src/native/NativeVault';

jest.mock('../src/native/NativeVault', () => ({
  unlock: jest.fn(),
  save: jest.fn(),
  lock: jest.fn(),
  pickText: jest.fn(),
}));
const bridge = jest.mocked(native);
let tree: ReactTestRenderer;
const field = (testID: string) => tree.root.findAllByProps({ testID })[0];
async function press(testID: string) {
  await act(async () => {
    await field(testID).props.onPress();
  });
}
async function type(testID: string, text: string) {
  await act(async () => {
    field(testID).props.onChangeText(text);
  });
}
const phrase = { kind: 'word', created: 1, title: '', body: 'FictionalWord' };
const payload = JSON.stringify({ version: 1, entries: [phrase] });
const es = strings['es-419'].safe;
beforeEach(async () => {
  jest.clearAllMocks();
  bridge.unlock.mockResolvedValue({ token: 'session', payload });
  bridge.save.mockResolvedValue(undefined);
  bridge.lock.mockResolvedValue(undefined);
  await act(async () => {
    tree = create(
      <Language.Provider value="es-419">
        <Vault />
      </Language.Provider>,
    );
  });
});
afterEach(async () => {
  await act(async () => tree.unmount());
  jest.useRealTimers();
});

test('read v1, persist v2 only after an explicit change', async () => {
  await press('vault-unlock');
  expect(bridge.save).not.toHaveBeenCalled();
  await press('task-power');
  expect(bridge.save).toHaveBeenCalledWith(
    'session',
    JSON.stringify({ version: 2, entries: [phrase], done: ['power'] }),
  );
  expect(field('task-power').props.accessibilityState.checked).toBe(true);
});

test('cancelled authentication and corrupt payloads never overwrite data', async () => {
  bridge.unlock.mockRejectedValueOnce({ code: 'E_CANCEL' });
  await press('vault-unlock');
  expect(field('vault-error').props.children).toBe(es.cancelled);
  for (const bad of [
    '{',
    '{"version":3,"entries":[],"done":[]}',
    '{"version":2,"entries":[{}],"done":[]}',
  ]) {
    bridge.unlock.mockResolvedValueOnce({ token: 'session', payload: bad });
    await press('vault-unlock');
    expect(field('vault-error').props.children).toBe(es.invalid);
    expect(field('vault-word')).toBeUndefined();
  }
  expect(bridge.save).not.toHaveBeenCalled();
});

test('secret hidden until revealed, cleared at five minutes', async () => {
  jest.useFakeTimers();
  await press('vault-unlock');
  await press('vault-word');
  await press('entry-0');
  expect(field('entry-detail')).toBeUndefined();
  await press('toggle-word');
  expect(field('entry-detail').props.children).toBe(phrase.body);
  await act(async () => {
    jest.advanceTimersByTime(300000);
  });
  expect(field('entry-detail')).toBeUndefined();
  expect(bridge.lock).toHaveBeenCalled();
  expect(field('vault-error').props.children).toBe(es.expired);
});

test('storage failure leaves the old checklist and permits retry', async () => {
  bridge.save.mockRejectedValueOnce({ code: 'E_WRITE' });
  await press('vault-unlock');
  await press('task-test');
  expect(field('task-test').props.accessibilityState.checked).toBe(false);
  expect(field('vault-error').props.children).toBe(es.writeError);
  await press('task-test');
  expect(field('task-test').props.accessibilityState.checked).toBe(true);
});

test('import requires authentication and confirmation, then persists the edited text', async () => {
  bridge.pickText.mockResolvedValue('Test file');
  await press('vault-import');
  expect(bridge.unlock).toHaveBeenCalled();
  expect(bridge.save).not.toHaveBeenCalled();
  expect(field('entry-body').props.value).toBe('Test file');
  await type('entry-title', 'Local copy');
  await press('entry-save');
  expect(decode(bridge.save.mock.calls[0][1]).entries[0]).toMatchObject({
    title: 'Local copy',
    body: 'Test file',
    kind: 'document',
  });
});

test('expiry during save clears drafts', async () => {
  bridge.save.mockRejectedValueOnce({ code: 'E_LOCKED' });
  await press('vault-unlock');
  await press('vault-incident');
  await press('entry-add');
  await type('entry-title', 'Outage');
  await type('entry-body', 'Notes');
  await press('entry-save');
  expect(field('entry-body')).toBeUndefined();
  expect(field('vault-unlock')).toBeDefined();
});
