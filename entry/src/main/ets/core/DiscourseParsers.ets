import { USCF_BASE_URL } from '../model/DiscourseModels';
import type {
  DiscourseCategory,
  DiscourseNotification,
  DiscoursePost,
  DiscourseUser,
  ParsedInternalTopicLink,
  PostReaction,
  SearchHit,
  SearchResult,
  TopicDetail,
  TopicListResult,
  TopicPosterRef,
  TopicSummary,
  TrustLevelMeta,
  UserActivityItem,
  UserPostReaction,
  UserProfileDetail
} from '../model/DiscourseModels';

type JsonMap = Record<string, Object>;

export function asJsonMap(val: Object | undefined | null): JsonMap | undefined {
  if (val === undefined || val === null || typeof val !== 'object' || Array.isArray(val)) {
    return undefined;
  }
  return val as JsonMap;
}

export function asJsonArray(val: Object | undefined | null): Object[] {
  if (val === undefined || val === null || !Array.isArray(val)) {
    return [];
  }
  return val as Object[];
}

export function readString(map: JsonMap | undefined, key: string, fallback: string = ''): string {
  if (!map) {
    return fallback;
  }
  const v = map[key];
  if (typeof v === 'string') {
    return v;
  }
  if (typeof v === 'number' || typeof v === 'boolean') {
    return String(v);
  }
  return fallback;
}

export function readNumber(map: JsonMap | undefined, key: string, fallback: number = 0): number {
  if (!map) {
    return fallback;
  }
  const v = map[key];
  if (typeof v === 'number' && !isNaN(v)) {
    return v;
  }
  if (typeof v === 'string' && v.trim().length > 0) {
    const parsed = Number(v);
    if (!isNaN(parsed)) {
      return parsed;
    }
  }
  return fallback;
}

export function readBool(map: JsonMap | undefined, key: string, fallback: boolean = false): boolean {
  if (!map) {
    return fallback;
  }
  const v = map[key];
  if (typeof v === 'boolean') {
    return v;
  }
  return fallback;
}

export function readStringArray(map: JsonMap | undefined, key: string): string[] {
  if (!map) {
    return [];
  }
  const arr = asJsonArray(map[key]);
  const out: string[] = [];
  for (let i = 0; i < arr.length; i++) {
    const item = arr[i];
    if (typeof item === 'string') {
      out.push(item);
    } else {
      const itemMap = asJsonMap(item);
      if (itemMap) {
        const name = readString(itemMap, 'name');
        if (name.length > 0) {
          out.push(name);
        }
      }
    }
  }
  return out;
}

export function readNumberArray(map: JsonMap | undefined, key: string): number[] {
  if (!map) {
    return [];
  }
  const arr = asJsonArray(map[key]);
  const out: number[] = [];
  for (let i = 0; i < arr.length; i++) {
    const item = arr[i];
    if (typeof item === 'number' && !isNaN(item)) {
      out.push(item);
    }
  }
  return out;
}

const USCF_AVATAR_CDN_BASE: string = 'https://www-cdn.uscardforum.com';
const USCF_ASSET_CDN_HOST: string = 'https://asset-cdn.uscardforum.com';

// Percent-encodes raw UTF-8 characters (such as CJK usernames in /user_avatar/.../皮卡丘/...) and spaces
// without double-encoding existing %XX escape sequences or URL delimiters.
export function encodeUrlSafely(rawUrl: string): string {
  if (rawUrl.length === 0) {
    return '';
  }
  let out = '';
  for (let i = 0; i < rawUrl.length; i++) {
    const code = rawUrl.charCodeAt(i);
    if (code === 0x20) {
      out += '%20';
    } else if (code > 0x7E || code < 0x21) {
      if (code >= 0xD800 && code <= 0xDBFF && i + 1 < rawUrl.length) {
        out += encodeURIComponent(rawUrl.substring(i, i + 2));
        i++;
      } else {
        out += encodeURIComponent(rawUrl.charAt(i));
      }
    } else {
      out += rawUrl.charAt(i);
    }
  }
  return out;
}

