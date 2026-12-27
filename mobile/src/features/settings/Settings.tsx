import { AccountPanel } from './AccountPanel';
import { Assistance } from '../assistant/Assistance';
import React, { useContext, useState, useEffect } from 'react';
import {
  AppState,
  Linking,
  PermissionsAndroid,
  Platform,
  Pressable,
  Text,
  View,
} from 'react-native';
import { Language, useCopy, type Locale } from '../../i18n';
import { Icon, s } from '../../ui/base';
import vault, { type DeviceReview } from '../../native/NativeVault';
import native from '../../native/NativeLinkChecks';

export function Settings({
  change,
  access,
}: {
  change: (locale: Locale) => void;
  access: boolean | null;
}) {
  const locale = useContext(Language);
  const t = useCopy();
  const [error, setError] = useState(false);
  const [busy, setBusy] = useState(false);
  const [device, setDevice] = useState<DeviceReview | null>(null);
  const [denied, setDenied] = useState(false);
  const [settingsError, setSettingsError] = useState(false);
  useEffect(() => {
    const refresh = () =>
      vault
        .review()
        .then(setDevice)
        .catch(() => setDevice(null));
    refresh();
    const sub = AppState.addEventListener('change', state => {
      if (state === 'active') refresh();
    });
    return () => sub.remove();
  }, []);
  async function enableAlerts() {
    setSettingsError(false);
    setBusy(true);
    try {
      if (Platform.OS === 'android') {
        if (Platform.Version >= 33) {
          await PermissionsAndroid.request(
            PermissionsAndroid.PERMISSIONS.POST_NOTIFICATIONS,
          );
        } else await Linking.openSettings();
      } else await native.requestAlerts();
      const state = await vault.review();
      setDevice(state);
      setDenied(!state.notifications);
    } catch {
      setSettingsError(true);
    } finally {
      setBusy(false);
    }
  }
  async function choose(value: Locale) {
    setError(false);
    setBusy(true);
    try {
      await native.setLanguage(value);
      change(value);
    } catch {
      setError(true);
    } finally {
      setBusy(false);
    }
  }
  return (
    <>
      <Text accessibilityRole="header" style={s.title}>
        {t.settings}
      </Text>
      <View style={s.group}>
        <Text accessibilityRole="header" style={s.heading}>
          {t.language}
        </Text>
        {(['en-US', 'es-419'] as const).map(value => (
          <Pressable
            key={value}
            testID={'lang-' + value}
            accessibilityRole="radio"
            accessibilityState={{ checked: value === locale, disabled: busy }}
            disabled={busy}
            onPress={() => choose(value)}
            style={({ pressed }) => [
              s.row,
              s.touch,
              s.line,
              pressed && s.pressed,
            ]}
          >
            <Text accessibilityLanguage={value} style={[s.label, s.fill]}>
              {value === 'en-US' ? 'English (US)' : 'Español (Latinoamérica)'}
            </Text>
            {locale === value && <Icon name="check" />}
          </Pressable>
        ))}
        {error && (
          <Text style={s.error} accessibilityRole="alert">
            {t.languageError}
          </Text>
        )}
      </View>
      <AccountPanel />
      <Assistance key={locale} />
      <View style={s.group}>
        <Text accessibilityRole="header" style={s.heading}>
          {t.safe.review}
        </Text>
        {(
          [
            ['secured', t.safe.screenLock],
            ['notifications', t.safe.notifications],
          ] as const
        ).map(([key, name]) => (
          <View key={key} style={s.row} accessible>
            <Text style={[s.label, s.fill]}>{name}</Text>
            <Text style={s.small}>
              {device === null
                ? t.unknown
                : device[key]
                ? t.safe.on
                : t.safe.off}
            </Text>
          </View>
        ))}
        {device?.secured === false && (
          <Text style={s.error}>{t.safe.risk}</Text>
        )}
        {Platform.OS === 'android' && (
          <View style={s.row} accessible>
            <Text style={[s.label, s.fill]}>{t.access}</Text>
            <Text style={[s.small, s.fill]}>
              {access === null ? t.unknown : access ? t.granted : t.denied}
            </Text>
          </View>
        )}
        <Text style={s.note}>
          {Platform.OS === 'android' ? t.automatic : t.scope}
        </Text>
        {Platform.OS === 'android' && (
          <Pressable
            testID="listener-settings"
            accessibilityRole="button"
            style={[s.line, s.touch]}
            onPress={() =>
              Linking.sendIntent(
                'android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS',
              ).catch(() => setSettingsError(true))
            }
          >
            <Text style={s.link}>{t.accessSettings}</Text>
          </Pressable>
        )}
        {device?.notifications === false &&
          (denied ? (
            <Text accessibilityRole="alert" style={s.note}>
              {t.alertsOff}
            </Text>
          ) : (
            <Pressable
              testID="enable-alerts"
              accessibilityRole="button"
              disabled={busy}
              style={[s.line, s.touch]}
              onPress={enableAlerts}
            >
              <Text style={s.link}>{t.alerts}</Text>
            </Pressable>
          ))}
        <Text style={s.note}>{t.safe.permissions}</Text>
        <Pressable
          testID="device-settings"
          accessibilityRole="button"
          style={s.touch}
          onPress={() =>
            Linking.openSettings().catch(() => setSettingsError(true))
          }
        >
          <Text style={s.link}>{t.safe.manage}</Text>
        </Pressable>
        {settingsError && (
          <Text accessibilityRole="alert" style={s.error}>
            {t.safe.settingsError}
          </Text>
        )}
      </View>
      <View style={s.group}>
        <Text accessibilityRole="header" style={s.heading}>
          {t.privacy}
        </Text>
        <Text style={s.note}>{t.retained}</Text>
      </View>
    </>
  );
}
