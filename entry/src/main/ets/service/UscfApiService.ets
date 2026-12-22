import {
  EmojiCatalogData,
  parseEmojisCatalogJson
} from '../core/EmojiCatalog';
import {
  asJsonArray,
  asJsonMap,
  parseCategoriesJson,
  parseCurrentUserJson,
  parseNotificationsJson,
  parsePostsBatchJson,
  parseSearchJson,
  parseSinglePost,
  parseTopicDetailJson,
  parseTopicListJson,
  parseUserActionsJson,
  parseUserBookmarksJson,
  parseUserProfileJson,
  readNumber,
  readString
} from '../core/DiscourseParsers';
import {
  BridgeHttpResult,
  DiscourseCategory,
  DiscourseNotification,
  DiscoursePost,
  DiscourseUser,
  CategorySortType,
  FeedTabType,
  SearchResult,
  TopicDetail,
  TopicListResult,
  TopPeriodType,
  UserActivityItem,
  UserProfileDetail
} from '../model/DiscourseModels';
import { WebApiBridge } from './WebApiBridge';

function extractDiscourseError(result: BridgeHttpResult, fallback: string): string {
  if (result.challengeDetected) {
    return '需要完成 Cloudflare 安全验证后重试';
  }
  if (result.body.trim().length > 0) {
    try {
      const map = asJsonMap(JSON.parse(result.body) as Object);
      const errs = asJsonArray(map ? map['errors'] : undefined);
      if (errs.length > 0) {
        const msgs: string[] = [];
        for (let i = 0; i < errs.length; i++) {
          msgs.push(String(errs[i]));
        }
        return msgs.join('；');
      }
      const single = readString(map, 'error');
      if (single.length > 0) {
        return single;
      }
    } catch (_) {
      // Non-JSON error body
    }
  }
  if (result.status === 401 || result.status === 403) {
    return '请先登录美卡论坛账号';
  }
  if (result.status === 429) {
    return '请求过于频繁，请稍后再试';
  }
  return result.errorMessage.length > 0 ? result.errorMessage : fallback;
}

export class UscfApiService {
  private static instance: UscfApiService | undefined = undefined;
  private bridge: WebApiBridge;

  private constructor() {
    this.bridge = WebApiBridge.getInstance();
  }

  public static getInstance(): UscfApiService {
    if (!UscfApiService.instance) {
      UscfApiService.instance = new UscfApiService();
    }
    return UscfApiService.instance;
  }