export function resolveDiscourseUrl(rawUrl: string, baseUrl: string = USCF_BASE_URL): string {
  const trimmed = rawUrl.trim();
  if (trimmed.length === 0) {
    return '';
  }
  let resolved = '';
  const s3Prefix = '//uscardforum-files.s3.dualstack.us-west-2.amazonaws.com/';
  const httpsS3Prefix = 'https://uscardforum-files.s3.dualstack.us-west-2.amazonaws.com/';
  if (trimmed.startsWith(s3Prefix)) {
    resolved = `${USCF_ASSET_CDN_HOST}/${trimmed.substring(s3Prefix.length)}`;
  } else if (trimmed.startsWith(httpsS3Prefix)) {
    resolved = `${USCF_ASSET_CDN_HOST}/${trimmed.substring(httpsS3Prefix.length)}`;
  } else if (trimmed.startsWith('https://') || trimmed.startsWith('http://')) {
    resolved = trimmed;
  } else if (trimmed.startsWith('//')) {
    resolved = `https:${trimmed}`;
  } else if (trimmed.startsWith('/')) {
    resolved = `${baseUrl}${trimmed}`;
  } else {
    resolved = `${baseUrl}/${trimmed}`;
  }
  return encodeUrlSafely(resolved);
}

export function resolveAvatarUrl(avatarTemplate: string, size: number = 96, baseUrl: string = USCF_AVATAR_CDN_BASE): string {
  const trimmed = avatarTemplate.trim();
  if (trimmed.length === 0) {
    return '';
  }
  const replaced = trimmed.replace(/\{size\}/g, String(size));
  // Route relative /user_avatar and /letter_avatar_proxy (and www.uscardforum.com equivalents)
  // straight to Discourse's direct CDN (www-cdn.uscardforum.com) and percent-encode raw CJK usernames!
  if (replaced.startsWith('/user_avatar/') || replaced.startsWith('/letter_avatar_proxy/') || replaced.startsWith('/system_avatar/')) {
    return encodeUrlSafely(`${baseUrl}${replaced}`);
  }
  const wwwPrefix = 'https://www.uscardforum.com/';
  if (replaced.startsWith(`${wwwPrefix}user_avatar/`) || replaced.startsWith(`${wwwPrefix}letter_avatar_proxy/`)) {
    return encodeUrlSafely(`${baseUrl}/${replaced.substring(wwwPrefix.length)}`);
  }
  return resolveDiscourseUrl(replaced, baseUrl);
}

export function normalizeMoreTopicsUrl(moreTopicsUrl: string): string {
  const trimmed = moreTopicsUrl.trim();
  if (trimmed.length === 0) {
    return '';
  }
  const qIndex = trimmed.indexOf('?');
  const pathPart = qIndex >= 0 ? trimmed.substring(0, qIndex) : trimmed;
  const queryPart = qIndex >= 0 ? trimmed.substring(qIndex) : '';
  const cleanPath = pathPart.endsWith('.json') ? pathPart : `${pathPart}.json`;
  return `${cleanPath}${queryPart}`;
}

export function normalizeCategoryColor(hex: string): string {
  const clean = hex.trim().replace('#', '');
  if (/^[0-9a-fA-F]{6}$/.test(clean)) {
    return `#${clean}`;
  }
  if (/^[0-9a-fA-F]{3}$/.test(clean)) {
    const r = clean.charAt(0);
    const g = clean.charAt(1);
    const b = clean.charAt(2);
    return `#${r}${r}${g}${g}${b}${b}`;
  }
  return '#1D4ED8';
}

export function getTrustLevelMeta(level: number): TrustLevelMeta {
  if (level >= 4) {
    return { level: 4, label: '钛金', bgColor: '#2E1065', textColor: '#E9D5FF' };
  }
  if (level === 3) {
    return { level: 3, label: '白金', bgColor: '#E2E8F0', textColor: '#1E293B' };
  }
  if (level === 2) {
    return { level: 2, label: '金卡', bgColor: '#FEF3C7', textColor: '#92400E' };
  }
  if (level === 1) {
    return { level: 1, label: '银卡', bgColor: '#F1F5F9', textColor: '#475569' };
  }
  return { level: 0, label: '新手', bgColor: '#F3F4F6', textColor: '#6B7280' };
}

