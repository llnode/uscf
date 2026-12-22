export const USCF_CDN_BASE: string = 'https://www-cdn.uscardforum.com';
export const USCF_ASSET_CDN_BASE: string = 'https://asset-cdn.uscardforum.com';

export interface DiscourseEmoji {
  name: string;
  url: string;
  group: string;
  label: string;
  custom: boolean;
  animated: boolean;
}

export interface EmojiGroup {
  id: string;
  title: string;
  emojis: DiscourseEmoji[];
}

export interface EmojiCatalogData {
  customEmojis: DiscourseEmoji[];
  groups: EmojiGroup[];
  urlByName: Map<string, string>;
}

// Exact 34 official Discourse reactions enabled on www.uscardforum.com (live verified via /t/{id}.json valid_reactions)
export const DEFAULT_VALID_REACTIONS: string[] = [
  'heart',
  'yaoming',
  'troll',
  'doge',
  '666',
  'wulian',
  'chigua',
  'liekai',
  'jiucai',
  'guile',
  'distorted_face',
  'joy',
  'laughing',
  'cry',
  'jingya',
  'xieyan',
  'yanjing',
  'yizhiyan',
  'angry',
  'hugs',
  'scream',
  'thinking',
  'sweat_smile',
  'partying_face',
  'pray',
  'rocket',
  'fire',
  'see_no_evil',
  'ox',
  'clown_face',
  'candle',
  'broken_heart',
  'monkey',
  'new_moon_with_face'
];

// Official custom stickers/emojis from www.uscardforum.com /emojis.json ("default" group)
export const BUILTIN_CUSTOM_EMOJIS: DiscourseEmoji[] = [
  {
    name: 'yaoming',
    url: `${USCF_ASSET_CDN_BASE}/original/3X/2/0/20854a782c784b51b8d7cf43a4b8075bbe4b9664.png?v=16`,
    group: 'default',
    label: '姚明',
    custom: true,
    animated: false
  },
  {
    name: 'troll',
    url: `${USCF_ASSET_CDN_BASE}/original/3X/6/5/653d1160ef6bcf94dbd05622698d3283e4c7be36.png?v=16`,
    group: 'default',
    label: '滑稽',
    custom: true,
    animated: false
  },
  {
    name: 'doge',
    url: `${USCF_ASSET_CDN_BASE}/original/2X/2/26d7974e0f8da4d59286e3ff5a98ba9c66a82038.png?v=16`,
    group: 'default',
    label: '狗头',
    custom: true,
    animated: false
  },
  {
    name: '666',
    url: `${USCF_ASSET_CDN_BASE}/original/2X/b/b0e259b1e104d572479889f15535dca8654a571a.png?v=16`,
    group: 'default',
    label: '666',
    custom: true,
    animated: false
  },
  {
    name: 'wulian',
    url: `${USCF_ASSET_CDN_BASE}/original/2X/3/3b1cae741aacdc141227202d44ddece7bf819f05.png?v=16`,
    group: 'default',
    label: '捂脸',
    custom: true,
    animated: false
  },
  {
    name: 'chigua',
    url: `${USCF_ASSET_CDN_BASE}/original/2X/8/804217f0a7d6877926a6c02fbf53a9c1b6ae5a67.png?v=16`,
    group: 'default',
    label: '吃瓜',
    custom: true,
    animated: false
  },
  {
    name: 'liekai',
    url: `${USCF_ASSET_CDN_BASE}/original/2X/6/65439a75f69c5f473796e48ddd052987afe28217.png?v=16`,
    group: 'default',
    label: '裂开',
    custom: true,
    animated: false
  },
  {
    name: 'jiucai',
    url: `${USCF_ASSET_CDN_BASE}/original/2X/a/ad8dc3db5cb7c0876ed99a359981968ed319b31e.png?v=16`,
    group: 'default',
    label: '韭菜',
    custom: true,
    animated: false
  },
  {
    name: 'guile',
    url: `${USCF_ASSET_CDN_BASE}/original/2X/2/2cc1fcf1ff88fd67fe7b4a7db0121005e01a831c.png?v=16`,
    group: 'default',
    label: '跪了',
    custom: true,
    animated: false
  },
  {
    name: 'cry',
    url: `${USCF_ASSET_CDN_BASE}/original/2X/7/7bb658c5aabe303f64d701b738dd5a696b04b01c.png?v=16`,
    group: 'default',
    label: '泪目',
    custom: true,
    animated: false
  },
  {
    name: 'jingya',
    url: `${USCF_ASSET_CDN_BASE}/original/2X/a/ad00e1da1e8c0ad53a32bd5addf46368f275be78.png?v=16`,
    group: 'default',
    label: '惊讶',
    custom: true,
    animated: false
  },
  {
    name: 'xieyan',
    url: `${USCF_ASSET_CDN_BASE}/original/2X/b/bf07390cae10481795b2556ad83b6d69c7a242e3.png?v=16`,
    group: 'default',
    label: '斜眼',
    custom: true,
    animated: false
  },
  {
    name: 'yanjing',
    url: `${USCF_ASSET_CDN_BASE}/original/2X/2/28fd89e729c992317b56a381e0a863a7f25b8e6d.png?v=16`,
    group: 'default',
    label: '眼镜',
    custom: true,
    animated: false
  },
  {
    name: 'yizhiyan',
    url: `${USCF_ASSET_CDN_BASE}/original/2X/8/8ce9e3a93cfed754c1d660a06af3a28b41a9d4b4.png?v=16`,
    group: 'default',
    label: '一只眼',
    custom: true,
    animated: false
  },
  {
    name: 'mobaidalao',
    url: `${USCF_ASSET_CDN_BASE}/original/3X/0/7/07761cc344dcfae09bc73f8805cae1e90600fdf8.gif?v=16`,
    group: 'default',
    label: '膜拜大佬',
    custom: true,
    animated: true
  },
  {
    name: 'emm',
    url: `${USCF_ASSET_CDN_BASE}/original/4X/b/d/c/bdc0eee0c012fc9b3409a07ce19528d3ce6e7af8.png?v=16`,
    group: 'default',
    label: 'emm',
    custom: true,
    animated: false
  }
];

