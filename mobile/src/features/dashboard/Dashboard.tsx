import { useAvailability } from '../review/Review';
import { useAssistantStatus } from '../assistant/Assistance';
import React from 'react';
import {
  Image,
  Platform,
  Pressable,
  StyleSheet,
  Text,
  useWindowDimensions,
  View,
} from 'react-native';
import { useCopy } from '../../i18n';
import { color, Icon, s } from '../../ui/base';
import { History, type HistoryProps } from '../history/History';

type Props = HistoryProps & {
  openVault: () => void;
  access: boolean | null;
  connected: boolean;
};

export function Dashboard({ openVault, access, connected, ...history }: Props) {
  const t = useCopy();
  const { width, height, fontScale } = useWindowDimensions();
  const size = Math.min(252, width - 24, Math.max(210, height * 0.26));
  const active = Platform.OS === 'android' && access === true && connected;
  const paused = Platform.OS === 'android' && !active;
  const outside = fontScale > 1.12 || size < 212;
  const label = active ? t.active : paused ? t.paused : t.manual;
  const assistant = useAssistantStatus();
  const { state: availability } = useAvailability();
  const layers = [
    ['shield-check', t.rules, t.ready],
    ['scan-line', t.text.layer, t.text.preview],
    ['audio-lines', t.audio.layer, t.text.preview],
    ['cpu', t.help, assistant],
    [
      'cloud',
      t.cloud,
      availability === 'online'
        ? t.review.manual
        : availability === 'offline'
        ? t.review.offline
        : availability === 'checking'
        ? t.checking
        : t.review.disabled,
    ],
  ] as const;
  return (
    <>
      <View style={styles.hero}>
        <View style={[styles.emblem, { width: size, height: size }]}>
          <Image
            accessible={false}
            source={require('../../ui/shield.png')}
            resizeMode="contain"
            style={[StyleSheet.absoluteFill, { width: size, height: size }]}
          />
          <Icon
            name={active ? 'shield-check' : paused ? 'pause' : 'scan-line'}
            tint={paused ? color.amber : '#a7d9ff'}
            size={outside ? 36 : 25}
          />
          {!outside && (
            <Text accessibilityRole="header" style={styles.face}>
              {label}
            </Text>
          )}
        </View>
        {outside && (
          <Text accessibilityRole="header" style={s.heading}>
            {label.replace('\n', ' ')}
          </Text>
        )}
        <Text style={styles.explanation}>
          {active ? t.activeNote : paused ? t.pausedNote : t.manualNote}
        </Text>
      </View>
      <Pressable
        testID="vault-shortcut"
        accessibilityRole="button"
        accessibilityLabel={t.vaultTitle + ', ' + t.safe.shortcut}
        style={({ pressed }) => [s.row, styles.silver, pressed && s.pressed]}
        onPress={openVault}
      >
        <View style={styles.lock}>
          <Icon name="vault" size={23} tint="#263d52" />
        </View>
        <View style={s.fill}>
          <Text style={styles.vault}>{t.vaultTitle}</Text>
          <Text style={styles.caption}>{t.safe.shortcut}</Text>
        </View>
        {fontScale < 1.35 && width >= 340 ? (
          <Text style={styles.view}>{t.view}</Text>
        ) : (
          <Icon name="chevron-right" tint={color.steel} />
        )}
      </Pressable>
      <View style={[s.group, s.condensed]}>
        <Text style={s.heading} accessibilityRole="header">
          {t.layers}
        </Text>
        <View>
          {layers.map(([icon, name, state], i) => (
            <View
              key={icon}
              accessible
              style={[s.row, styles.layer, i > 0 && s.line]}
            >
              <Icon name={icon} size={16} tint="#a6c0da" />
              <Text style={[s.fill, styles.label]}>{name}</Text>
              <Text
                style={[
                  styles.state,
                  (i === 0 || state === t.assistant.ready) && styles.ready,
                ]}
              >
                {state}
              </Text>
            </View>
          ))}
        </View>
      </View>
      <History {...history} recent />
    </>
  );
}
const styles = StyleSheet.create({
  hero: { alignItems: 'center', marginTop: -16, gap: 4 },
  emblem: {
    alignItems: 'center',
    justifyContent: 'center',
    paddingBottom: 10,
    gap: 5,
    marginBottom: -12,
  },
  face: {
    fontWeight: '800',
    fontSize: 16,
    letterSpacing: -0.5,
    textAlign: 'center',
    color: color.ink,
    lineHeight: 20,
  },
  explanation: {
    color: color.muted,
    textAlign: 'center',
    fontSize: 14,
    lineHeight: 19,
    maxWidth: 310,
  },
  silver: {
    padding: 9,
    borderRadius: 12,
    backgroundColor: '#c8d8e6',
    backgroundImage:
      'linear-gradient(110deg, #b3c0cc 0%, #dce8f2 56%, #aab9c6 100%)',
    borderColor: '#dbe9f2',
    borderWidth: 1,
  },
  lock: {
    width: 38,
    height: 42,
    alignItems: 'center',
    justifyContent: 'center',
    borderColor: '#65788d',
    borderWidth: 1,
    borderRadius: 8,
    backgroundImage: 'linear-gradient(180deg, #e3edf5, #a2b4c5)',
  },
  vault: { fontSize: 16, fontWeight: '700', color: color.steel },
  caption: { fontSize: 13, color: '#2f465a', marginTop: 2 },
  view: {
    color: color.steel,
    fontWeight: '700',
    fontSize: 14,
    paddingVertical: 10,
    paddingHorizontal: 13,
    borderWidth: 1,
    borderColor: '#65788d',
    borderRadius: 9,
    backgroundColor: '#e0ecf6',
  },
  layer: { minHeight: 27, paddingVertical: 4, gap: 7 },
  label: { color: color.ink, fontSize: 14 },
  state: {
    color: color.muted,
    textAlign: 'right',
    maxWidth: '44%',
    fontWeight: '600',
    fontSize: 12,
  },
  ready: { color: color.green },
});
