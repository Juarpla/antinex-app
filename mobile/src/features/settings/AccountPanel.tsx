import React, { useEffect, useRef, useState } from 'react';
import { Alert, AppState, Platform, Pressable, Text, View } from 'react-native';
import { useCopy } from '../../i18n';
import native, { type Account } from '../../native/NativeLinkChecks';
import { Icon, s } from '../../ui/base';

type Operation = 'apple' | 'google' | 'logout' | 'delete' | 'me' | 'status';

export function AccountPanel() {
  const t = useCopy().account;
  const [account, setAccount] = useState<Account | null>(null);
  const [expanded, setExpanded] = useState(false);
  const [message, setMessage] = useState<keyof typeof t | null>(null);
  const [busy, setBusy] = useState(false);
  const working = useRef(false);
  const revision = useRef(0);

  useEffect(() => {
    const refresh = async () => {
      if (working.current) return;
      const current = ++revision.current;
      try {
        const state = await native.account('status');
        if (current === revision.current) {
          setAccount(state);
          if (state.online) setMessage(old => (old === 'offline' ? null : old));
        }
      } catch {
        if (current === revision.current) setMessage('unavailable');
      }
    };
    refresh();
    const sub = AppState.addEventListener('change', state => {
      if (state === 'active') refresh();
    });
    return () => {
      sub.remove();
    };
  }, []);

  async function run(action: Operation) {
    if (working.current) return;
    revision.current++;
    working.current = true;
    setBusy(true);
    setMessage(null);
    try {
      const state = await native.account(action);
      setAccount(state);
      if (action !== 'status') setExpanded(false);
      if (action === 'delete') setMessage('deleted');
      if (action === 'me') setMessage('valid');
    } catch (error) {
      const code = (error as { code?: string })?.code;
      if (code !== 'E_CANCEL') {
        if (action !== 'status') {
          const current = await native.account('status').catch(() => null);
          if (current) setAccount(current);
        }
        setMessage(
          code === 'E_LIMIT'
            ? 'limit'
            : code === 'E_EXPIRED'
            ? 'expired'
            : code === 'E_OFFLINE'
            ? 'offline'
            : 'unavailable',
        );
      }
    } finally {
      working.current = false;
      setBusy(false);
    }
  }

  function button(
    id: string,
    label: string,
    press: () => void,
    destructive = false,
  ) {
    return (
      <Pressable
        key={id}
        testID={'account-' + id}
        accessibilityRole="button"
        accessibilityState={{ disabled: busy }}
        disabled={busy}
        onPress={press}
        style={({ pressed }) => [
          s.touch,
          s.line,
          (busy || pressed) && s.pressed,
        ]}
      >
        <View style={s.row}>
          <Text style={[s.link, s.fill, destructive && s.error]}>{label}</Text>
          {['open', 'apple', 'google'].includes(id) && (
            <Icon name="chevron-right" size={18} />
          )}
        </View>
      </Pressable>
    );
  }
  const providers: ('apple' | 'google')[] =
    Platform.OS === 'ios' ? ['apple', 'google'] : ['google', 'apple'];
  return (
    <View style={s.group} testID="account">
      <View style={s.row}>
        <Text accessibilityRole="header" style={[s.heading, s.fill]}>
          {t.title}
        </Text>
        {account && (
          <Text testID="account-label" style={s.note}>
            {account.provider === 'apple'
              ? 'Apple'
              : account.provider === 'google'
              ? 'Google'
              : t.guest}
          </Text>
        )}
      </View>
      {account &&
        (account.provider ? (
          <>
            {!!account.email && (
              <Text selectable style={s.label}>
                {account.email}
              </Text>
            )}
            <Text style={s.note}>{t.saved}</Text>
            {account.online && button('me', t.check, () => run('me'))}
            {button('logout', t.logout, () => run('logout'))}
            {account.online &&
              button(
                'delete',
                t.remove,
                () =>
                  Alert.alert(t.confirm, t.detail, [
                    { text: t.cancel, style: 'cancel' },
                    {
                      text: t.remove,
                      style: 'destructive',
                      onPress: () => run('delete'),
                    },
                  ]),
                true,
              )}
          </>
        ) : (
          <>
            <Text style={s.note}>
              {expanded && account.online ? t.info : t.local}
            </Text>
            {account.online &&
              (expanded ? (
                <>
                  {providers.map(p => button(p, t[p], () => run(p)))}
                  {button('cancel', t.cancel, () => {
                    setExpanded(false);
                    setMessage(null);
                  })}
                </>
              ) : (
                button('open', t.open, () => setExpanded(true))
              ))}
          </>
        ))}
      {busy && (
        <Text accessibilityLiveRegion="polite" style={s.note}>
          {t.busy}
        </Text>
      )}
      {message && message !== 'offline' && (
        <Text
          accessibilityRole="alert"
          style={
            message === 'deleted' || message === 'valid' ? s.note : s.error
          }
        >
          {t[message]}
        </Text>
      )}
      {(account?.online === false || message === 'offline') && (
        <>
          <Text style={s.note}>{t.offline}</Text>
          {button('refresh', t.refresh, () => run('status'))}
        </>
      )}
      {!account &&
        message === 'unavailable' &&
        button('retry', t.retry, () => run('status'))}
    </View>
  );
}