const REACTION_LABEL_MAP: Record<string, string> = {
  'heart': '喜欢',
  'yaoming': '姚明',
  'troll': '滑稽',
  'doge': '狗头',
  '666': '666',
  'wulian': '捂脸',
  'chigua': '吃瓜',
  'liekai': '裂开',
  'jiucai': '韭菜',
  'guile': '跪了',
  'distorted_face': '扭曲',
  'joy': '笑哭',
  'laughing': '大笑',
  'cry': '泪目',
  'jingya': '惊讶',
  'xieyan': '斜眼',
  'yanjing': '眼镜',
  'yizhiyan': '一只眼',
  'angry': '生气',
  'hugs': '抱抱',
  'scream': '震惊',
  'thinking': '思考',
  'sweat_smile': '汗颜',
  'partying_face': '庆祝',
  'pray': '感谢',
  'rocket': '起飞',
  'fire': '火了',
  'see_no_evil': '不忍看',
  'ox': '牛',
  'clown_face': '小丑',
  'candle': '点蜡',
  'broken_heart': '心碎',
  'monkey': '猴',
  'new_moon_with_face': '黑脸',
  'mobaidalao': '膜拜大佬',
  'emm': 'emm'
};

const GROUP_DISPLAY_ORDER: string[] = [
  'default',
  'smileys_&_emotion',
  'people_&_body',
  'animals_&_nature',
  'food_&_drink',
  'travel_&_places',
  'activities',
  'objects',
  'symbols'
];

const GROUP_TITLE_MAP: Record<string, string> = {
  'default': '泥潭专属',
  'reactions': '常用回应',
  'smileys_&_emotion': '表情',
  'people_&_body': '手势',
  'animals_&_nature': '动物',
  'food_&_drink': '美食',
  'travel_&_places': '旅行',
  'activities': '活动',
  'objects': '物品',
  'symbols': '符号',
  'flags': '旗帜'
};

const BUILTIN_URL_MAP: Map<string, string> = (() => {
  const m = new Map<string, string>();
  for (let i = 0; i < BUILTIN_CUSTOM_EMOJIS.length; i++) {
    m.set(BUILTIN_CUSTOM_EMOJIS[i].name.toLowerCase(), BUILTIN_CUSTOM_EMOJIS[i].url);
  }
  return m;
})();

export function getEmojiDisplayLabel(name: string): string {
  const clean = cleanEmojiShortcode(name);
  const hit = REACTION_LABEL_MAP[clean];
  return hit !== undefined ? hit : clean;
}

export function cleanEmojiShortcode(raw: string): string {
  return raw.trim().replace(/^:+|:+$/g, '').toLowerCase();
}

