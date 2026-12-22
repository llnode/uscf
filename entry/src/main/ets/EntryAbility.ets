import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { display, KeyboardAvoidMode, window } from '@kit.ArkUI';
import { webview } from '@kit.ArkWeb';
import { AppLogger } from './core/AppLogger';
import { syncAppIconForColorMode, syncSavedAppIconOnLaunch } from './service/AppIconService';
import { AppPreferences, ThemeModeType } from './service/AppPreferences';
import { WebApiBridge } from './service/WebApiBridge';

export const APP_STORAGE_TOP_INSET: string = 'uscfTopInset';
export const APP_STORAGE_BOTTOM_INSET: string = 'uscfBottomInset';
export const APP_STORAGE_IS_DARK: string = 'uscfIsDark';
export const APP_STORAGE_DEVICE_IS_DARK: string = 'uscfDeviceIsDark';
export const APP_STORAGE_WINDOW_WIDTH: string = 'uscfWindowWidth';

export default class EntryAbility extends UIAbility {
  private mainWindow?: window.Window;
  private lastSystemColorMode: ConfigurationConstant.ColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
  private foldStatusCb?: (status: display.FoldStatus) => void;
  private displayChangeCb?: (displayId: number) => void;
  private hasBeenBackgrounded: boolean = false;

  private applyThemeMode(mode: ThemeModeType): void {
    try {
      const appCtx = this.context.getApplicationContext();
      if (mode === 'light') {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
        AppStorage.setOrCreate<boolean>(APP_STORAGE_IS_DARK, false);
        this.updateSystemBars(false);
      } else if (mode === 'dark') {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
        AppStorage.setOrCreate<boolean>(APP_STORAGE_IS_DARK, true);
        this.updateSystemBars(true);
      } else {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
        const sysDark = this.lastSystemColorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
        AppStorage.setOrCreate<boolean>(APP_STORAGE_IS_DARK, sysDark);
        this.updateSystemBars(sysDark);
      }
    } catch (_) {
      // Ignore on unsupported runtime
    }
  }

  private updateSystemBars(isDark: boolean): void {
    const win = this.mainWindow;
    if (!win) {
      return;
    }
    try {
      const barProps: window.SystemBarProperties = {
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000',
        statusBarContentColor: isDark ? '#F1F5F9' : '#0F172A',
        navigationBarContentColor: isDark ? '#F1F5F9' : '#0F172A'
      };
      win.setWindowSystemBarProperties(barProps).catch(() => {});
    } catch (_) {
      // Ignore on unsupported window modes
    }
  }

  private syncWindowMetrics(win: window.Window): void {
    try {
      const uiContext = win.getUIContext();
      const props = win.getWindowProperties();
      const widthVp = Math.round(uiContext.px2vp(props.windowRect.width));
      const prevWidth = AppStorage.get<number>(APP_STORAGE_WINDOW_WIDTH) ?? 0;
      if (!isNaN(widthVp) && widthVp > 100) {
        AppStorage.setOrCreate<number>(APP_STORAGE_WINDOW_WIDTH, widthVp);
        if (Math.abs(widthVp - prevWidth) >= 12) {
          AppLogger.info(`Window width changed: ${prevWidth}vp -> ${widthVp}vp (px=${props.windowRect.width})`);
        }
      }

      const sysArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const navArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const topVp = uiContext.px2vp(Math.max(0, sysArea.topRect.height));
      const bottomVp = uiContext.px2vp(Math.max(0, navArea.bottomRect.height));
      AppStorage.setOrCreate<number>(APP_STORAGE_TOP_INSET, topVp);
      AppStorage.setOrCreate<number>(APP_STORAGE_BOTTOM_INSET, bottomVp);
    } catch (_) {
      AppStorage.setOrCreate<number>(APP_STORAGE_TOP_INSET, 36);
      AppStorage.setOrCreate<number>(APP_STORAGE_BOTTOM_INSET, 16);
    }
  }

  private scheduleMetricsSync(): void {
    const winRef = this.mainWindow;
    if (!winRef) {
      return;
    }
    this.syncWindowMetrics(winRef);
    setTimeout(() => {
      if (this.mainWindow === winRef) {
        this.syncWindowMetrics(winRef);
      }
    }, 120);
    setTimeout(() => {
      if (this.mainWindow === winRef) {
        this.syncWindowMetrics(winRef);
      }
    }, 380);
  }

  private resolveDeviceIsDark(): boolean {
    if (AppPreferences.getThemeMode() === 'system') {
      return this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    }
    return this.lastSystemColorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
  }

