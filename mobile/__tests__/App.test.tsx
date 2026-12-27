import React from 'react';
import { AccessibilityInfo, DeviceEventEmitter } from 'react-native';
import { act, create, type ReactTestRenderer } from 'react-test-renderer';
import App from '../App';
import native from '../src/native/NativeLinkChecks';
import { strings } from '../src/i18n';
import { verdict } from '../src/features/history/History';
import catalog from '../../shared/contracts/review.json';

jest.mock('../src/native/NativeVault', () => ({
  review: jest.fn().mockResolvedValue({ secured: true, notifications: false }),
}));

jest.mock('react-native-safe-area-context', () => {
  const { View } = jest.requireActual('react-native');
  return { SafeAreaProvider: View, SafeAreaView: View };
});

jest.mock('../src/native/NativeLinkChecks', () => ({
  account: jest
    .fn()
    .mockResolvedValue({ provider: '', email: '', online: true }),
  reviewStatus: jest.fn().mockResolvedValue('disabled'),
  requestReview: jest.fn(),
  cancelReview: jest.fn().mockResolvedValue(undefined),
  assistantStatus: jest
    .fn()
    .mockResolvedValue({ state: 'missing', version: 'LFM', percent: 0 }),
  installAssistant: jest.fn(),
  cancelInstall: jest.fn(),
  removeAssistant: jest.fn(),
  assist: jest.fn(),
  stopAssistant: jest.fn(),
  language: jest.fn(),
  setLanguage: jest.fn(),
  history: jest.fn(),
  syncInbox: jest.fn(),
  listenerConnected: jest.fn(),
  requestAlerts: jest.fn(),
  verify: jest.fn(),
  verifyText: jest.fn(),
  pickAudio: jest.fn(),
  notificationAccess: jest.fn(),
}));
const bridge = jest.mocked(native);
const check = {
  id: 'abcdef-123',
  createdAt: 1700000000000,
  reason: 'http',
  version: 'links-1',
};
let tree: ReactTestRenderer;
const field = (testID: string) => tree.root.findAllByProps({ testID })[0];
async function press(testID: string) {
  await act(async () => {
    await field(testID).props.onPress();
  });
}
async function launch() {
  await act(async () => {
    tree = create(<App />);
  });
}
beforeEach(() => {
  jest.clearAllMocks();
  bridge.reviewStatus.mockResolvedValue('disabled');
  jest
    .spyOn(AccessibilityInfo, 'isReduceMotionEnabled')
    .mockResolvedValue(true);
  jest
    .spyOn(AccessibilityInfo, 'announceForAccessibility')
    .mockImplementation(() => {});
  bridge.language.mockResolvedValue('en-US');
  bridge.setLanguage.mockResolvedValue(undefined);
  bridge.history.mockResolvedValue([]);
  bridge.syncInbox.mockResolvedValue('');
  bridge.listenerConnected.mockResolvedValue(false);
  bridge.notificationAccess.mockResolvedValue(false);
});
afterEach(async () => {
  await act(async () => {
    tree.unmount();
  });
  jest.restoreAllMocks();
});

test('opens the shared case and keeps the source and next step in both languages', async () => {
  const audio = { ...check, source: 'audio', reason: 'audio' };
  bridge.history.mockResolvedValue([audio]);
  bridge.syncInbox.mockResolvedValue(check.id);
  await launch();
  expect(field('result-source').props.children).toBe('Shared audio');
  expect(field('result-title').props.children).toBe('Inconclusive');
  expect(field('result-reason').props.children).toBe(
    strings['en-US'].reasons.audio,
  );
  await press('close');
  await press('tab-settings');
  await press('lang-es-419');
  await press('tab-history');
  await press('case-' + check.id);
  expect(field('result-source').props.children).toBe('Audio compartido');
  expect(field('result-title').props.children).toBe('No concluyente');
  expect(field('result-reason').props.children).toBe(
    strings['es-419'].reasons.audio,
  );
});

test('inbox failure does not hide earlier findings', async () => {
  bridge.syncInbox.mockRejectedValueOnce(new Error());
  bridge.history.mockResolvedValue([
    { ...check, source: 'notification', reason: 'partial' },
  ]);
  await launch();
  await press('case-' + check.id);
  expect(field('result-title').props.children).toBe('Inconclusive');
  expect(field('result-source').props.children).toBe('Notification');
});

