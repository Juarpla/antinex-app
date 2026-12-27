import React from 'react';
import { Image, Pressable, StyleSheet, Text } from 'react-native';
import { icons } from './icons';

export const color = {
  bg: '#101720',
  surface: '#1a2734',
  bar: '#1b2835',
  ink: '#ecf4fc',
  muted: '#b1c3d6',
  line: '#34495e',
  blue: '#9cc5ff',
  action: '#2864bb',
  green: '#9bdbbf',
  amber: '#ffd0a4',
  steel: '#172838',
};

export type Glyph = keyof typeof icons;
export function Icon({
  name,
  size = 20,
  tint = color.blue,
}: {
  name: Glyph;
  size?: number;
  tint?: string;
}) {
  return (
    <Image
      accessible={false}
      source={icons[name]}
      style={{ width: size, height: size, tintColor: tint }}
    />
  );
}
export const s = StyleSheet.create({
  fill: { flex: 1 },
  screen: { flex: 1, backgroundColor: color.bg },
  body: {
    width: '100%',
    maxWidth: 580,
    alignSelf: 'center',
    padding: 16,
    gap: 14,
  },
  group: {
    padding: 14,
    gap: 8,
    backgroundColor: color.surface,
    borderColor: color.line,
    borderWidth: 1,
    borderRadius: 12,
  },
  row: { flexDirection: 'row', alignItems: 'center', gap: 10 },
  touch: { minHeight: 48, justifyContent: 'center' },
  line: { borderTopWidth: StyleSheet.hairlineWidth, borderColor: color.line },
  title: {
    fontSize: 27,
    letterSpacing: -0.7,
    fontWeight: '700',
    color: color.ink,
  },
  heading: { fontSize: 16, fontWeight: '700', color: color.ink },
  label: { fontSize: 15, color: color.ink },
  note: { fontSize: 15, lineHeight: 21, color: color.muted },
  small: { fontSize: 13, color: color.muted },
  strong: { fontWeight: '600' },
  pressed: { opacity: 0.68 },
  action: {
    minHeight: 50,
    backgroundColor: color.action,
    paddingVertical: 12,
    paddingHorizontal: 16,
    borderRadius: 12,
    justifyContent: 'center',
    alignItems: 'center',
    flexDirection: 'row',
    gap: 9,
  },
  actionText: {
    fontSize: 17,
    fontWeight: '700',
    color: '#ffffff',
    textAlign: 'center',
    flexShrink: 1,
  },
  error: { color: color.amber, fontSize: 15 },
  link: { color: color.blue, fontSize: 16, fontWeight: '600' },
  condensed: { paddingVertical: 9, paddingHorizontal: 12, gap: 4 },
});
export function Action({
  title,
  onPress,
  testID,
  disabled = false,
  icon,
}: {
  title: string;
  onPress: () => void;
  testID: string;
  disabled?: boolean;
  icon?: Glyph;
}) {
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityState={{ disabled }}
      testID={testID}
      onPress={onPress}
      disabled={disabled}
      style={({ pressed }) => [s.action, (pressed || disabled) && s.pressed]}
    >
      {icon && <Icon name={icon} tint="#ffffff" />}
      <Text style={s.actionText}>{title}</Text>
    </Pressable>
  );
}
