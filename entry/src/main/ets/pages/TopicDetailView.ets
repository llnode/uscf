import { CategoryPill, EmptyStateView } from '../components/CommonWidgets';
import { EmojiPickerPanel } from '../components/EmojiPickerPanel';
import { ComposeTopicOverlay, FloorJumpOverlay } from '../components/Modals';
import { PostItemView } from '../components/PostItemView';
import {
  createMenuGlassMaterial,
  headerGlassModifier,
  isSystemGlassSupported,
  LiquidGlassBackdrop
} from '../components/UscfGlassKit';
import { formatCompactCount, parseInternalTopicLink } from '../core/DiscourseParsers';
import { APP_STORAGE_BOTTOM_INSET, APP_STORAGE_TOP_INSET } from '../EntryAbility';
import { ImageGalleryItem } from '../model/ContentBlock';
import {
  DiscourseCategory,
  DiscoursePost,
  DiscourseUser,
  TopicDetail,
  TopicRouteParam,
  UploadedImageAsset,
  USCF_BASE_URL
} from '../model/DiscourseModels';
import {
  AppPreferences,
  DEFAULT_ACCENT_HEX,
  DEFAULT_GLASS_STYLE_INDEX,
  STORAGE_ACCENT_COLOR,
  STORAGE_ACCENT_FG,
  STORAGE_GLASS_STYLE
} from '../service/AppPreferences';
import { EmojiStore } from '../service/EmojiStore';
import { ImageUploadService } from '../service/ImageUploadService';
import { UscfApiService } from '../service/UscfApiService';
import { applyOptimisticReaction, BasicDataSource, copyPostWithReaction, findCategoryById } from '../state/AppStore';

@Component
export struct TopicDetailView {
  @Prop @Watch('onRouteParamChanged') routeParam: TopicRouteParam = { topicId: 0, title: '', nearPostNumber: 1 };
  @Prop categories: DiscourseCategory[] = [];
  @Prop currentUser: DiscourseUser | undefined = undefined;
  @Prop fontScale: number = 1.0;
  @Prop embeddedInSplitPane: boolean = false;
  @Prop canPopInPane: boolean = false;