test('shows a saved case after changing languages', async () => {
  bridge.verify.mockResolvedValue(check);
  await launch();
  await press('verify');
  await act(async () =>
    field('link-input').props.onChangeText(' http://example.invalid '),
  );
  await press('analyze');
  expect(bridge.verify).toHaveBeenCalledWith('http://example.invalid');
  expect(field('result-title').props.children).toBe('Risk detected');
  await press('close');
  await press('tab-settings');
  await press('lang-es-419');
  expect(bridge.setLanguage).toHaveBeenCalledWith('es-419');
  await press('tab-history');
  await press('case-' + check.id);
  expect(field('result-reason').props.children).toBe(
    strings['es-419'].reasons.http,
  );
  expect(bridge.verify).toHaveBeenCalledTimes(1);
});
test('reloads stored data and never rechecks a previous link', async () => {
  bridge.language.mockResolvedValue('es-419');
  bridge.history.mockResolvedValue([check]);
  await launch();
  await press('case-' + check.id);
  expect(field('result-title').props.children).toBe('Riesgo detectado');
  expect(field('result-time').props.children).toContain('#ABCDEF');
  expect(bridge.verify).not.toHaveBeenCalled();
});
test.each(['E_LINK', 'E_LOCAL'])(
  'does not invent a result on %s',
  async code => {
    bridge.verify.mockRejectedValue({ code });
    await launch();
    await press('verify');
    await act(async () => field('link-input').props.onChangeText('test'));
    await press('analyze');
    expect(field('link-error').props.children).toBe(
      code === 'E_LINK' ? strings['en-US'].invalid : strings['en-US'].error,
    );
    expect(field('result-title')).toBeUndefined();
    await press('close');
    expect(field('case-' + check.id)).toBeUndefined();
  },
);
test('keeps all reason strings and verdicts in sync', () => {
  expect(Object.keys(strings['es-419'].reasons)).toEqual(
    Object.keys(strings['en-US'].reasons),
  );
  expect(
    ['http', 'ip', 'userinfo', 'short', 'encoded', 'unknown', 'none'].map(
      verdict,
    ),
  ).toEqual([
    'risk',
    'risk',
    'risk',
    'uncertain',
    'uncertain',
    'uncertain',
    'clear',
  ]);
});

test.each([
  ['textHigh', 'possible'],
  ['textLow', 'weak'],
  ['textUnsure', 'uncertain'],
  ['textLimited', 'uncertain'],
  ['textUnavailable', 'uncertain'],
] as const)(
  'shows a preliminary %s finding and translates the saved result',
  async (reason, status) => {
    bridge.verifyText.mockResolvedValue({
      ...check,
      reason,
      source: 'message',
    });
    await launch();
    await press('verify');
    await press('mode-message');
    await act(async () =>
      field('message-input').props.onChangeText(' hello world 123 '),
    );
    await press('analyze');
    expect(bridge.verifyText).toHaveBeenCalledWith('hello world 123');
    expect(bridge.verify).not.toHaveBeenCalled();
    expect(field('result-title').props.children).toBe(strings['en-US'][status]);
    expect(field('result-reason').props.children).toBe(
      strings['en-US'].reasons[reason],
    );
    await press('close');
    await press('tab-settings');
    await press('lang-es-419');
    await press('tab-history');
    await press('case-' + check.id);
    expect(field('result-title').props.children).toBe(
      strings['es-419'][status],
    );
    expect(field('result-reason').props.children).toBe(
      strings['es-419'].reasons[reason],
    );
    expect(bridge.verifyText).toHaveBeenCalledTimes(1);
  },
);
test('oversize text keeps the draft without recording a finding', async () => {
  bridge.verifyText.mockRejectedValueOnce({ code: 'E_TEXT' });
  await launch();
  await press('verify');
  await press('mode-message');
  const draft = 'ñ'.repeat(4097);
  await act(async () => field('message-input').props.onChangeText(draft));
  await press('analyze');
  expect(field('link-error').props.children).toBe(
    strings['en-US'].text.invalid,
  );
  expect(field('message-input').props.value).toBe(draft);
  expect(field('result-title')).toBeUndefined();
});

