import { getTrustLevelMeta } from '../core/DiscourseParsers';
import { BridgeState, DiscourseCategory } from '../model/DiscourseModels';
import { WebApiBridge } from '../service/WebApiBridge';
import { getInitialChar, pickAvatarBgColor } from '../state/AppStore';

@Component
export struct AvatarBadge {
  @Prop @Watch('onImageUrlChanged') imageUrl: string = '';
  @Prop username: string = '';
  @Prop avatarSize: number = 36;
  @State private resolvedSrc: string = '';
  @State private useFallbackMonogram: boolean = false;
  @State private triedBridgeFallback: boolean = false;

  aboutToAppear(): void {
    this.syncFromProp();
  }

  onImageUrlChanged(): void {
    this.syncFromProp();
  }

  private syncFromProp(): void {
    this.resolvedSrc = this.imageUrl;
    this.useFallbackMonogram = this.imageUrl.trim().length === 0;
    this.triedBridgeFallback = false;
  }

  private handleImageError(): void {
    const canTryOrigin = !this.triedBridgeFallback && (
      this.imageUrl.startsWith('https://www.uscardforum.com') ||
      this.imageUrl.startsWith('https://www-cdn.uscardforum.com')
    );
    if (canTryOrigin) {
      this.triedBridgeFallback = true;
      const originUrl = this.imageUrl.replace('https://www-cdn.uscardforum.com', 'https://www.uscardforum.com');
      WebApiBridge.getInstance().fetchSameOriginImageDataUri(originUrl).then((dataUri: string) => {
        if (dataUri.startsWith('data:image/')) {
          this.resolvedSrc = dataUri;
          this.useFallbackMonogram = false;
        } else {
          this.useFallbackMonogram = true;
        }
      }).catch(() => {
        this.useFallbackMonogram = true;
      });
    } else {
      this.useFallbackMonogram = true;
    }
  }

  build() {
    if (!this.useFallbackMonogram && this.resolvedSrc.length > 0) {
      Image(this.resolvedSrc)
        .width(this.avatarSize)
        .height(this.avatarSize)
        .borderRadius(this.avatarSize / 2)
        .objectFit(ImageFit.Cover)
        .backgroundColor($r('app.color.elevated_bg'))
        .onError(() => {
          this.handleImageError();
        })
    } else {
      Stack({ alignContent: Alignment.Center }) {
        Circle()
          .width(this.avatarSize)
          .height(this.avatarSize)
          .fill(pickAvatarBgColor(this.username))
        Text(getInitialChar(this.username))
          .fontSize(Math.max(11, Math.floor(this.avatarSize * 0.44)))
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
      }
      .width(this.avatarSize)
      .height(this.avatarSize)
    }
  }
}

@Component
export struct TrustLevelPill {
  @Prop trustLevel: number = 0;

  build() {
    Row() {
      Text(getTrustLevelMeta(this.trustLevel).label)
        .fontSize(10)
        .fontWeight(FontWeight.Medium)
        .fontColor(getTrustLevelMeta(this.trustLevel).textColor)
    }
    .padding({ left: 6, right: 6, top: 2, bottom: 2 })
    .borderRadius(6)
    .backgroundColor(getTrustLevelMeta(this.trustLevel).bgColor)
  }
}

@Component
export struct CategoryPill {
  @Prop categoryName: string = '';
  @Prop categoryColor: string = '#1D4ED8';

  build() {
    if (this.categoryName.length > 0) {
      Row({ space: 5 }) {
        Circle()
          .width(7)
          .height(7)
          .fill(this.categoryColor)
        Text(this.categoryName)
          .fontSize(11)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
      .borderRadius(8)
      .backgroundColor($r('app.color.elevated_bg'))
    }
  }
}

@Component
export struct BridgeStatusBanner {
  @Prop bridgeState: BridgeState = BridgeState.IDLE;
  @Prop statusMessage: string = '';
  onVerifyTap: () => void = () => {};
  onRetryTap: () => void = () => {};

  build() {
    if (this.bridgeState === BridgeState.CHALLENGE_REQUIRED) {
      Row({ space: 10 }) {
        Column({ space: 2 }) {
          Text('需要完成 Cloudflare 安全验证')
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.warning_text'))
          Text('通过验证后将自动恢复原生浏览与发帖')
            .fontSize(11)
            .fontColor($r('app.color.warning_text'))
            .opacity(0.85)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Button('去验证', { type: ButtonType.Capsule, stateEffect: true })
          .height(30)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .backgroundColor($r('app.color.accent_primary'))
          .fontColor($r('app.color.accent_on_primary'))
          .onClick(() => {
            this.onVerifyTap();
          })
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 10, bottom: 10 })
      .backgroundColor($r('app.color.warning_bg'))
    } else if (this.bridgeState === BridgeState.CONNECTING || this.bridgeState === BridgeState.IDLE) {
      Row({ space: 8 }) {
        LoadingProgress()
          .width(16)
          .height(16)
          .color($r('app.color.accent_primary'))
        Text(this.statusMessage.length > 0 ? this.statusMessage : '正在建立美卡论坛安全会话...')
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .layoutWeight(1)
        Text('查看')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.accent_primary'))
          .onClick(() => {
            this.onVerifyTap();
          })
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      .backgroundColor($r('app.color.surface_tint'))
    } else if (this.bridgeState === BridgeState.ERROR) {
      Row({ space: 10 }) {
        Text(this.statusMessage.length > 0 ? this.statusMessage : '连接美卡论坛失败')
          .fontSize(12)
          .fontColor($r('app.color.danger'))
          .layoutWeight(1)
        Button('重试', { type: ButtonType.Capsule })
          .height(28)
          .fontSize(12)
          .backgroundColor($r('app.color.elevated_bg'))
          .fontColor($r('app.color.text_primary'))
          .onClick(() => {
            this.onRetryTap();
          })
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      .backgroundColor($r('app.color.card_bg'))
    }
  }
}

@Component
export struct EmptyStateView {
  @Prop title: string = '暂无内容';
  @Prop subtitle: string = '';
  @Prop actionLabel: string = '';
  onAction: () => void = () => {};

  build() {
    Column({ space: 10 }) {
      Text(this.title)
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      if (this.subtitle.length > 0) {
        Text(this.subtitle)
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .textAlign(TextAlign.Center)
          .constraintSize({ maxWidth: 280 })
      }
      if (this.actionLabel.length > 0) {
        Button(this.actionLabel, { type: ButtonType.Capsule, stateEffect: true })
          .height(36)
          .padding({ left: 20, right: 20 })
          .margin({ top: 6 })
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .backgroundColor($r('app.color.accent_primary'))
          .fontColor($r('app.color.accent_on_primary'))
          .onClick(() => {
            this.onAction();
          })
      }
    }
    .width('100%')
    .padding({ top: 64, bottom: 64, left: 24, right: 24 })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
}

export function getCategoryLabel(cat: DiscourseCategory | undefined): string {
  return cat ? cat.name : '';
}

export function getCategoryHex(cat: DiscourseCategory | undefined): string {
  return cat ? cat.color : '#1D4ED8';
}
