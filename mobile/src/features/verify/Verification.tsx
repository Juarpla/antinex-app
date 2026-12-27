import { Review } from '../review/Review';
import { Assistance } from '../assistant/Assistance';
import React, { useRef, useState } from 'react';
import {
  AccessibilityInfo,
  Keyboard,
  KeyboardAvoidingView,
  Modal,
  Platform,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';
import { SafeAreaProvider, SafeAreaView } from 'react-native-safe-area-context';
import { useCopy } from '../../i18n';
import native, { type Check } from '../../native/NativeLinkChecks';
import { Action, color, Icon, s } from '../../ui/base';
import { useResult } from '../history/History';

function Result({ item }: { item: Check }) {
  const t = useCopy();
  const result = useResult(item);
  return (
    <>
      <View
        style={styles.verdict}
        accessibilityRole="header"
        accessibilityLiveRegion="polite"
      >
        <Icon name={result.icon} size={44} tint={result.tint} />
        <Text
          testID="result-title"
          accessibilityRole="header"
          style={[s.title, styles.center, { color: result.tint }]}
        >
          {result.title}
        </Text>
        <Text style={s.label} testID="result-source">
          {result.source}
        </Text>
        <Text style={[s.small, styles.center]} testID="result-time">
          {result.time}
        </Text>
      </View>
      <View style={s.group}>
        <Text accessibilityRole="header" style={s.heading}>
          {item.reason.startsWith('audio') && item.reason !== 'audio'
            ? t.audio.layer + ' · ' + t.text.preview
            : item.reason.startsWith('text')
            ? t.text.layer + ' · ' + t.text.preview
            : t.rules}
        </Text>
        <Text testID="result-reason" style={s.note}>
          {result.reason}
        </Text>
      </View>
      <View style={s.group}>
        <Text accessibilityRole="header" style={s.heading}>
          {t.next}
        </Text>
        <Text style={s.note}>{result.next}</Text>
      </View>
      <Text style={[styles.center, s.small]}>
        {t.saved} · {item.version}
      </Text>
    </>
  );
}

function Form({
  onSaved,
  setBusy,
  busy,
}: {
  onSaved: (item: Check) => void;
  setBusy: (value: boolean) => void;
  busy: boolean;
}) {
  const t = useCopy();
  const [selected, setMode] = useState('link');
  const message = selected === 'message';
  const audio = selected === 'audio';
  const [value, setValue] = useState('');
  const label = message ? t.text.field : t.link;
  const [error, setError] = useState('');
  const [focused, setFocused] = useState(false);
  const pending = useRef(false);
  async function analyze() {
    if (pending.current || (!audio && !value.trim())) return;
    pending.current = true;
    Keyboard.dismiss();
    setBusy(true);
    setError('');
    try {
      const item = audio
        ? await native.pickAudio()
        : message
        ? await native.verifyText(value.trim())
        : await native.verify(value.trim());
      onSaved(item);
    } catch (e) {
      const code = (e as { code?: string }).code;
      if (code === 'E_CANCEL') return;
      const feedback =
        code === 'E_FILE'
          ? t.audio.error
          : code === 'E_TEXT'
          ? t.text.invalid
          : code === 'E_LINK'
          ? t.invalid
          : t.error;
      setError(feedback);
      AccessibilityInfo.announceForAccessibility(feedback);
    } finally {
      pending.current = false;
      setBusy(false);
    }
  }
  return (
    <>
      <View style={styles.modes} accessibilityRole="radiogroup">
        {['link', 'message', 'audio'].map(mode => (
          <Pressable
            key={String(mode)}
            testID={'mode-' + mode}
            accessibilityRole="radio"
            accessibilityState={{ checked: mode === selected, disabled: busy }}
            disabled={busy}
            onPress={() => {
              Keyboard.dismiss();
              setMode(mode);
              setError('');
            }}
            style={({ pressed }) => [
              s.fill,
              s.touch,
              styles.mode,
              mode === selected && styles.chosen,
              pressed && s.pressed,
            ]}
          >
            <Text
              style={[s.label, styles.center, mode === selected && s.strong]}
            >
              {mode === 'audio'
                ? t.audio.mode
                : mode === 'message'
                ? t.text.mode
                : t.link}
            </Text>
          </Pressable>
        ))}
      </View>
      {audio ? (
        <>
          <Text style={s.note}>{t.audio.hint}</Text>
          <Text style={s.small}>{t.audio.formats}</Text>
          {!!error && (
            <Text
              style={s.error}
              accessibilityRole="alert"
              testID="audio-error"
            >
              {error}
            </Text>
          )}
          <Action
            title={busy ? t.checking : t.audio.pick}
            testID="pick-audio"
            icon="audio-lines"
            onPress={analyze}
            disabled={busy}
          />
        </>
      ) : (
        <>
          <Text style={s.note}>{message ? t.text.hint : t.hint}</Text>
          <View style={styles.field}>
            <Text style={s.heading}>{label}</Text>
            <TextInput
              testID={message ? 'message-input' : 'link-input'}
              accessibilityLabel={label}
              multiline={message}
              autoCapitalize="none"
              autoCorrect={false}
              autoComplete="off"
              importantForAutofill="no"
              keyboardType={message ? 'default' : 'url'}
              keyboardAppearance="dark"
              spellCheck={false}
              returnKeyType={message ? 'default' : 'go'}
              onSubmitEditing={message ? undefined : analyze}
              onFocus={() => setFocused(true)}
              onBlur={() => setFocused(false)}
              placeholder={message ? t.text.placeholder : 'https://example.org'}
              placeholderTextColor={color.muted}
              style={[
                styles.input,
                message && styles.longInput,
                focused && styles.focus,
                !!error && styles.invalid,
              ]}
              value={value}
              editable={!busy}
              onChangeText={text => {
                setValue(text);
                setError('');
              }}
            />
            {!!error && (
              <Text
                style={s.error}
                accessibilityRole="alert"
                testID="link-error"
              >
                {error}
              </Text>
            )}
          </View>
          <Action
            title={busy ? t.checking : message ? t.text.analyze : t.analyze}
            testID="analyze"
            icon="scan-line"
            onPress={analyze}
            disabled={busy || !value.trim()}
          />
        </>
      )}
      <Text style={s.small}>{t.retained}</Text>
    </>
  );
}

type Props = {
  reduced: boolean;
  item: Check | null;
  onClose: () => void;
  onSaved: (item: Check) => void;
};
export function Verification({ item, onClose, onSaved, reduced }: Props) {
  const t = useCopy();
  const [busy, setBusy] = useState(false);
  const scroll = useRef<React.ComponentRef<typeof ScrollView>>(null);
  const close = () => {
    if (!busy) onClose();
  };
  return (
    <Modal
      visible
      animationType={reduced ? 'none' : 'slide'}
      presentationStyle="pageSheet"
      onRequestClose={close}
    >
      <SafeAreaProvider>
        <SafeAreaView style={s.screen}>
          <KeyboardAvoidingView
            behavior={Platform.OS === 'ios' ? 'padding' : undefined}
            style={s.fill}
          >
            <ScrollView
              ref={scroll}
              keyboardShouldPersistTaps="handled"
              contentContainerStyle={s.body}
              key={item?.id ?? 'form'}
            >
              <View style={s.row}>
                <Text style={[s.title, s.fill]} accessibilityRole="header">
                  {item
                    ? item.reason.startsWith('text')
                      ? t.text.result
                      : item.reason.startsWith('audio')
                      ? t.models
                      : item.source === 'share'
                      ? t.sharedTitle
                      : t.title
                    : t.formTitle}
                </Text>
                <Pressable
                  style={({ pressed }) => [styles.close, pressed && s.pressed]}
                  disabled={busy}
                  testID="close"
                  accessibilityLabel={t.close}
                  accessibilityRole="button"
                  onPress={close}
                >
                  <Icon name="x" size={24} tint={color.ink} />
                </Pressable>
              </View>
              {item ? (
                <React.Fragment key={item.id}>
                  <Result item={item} />
                  <Assistance
                    reason={item.reason}
                    onAnswer={() =>
                      scroll.current?.scrollToEnd({ animated: !reduced })
                    }
                  />
                  <Review
                    reason={item.reason}
                    onExpand={() =>
                      scroll.current?.scrollToEnd({ animated: !reduced })
                    }
                  />
                </React.Fragment>
              ) : (
                <Form onSaved={onSaved} busy={busy} setBusy={setBusy} />
              )}
            </ScrollView>
          </KeyboardAvoidingView>
        </SafeAreaView>
      </SafeAreaProvider>
    </Modal>
  );
}
const styles = StyleSheet.create({
  modes: {
    flexDirection: 'row',
    padding: 3,
    backgroundColor: color.surface,
    borderRadius: 12,
  },
  mode: { borderRadius: 9, paddingHorizontal: 6, paddingVertical: 8 },
  chosen: { backgroundColor: color.action },
  longInput: { minHeight: 116, maxHeight: 200, textAlignVertical: 'top' },
  field: { gap: 8 },
  center: { textAlign: 'center' },
  verdict: { alignItems: 'center', gap: 10, paddingVertical: 20 },
  close: {
    width: 48,
    minHeight: 48,
    justifyContent: 'center',
    alignItems: 'center',
  },
  input: {
    minHeight: 54,
    backgroundColor: color.surface,
    borderRadius: 12,
    borderWidth: 1,
    borderColor: color.line,
    padding: 14,
    fontSize: 17,
    color: color.ink,
  },
  focus: { borderColor: color.blue },
  invalid: { borderColor: color.amber },
});