test.each(['en-US', 'es-419'] as const)(
  'audio picker, cancellation and recovery in %s',
  async locale => {
    const t = strings[locale];
    bridge.language.mockResolvedValue(locale);
    bridge.pickAudio
      .mockRejectedValueOnce({ code: 'E_CANCEL' })
      .mockRejectedValueOnce({ code: 'E_FILE' })
      .mockResolvedValueOnce({
        ...check,
        source: 'file',
        reason: 'audioHigh',
        version: 'AASIST-L',
      });
    await launch();
    await press('verify');
    await press('mode-audio');
    await press('pick-audio');
    expect(field('audio-error')).toBeUndefined();
    await press('pick-audio');
    expect(field('audio-error').props.children).toBe(t.audio.error);
    await press('pick-audio');
    expect(field('result-title').props.children).toBe(t.uncertain);
    expect(field('result-source').props.children).toBe(t.audio.file);
    expect(field('result-reason').props.children).toBe(t.reasons.audioHigh);
    expect(bridge.verifyText).not.toHaveBeenCalled();
    expect(bridge.verify).not.toHaveBeenCalled();
  },
);

test('voice model outputs and input errors stay inconclusive and localized', () => {
  for (const reason of Object.keys(strings['en-US'].audio.reasons)) {
    expect(verdict(reason)).toBe('uncertain');
    expect(strings['es-419'].audio.reasons).toHaveProperty(reason);
  }
});

test.each(['en-US', 'es-419'] as const)(
  'local help is opt-in and leaves the saved verdict unchanged in %s',
  async locale => {
    bridge.assistantStatus.mockResolvedValueOnce({
      state: 'ready',
      percent: 100,
      version: 'test',
    });
    bridge.language.mockResolvedValue(locale);
    bridge.history.mockResolvedValue([
      { ...check, reason: 'audioUnsure', source: 'audio' },
    ]);
    bridge.syncInbox.mockResolvedValue(check.id);
    bridge.assist.mockResolvedValueOnce('Local guidance');
    await launch();
    expect(bridge.installAssistant).not.toHaveBeenCalled();
    expect(bridge.assist).not.toHaveBeenCalled();
    await press('assist-ask');
    expect(bridge.assist).toHaveBeenCalledWith('audioUnsure', locale);
    expect(field('assist-answer').props.children).toBe('Local guidance');
    expect(field('result-title').props.children).toBe(
      strings[locale].uncertain,
    );
    expect(field('result-reason').props.children).toBe(
      strings[locale].reasons.audioUnsure,
    );
    await press('close');
    await press('case-' + check.id);
    expect(field('assist-answer')).toBeUndefined();
  },
);

test('interrupted download and invalid package preserve the local result', async () => {
  const state = { state: 'missing', percent: 0, version: 'test' };
  bridge.assistantStatus
    .mockResolvedValueOnce(state)
    .mockResolvedValueOnce({ ...state, state: 'failed' })
    .mockResolvedValueOnce({ ...state, state: 'invalid' });
  bridge.installAssistant.mockRejectedValue({ code: 'E_PACKAGE' });
  bridge.history.mockResolvedValue([check]);
  bridge.syncInbox.mockResolvedValue(check.id);
  await launch();
  expect(field('assist-ask')).toBeUndefined();
  await press('assist-install');
  expect(field('assist-state').props.children).toContain(
    strings['en-US'].assistant.failed,
  );
  await press('assist-install');
  expect(field('assist-state').props.children).toContain(
    strings['en-US'].assistant.invalid,
  );
  expect(field('result-title').props.children).toBe(strings['en-US'].risk);
  expect(bridge.assist).not.toHaveBeenCalled();
});

test('generation errors and cancellation leave guidance retryable', async () => {
  bridge.assistantStatus.mockResolvedValue({
    state: 'ready',
    percent: 0,
    version: 'test',
  });
  bridge.assist
    .mockRejectedValueOnce({ code: 'E_CANCEL' })
    .mockRejectedValueOnce({ code: 'E_ASSIST' });
  bridge.history.mockResolvedValue([check]);
  bridge.syncInbox.mockResolvedValue(check.id);
  await launch();
  await press('assist-ask');
  expect(field('assist-error').props.children).toBe(
    strings['en-US'].assistant.stopped,
  );
  await press('assist-ask');
  expect(field('assist-error').props.children).toBe(
    strings['en-US'].assistant.error,
  );
  expect(field('result-title').props.children).toBe(strings['en-US'].risk);
});

