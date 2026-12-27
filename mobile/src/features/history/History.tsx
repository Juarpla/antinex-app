import React, { useContext } from 'react';
import { Pressable, Text, View } from 'react-native';
import type { Check } from '../../native/NativeLinkChecks';
import { Language, useCopy } from '../../i18n';
import { color, Icon, s } from '../../ui/base';

export function verdict(reason: string) {
  switch (reason) {
    case 'textHigh':
      return 'possible';
    case 'textLow':
      return 'weak';
    case 'ip':
    case 'http':
    case 'userinfo':
      return 'risk';
    case 'none':
      return 'clear';
    default:
      return 'uncertain';
  }
}

export function useResult(item: Check) {
  const t = useCopy();
  const locale = useContext(Language);
  const status = verdict(item.reason);
  const risk = status === 'risk',
    clear = status === 'clear';
  const time = new Date(item.createdAt).toLocaleString(locale, {
    month: 'short',
    day: 'numeric',
    year: 'numeric',
    hour: 'numeric',
    minute: '2-digit',
  });
  return {
    time: time + ' · #' + item.id.slice(0, 6).toUpperCase(),
    title: t[status],
    reason: Object.prototype.hasOwnProperty.call(t.reasons, item.reason)
      ? t.reasons[item.reason as keyof typeof t.reasons]
      : t.reasons.other,
    source:
      item.source === 'file'
        ? t.audio.file
        : item.source === 'message' ||
          item.source === 'notification' ||
          item.source === 'share' ||
          item.source === 'audio'
        ? t.sources[item.source]
        : t.sources.manual,
    next:
      item.reason === 'textLimited'
        ? t.text.retry
        : item.reason.startsWith('text')
        ? t.text.next
        : [
            'audioShort',
            'audioQuiet',
            'audioLong',
            'audioUnsupported',
            'audioCorrupt',
          ].includes(item.reason)
        ? t.audio.retry + ' ' + t.audio.formats
        : item.reason.startsWith('audio')
        ? t.voiceNext
        : ['partial', 'unreadable'].includes(item.reason)
        ? t.partialNext
        : risk
        ? t.caution
        : clear
        ? t.limited
        : t.confirm,
    tint:
      risk || status === 'possible'
        ? color.amber
        : clear
        ? color.green
        : color.blue,
    icon: risk
      ? ('triangle-alert' as const)
      : clear
      ? ('circle-check' as const)
      : ('circle-help' as const),
  };
}

function Row({ item, onOpen }: { item: Check; onOpen: () => void }) {
  const result = useResult(item);
  return (
    <Pressable
      accessibilityRole="button"
      onPress={onOpen}
      testID={'case-' + item.id}
      style={({ pressed }) => [s.row, s.touch, pressed && s.pressed]}
    >
      <Icon name={result.icon} tint={result.tint} />
      <View style={s.fill}>
        <Text style={[s.label, s.strong, { color: result.tint }]}>
          {result.title}
        </Text>
        <Text style={s.small}>{result.source}</Text>
        <Text style={s.small}>{result.time}</Text>
      </View>
      <Icon name="chevron-right" size={16} tint={color.muted} />
    </Pressable>
  );
}

export type HistoryProps = {
  items: Check[];
  onOpen: (item: Check) => void;
  failed: boolean;
  inboxError: boolean;
  retry: () => void;
};
export function History({
  items,
  onOpen,
  failed,
  inboxError,
  retry,
  recent = false,
}: HistoryProps & { recent?: boolean }) {
  const t = useCopy();
  const list = recent ? items.slice(0, 1) : items;
  return (
    <>
      {!recent && (
        <Text style={s.title} accessibilityRole="header">
          {t.history}
        </Text>
      )}
      <View style={[s.group, recent && s.condensed]}>
        {recent && (
          <Text style={s.heading} accessibilityRole="header">
            {t.recent}
          </Text>
        )}
        {inboxError && (
          <Pressable accessibilityRole="button" style={s.touch} onPress={retry}>
            <Text accessibilityRole="alert" style={s.error}>
              {t.inboxError}
            </Text>
            <Text style={s.link}>{t.retry}</Text>
          </Pressable>
        )}
        {failed ? (
          <>
            <Text accessibilityRole="alert" style={s.error}>
              {t.loadError}
            </Text>
            <Pressable
              accessibilityRole="button"
              style={s.touch}
              onPress={retry}
            >
              <Text style={s.link}>{t.retry}</Text>
            </Pressable>
          </>
        ) : list.length === 0 ? (
          <Text style={s.note}>{t.empty}</Text>
        ) : (
          list.map((item, index) => (
            <View key={item.id} style={index > 0 && s.line}>
              <Row item={item} onOpen={() => onOpen(item)} />
            </View>
          ))
        )}
      </View>
      {!recent && <Text style={s.note}>{t.retained}</Text>}
    </>
  );
}
