import { DiscourseCategory, DiscoursePost, PostReaction, TopicSummary, UserPostReaction } from '../model/DiscourseModels';

export class BasicDataSource<T> implements IDataSource {
  private listeners: DataChangeListener[] = [];
  private items: T[] = [];

  public totalCount(): number {
    return this.items.length;
  }

  public getData(index: number): T {
    return this.items[index];
  }

  public getAll(): T[] {
    return this.items.slice();
  }

  public setData(nextItems: T[]): void {
    this.items = nextItems.slice();
    this.notifyDataReload();
  }

  public appendData(extraItems: T[]): void {
    if (extraItems.length === 0) {
      return;
    }
    const startIdx = this.items.length;
    for (let i = 0; i < extraItems.length; i++) {
      this.items.push(extraItems[i]);
    }
    for (let i = 0; i < extraItems.length; i++) {
      this.notifyDataAdd(startIdx + i);
    }
  }

  public replaceAt(index: number, item: T): void {
    if (index < 0 || index >= this.items.length) {
      return;
    }
    this.items[index] = item;
    this.notifyDataChange(index);
  }

  public registerDataChangeListener(listener: DataChangeListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  public unregisterDataChangeListener(listener: DataChangeListener): void {
    const idx = this.listeners.indexOf(listener);
    if (idx >= 0) {
      this.listeners.splice(idx, 1);
    }
  }

  private notifyDataReload(): void {
    for (let i = 0; i < this.listeners.length; i++) {
      this.listeners[i].onDataReloaded();
    }
  }

  private notifyDataAdd(index: number): void {
    for (let i = 0; i < this.listeners.length; i++) {
      this.listeners[i].onDataAdd(index);
    }
  }

  private notifyDataChange(index: number): void {
    for (let i = 0; i < this.listeners.length; i++) {
      this.listeners[i].onDataChange(index);
    }
  }
}

export const AVATAR_PALETTE: string[] = [
  '#1D4ED8',
  '#0F766E',
  '#B45309',
  '#7C3AED',
  '#BE123C',
  '#0369A1',
  '#4D7C0F',
  '#6D28D9'
];

export function pickAvatarBgColor(username: string): string {
  if (username.length === 0) {
    return AVATAR_PALETTE[0];
  }
  let hash = 0;
  for (let i = 0; i < username.length; i++) {
    hash = (hash * 31 + username.charCodeAt(i)) & 0x7fffffff;
  }
  return AVATAR_PALETTE[hash % AVATAR_PALETTE.length];
}

export function getInitialChar(name: string): string {
  const clean = name.trim();
  if (clean.length === 0) {
    return '?';
  }
  return clean.charAt(0).toUpperCase();
}

export function copyTopicWithUpdates(t: TopicSummary): TopicSummary {
  return {
    id: t.id,
    title: t.title,
    slug: t.slug,
    postsCount: t.postsCount,
    replyCount: t.replyCount,
    views: t.views,
    likeCount: t.likeCount,
    createdAt: t.createdAt,
    lastPostedAt: t.lastPostedAt,
    bumpedAt: t.bumpedAt,
    pinned: t.pinned,
    closed: t.closed,
    archived: t.archived,
    categoryId: t.categoryId,
    tags: t.tags.slice(),
    excerpt: t.excerpt,
    imageUrl: t.imageUrl,
    unseen: t.unseen,
    unreadPosts: t.unreadPosts,
    highestPostNumber: t.highestPostNumber,
    lastReadPostNumber: t.lastReadPostNumber,
    authorUsername: t.authorUsername,
    authorAvatarUrl: t.authorAvatarUrl,
    posters: t.posters.slice()
  };
}

export function copyPostWithReaction(
  p: DiscoursePost,
  liked: boolean,
  likeCount: number,
  bookmarked: boolean,
  bookmarkId: number
): DiscoursePost {
  return {
    id: p.id,
    postNumber: p.postNumber,
    topicId: p.topicId,
    username: p.username,
    displayName: p.displayName,
    avatarUrl: p.avatarUrl,
    createdAt: p.createdAt,
    updatedAt: p.updatedAt,
    cooked: p.cooked,
    replyCount: p.replyCount,
    replyToPostNumber: p.replyToPostNumber,
    replyToUsername: p.replyToUsername,
    likeCount: likeCount,
    liked: liked,
    canLike: p.canLike,
    reactions: p.reactions.slice(),
    currentUserReaction: p.currentUserReaction,
    currentUserUsedMainReaction: p.currentUserUsedMainReaction,
    reactionUsersCount: p.reactionUsersCount,
    bookmarked: bookmarked,
    bookmarkId: bookmarkId,
    trustLevel: p.trustLevel,
    admin: p.admin,
    moderator: p.moderator,
    userTitle: p.userTitle,
    yours: p.yours,
    postType: p.postType
  };
}

export function applyOptimisticReaction(p: DiscoursePost, reactionId: string): DiscoursePost {
  const prevId = p.currentUserReaction ? p.currentUserReaction.id : '';
  const nextReactions: PostReaction[] = [];
  for (let i = 0; i < p.reactions.length; i++) {
    nextReactions.push({
      id: p.reactions[i].id,
      type: p.reactions[i].type,
      count: p.reactions[i].count
    });
  }

  // Remove previous user reaction count if present
  if (prevId.length > 0) {
    for (let i = 0; i < nextReactions.length; i++) {
      if (nextReactions[i].id === prevId) {
        nextReactions[i].count = Math.max(0, nextReactions[i].count - 1);
        break;
      }
    }
  }

  let nextUserReaction: UserPostReaction | undefined = undefined;
  let nextTotal = p.reactionUsersCount;
  if (prevId === reactionId) {
    // Toggling off the same reaction
    nextTotal = Math.max(0, nextTotal - 1);
  } else {
    // Switching or adding a new reaction
    if (prevId.length === 0) {
      nextTotal = nextTotal + 1;
    }
    nextUserReaction = { id: reactionId, type: 'emoji', canUndo: true };
    let found = false;
    for (let i = 0; i < nextReactions.length; i++) {
      if (nextReactions[i].id === reactionId) {
        nextReactions[i].count += 1;
        found = true;
        break;
      }
    }
    if (!found) {
      nextReactions.push({ id: reactionId, type: 'emoji', count: 1 });
    }
  }

  const filtered: PostReaction[] = [];
  let heartCount = 0;
  for (let i = 0; i < nextReactions.length; i++) {
    if (nextReactions[i].count > 0) {
      filtered.push(nextReactions[i]);
      if (nextReactions[i].id === 'heart') {
        heartCount = nextReactions[i].count;
      }
    }
  }
  filtered.sort((a: PostReaction, b: PostReaction) => b.count - a.count);

  const isHeart = nextUserReaction !== undefined && nextUserReaction.id === 'heart';
  return {
    id: p.id,
    postNumber: p.postNumber,
    topicId: p.topicId,
    username: p.username,
    displayName: p.displayName,
    avatarUrl: p.avatarUrl,
    createdAt: p.createdAt,
    updatedAt: p.updatedAt,
    cooked: p.cooked,
    replyCount: p.replyCount,
    replyToPostNumber: p.replyToPostNumber,
    replyToUsername: p.replyToUsername,
    likeCount: heartCount,
    liked: isHeart,
    canLike: p.canLike,
    reactions: filtered,
    currentUserReaction: nextUserReaction,
    currentUserUsedMainReaction: isHeart,
    reactionUsersCount: nextTotal,
    bookmarked: p.bookmarked,
    bookmarkId: p.bookmarkId,
    trustLevel: p.trustLevel,
    admin: p.admin,
    moderator: p.moderator,
    userTitle: p.userTitle,
    yours: p.yours,
    postType: p.postType
  };
}

export function findCategoryById(categories: DiscourseCategory[], id: number): DiscourseCategory | undefined {
  for (let i = 0; i < categories.length; i++) {
    const cat = categories[i];
    if (cat.id === id) {
      return cat;
    }
    for (let j = 0; j < cat.subcategories.length; j++) {
      if (cat.subcategories[j].id === id) {
        return cat.subcategories[j];
      }
    }
  }
  return undefined;
}
