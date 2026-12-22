export interface TopicFloorEntry {
  topicId: number;
  floor: number;
  updatedAt: number;
}

const MAX_TRACKED_TOPICS: number = 400;

export function parseTopicFloorMap(rawJson: string): Map<number, TopicFloorEntry> {
  const map = new Map<number, TopicFloorEntry>();
  if (rawJson.trim().length === 0) {
    return map;
  }
  try {
    const parsed = JSON.parse(rawJson) as Object;
    if (!Array.isArray(parsed)) {
      return map;
    }
    const arr = parsed as Object[];
    for (let i = 0; i < arr.length; i++) {
      const item = arr[i];
      if (item !== null && typeof item === 'object' && !Array.isArray(item)) {
        const rec = item as Record<string, Object>;
        const tid = Number(rec['topicId']);
        const fl = Number(rec['floor']);
        const ts = Number(rec['updatedAt']);
        if (!isNaN(tid) && tid > 0 && !isNaN(fl) && fl >= 1) {
          map.set(Math.floor(tid), {
            topicId: Math.floor(tid),
            floor: Math.floor(fl),
            updatedAt: !isNaN(ts) && ts > 0 ? Math.floor(ts) : 0
          });
        }
      }
    }
  } catch (_) {
    // Ignore corrupted cache
  }
  return map;
}

export function upsertTopicFloor(
  map: Map<number, TopicFloorEntry>,
  topicId: number,
  floor: number,
  nowMs: number = Date.now()
): boolean {
  const tid = Math.floor(topicId);
  const fl = Math.floor(floor);
  if (isNaN(tid) || tid <= 0 || isNaN(fl) || fl < 1) {
    return false;
  }
  const existing = map.get(tid);
  if (existing && existing.floor === fl && nowMs - existing.updatedAt < 5000) {
    return false;
  }
  map.set(tid, {
    topicId: tid,
    floor: fl,
    updatedAt: nowMs
  });
  if (map.size > MAX_TRACKED_TOPICS) {
    const entries: TopicFloorEntry[] = [];
    map.forEach((v: TopicFloorEntry) => {
      entries.push(v);
    });
    entries.sort((a: TopicFloorEntry, b: TopicFloorEntry): number => b.updatedAt - a.updatedAt);
    map.clear();
    const limit = Math.min(entries.length, MAX_TRACKED_TOPICS);
    for (let i = 0; i < limit; i++) {
      map.set(entries[i].topicId, entries[i]);
    }
  }
  return true;
}

export function serializeTopicFloorMap(map: Map<number, TopicFloorEntry>): string {
  const entries: TopicFloorEntry[] = [];
  map.forEach((v: TopicFloorEntry) => {
    entries.push(v);
  });
  entries.sort((a: TopicFloorEntry, b: TopicFloorEntry): number => b.updatedAt - a.updatedAt);
  return JSON.stringify(entries.slice(0, MAX_TRACKED_TOPICS));
}

export function resolveResumeFloor(savedLocalFloor: number, serverLastReadFloor: number): number {
  if (savedLocalFloor >= 1) {
    return Math.floor(savedLocalFloor);
  }
  if (serverLastReadFloor >= 1) {
    return Math.floor(serverLastReadFloor);
  }
  return 1;
}
