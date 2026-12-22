export const USCF_BASE_URL: string = 'https://www.uscardforum.com';

export enum BridgeState {
  IDLE = 'IDLE',
  CONNECTING = 'CONNECTING',
  CHALLENGE_REQUIRED = 'CHALLENGE_REQUIRED',
  READY = 'READY',
  ERROR = 'ERROR'
}

export enum WebOverlayMode {
  HIDDEN = 'HIDDEN',
  CLOUDFLARE_VERIFY = 'CLOUDFLARE_VERIFY',
  LOGIN = 'LOGIN',
  BROWSE = 'BROWSE'
}

export type FeedTabType = 'latest' | 'hot' | 'top' | 'new' | 'unread';
export type HomeViewMode = 'categories' | FeedTabType;
export type CategorySortType = 'latest' | 'hot' | 'new' | 'unread' | 'top';
export type TopPeriodType = 'daily' | 'weekly' | 'monthly' | 'yearly' | 'all';
export type SettingsSectionId =
  'account'
  | 'appearance'
  | 'icons'
  | 'typography'
  | 'navigation'
  | 'reading'
  | 'media'
  | 'storage'
  | 'about';

export interface TrustLevelMeta {
  level: number;
  label: string;
  bgColor: string;
  textColor: string;
}

export interface DiscourseUser {
  id: number;
  username: string;
  name: string;
  avatarTemplate: string;
  avatarUrl: string;
  trustLevel: number;
  admin: boolean;
  moderator: boolean;
  title: string;
  unreadNotifications: number;
  unreadHighPriorityNotifications: number;
}

export interface DiscourseCategory {
  id: number;
  name: string;
  slug: string;
  color: string;
  textColor: string;
  topicCount: number;
  postCount: number;
  description: string;
  parentCategoryId: number;
  subcategories: DiscourseCategory[];
}

export interface TopicPosterRef {
  userId: number;
  username: string;
  avatarUrl: string;
  description: string;
}

export interface TopicSummary {
  id: number;
  title: string;
  slug: string;
  postsCount: number;
  replyCount: number;
  views: number;
  likeCount: number;
  createdAt: string;
  lastPostedAt: string;
  bumpedAt: string;
  pinned: boolean;
  closed: boolean;
  archived: boolean;
  categoryId: number;
  tags: string[];
  excerpt: string;
  imageUrl: string;
  unseen: boolean;
  unreadPosts: number;
  highestPostNumber: number;
  lastReadPostNumber: number;
  authorUsername: string;
  authorAvatarUrl: string;
  posters: TopicPosterRef[];
}

export interface TopicListResult {
  topics: TopicSummary[];
  moreTopicsUrl: string;
  canCreateTopic: boolean;
}

export interface PostReaction {
  id: string;
  type: string;
  count: number;
}

export interface UserPostReaction {
  id: string;
  type: string;
  canUndo: boolean;
}

export interface DiscoursePost {
  id: number;
  postNumber: number;
  topicId: number;
  username: string;
  displayName: string;
  avatarUrl: string;
  createdAt: string;
  updatedAt: string;
  cooked: string;
  replyCount: number;
  replyToPostNumber: number;
  replyToUsername: string;
  likeCount: number;
  liked: boolean;
  canLike: boolean;
  reactions: PostReaction[];
  currentUserReaction: UserPostReaction | undefined;
  currentUserUsedMainReaction: boolean;
  reactionUsersCount: number;
  bookmarked: boolean;
  bookmarkId: number;
  trustLevel: number;
  admin: boolean;
  moderator: boolean;
  userTitle: string;
  yours: boolean;
  postType: number;
}

export interface TopicDetail {
  id: number;
  title: string;
  slug: string;
  categoryId: number;
  tags: string[];
  postsCount: number;
  replyCount: number;
  views: number;
  likeCount: number;
  createdAt: string;
  closed: boolean;
  archived: boolean;
  canCreatePost: boolean;
  authorUsername: string;
  validReactions: string[];
  stream: number[];
  posts: DiscoursePost[];
}

export interface SearchHit {
  postId: number;
  topicId: number;
  topicTitle: string;
  topicSlug: string;
  categoryId: number;
  postNumber: number;
  username: string;
  avatarUrl: string;
  blurb: string;
  createdAt: string;
  likeCount: number;
  tags: string[];
}

export interface SearchResult {
  hits: SearchHit[];
  hasMore: boolean;
}

export interface DiscourseNotification {
  id: number;
  notificationType: number;
  read: boolean;
  createdAt: string;
  topicId: number;
  postNumber: number;
  slug: string;
  topicTitle: string;
  actorUsername: string;
  badgeName: string;
  summaryText: string;
}

export interface UserActivityItem {
  topicId: number;
  postNumber: number;
  title: string;
  excerpt: string;
  createdAt: string;
  categoryId: number;
  username: string;
}

export interface UserProfileDetail {
  id: number;
  username: string;
  name: string;
  avatarUrl: string;
  trustLevel: number;
  bio: string;
  title: string;
  createdAt: string;
  lastSeenAt: string;
  admin: boolean;
  moderator: boolean;
  daysVisited: number;
  postsReadCount: number;
  topicsEntered: number;
  likesGiven: number;
  likesReceived: number;
  topicCount: number;
  postCount: number;
  recentTopics: UserActivityItem[];
  recentReplies: UserActivityItem[];
}

export interface BridgeHttpResult {
  ok: boolean;
  status: number;
  contentType: string;
  body: string;
  challengeDetected: boolean;
  errorMessage: string;
}

export interface BridgeReadinessResult {
  ready: boolean;
  challengeDetected: boolean;
  onTargetOrigin: boolean;
  url: string;
  title: string;
  csrfToken: string;
  loggedIn: boolean;
  errorMessage: string;
}

export interface TopicRouteParam {
  topicId: number;
  title: string;
  nearPostNumber: number;
}

export interface CategoryRouteParam {
  categoryId: number;
  name: string;
  slug: string;
  color: string;
}

export interface UserRouteParam {
  username: string;
}

export interface ParsedInternalTopicLink {
  topicId: number;
  postNumber: number;
}

export interface UploadedImageAsset {
  id: number;
  url: string;
  shortUrl: string;
  originalFilename: string;
  width: number;
  height: number;
  markdown: string;
  previewSrc: string;
}