  public async fetchCurrentUser(): Promise<DiscourseUser | undefined> {
    const res = await this.bridge.request('GET', '/session/current.json');
    if (res.status === 404 || res.status === 403 || res.status === 401 || res.body.trim().length === 0) {
      return undefined;
    }
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '获取登录状态失败'));
    }
    return parseCurrentUserJson(res.body);
  }

  public async fetchCategories(): Promise<DiscourseCategory[]> {
    const res = await this.bridge.request('GET', '/categories.json?include_subcategories=true');
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '加载板块目录失败'));
    }
    return parseCategoriesJson(res.body);
  }

  public async fetchTopicList(
    tab: FeedTabType,
    period: TopPeriodType = 'weekly',
    moreUrl: string = ''
  ): Promise<TopicListResult> {
    let path = moreUrl;
    if (path.length === 0) {
      if (tab === 'top') {
        path = `/top.json?period=${period}`;
      } else if (tab === 'hot') {
        path = '/hot.json';
      } else if (tab === 'new') {
        path = '/new.json';
      } else if (tab === 'unread') {
        path = '/unread.json';
      } else {
        path = '/latest.json';
      }
    }
    let res = await this.bridge.request('GET', path);
    if (!res.ok && tab === 'hot' && moreUrl.length === 0 && res.status === 404) {
      res = await this.bridge.request('GET', `/top.json?period=${period}`);
    }
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '加载帖子列表失败'));
    }
    return parseTopicListJson(res.body);
  }

  public async fetchCategoryTopics(
    slug: string,
    categoryId: number,
    sortMode: CategorySortType = 'latest',
    moreUrl: string = ''
  ): Promise<TopicListResult> {
    let path = moreUrl;
    if (path.length === 0) {
      const safeSlug = encodeURIComponent(slug || 'category');
      if (sortMode === 'top') {
        path = `/c/${safeSlug}/${categoryId}/l/top.json`;
      } else if (sortMode === 'hot') {
        path = `/c/${safeSlug}/${categoryId}/l/hot.json`;
      } else if (sortMode === 'new') {
        path = `/c/${safeSlug}/${categoryId}/l/new.json`;
      } else if (sortMode === 'unread') {
        path = `/c/${safeSlug}/${categoryId}/l/unread.json`;
      } else {
        path = `/c/${safeSlug}/${categoryId}/l/latest.json`;
      }
    }
    let res = await this.bridge.request('GET', path);
    if (!res.ok && sortMode === 'hot' && moreUrl.length === 0 && res.status === 404) {
      const safeSlug = encodeURIComponent(slug || 'category');
      res = await this.bridge.request('GET', `/c/${safeSlug}/${categoryId}/l/top.json`);
    }
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '加载板块帖子失败'));
    }
    return parseTopicListJson(res.body);
  }

  public async fetchTopicDetail(topicId: number, nearPostNumber: number = 1): Promise<TopicDetail> {
    const path = nearPostNumber > 1
      ? `/t/${topicId}/${nearPostNumber}.json?track_visit=true&forceLoad=true`
      : `/t/${topicId}.json?track_visit=true`;
    const res = await this.bridge.request('GET', path);
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '加载帖子详情失败'));
    }
    return parseTopicDetailJson(res.body);
  }

  public async fetchTopicPostsByIds(topicId: number, postIds: number[]): Promise<DiscoursePost[]> {
    if (postIds.length === 0) {
      return [];
    }
    const params: string[] = [];
    for (let i = 0; i < postIds.length; i++) {
      params.push(`post_ids[]=${postIds[i]}`);
    }
    const path = `/t/${topicId}/posts.json?${params.join('&')}&include_suggested=false`;
    const res = await this.bridge.request('GET', path);
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '加载更多楼层失败'));
    }
    return parsePostsBatchJson(res.body, topicId);
  }

  public async search(query: string, page: number = 1): Promise<SearchResult> {
    const encoded = encodeURIComponent(query.trim());
    const path = `/search.json?q=${encoded}&page=${page}`;
    const res = await this.bridge.request('GET', path);
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '搜索失败'));
    }
    return parseSearchJson(res.body);
  }

  public async fetchNotifications(): Promise<DiscourseNotification[]> {
    const res = await this.bridge.request('GET', '/notifications.json?limit=40');
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '加载通知失败'));
    }
    return parseNotificationsJson(res.body);
  }

  public async markNotificationsRead(): Promise<void> {
    const res = await this.bridge.request('PUT', '/notifications/mark-read.json', '{}');
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '标记已读失败'));
    }
  }

  public async fetchUserProfile(username: string): Promise<UserProfileDetail> {
    const safeUser = encodeURIComponent(username);
    const profileRes = await this.bridge.request('GET', `/u/${safeUser}.json`);
    if (!profileRes.ok) {
      throw new Error(extractDiscourseError(profileRes, '加载用户资料失败'));
    }
    let summaryBody = '';
    try {
      const summaryRes = await this.bridge.request('GET', `/u/${safeUser}/summary.json`);
      if (summaryRes.ok) {
        summaryBody = summaryRes.body;
      }
    } catch (_) {
      // Optional summary endpoint
    }
    return parseUserProfileJson(profileRes.body, summaryBody);
  }

  public async fetchUserTopics(username: string): Promise<UserActivityItem[]> {
    const safeUser = encodeURIComponent(username);
    const res = await this.bridge.request('GET', `/user_actions.json?username=${safeUser}&filter=4&offset=0`);
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '加载主题列表失败'));
    }
    return parseUserActionsJson(res.body);
  }

  public async fetchUserReplies(username: string): Promise<UserActivityItem[]> {
    const safeUser = encodeURIComponent(username);
    const res = await this.bridge.request('GET', `/user_actions.json?username=${safeUser}&filter=5&offset=0`);
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '加载回复列表失败'));
    }
    return parseUserActionsJson(res.body);
  }

  public async fetchUserBookmarks(username: string): Promise<UserActivityItem[]> {
    const safeUser = encodeURIComponent(username);
    const res = await this.bridge.request('GET', `/u/${safeUser}/bookmarks.json`);
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '加载收藏失败'));
    }
    return parseUserBookmarksJson(res.body);
  }

  public async fetchEmojisCatalog(): Promise<EmojiCatalogData> {
    const res = await this.bridge.request('GET', '/emojis.json');
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '加载表情包失败'));
    }
    return parseEmojisCatalogJson(res.body);
  }

  public async togglePostReaction(postId: number, reactionId: string): Promise<DiscoursePost> {
    const safeId = encodeURIComponent(reactionId);
    const res = await this.bridge.request(
      'PUT',
      `/discourse-reactions/posts/${postId}/custom-reactions/${safeId}/toggle.json`,
      '{}'
    );
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '操作回应失败'));
    }
    const map = asJsonMap(JSON.parse(res.body) as Object);
    if (!map) {
      throw new Error('回应返回数据格式异常');
    }
    return parseSinglePost(map);
  }

  public async toggleLikePost(postId: number, currentlyLiked: boolean): Promise<void> {
    if (currentlyLiked) {
      const res = await this.bridge.request('DELETE', `/post_actions/${postId}.json?post_action_type_id=2`);
      if (!res.ok) {
        throw new Error(extractDiscourseError(res, '取消点赞失败'));
      }
      return;
    }
    const payload = JSON.stringify({
      id: postId,
      post_action_type_id: 2,
      flag_topic: false
    });
    const res = await this.bridge.request('POST', '/post_actions.json', payload);
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '点赞失败'));
    }
  }

  public async bookmarkPost(postId: number): Promise<number> {
    const payload = JSON.stringify({
      bookmarkable_id: postId,
      bookmarkable_type: 'Post'
    });
    const res = await this.bridge.request('POST', '/bookmarks.json', payload);
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '收藏失败'));
    }
    try {
      const map = asJsonMap(JSON.parse(res.body) as Object);
      return readNumber(map, 'id', 0);
    } catch (_) {
      return 0;
    }
  }

  public async removeBookmark(bookmarkId: number, postId: number, username: string = ''): Promise<void> {
    let resolvedId = bookmarkId;
    if (resolvedId <= 0 && username.length > 0) {
      try {
        const safeUser = encodeURIComponent(username);
        const listRes = await this.bridge.request('GET', `/u/${safeUser}/bookmarks.json`);
        if (listRes.ok && listRes.body.length > 0) {
          const root = asJsonMap(JSON.parse(listRes.body) as Object);
          const listObj = asJsonMap(root ? root['user_bookmark_list'] : undefined);
          const bms = asJsonArray(listObj ? listObj['bookmarks'] : undefined);
          for (let i = 0; i < bms.length; i++) {
            const bm = asJsonMap(bms[i]);
            if (bm && readNumber(bm, 'bookmarkable_id', 0) === postId) {
              resolvedId = readNumber(bm, 'id', 0);
              break;
            }
          }
        }
      } catch (_) {
        // Fallback below
      }
    }
    if (resolvedId > 0) {
      const res = await this.bridge.request('DELETE', `/bookmarks/${resolvedId}.json`);
      if (!res.ok) {
        throw new Error(extractDiscourseError(res, '取消收藏失败'));
      }
      return;
    }
    const res = await this.bridge.request('PUT', `/posts/${postId}/bookmark.json`, JSON.stringify({ bookmarked: false }));
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '取消收藏失败'));
    }
  }

  public async replyToTopic(topicId: number, raw: string, replyToPostNumber: number = 0): Promise<DiscoursePost> {
    const bodyObj: Record<string, Object> = {};
    bodyObj['topic_id'] = topicId;
    bodyObj['raw'] = raw;
    if (replyToPostNumber > 0) {
      bodyObj['reply_to_post_number'] = replyToPostNumber;
    }
    const res = await this.bridge.request('POST', '/posts.json', JSON.stringify(bodyObj));
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '发表回复失败'));
    }
    const map = asJsonMap(JSON.parse(res.body) as Object);
    if (!map) {
      throw new Error('回复返回数据格式异常');
    }
    return parseSinglePost(map, topicId);
  }

  public async createTopic(title: string, raw: string, categoryId: number, tags: string[]): Promise<number> {
    const bodyObj: Record<string, Object> = {};
    bodyObj['title'] = title;
    bodyObj['raw'] = raw;
    if (categoryId > 0) {
      bodyObj['category'] = categoryId;
    }
    if (tags.length > 0) {
      bodyObj['tags'] = tags;
    }
    const res = await this.bridge.request('POST', '/posts.json', JSON.stringify(bodyObj));
    if (!res.ok) {
      throw new Error(extractDiscourseError(res, '发布主题失败'));
    }
    const map = asJsonMap(JSON.parse(res.body) as Object);
    return readNumber(map, 'topic_id', 0);
  }

  public async logout(username: string): Promise<void> {
    if (username.length > 0) {
      const safe = encodeURIComponent(username);
      try {
        await this.bridge.request('DELETE', `/session/${safe}.json`);
      } catch (_) {
        // Proceed with local cookie cleanup
      }
    }
    this.bridge.clearAllCookiesAndReload();
  }
}
