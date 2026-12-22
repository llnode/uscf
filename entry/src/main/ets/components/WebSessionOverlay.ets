import { AppLogger } from '../core/AppLogger';
import { APP_STORAGE_BOTTOM_INSET, APP_STORAGE_TOP_INSET } from '../EntryAbility';
import { BridgeReadinessResult, BridgeState, USCF_BASE_URL, WebOverlayMode } from '../model/DiscourseModels';
import { USCF_IDLE_BRIDGE_URL, WebApiBridge } from '../service/WebApiBridge';

@Component
export struct WebSessionOverlay {
  @Prop @Watch('onOverlayModeChanged') overlayMode: WebOverlayMode = WebOverlayMode.HIDDEN;
  @Prop overlayTitle: string = '美卡论坛';
  @StorageProp(APP_STORAGE_TOP_INSET) topInset: number = 36;
  @StorageProp(APP_STORAGE_BOTTOM_INSET) bottomInset: number = 16;

  @State private pageTitle: string = '美卡论坛';
  @State private currentUrl: string = USCF_IDLE_BRIDGE_URL;
  @State private loadProgress: number = 0;

  onClose: () => void = () => {};
  onVerifiedOrLoggedIn: (probe: BridgeReadinessResult) => void = () => {};

  private bridge: WebApiBridge = WebApiBridge.getInstance();
  private pollTimerId: number = -1;
  private startupTimerId: number = -1;

  aboutToDisappear(): void {
    this.stopPollTimer();
    if (this.startupTimerId >= 0) {
      clearTimeout(this.startupTimerId);
      this.startupTimerId = -1;
    }
  }

  onOverlayModeChanged(): void {
    if (this.overlayMode === WebOverlayMode.LOGIN || this.overlayMode === WebOverlayMode.CLOUDFLARE_VERIFY) {
      this.startPollTimer();
    } else {
      this.stopPollTimer();
    }
  }

  private startPollTimer(): void {
    this.stopPollTimer();
    this.pollTimerId = setInterval(() => {
      if (this.overlayMode !== WebOverlayMode.LOGIN && this.overlayMode !== WebOverlayMode.CLOUDFLARE_VERIFY) {
        this.stopPollTimer();
        return;
      }
      this.bridge.probeReadiness().then((probe: BridgeReadinessResult) => {
        if (this.overlayMode === WebOverlayMode.CLOUDFLARE_VERIFY && probe.ready && !probe.challengeDetected) {
          this.stopPollTimer();
          this.onVerifiedOrLoggedIn(probe);
        } else if (this.overlayMode === WebOverlayMode.LOGIN && probe.ready && probe.loggedIn) {
          this.stopPollTimer();
          this.onVerifiedOrLoggedIn(probe);
        }
      }).catch(() => {});
    }, 2200);
  }

  private stopPollTimer(): void {
    if (this.pollTimerId >= 0) {
      clearInterval(this.pollTimerId);
      this.pollTimerId = -1;
    }
  }

  private headerLabel(): string {
    if (this.overlayMode === WebOverlayMode.CLOUDFLARE_VERIFY) {
      return 'Cloudflare 安全验证';
    }
    if (this.overlayMode === WebOverlayMode.LOGIN) {
      return '登录美卡论坛';
    }
    return this.pageTitle.length > 0 ? this.pageTitle : this.overlayTitle;
  }

  private helperBannerText(): string {
    if (this.overlayMode === WebOverlayMode.CLOUDFLARE_VERIFY) {
      return '请完成页面中的 Cloudflare 人机验证，通过后将自动返回原生界面';
    }
    if (this.overlayMode === WebOverlayMode.LOGIN) {
      return '请使用你的美卡论坛账号登录，登录成功后将自动同步会话';
    }
    return '';
  }

  private async handleManualCheck(): Promise<void> {
    const probe = await this.bridge.onWebPageFinished(this.currentUrl);
    if (probe.ready) {
      this.onVerifiedOrLoggedIn(probe);
    }
  }

