import React, {
  useCallback,
  useContext,
  useEffect,
  useRef,
  useState,
} from 'react';
import {
  Alert,
  AppState,
  BackHandler,
  Keyboard,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';
import { Language, useCopy } from '../../i18n';
import native from '../../native/NativeVault';
import { Action, color, Icon, s } from '../../ui/base';
import { decode, steps, type Contents, type Entry, type Kind } from './schema';

type Session = { token: string; data: Contents };
type Page = { kind: Kind; index?: number; imported?: string; edit?: boolean };
const duration = 5 * 60 * 1000;
const errorKey = {
  E_CANCEL: 'cancelled',
  E_SETUP: 'setup',
  E_KEY: 'lost',
  E_FILE: 'fileError',
  E_FORMAT: 'invalid',
  E_LOCKED: 'expired',
  E_WRITE: 'writeError',
  E_SIZE: 'tooLarge',
} as const;
type ErrorKey = (typeof errorKey)[keyof typeof errorKey] | 'accessError';

function Button({
  title,
  onPress,
  id,
  disabled = false,
  danger = false,
}: {
  title: string;
  onPress: () => void;
  id: string;
  disabled?: boolean;
  danger?: boolean;
}) {
  return (
    <Pressable
      testID={id}
      accessibilityRole="button"
      disabled={disabled}
      style={({ pressed }) => [
        s.touch,
        styles.button,
        (pressed || disabled) && s.pressed,
      ]}
      onPress={onPress}
    >
      <Text style={[s.link, danger && s.error]}>{title}</Text>
    </Pressable>
  );
}

function Message({ error }: { error: ErrorKey | null }) {
  const t = useCopy().safe;
  return error ? (
    <Text
      accessibilityLiveRegion="polite"
      accessibilityRole="alert"
      style={s.error}
      testID="vault-error"
    >
      {t[error]}
    </Text>
  ) : null;
}

function Locked({
  open,
  busy,
  error,
}: {
  open: (file: boolean) => void;
  busy: boolean;
  error: ErrorKey | null;
}) {
  const copy = useCopy();
  const t = copy.safe;
  return (
    <>
      <Text accessibilityRole="header" style={s.title}>
        {copy.vaultTitle}
      </Text>
      <View style={[s.row, styles.silver]}>
        <Icon name="vault" size={42} tint={color.steel} />
        <View style={s.fill}>
          <Text style={[s.heading, styles.ink]}>{t.locked}</Text>
          <Text style={[s.small, styles.ink]}>{t.shortcut}</Text>
        </View>
      </View>
      <Text style={s.note}>{t.intro}</Text>
      <Message error={error} />
      <Action
        title={busy ? t.working : t.unlock}
        disabled={busy}
        icon="lock-keyhole"
        testID="vault-unlock"
        onPress={() => open(false)}
      />
      <Text style={s.small}>{t.limits}</Text>
      <View style={s.group}>
        <Button
          id="vault-import"
          disabled={busy}
          title={t.importFile}
          onPress={() => open(true)}
        />
        <Text style={s.note}>{t.importHint}</Text>
      </View>
      <Text style={s.small}>{t.loss}</Text>
    </>
  );
}

function Overview({
  data,
  go,
  save,
  busy,
  error,
}: {
  data: Contents;
  go: (p: Page) => void;
  save: (data: Contents) => void;
  busy: boolean;
  error: ErrorKey | null;
}) {
  const t = useCopy().safe;
  const groups = ['contact', 'document', 'word', 'incident'] as const;
  const locale = useContext(Language);
  return (
    <>
      <Text style={s.small}>{t.limits}</Text>
      <View style={s.group}>
        <Text accessibilityRole="header" style={s.heading}>
          {t.records}
        </Text>
        {groups.map(kind => {
          const count = data.entries.filter(e => e.kind === kind).length;
          const meta =
            kind === 'word' ? (count ? t.saved : t.empty) : String(count);
          return (
            <Pressable
              key={kind}
              testID={'vault-' + kind}
              accessibilityRole="button"
              disabled={busy}
              style={({ pressed }) => [
                s.row,
                s.touch,
                s.line,
                pressed && s.pressed,
              ]}
              onPress={() => go({ kind })}
            >
              <Text style={[s.label, s.fill]}>
                {kind === 'incident' ? t.journal : t[kind]}
              </Text>
              <Text style={s.small}>{meta}</Text>
              <Icon name="chevron-right" size={17} />
            </Pressable>
          );
        })}
      </View>
      <View style={s.group}>
        <View style={s.row}>
          <Text accessibilityRole="header" style={[s.heading, s.fill]}>
            {t.plan}
          </Text>
          <Text testID="plan-count" style={s.small}>
            {data.done.length}/{steps.length} {t.progress}
          </Text>
        </View>
        <Message error={error} />
        {steps.map(step => {
          const checked = data.done.includes(step);
          const done = checked
            ? data.done.filter(x => x !== step)
            : [...data.done, step];
          return (
            <Pressable
              key={step}
              accessibilityLanguage={locale}
              accessibilityRole="checkbox"
              accessibilityState={{ checked, disabled: busy }}
              disabled={busy}
              testID={'task-' + step}
              onPress={() => save({ ...data, done })}
              style={({ pressed }) => [
                s.row,
                s.touch,
                s.line,
                styles.task,
                pressed && s.pressed,
              ]}
            >
              <View style={[styles.box, checked && styles.selected]}>
                {checked && <Icon name="check" size={17} tint={color.ink} />}
              </View>
              <Text style={[s.label, s.fill]}>{t.tasks[step]}</Text>
            </Pressable>
          );
        })}
      </View>
    </>
  );
}

type SectionProps = {
  page: Page;
  data: Contents;
  go: (p: Page | null) => void;
  busy: boolean;
  save: (d: Contents) => void;
  error: ErrorKey | null;
};
function Section({ page, data, go, busy, save, error }: SectionProps) {
  const t = useCopy().safe;
  const locale = useContext(Language);
  const { kind, index, edit, imported } = page;
  const existing = index === undefined ? undefined : data.entries[index];
  const [title, setTitle] = useState(existing?.title ?? '');
  const [body, setBody] = useState(existing?.body ?? imported ?? '');
  const [visible, setVisible] = useState(false);
  const word = kind === 'word';
  const contact = kind === 'contact';
  const list = data.entries
    .map((entry, i) => ({ entry, i }))
    .filter(({ entry }) => entry.kind === kind);
  const titleLabel = contact ? t.name : t.label;
  const bodyLabel = word
    ? t.phrase
    : contact
    ? t.phone
    : kind === 'document'
    ? t.content
    : t.details;
  const date = (entry: Entry) => new Date(entry.created).toLocaleString(locale);
  const cancel = () => go({ kind });
  function commit() {
    const item = {
      kind,
      title: title.trim(),
      body: body.trim(),
      created: existing?.created ?? Date.now(),
    };
    const entries = data.entries.slice();
    if (index === undefined) entries.unshift(item);
    else entries[index] = item;
    save({ ...data, entries });
  }
  function remove() {
    Alert.alert(t.removeAsk, undefined, [
      { text: t.cancel, style: 'cancel' },
      {
        text: t.remove,
        style: 'destructive',
        onPress: () =>
          save({
            ...data,
            entries: data.entries.filter((_, i) => i !== index),
          }),
      },
    ]);
  }
  const common = {
    autoComplete: 'off' as const,
    autoCorrect: false,
    spellCheck: false,
    importantForAutofill: 'no' as const,
    keyboardAppearance: 'dark' as const,
    editable: !busy,
  };
  if (edit)
    return (
      <>
        <Text accessibilityRole="header" style={s.heading}>
          {existing ? t.edit[kind] : t.add[kind]}
        </Text>
        {!word && (
          <>
            <Text style={s.label}>{titleLabel}</Text>
            <TextInput
              {...common}
              accessibilityLabel={titleLabel}
              testID="entry-title"
              style={styles.field}
              maxLength={100}
              value={title}
              onChangeText={setTitle}
            />
          </>
        )}
        <Text style={s.label}>{bodyLabel}</Text>
        <TextInput
          {...common}
          testID="entry-body"
          accessibilityLabel={bodyLabel}
          value={body}
          secureTextEntry={word && !visible}
          multiline={!word && !contact}
          autoCapitalize="none"
          keyboardType={contact ? 'phone-pad' : 'default'}
          maxLength={word ? 120 : contact ? 80 : 65536}
          style={[styles.field, !word && !contact && styles.long]}
          onChangeText={setBody}
        />
        {word && (
          <Button
            title={visible ? t.hide : t.show}
            id="toggle-word"
            onPress={() => setVisible(!visible)}
          />
        )}
        <Message error={error} />
        <Action
          title={t.save}
          testID="entry-save"
          onPress={commit}
          disabled={busy || !body.trim() || (!word && !title.trim())}
        />
        <Button
          id="entry-cancel"
          title={t.cancel}
          disabled={busy}
          onPress={cancel}
        />
      </>
    );
  if (existing)
    return (
      <>
        <Text accessibilityRole="header" style={s.heading}>
          {word ? t.word : existing.title}
        </Text>
        {kind === 'incident' && <Text style={s.small}>{date(existing)}</Text>}
        <View style={s.group}>
          {(!word || visible) && (
            <Text testID="entry-detail" style={s.label}>
              {existing.body}
            </Text>
          )}
          {word && (
            <Button
              title={visible ? t.hide : t.show}
              id="toggle-word"
              onPress={() => setVisible(!visible)}
            />
          )}
        </View>
        {word && <Text style={s.note}>{t.wordHelp}</Text>}
        <Message error={error} />
        <Button
          id="entry-edit"
          title={t.editItem}
          disabled={busy}
          onPress={() => go({ ...page, edit: true })}
        />
        <Button
          id="entry-delete"
          title={t.remove}
          disabled={busy}
          danger
          onPress={remove}
        />
      </>
    );
  return (
    <>
      <Text accessibilityRole="header" style={s.heading}>
        {kind === 'incident' ? t.journal : t[kind]}
      </Text>
      {word && <Text style={s.note}>{t.wordHelp}</Text>}
      {kind === 'incident' && !list.length && (
        <Text style={s.note}>{t.noEntries}</Text>
      )}
      {(!word || !list.length) && (
        <Action
          title={t.add[kind]}
          testID="entry-add"
          onPress={() => go({ kind, edit: true })}
        />
      )}
      {list.length > 0 && (
        <View style={s.group}>
          {list.map(({ entry, i }, n) => (
            <Pressable
              key={i}
              testID={'entry-' + n}
              accessibilityRole="button"
              onPress={() => go({ kind, index: i })}
              style={({ pressed }) => [
                s.row,
                s.touch,
                n > 0 && s.line,
                pressed && s.pressed,
              ]}
            >
              <View style={s.fill}>
                <Text style={s.label}>{word ? t.word : entry.title}</Text>
                {kind === 'incident' && (
                  <Text style={s.small}>{date(entry)}</Text>
                )}
                {contact && <Text style={s.note}>{entry.body}</Text>}
              </View>
              <Icon name="chevron-right" size={18} />
            </Pressable>
          ))}
        </View>
      )}
    </>
  );
}

export function Vault() {
  const copy = useCopy();
  const t = copy.safe;
  const [session, setSession] = useState<Session | null>(null);
  const [page, setPage] = useState<Page | null>(null);
  const [error, setError] = useState<ErrorKey | null>(null);
  const [busy, setBusy] = useState(false);
  const generation = useRef(0);
  const pending = useRef(false);
  const unlocked = useRef(false);
  const scroll = useRef<React.ComponentRef<typeof ScrollView>>(null);
  const go = useCallback((next: Page | null) => {
    Keyboard.dismiss();
    setError(null);
    setPage(next);
    scroll.current?.scrollTo({ y: 0, animated: false });
  }, []);
  const clear = useCallback(() => {
    generation.current++;
    unlocked.current = false;
    pending.current = false;
    native.lock().catch(() => {});
  }, []);
  const lock = useCallback(
    (expired = false) => {
      clear();
      setSession(null);
      setBusy(false);
      go(null);
      if (expired) setError('expired');
    },
    [clear, go],
  );
  useEffect(() => {
    const listener = AppState.addEventListener('change', state => {
      if (state === 'background' && unlocked.current) lock();
    });
    return () => {
      listener.remove();
      clear();
    };
  }, [clear, lock]);
  const token = session?.token;
  useEffect(() => {
    if (!token) return;
    const timer = setTimeout(() => lock(true), duration);
    return () => clearTimeout(timer);
  }, [token, lock]);
  const back = useCallback(() => {
    if (!page || busy) return;
    go(page.index !== undefined || page.edit ? { kind: page.kind } : null);
  }, [page, go, busy]);
  useEffect(() => {
    if (!page) return;
    const handler = BackHandler.addEventListener('hardwareBackPress', () => {
      back();
      return true;
    });
    return () => handler.remove();
  }, [page, back]);
  async function run(operation: (current: () => boolean) => Promise<void>) {
    if (pending.current) return;
    pending.current = true;
    const start = generation.current;
    const current = () => generation.current === start;
    setBusy(true);
    setError(null);
    try {
      await operation(current);
    } catch (e) {
      if (!current()) return;
      const code = (e as { code?: keyof typeof errorKey })?.code;
      if (code === 'E_LOCKED') {
        lock(true);
        return;
      }
      if (!unlocked.current) native.lock().catch(() => {});
      setError(code && errorKey[code] ? errorKey[code] : 'accessError');
    } finally {
      if (current()) {
        pending.current = false;
        setBusy(false);
      }
    }
  }
  function open(file: boolean) {
    run(async current => {
      const imported = file ? await native.pickText() : undefined;
      if (!current()) return;
      const result = await native.unlock(t.reason);
      if (!current()) return;
      if (AppState.currentState === 'background') {
        lock();
        return;
      }
      let data: Contents;
      try {
        data = decode(result.payload);
      } catch {
        throw Object.assign(new Error(), { code: 'E_FORMAT' });
      }
      unlocked.current = true;
      setSession({ token: result.token, data });
      go(imported ? { kind: 'document', edit: true, imported } : null);
    });
  }
  function save(data: Contents) {
    if (!session) return;
    run(async current => {
      const payload = JSON.stringify(data);
      if (payload.length > 1048576)
        throw Object.assign(new Error(), { code: 'E_SIZE' });
      await native.save(session.token, payload);
      if (!current()) return;
      setSession({ ...session, data });
      if (page) go({ kind: page.kind });
    });
  }
  return (
    <ScrollView
      ref={scroll}
      automaticallyAdjustKeyboardInsets
      keyboardShouldPersistTaps="handled"
      style={s.screen}
      contentContainerStyle={s.body}
    >
      {!session ? (
        <Locked open={open} busy={busy} error={error} />
      ) : (
        <>
          <View style={s.row}>
            {page ? (
              <View style={s.fill}>
                <Button
                  title={t.back}
                  id="vault-back"
                  onPress={back}
                  disabled={busy}
                />
              </View>
            ) : (
              <Text accessibilityRole="header" style={[s.title, s.fill]}>
                {copy.vault}
              </Text>
            )}
            <Pressable
              accessibilityRole="button"
              testID="vault-lock"
              style={[s.row, s.touch]}
              onPress={() => lock()}
            >
              <Icon name="lock-keyhole" size={18} />
              <Text style={s.link}>{t.lock}</Text>
            </Pressable>
          </View>
          {page ? (
            <Section
              key={JSON.stringify([page.kind, page.index, page.edit])}
              page={page}
              data={session.data}
              go={go}
              save={save}
              busy={busy}
              error={error}
            />
          ) : (
            <Overview
              data={session.data}
              go={go}
              save={save}
              busy={busy}
              error={error}
            />
          )}
        </>
      )}
    </ScrollView>
  );
}
const styles = StyleSheet.create({
  button: { alignItems: 'flex-start' },
  task: { paddingVertical: 10 },
  box: {
    width: 23,
    height: 23,
    borderRadius: 6,
    borderColor: color.muted,
    borderWidth: 1,
    alignItems: 'center',
    justifyContent: 'center',
  },
  selected: { backgroundColor: color.action, borderColor: color.blue },
  field: {
    minHeight: 52,
    padding: 13,
    color: color.ink,
    backgroundColor: color.surface,
    borderRadius: 12,
    borderColor: color.line,
    borderWidth: 1,
    fontSize: 17,
  },
  long: { minHeight: 150, maxHeight: 280, textAlignVertical: 'top' },
  silver: {
    padding: 18,
    borderRadius: 12,
    backgroundColor: '#c8d8e6',
    backgroundImage:
      'linear-gradient(110deg, #b3c0cc 0%, #dce8f2 56%, #aab9c6 100%)',
  },
  ink: { color: color.steel },
});