async function openReview(reason = 'http', status = 'online') {
  bridge.reviewStatus.mockResolvedValue(status);
  const marked = {
    ...check,
    reason,
    name: 'QA-person',
    phone: '+12025550114',
    link: 'https://example.invalid/h7-marker',
    message: 'QA-text',
    recording: 'QA-audio',
    vault: 'QA-vault',
  };
  bridge.history.mockResolvedValue([marked]);
  bridge.syncInbox.mockResolvedValue(check.id);
  await launch();
}
test.each(['en-US', 'es-419'] as const)(
  'explicit preview, closed labels, single call and independent local result in %s',
  async locale => {
    const t = strings[locale];
    bridge.language.mockResolvedValue(locale);
    await openReview();
    for (const summary of Object.values(catalog))
      for (const tag of Object.values(summary)) {
        expect(
          t.review.labels[tag as keyof typeof t.review.labels],
        ).toBeTruthy();
      }
    await press('review-preview');
    expect(field('review-signal').props.children).toBe(
      t.review.labels.unencrypted,
    );
    await press('review-cancel');
    expect(field('review-send')).toBeUndefined();
    await press('review-preview');
    expect(bridge.requestReview).not.toHaveBeenCalled();
    bridge.requestReview.mockResolvedValueOnce(
      '{"assessment":"caution","action":"sender"}',
    );
    const send = field('review-send').props.onPress;
    await act(async () => {
      await Promise.all([send(), send()]);
    });
    expect(bridge.requestReview.mock.calls).toEqual([['http']]);
    expect(field('review-assessment').props.children).toBe(
      t.review.assessment.caution,
    );
    expect(field('result-title').props.children).toBe(t.risk);
    await press('close');
    await press('tab-history');
    await press('case-' + check.id);
    expect(field('review-assessment')).toBeUndefined();
    expect(bridge.requestReview).toHaveBeenCalledTimes(1);
  },
);
test('connection lost before consent stops the request, reconnect never replays', async () => {
  await openReview();
  await press('review-preview');
  bridge.reviewStatus.mockResolvedValue('offline');
  await press('review-send');
  expect(field('review-status').props.children).toBe(
    strings['en-US'].review.disconnected,
  );
  bridge.reviewStatus.mockResolvedValue('online');
  await press('review-refresh');
  expect(field('review-send')).toBeUndefined();
  expect(field('review-preview')).toBeTruthy();
  expect(bridge.requestReview).not.toHaveBeenCalled();
});
test.each(['offline', 'disabled'])(
  'no outbound attempt when %s',
  async status => {
    await openReview('textHigh', status);
    expect(field('review-preview')).toBeUndefined();
    expect(field('review-send')).toBeUndefined();
    expect(bridge.requestReview).not.toHaveBeenCalled();
  },
);
test('unknown reason is never sent', async () => {
  await openReview('__proto__');
  expect(field('review-preview')).toBeUndefined();
  expect(bridge.requestReview).not.toHaveBeenCalled();
});
test.each(['timeout', 'provider', 'invalid', 'extra', 'rate'])(
  'preserve local audio finding on %s',
  async mode => {
    await openReview('audioHigh');
    const before = field('result-time').props.children;
    await press('review-preview');
    if (mode === 'invalid')
      bridge.requestReview.mockResolvedValueOnce(
        '{"assessment":"authentic","action":"call"}',
      );
    else if (mode === 'extra')
      bridge.requestReview.mockResolvedValueOnce(
        '{"assessment":"caution","action":"call","url":"QA-private"}',
      );
    else
      bridge.requestReview.mockRejectedValueOnce({
        code: mode === 'rate' ? 'E_LIMIT' : 'E_REVIEW',
        message: 'QA-private',
      });
    await press('review-send');
    expect(bridge.requestReview.mock.calls).toEqual([['audioHigh']]);
    expect(field('review-assessment')).toBeUndefined();
    expect(field('review-error').props.children).toBe(
      strings['en-US'].review[mode === 'rate' ? 'limit' : 'failed'],
    );
    expect(field('result-title').props.children).toBe('Inconclusive');
    expect(field('result-time').props.children).toBe(before);
  },
);
test('closing the case cancels an outstanding request', async () => {
  await openReview();
  await press('review-preview');
  bridge.requestReview.mockImplementationOnce(() => new Promise(() => {}));
  await act(async () => {
    field('review-send').props.onPress();
  });
  await press('close');
  expect(bridge.cancelReview).toHaveBeenCalledTimes(1);
});

