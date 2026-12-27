import { AssistantProvider } from '../features/assistant/Assistance';
import React, { useCallback, useEffect, useState } from 'react';
import {
  AccessibilityInfo,
  ActivityIndicator,
  AppState,
  BackHandler,
  DeviceEventEmitter,
  Platform,
  Pressable,
  ScrollView,
  StatusBar,
  StyleSheet,
  Text,
  View,
  useWindowDimensions,
} from 'react-native';
import { SafeAreaProvider, SafeAreaView } from 'react-native-safe-area-context';
import { Dashboard } from '../features/dashboard/Dashboard';
import { History, verdict } from '../features/history/History';
import { Settings } from '../features/settings/Settings';
import { Vault } from '../features/vault/Vault';
import { Verification } from '../features/verify/Verification';
import { defaultLocale, Language, type Locale, strings } from '../i18n';
import native, { type Check } from '../native/NativeLinkChecks';
import { Action, color, Icon, s } from '../ui/base';

const tabs = {
  home: 'layout-dashboard',
  vault: 'lock-keyhole',
  history: 'history',
  settings: 'settings',
} as const;
type Tab = keyof typeof tabs;
export default function Antinex() {
  const [locale, setLocale] = useState<Locale>(defaultLocale);
  const [tab, setTab] = useState<Tab>('home');
  const [items, setItems] = useState<Check[]>([]);
  const [loaded, setLoaded] = useState(false);
  const [reduced, setReduced] = useState(true);
  useEffect(() => {
    AccessibilityInfo.isReduceMotionEnabled()
      .then(setReduced)
      .catch(() => {});
    const subscription = AccessibilityInfo.addEventListener(
      'reduceMotionChanged',
      setReduced,
    );
    return () => subscription.remove();
  }, []);
  const [failed, setFailed] = useState(false);
  const [connected, setConnected] = useState(false);
  const [inboxError, setInboxError] = useState(false);
  const [access, setAccess] = useState<boolean | null>(null);
  const [sheet, setSheet] = useState<{ item: Check | null } | null>(null);
  const { width, fontScale } = useWindowDimensions();
  const t = strings[locale];

  const refresh = useCallback(async () => {
    let selected = '';
    try {
      selected = await native.syncInbox();
      setInboxError(false);
    } catch {
      setInboxError(true);
    }
    try {
      const rows = await native.history();
      setItems(rows);
      const chosen = rows.find(row => row.id === selected);
      if (chosen) setSheet({ item: chosen });
      setFailed(false);
    } catch {
      setFailed(true);
    } finally {
      setLoaded(true);
    }
  }, []);
  useEffect(() => {
    native
      .language()
      .then(value => {
        if (value === 'es-419' || value === 'en-US') setLocale(value);
      })
      .catch(() => {})
      .finally(refresh);
    const status = () => {
      if (Platform.OS !== 'android') return;
      native
        .notificationAccess()
        .then(setAccess)
        .catch(() => setAccess(null));
      native
        .listenerConnected()
        .then(setConnected)
        .catch(() => setConnected(false));
    };
    status();
    const update = () => {
      status();
      refresh();
    };
    const changes = DeviceEventEmitter.addListener('AntinexChanged', update);
    const subscription = AppState.addEventListener('change', state => {
      if (state === 'active') update();
    });
    return () => {
      subscription.remove();
      changes.remove();
    };
  }, [refresh]);

  useEffect(() => {
    if (tab === 'home') return;
    const back = BackHandler.addEventListener('hardwareBackPress', () => {
      setTab('home');
      return true;
    });
    return () => back.remove();
  }, [tab]);

  const onSaved = (item: Check) => {
    setItems(previous =>
      [item, ...previous.filter(row => row.id !== item.id)].slice(0, 50),
    );
    setSheet({ item });
    AccessibilityInfo.announceForAccessibility(t[verdict(item.reason)]);
  };
  const history = {
    items,
    failed,
    inboxError,
    retry: refresh,
    onOpen: (item: Check) => setSheet({ item }),
  };
  const compact = width / fontScale < 270;

  return (
    <SafeAreaProvider>
      <Language.Provider value={locale}>
        <AssistantProvider>
          <StatusBar barStyle="light-content" />
          <SafeAreaView style={styles.safe} accessibilityLanguage={locale}>
            <View style={styles.header}>
              <View style={s.row}>
                <Icon name="layers" size={20} tint="#bad7fa" />
                <Text testID="h0-runtime-ready" style={styles.brand}>
                  Antinex
                </Text>
              </View>
              <View style={s.row}>
                <Icon name="smartphone" size={15} tint={color.muted} />
                {!compact && <Text style={s.small}>{t.device}</Text>}
              </View>
            </View>
            {!loaded ? (
              <View style={[s.fill, s.touch]}>
                <ActivityIndicator color={color.blue} />
              </View>
            ) : (
              <>
                {tab === 'vault' ? (
                  <Vault />
                ) : (
                  <ScrollView
                    key={tab}
                    automaticallyAdjustKeyboardInsets
                    keyboardShouldPersistTaps="handled"
                    style={styles.page}
                    contentContainerStyle={[
                      s.body,
                      tab === 'home' && styles.dashboard,
                    ]}
                  >
                    {tab === 'home' && (
                      <Dashboard
                        {...history}
                        openVault={() => setTab('vault')}
                        access={access}
                        connected={connected}
                      />
                    )}

                    {tab === 'history' && <History {...history} />}
                    {tab === 'settings' && (
                      <Settings change={setLocale} access={access} />
                    )}
                  </ScrollView>
                )}
                {tab === 'home' && (
                  <View style={styles.cta}>
                    <Action
                      title={t.verify}
                      icon="scan-line"
                      testID="verify"
                      onPress={() => setSheet({ item: null })}
                    />
                  </View>
                )}
                <View style={styles.bar} accessibilityRole="tablist">
                  {(Object.keys(tabs) as Tab[]).map(key => {
                    const selected = key === tab;
                    const tint = selected ? color.blue : color.muted;
                    return (
                      <Pressable
                        key={key}
                        onPress={() => setTab(key)}
                        accessibilityRole="tab"
                        accessibilityLabel={t[key]}
                        accessibilityState={{ selected }}
                        testID={'tab-' + key}
                        style={({ pressed }) => [
                          styles.tab,
                          pressed && s.pressed,
                        ]}
                      >
                        <Icon name={tabs[key]} size={23} tint={tint} />
                        <Text
                          maxFontSizeMultiplier={width < 360 ? 1.25 : 1.5}
                          style={[
                            styles.tabText,
                            { color: tint },
                            selected && s.strong,
                          ]}
                        >
                          {t[key]}
                        </Text>
                      </Pressable>
                    );
                  })}
                </View>
              </>
            )}
            {sheet && (
              <Verification
                item={sheet.item}
                reduced={reduced}
                onSaved={onSaved}
                onClose={() => setSheet(null)}
              />
            )}
          </SafeAreaView>
        </AssistantProvider>
      </Language.Provider>
    </SafeAreaProvider>
  );
}
const styles = StyleSheet.create({
  safe: { flex: 1, backgroundColor: color.bar },
  header: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingVertical: 10,
    paddingHorizontal: 18,
    minHeight: 52,
    borderBottomWidth: 1,
    borderColor: color.line,
  },
  brand: {
    fontSize: 20,
    fontWeight: '800',
    letterSpacing: -0.6,
    color: color.ink,
  },
  dashboard: { gap: 10, paddingBottom: 12 },
  page: {
    flex: 1,
    backgroundColor: color.bg,
    backgroundImage:
      'linear-gradient(180deg, #1c2a37 0%, #121b25 38%, #101720 100%)',
  },
  cta: {
    width: '100%',
    maxWidth: 580,
    alignSelf: 'center',
    paddingHorizontal: 16,
    paddingVertical: 10,
  },
  bar: {
    flexDirection: 'row',
    alignSelf: 'center',
    width: '100%',
    maxWidth: 580,
    borderTopWidth: StyleSheet.hairlineWidth,
    borderColor: color.line,
  },
  tab: {
    flex: 1,
    minHeight: 60,
    alignItems: 'center',
    justifyContent: 'center',
    gap: 4,
    paddingVertical: 7,
  },
  tabText: { fontSize: 12, textAlign: 'center' },
});
