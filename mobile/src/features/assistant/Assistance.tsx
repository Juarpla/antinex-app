import React, {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useRef,
  useState,
} from 'react';
import { Alert, AppState, Pressable, Text, View } from 'react-native';
import { Language, useCopy } from '../../i18n';
import native, { type AssistantState } from '../../native/NativeLinkChecks';
import { Action, Icon, s } from '../../ui/base';

const initial = { state: 'checking', version: '', percent: 0 };
const Package = createContext({
  info: initial,
  refresh: () => {},
  install: () => {},
});
export function AssistantProvider({ children }: React.PropsWithChildren) {
  const [info, setInfo] = useState<AssistantState>(initial);
  const request = useRef(0);
  const refresh = useCallback(() => {
    const id = ++request.current;
    native
      .assistantStatus()
      .then(value => {
        if (id === request.current) setInfo(value);
      })
      .catch(() => {
        if (id === request.current)
          setInfo({ ...initial, state: 'unsupported' });
      });
  }, []);
  useEffect(() => {
    refresh();
    const sub = AppState.addEventListener('change', state => {
      if (state === 'active') refresh();
    });
    return () => {
      sub.remove();
    };
  }, [refresh]);
  useEffect(() => {
    if (info.state !== 'downloading') return;
    const timer = setInterval(refresh, 600);
    return () => clearInterval(timer);
  }, [info.state, refresh]);
  function install() {
    setInfo({ ...info, state: 'downloading', percent: 0 });
    native.installAssistant().then(refresh, refresh);
  }
  return (
    <Package.Provider value={{ info, refresh, install }}>
      {children}
    </Package.Provider>
  );
}

export function useAssistantStatus() {
  const {
    info: { state, percent },
  } = useContext(Package);
  const t = useCopy().assistant;
  if (state === 'downloading')
    return percent >= 100 ? t.verifying : t.downloading + ' ' + percent + '%';
  return t[state as keyof typeof t] || t.unsupported;
}

export function Assistance({
  reason = 'outage',
  onAnswer,
}: {
  reason?: string;
  onAnswer?: () => void;
}) {
  const { info, install, refresh } = useContext(Package);
  const status = useAssistantStatus();
  const locale = useContext(Language);
  const copy = useCopy();
  const t = copy.assistant;
  const [busy, setBusy] = useState(false);
  const [answer, setAnswer] = useState('');
  const [error, setError] = useState('');
  const pending = useRef(false);
  const settings = reason === 'outage';
  const ready = info.state === 'ready';
  const downloading = info.state === 'downloading';
  useEffect(() => {
    const sub = AppState.addEventListener('change', state => {
      if (state !== 'active' && pending.current)
        native.stopAssistant().catch(() => {});
    });
    return () => {
      sub.remove();
      if (pending.current) native.stopAssistant().catch(() => {});
    };
  }, []);
  async function ask() {
    if (pending.current) return;
    pending.current = true;
    setBusy(true);
    setError('');
    try {
      setAnswer(await native.assist(reason, locale));
    } catch (e) {
      setError(
        (e as { code?: string }).code === 'E_CANCEL' ? t.stopped : t.error,
      );
      refresh();
    } finally {
      pending.current = false;
      setBusy(false);
    }
  }
  function remove() {
    Alert.alert(t.remove, t.removeNote, [
      { text: t.cancel, style: 'cancel' },
      {
        text: t.remove,
        style: 'destructive',
        onPress: () =>
          native
            .removeAssistant()
            .then(() => {
              setAnswer('');
              setError('');
              refresh();
            })
            .catch(() => setError(t.removeError)),
      },
    ]);
  }
  const hint =
    info.state === 'invalid'
      ? t.damaged
      : info.state === 'failed'
      ? t.network
      : info.state === 'unsupported'
      ? t.unavailable
      : t.prepare;
  return (
    <View style={s.group}>
      <View style={s.row}>
        <Icon name="cpu" />
        <Text style={[s.heading, s.fill]} accessibilityRole="header">
          {copy.help}
        </Text>
      </View>
      <Text testID="assist-state" style={s.small}>
        {status}
        {settings && info.version ? ' · ' + info.version : ''}
      </Text>
      {ready ? (
        <>
          {answer ? (
            <View onLayout={onAnswer}>
              <Text
                testID="assist-answer"
                accessibilityLiveRegion="polite"
                style={s.note}
              >
                {answer}
              </Text>
              <Text style={s.small}>{t.generated}</Text>
            </View>
          ) : busy ? (
            <>
              <Text style={s.note} accessibilityLiveRegion="polite">
                {t.working}
              </Text>
              <Action
                title={t.cancel}
                testID="assist-stop"
                onPress={() =>
                  native.stopAssistant().catch(() => setError(t.error))
                }
              />
            </>
          ) : (
            <>
              {!settings && <Text style={s.note}>{t.offline}</Text>}
              <Action
                icon="cpu"
                title={settings ? t.outage : t.explain}
                testID="assist-ask"
                onPress={ask}
              />
            </>
          )}
          {!!error && (
            <Text
              style={s.error}
              accessibilityRole="alert"
              testID="assist-error"
            >
              {error}
            </Text>
          )}
          {settings && !busy && (
            <Pressable
              accessibilityRole="button"
              testID="assist-remove"
              style={[s.touch, s.line]}
              onPress={remove}
            >
              <Text style={s.link}>{t.remove}</Text>
            </Pressable>
          )}
        </>
      ) : downloading ? (
        <Action
          title={t.cancel}
          testID="assist-cancel"
          onPress={() => native.cancelInstall().then(refresh, refresh)}
        />
      ) : (
        info.state !== 'checking' && (
          <>
            <Text style={s.note}>{hint}</Text>
            {info.state !== 'unsupported' && (
              <Action
                title={info.state === 'missing' ? t.download : t.retry}
                testID="assist-install"
                onPress={install}
              />
            )}
          </>
        )
      )}
    </View>
  );
}