// Normalizes any Discourse emoji/sticker URL onto CDN endpoints that return HTTP 200 directly without Cloudflare challenge.
export function normalizeEmojiUrl(rawUrl: string): string {
  const trimmed = rawUrl.trim();
  if (trimmed.length === 0) {
    return '';
  }
  const s3Prefix = '//uscardforum-files.s3.dualstack.us-west-2.amazonaws.com/';
  if (trimmed.startsWith(s3Prefix)) {
    return `${USCF_ASSET_CDN_BASE}/${trimmed.substring(s3Prefix.length)}`;
  }
  const httpsS3Prefix = 'https://uscardforum-files.s3.dualstack.us-west-2.amazonaws.com/';
  if (trimmed.startsWith(httpsS3Prefix)) {
    return `${USCF_ASSET_CDN_BASE}/${trimmed.substring(httpsS3Prefix.length)}`;
  }
  if (trimmed.startsWith('https://www.uscardforum.com/images/emoji/')) {
    return `${USCF_CDN_BASE}${trimmed.substring('https://www.uscardforum.com'.length)}`;
  }
  if (trimmed.startsWith('/images/emoji/')) {
    return `${USCF_CDN_BASE}${trimmed}`;
  }
  if (trimmed.startsWith('/original/') || trimmed.startsWith('/optimized/')) {
    return `${USCF_ASSET_CDN_BASE}${trimmed}`;
  }
  if (trimmed.startsWith('//')) {
    return `https:${trimmed}`;
  }
  if (trimmed.startsWith('https://') || trimmed.startsWith('http://')) {
    return trimmed;
  }
  if (trimmed.startsWith('/')) {
    return `${USCF_CDN_BASE}${trimmed}`;
  }
  return `${USCF_CDN_BASE}/${trimmed}`;
}

export function resolveEmojiImageUrl(nameOrShortcode: string, dynamicMap?: Map<string, string>): string {
  const clean = cleanEmojiShortcode(nameOrShortcode);
  if (clean.length === 0) {
    return '';
  }
  if (dynamicMap) {
    const dyn = dynamicMap.get(clean);
    if (dyn !== undefined && dyn.length > 0) {
      return dyn;
    }
  }
  const builtin = BUILTIN_URL_MAP.get(clean);
  if (builtin !== undefined && builtin.length > 0) {
    return builtin;
  }
  return `${USCF_CDN_BASE}/images/emoji/twemoji/${encodeURIComponent(clean)}.png?v=16`;
}

export function buildReactionEmojiList(
  validReactions: string[] = DEFAULT_VALID_REACTIONS,
  dynamicMap?: Map<string, string>
): DiscourseEmoji[] {
  const source = validReactions.length > 0 ? validReactions : DEFAULT_VALID_REACTIONS;
  // Keep heart first, then custom forum stickers prioritized for quick reach, then remaining official reactions
  const ordered: string[] = [];
  const seen = new Set<string>();
  const priorityOrder: string[] = [
    'heart', 'yaoming', 'troll', 'doge', '666', 'wulian', 'chigua', 'liekai',
    'jiucai', 'guile', 'distorted_face', 'joy', 'cry', 'jingya', 'xieyan', 'yanjing', 'yizhiyan'
  ];
  for (let i = 0; i < priorityOrder.length; i++) {
    const id = priorityOrder[i];
    if (source.indexOf(id) >= 0 && !seen.has(id)) {
      seen.add(id);
      ordered.push(id);
    }
  }
  for (let i = 0; i < source.length; i++) {
    const id = cleanEmojiShortcode(source[i]);
    if (id.length > 0 && !seen.has(id)) {
      seen.add(id);
      ordered.push(id);
    }
  }

  const out: DiscourseEmoji[] = [];
  for (let i = 0; i < ordered.length; i++) {
    const id = ordered[i];
    const url = resolveEmojiImageUrl(id, dynamicMap);
    out.push({
      name: id,
      url: url,
      group: 'reactions',
      label: getEmojiDisplayLabel(id),
      custom: BUILTIN_URL_MAP.has(id),
      animated: url.toLowerCase().indexOf('.gif') >= 0
    });
  }
  return out;
}

