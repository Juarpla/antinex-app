import React, { useCallback, useEffect, useRef, useState } from 'react';
import { AppState, Pressable, Text, View } from 'react-native';
import { useCopy } from '../../i18n';
import { Action, Icon, s } from '../../ui/base';
import native from '../../native/NativeLinkChecks';
import catalog from '../../../../shared/contracts/review.json';
import { opinion, type Opinion } from '../../../../shared/contracts/opinion';

export function useAvailability() {
  const [state, setState] = useState('checking');
  const refresh = useCallback(async () => {
    const current = await native.reviewStatus().catch(() => 'disabled');
    setState(current);
    return current;
  }, []);
  useEffect(() => {
    refresh();
    const sub = AppState.addEventListener('change', value => {
      if (value === 'active') refresh();
    });
    return () => sub.remove();
  }, [refresh]);
  return { state, refresh };
}

export function Review({
  reason,
  onExpand,
}: {
  reason: string;
  onExpand: () => void;
}) {
  const copy = useCopy();
  const t = copy.review;
  const { state, refresh } = useAvailability();
  const [expanded, setExpanded] = useState(false);
  const [answer, setAnswer] = useState<Opinion | null>(null);
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const pending = useRef(false);
  const mounted = useRef(false);
  useEffect(() => {
    mounted.current = true;
    return () => {
      mounted.current = false;
      if (pending.current) native.cancelReview().catch(() => {});
    };
  }, []);
  if (!Object.prototype.hasOwnProperty.call(catalog, reason)) return null;
  const summary = catalog[reason as keyof typeof catalog];
  const online = state === 'online';
  async function submit() {
    if (pending.current || answer || !online || !expanded) return;
    pending.current = true;
    setBusy(true);
    setError('');
    try {
      if ((await refresh()) !== 'online' || !mounted.current) return;
      // Only the enum key crosses the bridge. Native code picks the fixed record.
      const raw = await native.requestReview(reason);
      const checked = opinion(JSON.parse(raw), summary);
      if (!checked) throw new Error();
      if (mounted.current) setAnswer(checked);
    } catch (e) {
      const code = (e as { code?: string } | null)?.code;
      if (!mounted.current) return;
      if (code === 'E_OFFLINE') await refresh();
      else
        setError(
          code === 'E_DAILY'
            ? t.daily
            : code === 'E_AUTH'
            ? t.auth
            : code === 'E_LIMIT'
            ? t.limit
            : code === 'E_CANCEL'
            ? t.stopped
            : t.failed,
        );
    } finally {
      pending.current = false;
      if (mounted.current) setBusy(false);
    }
  }
  return (
    <View style={s.group}>
      <View style={s.row}>
        <Icon name="cloud" />
        <Text style={[s.heading, s.fill]} accessibilityRole="header">
          {t.title}
        </Text>
      </View>
      {answer ? (
        <View
          testID="review-result"
          onLayout={onExpand}
          accessibilityLiveRegion="polite"
        >
          <Text style={[s.label, s.strong]} testID="review-assessment">
            {t.assessment[answer.assessment]}
          </Text>
          <Text style={s.note}>{t.action[answer.action]}</Text>
          <Text style={s.small}>{t.note}</Text>
        </View>
      ) : error === t.daily ? (
        <Text
          testID="review-error"
          style={s.note}
          accessibilityRole="alert"
          onLayout={onExpand}
        >
          {t.daily}
        </Text>
      ) : busy ? (
        <Text style={s.note} accessibilityLiveRegion="polite">
          {t.pending}
        </Text>
      ) : !online ? (
        <>
          <Text testID="review-status" style={s.note}>
            {state === 'offline'
              ? t.disconnected
              : state === 'checking'
              ? copy.checking
              : t.unavailable}
          </Text>
          {state === 'offline' && (
            <Pressable
              style={s.touch}
              accessibilityRole="button"
              testID="review-refresh"
              onPress={() => {
                setExpanded(false);
                refresh();
              }}
            >
              <Text style={s.link}>{t.refresh}</Text>
            </Pressable>
          )}
        </>
      ) : !expanded ? (
        <Pressable
          style={[s.touch, s.row]}
          accessibilityRole="button"
          testID="review-preview"
          onPress={() => {
            setExpanded(true);
            refresh();
          }}
        >
          <Text style={[s.link, s.fill]}>{t.preview}</Text>
          <Icon name="chevron-right" size={16} />
        </Pressable>
      ) : (
        <View style={styles.detail} onLayout={onExpand}>
          <Text style={s.label}>{t.fields}</Text>
          {(['category', 'signal', 'quality'] as const).map(field => (
            <View key={field} style={s.row}>
              <Text style={[s.small, s.fill]}>{t[field]}</Text>
              <Text style={[s.label, s.fill]} testID={'review-' + field}>
                {t.labels[summary[field] as keyof typeof t.labels]}
              </Text>
            </View>
          ))}
          <Text style={s.note}>{t.private}</Text>
          <Text style={s.small}>{t.disclosure}</Text>
          {!!error && (
            <Text
              style={s.error}
              accessibilityRole="alert"
              testID="review-error"
            >
              {error}
            </Text>
          )}
          <Action testID="review-send" title={t.send} onPress={submit} />
          <Pressable
            style={s.touch}
            testID="review-cancel"
            accessibilityRole="button"
            onPress={() => {
              setExpanded(false);
              setError('');
            }}
          >
            <Text style={s.link}>{copy.assistant.cancel}</Text>
          </Pressable>
        </View>
      )}
    </View>
  );
}
const styles = { detail: { gap: 10 } };