export function parseInternalTopicLink(rawUrl: string): ParsedInternalTopicLink | undefined {
  const full = resolveDiscourseUrl(rawUrl);
  const match = full.match(/^https?:\/\/(?:www\.)?uscardforum\.com\/t\/(?:[^/?#]+\/)?(\d+)(?:\/(\d+))?/i);
  if (!match) {
    return undefined;
  }
  const topicId = Number(match[1]);
  const postNumber = match[2] ? Number(match[2]) : 1;
  if (isNaN(topicId) || topicId <= 0) {
    return undefined;
  }
  return {
    topicId: topicId,
    postNumber: isNaN(postNumber) || postNumber <= 0 ? 1 : postNumber
  };
}

export function formatRelativeTime(isoDate: string, nowMs: number = Date.now()): string {
  if (isoDate.trim().length === 0) {
    return '';
  }
  const ts = Date.parse(isoDate);
  if (isNaN(ts)) {
    return isoDate;
  }
  const diffSec = Math.floor((nowMs - ts) / 1000);
  if (diffSec < 60) {
    return '刚刚';
  }
  const diffMin = Math.floor(diffSec / 60);
  if (diffMin < 60) {
    return `${diffMin}分钟前`;
  }
  const diffHour = Math.floor(diffMin / 60);
  if (diffHour < 24) {
    return `${diffHour}小时前`;
  }
  const diffDay = Math.floor(diffHour / 24);
  if (diffDay < 30) {
    return `${diffDay}天前`;
  }
  const d = new Date(ts);
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  const nowYear = new Date(nowMs).getFullYear();
  if (y === nowYear) {
    return `${m}-${day}`;
  }
  return `${y}-${m}-${day}`;
}

export function formatCompactCount(count: number): string {
  if (count >= 10000) {
    const val = (count / 10000).toFixed(1);
    return `${val.endsWith('.0') ? val.slice(0, -2) : val}w`;
  }
  if (count >= 1000) {
    const val = (count / 1000).toFixed(1);
    return `${val.endsWith('.0') ? val.slice(0, -2) : val}k`;
  }
  return String(count);
}

export function stripHtmlTagsSimple(html: string): string {
  if (html.trim().length === 0) {
    return '';
  }
  return html
    .replace(/<[^>]+>/g, ' ')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&nbsp;/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

export function parseCurrentUserJson(jsonText: string): DiscourseUser | undefined {
  const root = asJsonMap(JSON.parse(jsonText) as Object);
  const cu = asJsonMap(root ? root['current_user'] : undefined);
  if (!cu) {
    return undefined;
  }
  const avatarTemplate = readString(cu, 'avatar_template');
  return {
    id: readNumber(cu, 'id'),
    username: readString(cu, 'username'),
    name: readString(cu, 'name') || readString(cu, 'username'),
    avatarTemplate: avatarTemplate,
    avatarUrl: resolveAvatarUrl(avatarTemplate, 120),
    trustLevel: readNumber(cu, 'trust_level'),
    admin: readBool(cu, 'admin'),
    moderator: readBool(cu, 'moderator'),
    title: readString(cu, 'title'),
    unreadNotifications: readNumber(cu, 'unread_notifications'),
    unreadHighPriorityNotifications: readNumber(cu, 'unread_high_priority_notifications')
  };
}

function parseSingleCategory(catMap: JsonMap): DiscourseCategory {
  const subsRaw = asJsonArray(catMap['subcategory_list']);
  const subs: DiscourseCategory[] = [];
  for (let i = 0; i < subsRaw.length; i++) {
    const subMap = asJsonMap(subsRaw[i]);
    if (subMap) {
      subs.push(parseSingleCategory(subMap));
    }
  }
  return {
    id: readNumber(catMap, 'id'),
    name: readString(catMap, 'name'),
    slug: readString(catMap, 'slug'),
    color: normalizeCategoryColor(readString(catMap, 'color', '1D4ED8')),
    textColor: normalizeCategoryColor(readString(catMap, 'text_color', 'FFFFFF')),
    topicCount: readNumber(catMap, 'topic_count'),
    postCount: readNumber(catMap, 'post_count'),
    description: readString(catMap, 'description_text') || stripHtmlTagsSimple(readString(catMap, 'description')),
    parentCategoryId: readNumber(catMap, 'parent_category_id', 0),
    subcategories: subs
  };
}

export function parseCategoriesJson(jsonText: string): DiscourseCategory[] {
  const root = asJsonMap(JSON.parse(jsonText) as Object);
  const listObj = asJsonMap(root ? root['category_list'] : undefined);
  const catsRaw = asJsonArray(listObj ? listObj['categories'] : undefined);
  const result: DiscourseCategory[] = [];
  for (let i = 0; i < catsRaw.length; i++) {
    const catMap = asJsonMap(catsRaw[i]);
    if (catMap) {
      result.push(parseSingleCategory(catMap));
    }
  }
  return result;
}

export function flattenCategoryMap(categories: DiscourseCategory[]): Map<number, DiscourseCategory> {
  const map = new Map<number, DiscourseCategory>();
  for (let i = 0; i < categories.length; i++) {
    const cat = categories[i];
    map.set(cat.id, cat);
    for (let j = 0; j < cat.subcategories.length; j++) {
      const sub = cat.subcategories[j];
      map.set(sub.id, sub);
    }
  }
  return map;
}

export function parseTopicListJson(jsonText: string): TopicListResult {
  const root = asJsonMap(JSON.parse(jsonText) as Object);
  const usersArr = asJsonArray(root ? root['users'] : undefined);
  const userLookup = new Map<number, DiscourseUser>();

  for (let i = 0; i < usersArr.length; i++) {
    const uMap = asJsonMap(usersArr[i]);
    if (uMap) {
      const id = readNumber(uMap, 'id');
      const tpl = readString(uMap, 'avatar_template');
      userLookup.set(id, {
        id: id,
        username: readString(uMap, 'username'),
        name: readString(uMap, 'name') || readString(uMap, 'username'),
        avatarTemplate: tpl,
        avatarUrl: resolveAvatarUrl(tpl, 96),
        trustLevel: readNumber(uMap, 'trust_level'),
        admin: readBool(uMap, 'admin'),
        moderator: readBool(uMap, 'moderator'),
        title: readString(uMap, 'title'),
        unreadNotifications: 0,
        unreadHighPriorityNotifications: 0
      });
    }
  }

  const topicListObj = asJsonMap(root ? root['topic_list'] : undefined);
  const topicsRaw = asJsonArray(topicListObj ? topicListObj['topics'] : undefined);
  const topics: TopicSummary[] = [];

  for (let i = 0; i < topicsRaw.length; i++) {
    const tMap = asJsonMap(topicsRaw[i]);
    if (!tMap) {
      continue;
    }
    const postersRaw = asJsonArray(tMap['posters']);
    const posters: TopicPosterRef[] = [];
    let authorUsername = '';
    let authorAvatarUrl = '';

    for (let p = 0; p < postersRaw.length; p++) {
      const pMap = asJsonMap(postersRaw[p]);
      if (!pMap) {
        continue;
      }
      const uid = readNumber(pMap, 'user_id');
      const u = userLookup.get(uid);
      const desc = readString(pMap, 'description');
      const uname = u ? u.username : '';
      const uavatar = u ? u.avatarUrl : '';
      if (desc.indexOf('Original Poster') >= 0 && uname.length > 0) {
        authorUsername = uname;
        authorAvatarUrl = uavatar;
      } else if (p === 0 && authorUsername.length === 0 && uname.length > 0) {
        authorUsername = uname;
        authorAvatarUrl = uavatar;
      }
      if (uname.length > 0) {
        posters.push({
          userId: uid,
          username: uname,
          avatarUrl: uavatar,
          description: desc
        });
      }
    }

    const title = readString(tMap, 'title') || stripHtmlTagsSimple(readString(tMap, 'fancy_title'));
    topics.push({
      id: readNumber(tMap, 'id'),
      title: title,
      slug: readString(tMap, 'slug'),
      postsCount: readNumber(tMap, 'posts_count'),
      replyCount: readNumber(tMap, 'reply_count'),
      views: readNumber(tMap, 'views'),
      likeCount: readNumber(tMap, 'like_count'),
      createdAt: readString(tMap, 'created_at'),
      lastPostedAt: readString(tMap, 'last_posted_at'),
      bumpedAt: readString(tMap, 'bumped_at'),
      pinned: readBool(tMap, 'pinned'),
      closed: readBool(tMap, 'closed'),
      archived: readBool(tMap, 'archived'),
      categoryId: readNumber(tMap, 'category_id'),
      tags: readStringArray(tMap, 'tags'),
      excerpt: stripHtmlTagsSimple(readString(tMap, 'excerpt')),
      imageUrl: resolveDiscourseUrl(readString(tMap, 'image_url')),
      unseen: readBool(tMap, 'unseen'),
      unreadPosts: readNumber(tMap, 'unread_posts'),
      highestPostNumber: readNumber(tMap, 'highest_post_number'),
      lastReadPostNumber: readNumber(tMap, 'last_read_post_number'),
      authorUsername: authorUsername || readString(tMap, 'last_poster_username'),
      authorAvatarUrl: authorAvatarUrl,
      posters: posters
    });
  }

  return {
    topics: topics,
    moreTopicsUrl: normalizeMoreTopicsUrl(readString(topicListObj, 'more_topics_url')),
    canCreateTopic: readBool(topicListObj, 'can_create_topic')
  };
}

export function parseSinglePost(pMap: JsonMap, fallbackTopicId: number = 0): DiscoursePost {
  const actionsRaw = asJsonArray(pMap['actions_summary']);
  let likeCount = 0;
  let liked = false;
  let canLike = false;

  for (let i = 0; i < actionsRaw.length; i++) {
    const aMap = asJsonMap(actionsRaw[i]);
    if (aMap && readNumber(aMap, 'id') === 2) {
      likeCount = readNumber(aMap, 'count');
      liked = readBool(aMap, 'acted');
      canLike = readBool(aMap, 'can_act') || liked;
      break;
    }
  }

  // Parse Discourse Reactions plugin fields (live on www.uscardforum.com)
  const reactionsRaw = asJsonArray(pMap['reactions']);
  const reactions: PostReaction[] = [];
  let sumReactionCounts = 0;
  for (let i = 0; i < reactionsRaw.length; i++) {
    const rMap = asJsonMap(reactionsRaw[i]);
    if (!rMap) {
      continue;
    }
    const rId = readString(rMap, 'id').trim();
    const rCount = readNumber(rMap, 'count', 0);
    if (rId.length > 0 && rCount > 0) {
      reactions.push({
        id: rId,
        type: readString(rMap, 'type', 'emoji'),
        count: rCount
      });
      sumReactionCounts += rCount;
      if (rId === 'heart' && likeCount === 0) {
        likeCount = rCount;
      }
    }
  }

  const curReactObj = asJsonMap(pMap['current_user_reaction']);
  let currentUserReaction: UserPostReaction | undefined = undefined;
  if (curReactObj) {
    const curId = readString(curReactObj, 'id').trim();
    if (curId.length > 0) {
      currentUserReaction = {
        id: curId,
        type: readString(curReactObj, 'type', 'emoji'),
        canUndo: readBool(curReactObj, 'can_undo', true)
      };
    }
  }

  const usedMainReaction = readBool(pMap, 'current_user_used_main_reaction', false);
  if (usedMainReaction || (currentUserReaction && currentUserReaction.id === 'heart')) {
    liked = true;
  }
  const reactionUsersCount = Math.max(
    readNumber(pMap, 'reaction_users_count', 0),
    sumReactionCounts,
    likeCount
  );

  const replyUserObj = asJsonMap(pMap['reply_to_user']);
  const username = readString(pMap, 'username');
  const displayName = readString(pMap, 'name') || username;
  let bookmarkId = readNumber(pMap, 'bookmark_id', 0);
  if (bookmarkId === 0) {
    const bmArr = asJsonArray(pMap['bookmarks']);
    if (bmArr.length > 0) {
      const bmFirst = asJsonMap(bmArr[0]);
      bookmarkId = readNumber(bmFirst, 'id', 0);
    }
  }

  return {
    id: readNumber(pMap, 'id'),
    postNumber: readNumber(pMap, 'post_number'),
    topicId: readNumber(pMap, 'topic_id', fallbackTopicId),
    username: username,
    displayName: displayName,
    avatarUrl: resolveAvatarUrl(readString(pMap, 'avatar_template'), 96),
    createdAt: readString(pMap, 'created_at'),
    updatedAt: readString(pMap, 'updated_at'),
    cooked: readString(pMap, 'cooked'),
    replyCount: readNumber(pMap, 'reply_count'),
    replyToPostNumber: readNumber(pMap, 'reply_to_post_number', 0),
    replyToUsername: readString(replyUserObj, 'username'),
    likeCount: likeCount,
    liked: liked,
    canLike: canLike,
    reactions: reactions,
    currentUserReaction: currentUserReaction,
    currentUserUsedMainReaction: usedMainReaction,
    reactionUsersCount: reactionUsersCount,
    bookmarked: readBool(pMap, 'bookmarked') || bookmarkId > 0,
    bookmarkId: bookmarkId,
    trustLevel: readNumber(pMap, 'trust_level'),
    admin: readBool(pMap, 'admin'),
    moderator: readBool(pMap, 'moderator'),
    userTitle: readString(pMap, 'user_title'),
    yours: readBool(pMap, 'yours'),
    postType: readNumber(pMap, 'post_type', 1)
  };
}

export function parseTopicDetailJson(jsonText: string): TopicDetail {
  const root = asJsonMap(JSON.parse(jsonText) as Object);
  const topicId = readNumber(root, 'id');
  const detailsObj = asJsonMap(root ? root['details'] : undefined);
  const createdByObj = asJsonMap(detailsObj ? detailsObj['created_by'] : undefined);
  const postStreamObj = asJsonMap(root ? root['post_stream'] : undefined);
  const stream = readNumberArray(postStreamObj, 'stream');
  const postsRaw = asJsonArray(postStreamObj ? postStreamObj['posts'] : undefined);
  const posts: DiscoursePost[] = [];

  for (let i = 0; i < postsRaw.length; i++) {
    const pMap = asJsonMap(postsRaw[i]);
    if (pMap) {
      posts.push(parseSinglePost(pMap, topicId));
    }
  }

  let authorUsername = readString(createdByObj, 'username');
  if (authorUsername.length === 0 && posts.length > 0 && posts[0].postNumber === 1) {
    authorUsername = posts[0].username;
  }

  return {
    id: topicId,
    title: readString(root, 'title') || stripHtmlTagsSimple(readString(root, 'fancy_title')),
    slug: readString(root, 'slug'),
    categoryId: readNumber(root, 'category_id'),
    tags: readStringArray(root, 'tags'),
    postsCount: readNumber(root, 'posts_count'),
    replyCount: readNumber(root, 'reply_count'),
    views: readNumber(root, 'views'),
    likeCount: readNumber(root, 'like_count'),
    createdAt: readString(root, 'created_at'),
    closed: readBool(root, 'closed'),
    archived: readBool(root, 'archived'),
    canCreatePost: readBool(detailsObj, 'can_create_post', true),
    authorUsername: authorUsername,
    validReactions: readStringArray(root, 'valid_reactions'),
    stream: stream,
    posts: posts
  };
}

export function parsePostsBatchJson(jsonText: string, topicId: number): DiscoursePost[] {
  const root = asJsonMap(JSON.parse(jsonText) as Object);
  const postStreamObj = asJsonMap(root ? root['post_stream'] : undefined);
  const postsRaw = asJsonArray(postStreamObj ? postStreamObj['posts'] : undefined);
  const posts: DiscoursePost[] = [];
  for (let i = 0; i < postsRaw.length; i++) {
    const pMap = asJsonMap(postsRaw[i]);
    if (pMap) {
      posts.push(parseSinglePost(pMap, topicId));
    }
  }
  return posts;
}

export function parseSearchJson(jsonText: string): SearchResult {
  const root = asJsonMap(JSON.parse(jsonText) as Object);
  const topicsRaw = asJsonArray(root ? root['topics'] : undefined);
  const topicLookup = new Map<number, JsonMap>();
  for (let i = 0; i < topicsRaw.length; i++) {
    const tMap = asJsonMap(topicsRaw[i]);
    if (tMap) {
      topicLookup.set(readNumber(tMap, 'id'), tMap);
    }
  }

  const postsRaw = asJsonArray(root ? root['posts'] : undefined);
  const hits: SearchHit[] = [];
  for (let i = 0; i < postsRaw.length; i++) {
    const pMap = asJsonMap(postsRaw[i]);
    if (!pMap) {
      continue;
    }
    const tid = readNumber(pMap, 'topic_id');
    const tMap = topicLookup.get(tid);
    hits.push({
      postId: readNumber(pMap, 'id'),
      topicId: tid,
      topicTitle: readString(tMap, 'title') || stripHtmlTagsSimple(readString(tMap, 'fancy_title')),
      topicSlug: readString(tMap, 'slug'),
      categoryId: readNumber(tMap, 'category_id'),
      postNumber: readNumber(pMap, 'post_number', 1),
      username: readString(pMap, 'username'),
      avatarUrl: resolveAvatarUrl(readString(pMap, 'avatar_template'), 96),
      blurb: stripHtmlTagsSimple(readString(pMap, 'blurb')),
      createdAt: readString(pMap, 'created_at'),
      likeCount: readNumber(pMap, 'like_count'),
      tags: readStringArray(tMap, 'tags')
    });
  }

  const grouped = asJsonMap(root ? root['grouped_search_result'] : undefined);
  const hasMore = readBool(grouped, 'more_full_page_results');
  return {
    hits: hits,
    hasMore: hasMore
  };
}

function formatNotificationActor(actor: string): string {
  const clean = actor.trim();
  if (clean.length === 0) {
    return '有人';
  }
  if (/\s/.test(clean) || /^\d+/.test(clean)) {
    return clean;
  }
  return `@${clean}`;
}

function describeNotification(typeCode: number, actor: string, topicTitle: string, badge: string): string {
  const who = formatNotificationActor(actor);
  const isGroupedCount = /\s/.test(actor.trim()) || /^\d+/.test(actor.trim());
  if (typeCode === 1) {
    return `${who} 提到了你 · ${topicTitle}`;
  }
  if (typeCode === 2) {
    return isGroupedCount ? `${who} · ${topicTitle}` : `${who} 回复了你的帖子 · ${topicTitle}`;
  }
  if (typeCode === 3) {
    return `${who} 引用了你的内容 · ${topicTitle}`;
  }
  if (typeCode === 5) {
    return `${who} 赞了你的帖子 · ${topicTitle}`;
  }
  if (typeCode === 6 || typeCode === 7) {
    return `${who} 发来一条私信 · ${topicTitle}`;
  }
  if (typeCode === 9) {
    return isGroupedCount ? `${who} · ${topicTitle}` : `${who} 在话题中发表了回复 · ${topicTitle}`;
  }
  if (typeCode === 12) {
    return `获得徽章：${badge || topicTitle}`;
  }
  if (typeCode === 19) {
    return `${who} 多次赞了你的帖子 · ${topicTitle}`;
  }
  if (typeCode === 25) {
    return `${who} 回应了你的帖子 · ${topicTitle}`;
  }
  if (topicTitle.length > 0) {
    return `${who} 互动了 · ${topicTitle}`;
  }
  return '新通知';
}

export function parseNotificationsJson(jsonText: string): DiscourseNotification[] {
  const root = asJsonMap(JSON.parse(jsonText) as Object);
  const arr = asJsonArray(root ? root['notifications'] : undefined);
  const out: DiscourseNotification[] = [];
  for (let i = 0; i < arr.length; i++) {
    const nMap = asJsonMap(arr[i]);
    if (!nMap) {
      continue;
    }
    const dataObj = asJsonMap(nMap['data']);
    const typeCode = readNumber(nMap, 'notification_type');
    const topicTitle = readString(dataObj, 'topic_title') || stripHtmlTagsSimple(readString(nMap, 'fancy_title'));
    const actor = readString(dataObj, 'display_username') || readString(dataObj, 'original_username');
    const badge = readString(dataObj, 'badge_name');
    out.push({
      id: readNumber(nMap, 'id'),
      notificationType: typeCode,
      read: readBool(nMap, 'read'),
      createdAt: readString(nMap, 'created_at'),
      topicId: readNumber(nMap, 'topic_id'),
      postNumber: readNumber(nMap, 'post_number', 1),
      slug: readString(nMap, 'slug'),
      topicTitle: topicTitle,
      actorUsername: actor,
      badgeName: badge,
      summaryText: describeNotification(typeCode, actor, topicTitle, badge)
    });
  }
  return out;
}

export function parseUserProfileJson(profileJson: string, summaryJson: string = ''): UserProfileDetail {
  const root = asJsonMap(JSON.parse(profileJson) as Object);
  const uObj = asJsonMap(root ? root['user'] : undefined);
  const username = readString(uObj, 'username');

  let daysVisited = 0;
  let postsReadCount = 0;
  let topicsEntered = 0;
  let likesGiven = 0;
  let likesReceived = 0;
  let topicCount = 0;
  let postCount = 0;
  const recentTopics: UserActivityItem[] = [];
  const recentReplies: UserActivityItem[] = [];

  if (summaryJson.trim().length > 0) {
    try {
      const sRoot = asJsonMap(JSON.parse(summaryJson) as Object);
      const summary = asJsonMap(sRoot ? sRoot['user_summary'] : undefined);
      daysVisited = readNumber(summary, 'days_visited');
      postsReadCount = readNumber(summary, 'posts_read_count');
      topicsEntered = readNumber(summary, 'topics_entered');
      likesGiven = readNumber(summary, 'likes_given');
      likesReceived = readNumber(summary, 'likes_received');
      topicCount = readNumber(summary, 'topic_count');
      postCount = readNumber(summary, 'post_count');

      const topicsArr = asJsonArray(sRoot ? sRoot['topics'] : undefined);
      const topicMap = new Map<number, JsonMap>();
      for (let i = 0; i < topicsArr.length; i++) {
        const tm = asJsonMap(topicsArr[i]);
        if (tm) {
          const tid = readNumber(tm, 'id');
          topicMap.set(tid, tm);
          recentTopics.push({
            topicId: tid,
            postNumber: 1,
            title: readString(tm, 'title') || stripHtmlTagsSimple(readString(tm, 'fancy_title')),
            excerpt: '',
            createdAt: readString(tm, 'created_at'),
            categoryId: readNumber(tm, 'category_id'),
            username: username
          });
        }
      }

      const repliesArr = asJsonArray(summary ? summary['replies'] : undefined);
      for (let i = 0; i < repliesArr.length; i++) {
        const rm = asJsonMap(repliesArr[i]);
        if (!rm) {
          continue;
        }
        const tid = readNumber(rm, 'topic_id');
        const tm = topicMap.get(tid);
        recentReplies.push({
          topicId: tid,
          postNumber: readNumber(rm, 'post_number', 1),
          title: readString(tm, 'title') || `话题 #${tid}`,
          excerpt: '',
          createdAt: readString(rm, 'created_at'),
          categoryId: readNumber(tm, 'category_id'),
          username: username
        });
      }
    } catch (_) {
      // Summary endpoint may be hidden for private profiles
    }
  }

  return {
    id: readNumber(uObj, 'id'),
    username: username,
    name: readString(uObj, 'name') || username,
    avatarUrl: resolveAvatarUrl(readString(uObj, 'avatar_template'), 144),
    trustLevel: readNumber(uObj, 'trust_level'),
    bio: stripHtmlTagsSimple(readString(uObj, 'bio_cooked') || readString(uObj, 'bio_raw')),
    title: readString(uObj, 'title'),
    createdAt: readString(uObj, 'created_at'),
    lastSeenAt: readString(uObj, 'last_seen_at'),
    admin: readBool(uObj, 'admin'),
    moderator: readBool(uObj, 'moderator'),
    daysVisited: daysVisited,
    postsReadCount: postsReadCount,
    topicsEntered: topicsEntered,
    likesGiven: likesGiven,
    likesReceived: likesReceived,
    topicCount: topicCount,
    postCount: postCount,
    recentTopics: recentTopics,
    recentReplies: recentReplies
  };
}

export function parseUserActionsJson(jsonText: string): UserActivityItem[] {
  const root = asJsonMap(JSON.parse(jsonText) as Object);
  const actions = asJsonArray(root ? root['user_actions'] : undefined);
  const out: UserActivityItem[] = [];
  for (let i = 0; i < actions.length; i++) {
    const aMap = asJsonMap(actions[i]);
    if (!aMap) {
      continue;
    }
    out.push({
      topicId: readNumber(aMap, 'topic_id'),
      postNumber: readNumber(aMap, 'post_number', 1),
      title: readString(aMap, 'title'),
      excerpt: stripHtmlTagsSimple(readString(aMap, 'excerpt')),
      createdAt: readString(aMap, 'created_at'),
      categoryId: readNumber(aMap, 'category_id'),
      username: readString(aMap, 'username')
    });
  }
  return out;
}

export function parseUserBookmarksJson(jsonText: string): UserActivityItem[] {
  const root = asJsonMap(JSON.parse(jsonText) as Object);
  const listObj = asJsonMap(root ? root['user_bookmark_list'] : undefined);
  const bookmarks = asJsonArray(listObj ? listObj['bookmarks'] : undefined);
  const out: UserActivityItem[] = [];
  for (let i = 0; i < bookmarks.length; i++) {
    const bMap = asJsonMap(bookmarks[i]);
    if (!bMap) {
      continue;
    }
    out.push({
      topicId: readNumber(bMap, 'topic_id') || readNumber(bMap, 'bookmarkable_id'),
      postNumber: readNumber(bMap, 'linked_post_number', 1),
      title: readString(bMap, 'title') || readString(bMap, 'name') || '收藏帖子',
      excerpt: stripHtmlTagsSimple(readString(bMap, 'excerpt')),
      createdAt: readString(bMap, 'created_at'),
      categoryId: readNumber(bMap, 'category_id'),
      username: readString(bMap, 'username')
    });
  }
  return out;
}