export function createBuiltinEmojiCatalog(): EmojiCatalogData {
  const urlByName = new Map<string, string>();
  for (let i = 0; i < BUILTIN_CUSTOM_EMOJIS.length; i++) {
    urlByName.set(BUILTIN_CUSTOM_EMOJIS[i].name.toLowerCase(), BUILTIN_CUSTOM_EMOJIS[i].url);
  }
  const reactions = buildReactionEmojiList(DEFAULT_VALID_REACTIONS, urlByName);
  for (let i = 0; i < reactions.length; i++) {
    if (!urlByName.has(reactions[i].name)) {
      urlByName.set(reactions[i].name, reactions[i].url);
    }
  }
  const groups: EmojiGroup[] = [
    { id: 'default', title: '泥潭专属', emojis: BUILTIN_CUSTOM_EMOJIS.slice() },
    { id: 'reactions', title: '常用回应', emojis: reactions }
  ];
  return {
    customEmojis: BUILTIN_CUSTOM_EMOJIS.slice(),
    groups: groups,
    urlByName: urlByName
  };
}

export function parseEmojisCatalogJson(jsonText: string): EmojiCatalogData {
  const fallback = createBuiltinEmojiCatalog();
  if (jsonText.trim().length === 0) {
    return fallback;
  }
  try {
    const raw = JSON.parse(jsonText) as Record<string, Object>;
    if (!raw || typeof raw !== 'object' || Array.isArray(raw)) {
      return fallback;
    }

    const urlByName = new Map<string, string>();
    const customEmojis: DiscourseEmoji[] = [];
    const parsedGroupsMap = new Map<string, DiscourseEmoji[]>();
    const keys = Object.keys(raw);

    for (let k = 0; k < keys.length; k++) {
      const groupId = keys[k];
      const arr = raw[groupId];
      if (!Array.isArray(arr)) {
        continue;
      }
      const isCustomGroup = groupId === 'default' || GROUP_TITLE_MAP[groupId] === undefined;
      const list: DiscourseEmoji[] = [];
      for (let i = 0; i < arr.length; i++) {
        const entry = arr[i] as Record<string, Object>;
        if (!entry || typeof entry !== 'object') {
          continue;
        }
        const nameVal = typeof entry['name'] === 'string' ? entry['name'].trim() : '';
        const urlVal = typeof entry['url'] === 'string' ? normalizeEmojiUrl(entry['url']) : '';
        if (nameVal.length === 0 || urlVal.length === 0) {
          continue;
        }
        const lower = nameVal.toLowerCase();
        const item: DiscourseEmoji = {
          name: nameVal,
          url: urlVal,
          group: groupId,
          label: getEmojiDisplayLabel(lower),
          custom: isCustomGroup || urlVal.indexOf('/original/') >= 0,
          animated: urlVal.toLowerCase().indexOf('.gif') >= 0
        };
        list.push(item);
        urlByName.set(lower, urlVal);
        if (item.custom) {
          customEmojis.push(item);
        }
      }
      if (list.length > 0) {
        parsedGroupsMap.set(groupId, list);
      }
    }

    // Ensure any built-in custom stickers remain mapped
    for (let i = 0; i < BUILTIN_CUSTOM_EMOJIS.length; i++) {
      const b = BUILTIN_CUSTOM_EMOJIS[i];
      if (!urlByName.has(b.name.toLowerCase())) {
        urlByName.set(b.name.toLowerCase(), b.url);
        customEmojis.push(b);
      }
    }

    const groups: EmojiGroup[] = [];
    // 1. Custom stickers ("default" + any custom packs) first!
    if (customEmojis.length > 0) {
      groups.push({ id: 'default', title: '泥潭专属', emojis: customEmojis });
    }
    // 2. Curated 34 official forum reactions right next to custom stickers
    groups.push({
      id: 'reactions',
      title: '常用回应',
      emojis: buildReactionEmojiList(DEFAULT_VALID_REACTIONS, urlByName)
    });
    // 3. Standard Discourse emoji groups (capped per group to keep picker snappy)
    for (let g = 0; g < GROUP_DISPLAY_ORDER.length; g++) {
      const gid = GROUP_DISPLAY_ORDER[g];
      if (gid === 'default') {
        continue;
      }
      const list = parsedGroupsMap.get(gid);
      if (list && list.length > 0) {
        const title = GROUP_TITLE_MAP[gid] !== undefined ? GROUP_TITLE_MAP[gid] : gid;
        groups.push({
          id: gid,
          title: title,
          emojis: list.slice(0, 96)
        });
      }
    }

    return {
      customEmojis: customEmojis,
      groups: groups,
      urlByName: urlByName
    };
  } catch (_) {
    return fallback;
  }
}