  @StorageProp(APP_STORAGE_TOP_INSET) topInset: number = 36;
  @StorageProp(APP_STORAGE_BOTTOM_INSET) bottomInset: number = 16;
  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_ACCENT_FG) accentFg: string = '#FFFFFF';
  @StorageProp(STORAGE_GLASS_STYLE) glassStyleIndex: number = DEFAULT_GLASS_STYLE_INDEX;

  onBack: () => void = () => {};
  onOpenTopicRoute: (param: TopicRouteParam) => void = () => {};
  onOpenAuthor: (username: string) => void = () => {};
  onOpenWebUrl: (url: string, title: string) => void = () => {};
  onPreviewImage: (images: ImageGalleryItem[], initialIndex: number) => void = () => {};
  onRequestLogin: () => void = () => {};
  onShowToast: (msg: string) => void = () => {};

  @State private detail: TopicDetail | undefined = undefined;
  @State private isLoading: boolean = true;
  @State private isLoadingMore: boolean = false;
  @State private isLoadingPrev: boolean = false;
  @State private errorMsg: string = '';
  @State private opOnly: boolean = false;
  @State private showJumpModal: boolean = false;
  @State private showRichReplySheet: boolean = false;
  @State private hasMoreAfter: boolean = false;
  @State private hasMoreBefore: boolean = false;
  @State private currentFloorHint: number = 1;
  @State private replyBarWidth: number = 320;

  // Reply composer state
  @State private replyText: string = '';
  @State private replyToPostNumber: number = 0;
  @State private replyToUsername: string = '';
  @State private sendingReply: boolean = false;
  @State private uploadingReplyImage: boolean = false;
  @State private showReplyEmojiPicker: boolean = false;
  @State private replyUploadedImages: UploadedImageAsset[] = [];

  private lastLoadedKey: string = '';
  private allLoadedPosts: DiscoursePost[] = [];
  private streamIds: number[] = [];
  private postSource: BasicDataSource<DiscoursePost> = new BasicDataSource<DiscoursePost>();
  private listScroller: Scroller = new Scroller();
  private api: UscfApiService = UscfApiService.getInstance();
  private floorSaveTimerId: number = -1;
  private pendingFloorTopicId: number = 0;
  private pendingFloorNum: number = 0;

  aboutToAppear(): void {
    this.loadFromRouteParam();
  }

  aboutToDisappear(): void {
    this.flushPendingFloorSave();
    if (this.detail && this.currentFloorHint >= 1) {
      AppPreferences.saveTopicReadFloor(this.detail.id, this.currentFloorHint);
    }
  }

  private scheduleSaveFloor(topicId: number, floor: number): void {
    this.pendingFloorTopicId = topicId;
    this.pendingFloorNum = floor;
    if (this.floorSaveTimerId >= 0) {
      clearTimeout(this.floorSaveTimerId);
    }
    this.floorSaveTimerId = setTimeout(() => {
      this.floorSaveTimerId = -1;
      if (this.pendingFloorTopicId > 0 && this.pendingFloorNum >= 1) {
        AppPreferences.saveTopicReadFloor(this.pendingFloorTopicId, this.pendingFloorNum);
      }
    }, 450);
  }

  private flushPendingFloorSave(): void {
    if (this.floorSaveTimerId >= 0) {
      clearTimeout(this.floorSaveTimerId);
      this.floorSaveTimerId = -1;
    }
    if (this.pendingFloorTopicId > 0 && this.pendingFloorNum >= 1) {
      AppPreferences.saveTopicReadFloor(this.pendingFloorTopicId, this.pendingFloorNum);
      this.pendingFloorTopicId = 0;
      this.pendingFloorNum = 0;
    }
  }

  onRouteParamChanged(): void {
    const key = `${this.routeParam.topicId}:${this.routeParam.nearPostNumber}`;
    if (key !== this.lastLoadedKey) {
      this.flushPendingFloorSave();
      if (this.detail && this.currentFloorHint >= 1) {
        AppPreferences.saveTopicReadFloor(this.detail.id, this.currentFloorHint);
      }
      this.opOnly = false;
      this.replyText = '';
      this.replyToPostNumber = 0;
      this.replyToUsername = '';
      this.showReplyEmojiPicker = false;
      this.replyUploadedImages = [];
      this.loadFromRouteParam();
    }
  }

  private loadFromRouteParam(): void {
    const targetFloor = Math.max(1, this.routeParam.nearPostNumber);
    this.lastLoadedKey = `${this.routeParam.topicId}:${this.routeParam.nearPostNumber}`;
    this.currentFloorHint = targetFloor;
    this.loadTopic(targetFloor);
  }

  private recomputeVisiblePosts(): void {
    const author = this.detail ? this.detail.authorUsername : '';
    if (this.opOnly && author.length > 0) {
      const filtered: DiscoursePost[] = [];
      for (let i = 0; i < this.allLoadedPosts.length; i++) {
        if (this.allLoadedPosts[i].username === author) {
          filtered.push(this.allLoadedPosts[i]);
        }
      }
      this.postSource.setData(filtered);
    } else {
      this.postSource.setData(this.allLoadedPosts);
    }

    if (this.allLoadedPosts.length > 0 && this.streamIds.length > 0) {
      const firstId = this.allLoadedPosts[0].id;
      const lastId = this.allLoadedPosts[this.allLoadedPosts.length - 1].id;
      const firstIdx = this.streamIds.indexOf(firstId);
      const lastIdx = this.streamIds.indexOf(lastId);
      this.hasMoreBefore = firstIdx > 0;
      this.hasMoreAfter = lastIdx >= 0 && lastIdx < this.streamIds.length - 1;
    } else {
      this.hasMoreBefore = false;
      this.hasMoreAfter = false;
    }
  }

  private findLatestPost(postId: number, fallback: DiscoursePost): DiscoursePost {
    for (let i = 0; i < this.allLoadedPosts.length; i++) {
      if (this.allLoadedPosts[i].id === postId) {
        return this.allLoadedPosts[i];
      }
    }
    return fallback;
  }

  private async loadTopic(nearFloor: number): Promise<void> {
    if (this.routeParam.topicId <= 0) {
      this.errorMsg = '无效的话题编号';
      this.isLoading = false;
      return;
    }
    const reqTopicId = this.routeParam.topicId;
    this.isLoading = true;
    this.errorMsg = '';
    try {
      const data = await this.api.fetchTopicDetail(reqTopicId, nearFloor);
      if (reqTopicId !== this.routeParam.topicId) {
        return;
      }
      this.detail = data;
      if (data.validReactions.length > 0) {
        EmojiStore.updateValidReactions(data.validReactions);
      }
      this.streamIds = data.stream;
      this.allLoadedPosts = data.posts.slice();
      this.recomputeVisiblePosts();

      // Locate exact target post index and scroll right to it so floor resume is exact!
      let matchPostIdx = 0;
      if (nearFloor > 1 && data.posts.length > 0) {
        for (let i = 0; i < data.posts.length; i++) {
          if (data.posts[i].postNumber >= nearFloor) {
            matchPostIdx = i;
            break;
          }
          matchPostIdx = i;
        }
      }
      const landedFloor = data.posts.length > 0 ? data.posts[matchPostIdx].postNumber : Math.max(1, nearFloor);
      this.currentFloorHint = landedFloor;
      AppPreferences.saveTopicReadFloor(data.id, landedFloor);

      if (nearFloor > 1 && matchPostIdx > 0) {
        const headerOffset = this.hasMoreBefore && !this.opOnly ? 3 : 2;
        const targetListIdx = headerOffset + matchPostIdx;
        setTimeout(() => {
          try {
            this.listScroller.scrollToIndex(targetListIdx, false, ScrollAlign.START);
          } catch (_) {
            // Ignore scroll timing errors
          }
        }, 60);
      }
    } catch (err) {
      this.errorMsg = err instanceof Error ? err.message : String(err);
    } finally {
      this.isLoading = false;
    }
  }

  private async loadMoreAfter(): Promise<void> {
    if (this.isLoadingMore || !this.hasMoreAfter || !this.detail || this.allLoadedPosts.length === 0) {
      return;
    }
    const lastId = this.allLoadedPosts[this.allLoadedPosts.length - 1].id;
    const lastIdx = this.streamIds.indexOf(lastId);
    if (lastIdx < 0 || lastIdx >= this.streamIds.length - 1) {
      this.hasMoreAfter = false;
      return;
    }
    const nextIds = this.streamIds.slice(lastIdx + 1, lastIdx + 21);
    if (nextIds.length === 0) {
      this.hasMoreAfter = false;
      return;
    }
    this.isLoadingMore = true;
    try {
      const extra = await this.api.fetchTopicPostsByIds(this.detail.id, nextIds);
      const existing = new Set<number>();
      for (let i = 0; i < this.allLoadedPosts.length; i++) {
        existing.add(this.allLoadedPosts[i].id);
      }
      for (let i = 0; i < extra.length; i++) {
        if (!existing.has(extra[i].id)) {
          this.allLoadedPosts.push(extra[i]);
        }
      }
      this.recomputeVisiblePosts();
    } catch (err) {
      this.onShowToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.isLoadingMore = false;
    }
  }

  private async loadMoreBefore(): Promise<void> {
    if (this.isLoadingPrev || !this.hasMoreBefore || !this.detail || this.allLoadedPosts.length === 0) {
      return;
    }
    const firstId = this.allLoadedPosts[0].id;
    const firstIdx = this.streamIds.indexOf(firstId);
    if (firstIdx <= 0) {
      this.hasMoreBefore = false;
      return;
    }
    const startIdx = Math.max(0, firstIdx - 20);
    const prevIds = this.streamIds.slice(startIdx, firstIdx);
    this.isLoadingPrev = true;
    try {
      const prevPosts = await this.api.fetchTopicPostsByIds(this.detail.id, prevIds);
      const existing = new Set<number>();
      for (let i = 0; i < this.allLoadedPosts.length; i++) {
        existing.add(this.allLoadedPosts[i].id);
      }
      const prefix: DiscoursePost[] = [];
      for (let i = 0; i < prevPosts.length; i++) {
        if (!existing.has(prevPosts[i].id)) {
          prefix.push(prevPosts[i]);
        }
      }
      this.allLoadedPosts = prefix.concat(this.allLoadedPosts);
      this.recomputeVisiblePosts();
    } catch (err) {
      this.onShowToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.isLoadingPrev = false;
    }
  }

  private replacePostInState(updated: DiscoursePost): void {
    for (let i = 0; i < this.allLoadedPosts.length; i++) {
      if (this.allLoadedPosts[i].id === updated.id) {
        this.allLoadedPosts[i] = updated;
        break;
      }
    }
    const visible = this.postSource.getAll();
    for (let i = 0; i < visible.length; i++) {
      if (visible[i].id === updated.id) {
        this.postSource.replaceAt(i, updated);
        break;
      }
    }
  }

  private reactionKeySignature(post: DiscoursePost): string {
    const cur = post.currentUserReaction ? post.currentUserReaction.id : '';
    const parts: string[] = [cur, String(post.reactionUsersCount)];
    for (let i = 0; i < post.reactions.length; i++) {
      parts.push(`${post.reactions[i].id}:${post.reactions[i].count}`);
    }
    return parts.join(',');
  }

  private async handleReactionTap(rawPost: DiscoursePost, reactionId: string): Promise<void> {
    if (!this.currentUser) {
      this.onShowToast('请先登录后再表情回应');
      this.onRequestLogin();
      return;
    }
    const post = this.findLatestPost(rawPost.id, rawPost);
    const optimistic = applyOptimisticReaction(post, reactionId);
    this.replacePostInState(optimistic);

    try {
      const updatedFromServer = await this.api.togglePostReaction(post.id, reactionId);
      // Merge server's authoritative reaction state while preserving cooked/bookmark if omitted
      const merged: DiscoursePost = {
        id: post.id,
        postNumber: post.postNumber,
        topicId: post.topicId,
        username: post.username,
        displayName: post.displayName,
        avatarUrl: post.avatarUrl,
        createdAt: post.createdAt,
        updatedAt: post.updatedAt,
        cooked: post.cooked,
        replyCount: post.replyCount,
        replyToPostNumber: post.replyToPostNumber,
        replyToUsername: post.replyToUsername,
        likeCount: updatedFromServer.likeCount,
        liked: updatedFromServer.liked,
        canLike: post.canLike,
        reactions: updatedFromServer.reactions,
        currentUserReaction: updatedFromServer.currentUserReaction,
        currentUserUsedMainReaction: updatedFromServer.currentUserUsedMainReaction,
        reactionUsersCount: updatedFromServer.reactionUsersCount,
        bookmarked: post.bookmarked,
        bookmarkId: post.bookmarkId,
        trustLevel: post.trustLevel,
        admin: post.admin,
        moderator: post.moderator,
        userTitle: post.userTitle,
        yours: post.yours,
        postType: post.postType
      };
      this.replacePostInState(merged);
    } catch (err) {
      this.replacePostInState(post);
      this.onShowToast(err instanceof Error ? err.message : String(err));
    }
  }

  private async handleBookmarkTap(rawPost: DiscoursePost): Promise<void> {
    if (!this.currentUser) {
      this.onShowToast('请先登录后再收藏');
      this.onRequestLogin();
      return;
    }
    const post = this.findLatestPost(rawPost.id, rawPost);
    const nextBookmarked = !post.bookmarked;
    const optimistic = copyPostWithReaction(post, post.liked, post.likeCount, nextBookmarked, post.bookmarkId);
    this.replacePostInState(optimistic);

    try {
      if (nextBookmarked) {
        const bmId = await this.api.bookmarkPost(post.id);
        this.replacePostInState(copyPostWithReaction(post, post.liked, post.likeCount, true, bmId));
        this.onShowToast('已收藏该楼层');
      } else {
        await this.api.removeBookmark(post.bookmarkId, post.id, this.currentUser.username);
        this.replacePostInState(copyPostWithReaction(post, post.liked, post.likeCount, false, 0));
        this.onShowToast('已取消收藏');
      }
    } catch (err) {
      this.replacePostInState(post);
      this.onShowToast(err instanceof Error ? err.message : String(err));
    }
  }

  private async handleInlineReplyImageUpload(): Promise<void> {
    if (!this.currentUser) {
      this.onShowToast('请先登录后上传图片');
      this.onRequestLogin();
      return;
    }
    if (this.uploadingReplyImage) {
      return;
    }
    this.uploadingReplyImage = true;
    this.onShowToast('正在上传图片...');
    try {
      const assets = await ImageUploadService.pickAndUploadImages(3);
      if (assets.length > 0) {
        for (let i = 0; i < assets.length; i++) {
          this.replyUploadedImages = this.replyUploadedImages.concat([assets[i]]);
          this.replyText = this.replyText.length > 0
            ? `${this.replyText}\n${assets[i].markdown}`
            : assets[i].markdown;
        }
        this.onShowToast(`已插入 ${assets.length} 张图片`);
      }
    } catch (err) {
      this.onShowToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.uploadingReplyImage = false;
    }
  }

  private async submitReplyRaw(rawBody: string): Promise<void> {
    if (!this.detail || this.sendingReply) {
      return;
    }
    if (!this.currentUser) {
      this.onShowToast('请先登录后回复');
      this.onRequestLogin();
      return;
    }
    const clean = rawBody.trim();
    if (clean.length < 2) {
      this.onShowToast('请输入回复内容');
      return;
    }
    this.sendingReply = true;
    try {
      const created = await this.api.replyToTopic(this.detail.id, clean, this.replyToPostNumber);
      this.replyText = '';
      this.replyToPostNumber = 0;
      this.replyToUsername = '';
      this.showReplyEmojiPicker = false;
      this.replyUploadedImages = [];
      this.showRichReplySheet = false;
      this.allLoadedPosts.push(created);
      if (this.streamIds.indexOf(created.id) < 0) {
        this.streamIds.push(created.id);
      }
      this.currentFloorHint = created.postNumber;
      AppPreferences.saveTopicReadFloor(this.detail.id, created.postNumber);
      this.recomputeVisiblePosts();
      this.onShowToast('回复已发布');
    } catch (err) {
      this.onShowToast(err instanceof Error ? err.message : String(err));
      throw new Error(err instanceof Error ? err.message : String(err));
    } finally {
      this.sendingReply = false;
    }
  }

  private handleLinkTap(url: string): void {
    const internal = parseInternalTopicLink(url);
    if (internal) {
      if (this.detail && internal.topicId === this.detail.id) {
        this.loadTopic(internal.postNumber);
      } else {
        this.onOpenTopicRoute({
          topicId: internal.topicId,
          title: '',
          nearPostNumber: internal.postNumber
        });
      }
      return;
    }
    this.onOpenWebUrl(url, '网页浏览');
  }

  @Builder
  private buildTopicMoreMenu() {
    Menu() {
      MenuItem({ content: '跳到 1 楼' }).onClick(() => {
        this.loadTopic(1);
      })
      MenuItem({ content: '跳到末楼' }).onClick(() => {
        if (this.detail) {
          this.loadTopic(this.detail.postsCount);
        }
      })
      MenuItem({ content: '刷新帖子' }).onClick(() => {
        this.loadTopic(this.currentFloorHint);
      })
      MenuItem({ content: '在网页中打开' }).onClick(() => {
        if (this.detail) {
          const targetUrl = `${USCF_BASE_URL}/t/${this.detail.id}/${this.currentFloorHint}`;
          this.onOpenWebUrl(targetUrl, this.detail.title);
        }
      })
    }
  }

  @Builder
  private buildFloatingHeader() {
    Row({ space: 8 }) {
      // Back (phone or in-pane stack) or Close (embedded right pane root)
      if (!this.embeddedInSplitPane || this.canPopInPane) {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.chevron_left'))
            .fontSize(20)
            .fontWeight(FontWeight.Medium)
            .fontColor([$r('app.color.glass_ink')])
        }
        .width(40)
        .height(40)
        .borderRadius(20)
        .backgroundColor(Color.Transparent)
        .attributeModifier(headerGlassModifier(this.glassStyleIndex))
        .onClick(() => {
          this.onBack();
        })
      } else {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.xmark'))
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor([$r('app.color.glass_ink')])
        }
        .width(38)
        .height(38)
        .borderRadius(19)
        .backgroundColor(Color.Transparent)
        .attributeModifier(headerGlassModifier(this.glassStyleIndex))
        .onClick(() => {
          this.onBack();
        })
      }

      Blank()

      // Grouped Liquid Glass Action Capsule
      if (this.detail) {
        Row({ space: 4 }) {
          Text(this.opOnly ? '看全部' : '只看楼主')
            .fontSize(12)
            .fontWeight(this.opOnly ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(this.opOnly ? this.accentFg : $r('app.color.glass_ink'))
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .borderRadius(15)
            .backgroundColor(this.opOnly ? this.accentColor : Color.Transparent)
            .onClick(() => {
              this.opOnly = !this.opOnly;
              this.recomputeVisiblePosts();
            })

          Text(`${this.currentFloorHint}/${this.detail.postsCount}楼`)
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.accentColor)
            .padding({ left: 8, right: 8, top: 6, bottom: 6 })
            .borderRadius(15)
            .onClick(() => {
              this.showJumpModal = true;
            })

          Button({ type: ButtonType.Circle }) {
            SymbolGlyph($r('sys.symbol.dot_grid_2x1'))
              .fontSize(16)
              .fontColor([$r('app.color.glass_ink')])
          }
          .width(32)
          .height(32)
          .backgroundColor(Color.Transparent)
          .bindMenu(
            this.buildTopicMoreMenu(),
            isSystemGlassSupported() ? { systemMaterial: createMenuGlassMaterial() } : undefined
          )
        }
        .height(40)
        .padding({ left: 4, right: 4 })
        .borderRadius(20)
        .backgroundColor(Color.Transparent)
        .attributeModifier(headerGlassModifier(this.glassStyleIndex))
      }
    }
    .width('100%')
    .height(48)
    .padding({ left: 12, right: 12 })
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      if (this.isLoading) {
        Column({ space: 12 }) {
          LoadingProgress()
            .width(36)
            .height(36)
            .color(this.accentColor)
          Text(this.routeParam.nearPostNumber > 1
            ? `正在跳转至 #${this.routeParam.nearPostNumber}楼...`
            : '正在加载帖子楼层...')
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
      } else if (this.errorMsg.length > 0 || !this.detail) {
        Column() {
          Column().height(this.topInset + 56)
          EmptyStateView({
            title: '加载失败',
            subtitle: this.errorMsg || '无法获取帖子内容',
            actionLabel: '重试',
            onAction: () => {
              this.loadTopic(this.currentFloorHint);
            }
          })
        }
        .width('100%')
        .height('100%')
      } else {
        List({ space: 0, scroller: this.listScroller }) {
          ListItem() {
            Column().height(this.topInset + 54)
              .backgroundColor($r('app.color.card_bg'))
          }

          ListItem() {
            Column({ space: 6 }) {
              Row({ space: 6 }) {
                if (findCategoryById(this.categories, this.detail.categoryId)) {
                  CategoryPill({
                    categoryName: findCategoryById(this.categories, this.detail.categoryId)!.name,
                    categoryColor: findCategoryById(this.categories, this.detail.categoryId)!.color
                  })
                }
                if (this.detail.closed) {
                  Text('已关闭')
                    .fontSize(10.5)
                    .fontColor($r('app.color.text_tertiary'))
                    .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                    .borderRadius(6)
                    .backgroundColor($r('app.color.elevated_bg'))
                }
                Blank()
                Text(`${formatCompactCount(this.detail.views)} 浏览 · ${this.detail.postsCount} 楼`)
                  .fontSize(11.5)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .width('100%')

              Text(this.detail.title)
                .fontSize(Math.round(17 * this.fontScale))
                .fontWeight(FontWeight.Bold)
                .lineHeight(Math.round(23 * this.fontScale))
                .fontColor($r('app.color.text_primary'))
                .copyOption(CopyOptions.LocalDevice)
                .width('100%')

              if (this.detail.tags.length > 0) {
                Flex({ wrap: FlexWrap.Wrap }) {
                  ForEach(this.detail.tags, (tag: string) => {
                    Text(`#${tag}`)
                      .fontSize(10.5)
                      .fontColor($r('app.color.text_secondary'))
                      .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                      .margin({ right: 5, bottom: 2 })
                      .borderRadius(7)
                      .backgroundColor($r('app.color.elevated_bg'))
                  }, (tag: string) => `dt_tag_${tag}`)
                }
                .width('100%')
              }
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 8, bottom: 10 })
            .backgroundColor($r('app.color.card_bg'))
            .border({ width: { bottom: 0.7 }, color: $r('app.color.border_subtle') })
          }

          if (this.hasMoreBefore && !this.opOnly) {
            ListItem() {
              Row() {
                Button(this.isLoadingPrev ? '正在加载前面楼层...' : '↑ 加载前面 20 楼', { type: ButtonType.Capsule })
                  .height(34)
                  .fontSize(12)
                  .backgroundColor($r('app.color.surface_tint'))
                  .fontColor(this.accentColor)
                  .onClick(() => {
                    this.loadMoreBefore();
                  })
              }
              .width('100%')
              .justifyContent(FlexAlign.Center)
              .padding({ top: 4, bottom: 4 })
            }
          }

          LazyForEach(this.postSource, (post: DiscoursePost) => {
            ListItem() {
              PostItemView({
                post: post,
                topicAuthorUsername: this.detail ? this.detail.authorUsername : '',
                fontScale: this.fontScale,
                onAuthorTap: this.onOpenAuthor,
                onReactTap: (p: DiscoursePost, rxId: string) => {
                  this.handleReactionTap(p, rxId);
                },
                onBookmarkTap: (p: DiscoursePost) => {
                  this.handleBookmarkTap(p);
                },
                onReplyTap: (p: DiscoursePost) => {
                  this.replyToPostNumber = p.postNumber;
                  this.replyToUsername = p.username;
                },
                onLinkTap: (url: string) => {
                  this.handleLinkTap(url);
                },
                onImageTap: this.onPreviewImage,
                onJumpToFloor: (floorNum: number) => {
                  this.loadTopic(floorNum);
                }
              })
            }
          }, (post: DiscoursePost) => `post_${post.id}_${this.reactionKeySignature(post)}_${post.bookmarked}_${post.bookmarkId}`)

          ListItem() {
            Row({ space: 8 }) {
              if (this.isLoadingMore) {
                LoadingProgress()
                  .width(18)
                  .height(18)
                  .color(this.accentColor)
                Text('正在加载后续楼层...')
                  .fontSize(12)
                  .fontColor($r('app.color.text_tertiary'))
              } else if (this.hasMoreAfter) {
                Button('加载更多楼层', { type: ButtonType.Capsule })
                  .height(34)
                  .fontSize(12)
                  .backgroundColor($r('app.color.elevated_bg'))
                  .fontColor(this.accentColor)
                  .onClick(() => {
                    this.loadMoreAfter();
                  })
              } else {
                Text(`— 已显示全部 ${this.detail.postsCount} 楼 —`)
                  .fontSize(12)
                  .fontColor($r('app.color.text_tertiary'))
              }
            }
            .width('100%')
            .justifyContent(FlexAlign.Center)
            .padding({ top: 12, bottom: this.bottomInset + 96 })
          }
        }
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.card_bg'))
        .onScrollIndex((start: number) => {
          const headerOffset = this.hasMoreBefore && !this.opOnly ? 3 : 2;
          const postIdx = Math.max(0, start - headerOffset);
          const count = this.postSource.totalCount();
          if (count > 0 && postIdx < count) {
            const p = this.postSource.getData(postIdx);
            if (p && p.postNumber > 0 && p.postNumber !== this.currentFloorHint) {
              this.currentFloorHint = p.postNumber;
              if (this.detail) {
                this.scheduleSaveFloor(this.detail.id, p.postNumber);
              }
            }
          }
        })
        .onReachEnd(() => {
          if (this.hasMoreAfter && !this.isLoadingMore) {
            this.loadMoreAfter();
          }
        })
      }

      // Soft matched-hue status-bar fade mask (zero gray band)
      Column()
        .width('100%')
        .height(this.topInset + 14)
        .linearGradient({
          angle: 180,
          colors: [[$r('app.color.card_bg'), 0.0], [$r('app.color.card_bg'), 0.58], [$r('app.color.card_bg_fade'), 1.0]]
        })
        .hitTestBehavior(HitTestMode.None)

      // Floating Liquid Glass Top Header Bar
      Navigation()
        .mode(NavigationMode.Stack)
        .titleMode(NavigationTitleMode.Mini)
        .hideBackButton(true)
        .hideToolBar(true)
        .title({ builder: this.buildFloatingHeader, height: 48 }, { backgroundColor: Color.Transparent })
        .width('100%')
        .height(48)
        .margin({ top: this.topInset + 4 })
        .backgroundColor(Color.Transparent)
        .clip(false)
        .hitTestBehavior(HitTestMode.Transparent)

      // Floating Liquid Glass Bottom Reply Capsule with 1-tap Image Upload + Sticker Picker + Rich Composer
      if (this.detail && !this.detail.closed && !this.detail.archived) {
        Column({ space: 6 }) {
          if (this.showReplyEmojiPicker) {
            EmojiPickerPanel({
              panelHeight: 204,
              onSelectEmoji: (shortcode: string) => {
                this.replyText = this.replyText.length > 0 && !this.replyText.endsWith(' ')
                  ? `${this.replyText} ${shortcode} `
                  : `${this.replyText}${shortcode} `;
              },
              onClose: () => {
                this.showReplyEmojiPicker = false;
              }
            })
          }

          if (this.replyToPostNumber > 0 || this.replyUploadedImages.length > 0) {
            Row({ space: 8 }) {
              if (this.replyToPostNumber > 0) {
                Text(`↳ 回复 #${this.replyToPostNumber}楼 @${this.replyToUsername}`)
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.accentColor)
                Text('×')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_tertiary'))
                  .onClick(() => {
                    this.replyToPostNumber = 0;
                    this.replyToUsername = '';
                  })
              }
              if (this.replyUploadedImages.length > 0) {
                Text(`已附 ${this.replyUploadedImages.length} 图`)
                  .fontSize(11.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.accentColor)
              }
            }
            .padding({ left: 12, right: 12, top: 5, bottom: 5 })
            .borderRadius(14)
            .backgroundBlurStyle(BlurStyle.COMPONENT_ULTRA_THICK)
            .border({ width: 0.75, color: $r('app.color.glass_border') })
          }

          Stack({ alignContent: Alignment.Center }) {
            LiquidGlassBackdrop({
              widthVp: this.replyBarWidth,
              heightVp: 48
            })

            Row({ space: 4 }) {
              // 1-Tap Photo Picker -> Upload -> Insert Markdown!
              Button({ type: ButtonType.Circle }) {
                if (this.uploadingReplyImage) {
                  LoadingProgress().width(16).height(16).color(this.accentColor)
                } else {
                  SymbolGlyph($r('sys.symbol.ohos_photo'))
                    .fontSize(17)
                    .fontColor([$r('app.color.glass_ink')])
                }
              }
              .width(32)
              .height(32)
              .backgroundColor(Color.Transparent)
              .onClick(() => {
                this.handleInlineReplyImageUpload();
              })

              // 1-Tap Official Sticker / Emoji Picker toggle
              Button({ type: ButtonType.Circle }) {
                SymbolGlyph($r('sys.symbol.face_smiling'))
                  .fontSize(17)
                  .fontColor([this.showReplyEmojiPicker ? this.accentColor : $r('app.color.glass_ink')])
              }
              .width(32)
              .height(32)
              .backgroundColor(Color.Transparent)
              .onClick(() => {
                this.showReplyEmojiPicker = !this.showReplyEmojiPicker;
              })

              TextInput({
                placeholder: this.currentUser ? '写下回复...' : '登录后即可回复...',
                text: this.replyText
              })
                .layoutWeight(1)
                .height(40)
                .fontSize(14)
                .backgroundColor(Color.Transparent)
                .fontColor($r('app.color.glass_ink'))
                .onChange((val: string) => {
                  this.replyText = val;
                })

              // Expand to full Discourse rich Markdown & Image Composer
              Button({ type: ButtonType.Circle }) {
                SymbolGlyph($r('sys.symbol.square_and_pencil'))
                  .fontSize(15)
                  .fontColor([$r('app.color.glass_ink')])
              }
              .width(30)
              .height(30)
              .backgroundColor(Color.Transparent)
              .onClick(() => {
                if (!this.currentUser) {
                  this.onRequestLogin();
                } else {
                  this.showReplyEmojiPicker = false;
                  this.showRichReplySheet = true;
                }
              })

              Button({ type: ButtonType.Circle }) {
                if (this.sendingReply) {
                  LoadingProgress().width(16).height(16).color(this.accentFg)
                } else {
                  SymbolGlyph($r('sys.symbol.paperplane_fill'))
                    .fontSize(16)
                    .fontColor([this.accentFg])
                }
              }
              .width(36)
              .height(36)
              .enabled(!this.sendingReply && !this.uploadingReplyImage)
              .backgroundColor(this.accentColor)
              .onClick(() => {
                this.showReplyEmojiPicker = false;
                this.submitReplyRaw(this.replyText).catch(() => {});
              })
            }
            .width('100%')
            .height(48)
            .padding({ left: 6, right: 6 })
          }
          .width('100%')
          .height(48)
          .onAreaChange((_old: Area, area: Area) => {
            const w = Number(area.width);
            if (!isNaN(w) && w > 80 && Math.abs(w - this.replyBarWidth) > 1) {
              this.replyBarWidth = w;
            }
          })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ left: 12, right: 12 })
        .position({ x: 0, y: '100%' })
        .translate({
          y: -(this.bottomInset + 8 + 48
            + ((this.replyToPostNumber > 0 || this.replyUploadedImages.length > 0) ? 32 : 0)
            + (this.showReplyEmojiPicker ? 210 : 0))
        })
        .hitTestBehavior(HitTestMode.Transparent)
      }

      if (this.showJumpModal && this.detail) {
        FloorJumpOverlay({
          totalFloors: this.detail.postsCount,
          currentFloor: this.currentFloorHint,
          onDismiss: () => {
            this.showJumpModal = false;
          },
          onJump: (floor: number) => {
            this.showJumpModal = false;
            this.loadTopic(floor);
          }
        })
      }

      if (this.showRichReplySheet && this.detail) {
        ComposeTopicOverlay({
          categories: this.categories,
          replyMode: true,
          replyHeaderTitle: this.replyToPostNumber > 0
            ? `回复 #${this.replyToPostNumber}楼 @${this.replyToUsername} · ${this.detail.title}`
            : `回复主题 · ${this.detail.title}`,
          initialBody: this.replyText,
          onDismiss: () => {
            this.showRichReplySheet = false;
          },
          onSubmit: async (_title: string, body: string): Promise<void> => {
            await this.submitReplyRaw(body);
          }
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.card_bg'))
  }
}