  onCreate(_want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    const initialMode = this.context.config.colorMode ?? ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
    this.lastSystemColorMode = initialMode;
    const isDark = initialMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    AppStorage.setOrCreate<boolean>(APP_STORAGE_IS_DARK, isDark);
    AppStorage.setOrCreate<boolean>(APP_STORAGE_DEVICE_IS_DARK, isDark);
    AppStorage.setOrCreate<number>(APP_STORAGE_TOP_INSET, 36);
    AppStorage.setOrCreate<number>(APP_STORAGE_BOTTOM_INSET, 16);
    AppStorage.setOrCreate<number>(APP_STORAGE_WINDOW_WIDTH, 400);

    try {
      webview.WebviewController.initializeWebEngine();
    } catch (_) {
      // Web engine may already be initialized
    }
    AppPreferences.init(this.context);
    AppPreferences.registerThemeModeHook((mode: ThemeModeType) => {
      this.applyThemeMode(mode);
    });
    const savedMode = AppPreferences.getThemeMode();
    if (savedMode !== 'system') {
      this.applyThemeMode(savedMode);
    }
  }

  onForeground(): void {
    WebApiBridge.getInstance().setWebActive(true);
    this.scheduleMetricsSync();
    if (this.hasBeenBackgrounded) {
      this.hasBeenBackgrounded = false;
      const deviceDark = this.resolveDeviceIsDark();
      AppStorage.setOrCreate<boolean>(APP_STORAGE_DEVICE_IS_DARK, deviceDark);
      syncAppIconForColorMode(
        this.context,
        AppPreferences.getAppIconPair(),
        AppPreferences.getAppIconMode(),
        deviceDark
      ).catch(() => {});
    }
  }

  onBackground(): void {
    this.hasBeenBackgrounded = true;
    WebApiBridge.getInstance().setWebActive(false);
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    if (AppPreferences.getThemeMode() === 'system') {
      this.lastSystemColorMode = newConfig.colorMode ?? ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
    }
    const isDark = newConfig.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    const deviceDark = this.lastSystemColorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    AppStorage.setOrCreate<boolean>(APP_STORAGE_IS_DARK, isDark);
    AppStorage.setOrCreate<boolean>(APP_STORAGE_DEVICE_IS_DARK, deviceDark);
    this.updateSystemBars(isDark);
    this.scheduleMetricsSync();
    syncAppIconForColorMode(
      this.context,
      AppPreferences.getAppIconPair(),
      AppPreferences.getAppIconMode(),
      deviceDark
    ).catch(() => {});
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', () => {
      windowStage.getMainWindow().then((win: window.Window) => {
        this.mainWindow = win;
        win.setWindowLayoutFullScreen(true).catch(() => {});
        try {
          win.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
        } catch (_) {
          // Best-effort keyboard resize mode
        }
        const isDark = AppStorage.get<boolean>(APP_STORAGE_IS_DARK) ?? false;
        this.updateSystemBars(isDark);
        this.scheduleMetricsSync();

        win.on('windowSizeChange', (size: window.Size) => {
          try {
            const widthVp = Math.round(win.getUIContext().px2vp(size.width));
            if (!isNaN(widthVp) && widthVp > 100) {
              AppStorage.setOrCreate<number>(APP_STORAGE_WINDOW_WIDTH, widthVp);
            }
            this.scheduleMetricsSync();
          } catch (_) {
            // Ignore resize conversion errors
          }
        });
        win.on('avoidAreaChange', () => {
          this.syncWindowMetrics(win);
        });

        // Listen for foldable hinge transitions & display density changes
        try {
          this.foldStatusCb = (_status: display.FoldStatus) => {
            this.scheduleMetricsSync();
          };
          display.on('foldStatusChange', this.foldStatusCb);
        } catch (_) {
          // Non-foldable device
        }
        try {
          this.displayChangeCb = (_displayId: number) => {
            this.scheduleMetricsSync();
          };
          display.on('change', this.displayChangeCb);
        } catch (_) {
          // Ignore display change unsupported
        }

        // Sync desktop launcher icon with saved pair + current device light/dark mode after first frame renders
        setTimeout(() => {
          try {
            const deviceDark = this.resolveDeviceIsDark();
            AppStorage.setOrCreate<boolean>(APP_STORAGE_DEVICE_IS_DARK, deviceDark);
            syncSavedAppIconOnLaunch(
              this.context,
              AppPreferences.getAppIconPair(),
              AppPreferences.getAppIconMode(),
              deviceDark
            ).catch(() => {});
          } catch (_) {
            // Ignore launch icon sync errors
          }
        }, 800);
      }).catch(() => {});
    });
  }

  onWindowStageDestroy(): void {
    try {
      if (this.foldStatusCb) {
        display.off('foldStatusChange', this.foldStatusCb);
        this.foldStatusCb = undefined;
      }
    } catch (_) {
      // Ignore
    }
    try {
      if (this.displayChangeCb) {
        display.off('change', this.displayChangeCb);
        this.displayChangeCb = undefined;
      }
    } catch (_) {
      // Ignore
    }
    this.mainWindow = undefined;
  }
}
