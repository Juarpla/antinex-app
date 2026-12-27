export const steps = [
  'contact',
  'phrase',
  'documents',
  'power',
  'test',
] as const;
export type Task = (typeof steps)[number];
export type Kind = 'contact' | 'word' | 'document' | 'incident';
export type Entry = {
  kind: Kind;
  title: string;
  body: string;
  created: number;
};
export type Contents = { version: 2; entries: Entry[]; done: Task[] };

function valid(entry: Entry) {
  return (
    entry &&
    ['word', 'contact', 'document', 'incident'].includes(entry.kind) &&
    typeof entry.title === 'string' &&
    entry.title.length <= 100 &&
    (entry.kind === 'word' || entry.title.trim().length > 0) &&
    typeof entry.body === 'string' &&
    !!entry.body.trim() &&
    entry.body.length <= 65536 &&
    Number.isSafeInteger(entry.created) &&
    entry.created > 0 &&
    entry.created < 8640000000000000
  );
}

export function decode(payload: string): Contents {
  if (payload === '') return { version: 2, entries: [], done: [] };
  const value = JSON.parse(payload);
  // The initial records-only format predates checklist progress. Migrate in memory.
  if (value?.version === 1 && value.done === undefined) {
    value.version = 2;
    value.done = [];
  }
  if (
    value?.version !== 2 ||
    !Array.isArray(value.entries) ||
    !value.entries.every(valid) ||
    value.entries.filter((e: Entry) => e.kind === 'word').length > 1 ||
    !Array.isArray(value.done) ||
    !value.done.every((task: Task) => steps.includes(task)) ||
    new Set(value.done).size !== value.done.length
  )
    throw new Error('E_FORMAT');
  return value;
}