  build() {
    Column() {
      // Top toolbar (only meaningful when visible)
      Column() {
        Row({ space: 10 }) {
          Button('关闭', { type: ButtonType.Capsule })
            .height(32)
            .fontSize(13)
            .backgroundColor($r('app.color.elevated_bg'))
            .fontColor($r('app.color.text_primary'))
            .onClick(() => {
              this.onClose();
            })

          if (this.overlayMode === WebOverlayMode.BROWSE) {
            Button('‹', { type: ButtonType.Circle })
              .width(32)
              .height(32)
              .fontSize(16)
              .backgroundColor($r('app.color.elevated_bg'))
              .fontColor($r('app.color.text_primary'))
              .onClick(() => {
                try {
                  if (this.bridge.controller.accessBackward()) {
                    this.bridge.controller.backward();
                  }
                } catch (_) {
                  // Ignore
                }
              })
          }

          Column({ space: 1 }) {
            Text(this.headerLabel())
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(this.currentUrl)
              .fontSize(10)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Button('刷新', { type: ButtonType.Capsule })
            .height(32)
            .fontSize(12)
            .backgroundColor($r('app.color.elevated_bg'))
            .fontColor($r('app.color.text_primary'))
            .onClick(() => {
              this.bridge.reload();
            })

          if (this.overlayMode === WebOverlayMode.CLOUDFLARE_VERIFY || this.overlayMode === WebOverlayMode.LOGIN) {
            Button('已完成', { type: ButtonType.Capsule })
              .height(32)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .backgroundColor($r('app.color.accent_primary'))
              .fontColor($r('app.color.accent_on_primary'))
              .onClick(() => {
                this.handleManualCheck();
              })
          }
        }
        .width('100%')
        .padding({
          left: 14,
          right: 14,
          top: this.topInset + 8,
          bottom: 10
        })
        .backgroundColor($r('app.color.card_bg'))

        if (this.loadProgress > 0 && this.loadProgress < 100) {
          Progress({ value: this.loadProgress, total: 100, type: ProgressType.Linear })
            .width('100%')
            .height(2)
            .color($r('app.color.accent_primary'))
        }

        if (this.helperBannerText().length > 0) {
          Text(this.helperBannerText())
            .width('100%')
            .fontSize(12)
            .fontColor($r('app.color.warning_text'))
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .backgroundColor($r('app.color.warning_bg'))
        }
      }
      .width('100%')

      // Single persistent ArkWeb host (boots on lightweight 1.5KB /robots.txt to avoid background Ember/MessageBus heat)
      Web({ src: USCF_IDLE_BRIDGE_URL, controller: this.bridge.controller })
        .javaScriptAccess(true)
        .domStorageAccess(true)
        .databaseAccess(true)
        .fileAccess(false)
        .mixedMode(MixedMode.Compatible)
        .javaScriptProxy({
          object: this.bridge.proxyObject,
          name: this.bridge.getProxyName(),
          methodList: ['onBridgeMessage'],
          controller: this.bridge.controller
        })
        .onControllerAttached(() => {
          AppLogger.info('WebSessionOverlay onControllerAttached');
          this.bridge.setControllerAttached(true);
          if (this.startupTimerId >= 0) {
            clearTimeout(this.startupTimerId);
          }
          this.startupTimerId = setTimeout(() => {
            this.startupTimerId = -1;
            if (this.bridge.getState() !== BridgeState.READY) {
              AppLogger.info('WebSessionOverlay startup fallback readiness probe');
              this.bridge.onWebPageFinished(this.currentUrl).catch(() => {});
            }
          }, 3000);
        })
        .onTitleReceive((event) => {
          if (event && event.title) {
            this.pageTitle = event.title;
          }
        })
        .onProgressChange((event) => {
          if (event) {
            this.loadProgress = event.newProgress;
          }
        })
        .onErrorReceive((event) => {
          if (event && event.request && event.request.isMainFrame()) {
            const info = event.error ? event.error.getErrorInfo() : '页面加载错误';
            this.bridge.reportNetworkError(info);
          }
        })
        .onPageEnd((event) => {
          const url = event && event.url ? event.url : this.currentUrl;
          this.currentUrl = url;
          this.loadProgress = 100;
          this.bridge.onWebPageFinished(url).then((probe: BridgeReadinessResult) => {
            if (this.overlayMode === WebOverlayMode.CLOUDFLARE_VERIFY && probe.ready && !probe.challengeDetected) {
              this.onVerifiedOrLoggedIn(probe);
            } else if (this.overlayMode === WebOverlayMode.LOGIN && probe.ready && probe.loggedIn) {
              this.onVerifiedOrLoggedIn(probe);
            }
          }).catch(() => {});
        })
        .layoutWeight(1)
        .width('100%')
        .padding({ bottom: this.bottomInset })
    }
    .width(this.overlayMode === WebOverlayMode.HIDDEN ? 1 : '100%')
    .height(this.overlayMode === WebOverlayMode.HIDDEN ? 1 : '100%')
    .backgroundColor($r('app.color.page_bg'))
    .zIndex(this.overlayMode === WebOverlayMode.HIDDEN ? 0 : 100)
    .opacity(this.overlayMode === WebOverlayMode.HIDDEN ? 0 : 1)
    .enabled(this.overlayMode !== WebOverlayMode.HIDDEN)
    .accessibilityLevel(this.overlayMode === WebOverlayMode.HIDDEN ? 'no-hide-descendants' : 'auto')
    .hitTestBehavior(this.overlayMode === WebOverlayMode.HIDDEN ? HitTestMode.None : HitTestMode.Default)
  }
}