test('a newly shared case always requires a new preview', async () => {
  await openReview();
  await press('review-preview');
  const another = { ...check, id: 'another', reason: 'audioHigh' };
  bridge.history.mockResolvedValue([another, check]);
  bridge.syncInbox.mockResolvedValue(another.id);
  await act(async () => {
    DeviceEventEmitter.emit('AntinexChanged');
  });
  expect(field('result-time').props.children).toContain('ANOTHE');
  expect(field('review-send')).toBeUndefined();
  expect(bridge.requestReview).not.toHaveBeenCalled();
  await press('review-preview');
  expect(field('review-category').props.children).toBe('Voice');
});

test.each(['en-US', 'es-419'] as const)(
  'free allowance and installation checks keep the local result in %s',
  async locale => {
    bridge.language.mockResolvedValue(locale);
    await openReview();
    const original = field('result-title').props.children;
    await press('review-preview');
    bridge.requestReview.mockRejectedValueOnce({ code: 'E_AUTH' });
    await press('review-send');
    expect(field('review-error').props.children).toBe(
      strings[locale].review.auth,
    );
    bridge.requestReview.mockRejectedValueOnce({ code: 'E_DAILY' });
    await press('review-send');
    expect(field('review-error').props.children).toBe(
      strings[locale].review.daily,
    );
    expect(field('review-send')).toBeUndefined();
    expect(field('result-title').props.children).toBe(original);
    expect(bridge.requestReview).toHaveBeenCalledTimes(2);
  },
);

test('guest startup skips credentials and an offline guest can check connectivity without signing in', async () => {
  await launch();
  expect(bridge.account).not.toHaveBeenCalled();
  bridge.account.mockResolvedValueOnce({
    provider: '',
    email: '',
    online: false,
  });
  await press('tab-settings');
  expect(field('account-label').props.children).toBe('Guest');
  expect(field('account-open')).toBeUndefined();
  await press('lang-es-419');
  expect(field('account-label').props.children).toBe('Invitado');
  await press('account-refresh');
  await press('account-open');
  await press('account-cancel');
  expect(bridge.account.mock.calls).toEqual([['status'], ['status']]);
  expect(bridge.requestReview).not.toHaveBeenCalled();
});

test.each(['apple', 'google'])(
  'optional %s sign-in, explicit check and offline sign-out leave local history alone',
  async provider => {
    const user = { provider, email: 'demo@example.invalid', online: true };
    bridge.history.mockResolvedValue([check]);
    await launch();
    await press('tab-settings');
    await press('account-open');
    bridge.account.mockResolvedValueOnce(user);
    await press('account-' + provider);
    expect(bridge.account).toHaveBeenLastCalledWith(provider);
    expect(field('account-delete')).toBeDefined();
    bridge.account.mockResolvedValueOnce(user);
    await press('account-me');
    expect(bridge.account).toHaveBeenLastCalledWith('me');
    await press('tab-history');
    bridge.account.mockResolvedValueOnce({ ...user, online: false });
    await press('tab-settings');
    expect(field('account-delete')).toBeUndefined();
    expect(field('account-logout')).toBeDefined();
    bridge.account.mockResolvedValueOnce({
      provider: '',
      email: '',
      online: false,
    });
    await press('account-logout');
    expect(bridge.account).toHaveBeenLastCalledWith('logout');
    expect(field('account-label').props.children).toBe('Guest');
    await press('tab-history');
    expect(field('case-' + check.id)).toBeDefined();
    expect(bridge.requestReview).not.toHaveBeenCalled();
  },
);

test('a cancelled login or unavailable provider never blocks the guest', async () => {
  await launch();
  await press('tab-settings');
  await press('account-open');
  bridge.account.mockRejectedValueOnce({ code: 'E_CANCEL' });
  await press('account-google');
  bridge.account.mockRejectedValueOnce({ code: 'E_ACCOUNT' });
  await press('account-apple');
  expect(field('account-label').props.children).toBe('Guest');
  await press('tab-home');
  expect(field('verify')).toBeDefined();
});
