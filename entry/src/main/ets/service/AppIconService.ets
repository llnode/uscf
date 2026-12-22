import { bundleManager, common, ConfigurationConstant } from '@kit.AbilityKit';
import { appInfoManager } from '@kit.AppGalleryKit';
import { BusinessError, deviceInfo } from '@kit.BasicServicesKit';
import { image } from '@kit.ImageKit';
import { AppLogger } from '../core/AppLogger';
import {
  DEFAULT_USCF_ICON_MODE,
  DEFAULT_USCF_ICON_PAIR,
  normalizeIconMode,
  normalizeIconPairId,
  resolveEffectiveIconDark,
  resolveTargetAlternateIconName,
  UscfIconMode,
  UscfIconPairId
} from '../core/AppIconPolicy';

export interface AppIconApplyResult {
  desktopUpdated: boolean;
  missionUpdated: boolean;
  errorCode: number;
  targetName: string;
}

export interface IconPairResources {
  light: Resource;
  dark: Resource;
}

const ERR_NO_ALTERNATE_ICON_ENABLED: number = 17700309;

let iconApplyQueue: Promise<void> = Promise.resolve();

function enqueueIconOp<T>(op: () => Promise<T>): Promise<T> {
  const result = iconApplyQueue.then(op, op);
  iconApplyQueue = result.then(() => undefined, () => undefined);
  return result;
}

export function appIconPairResources(pairId?: string): IconPairResources {
  const safe = normalizeIconPairId(pairId);
  if (safe === 'b1') {
    return {
      light: $r('app.media.app_icon_b1_light'),
      dark: $r('app.media.app_icon_b1_dark')
    };
  }
  if (safe === 'b2') {
    return {
      light: $r('app.media.app_icon_b2_light'),
      dark: $r('app.media.app_icon_b2_dark')
    };
  }
  if (safe === 'b3') {
    return {
      light: $r('app.media.app_icon_b3_light'),
      dark: $r('app.media.app_icon_b3_dark')
    };
  }
  return {
    light: $r('app.media.app_icon_b4_light'),
    dark: $r('app.media.app_icon_b4_dark')
  };
}

export function appIconResource(
  pairId: string | undefined = DEFAULT_USCF_ICON_PAIR,
  deviceIsDark: boolean = false,
  mode: string | undefined = DEFAULT_USCF_ICON_MODE
): Resource {
  const pairRes = appIconPairResources(pairId);
  const useDark = resolveEffectiveIconDark(normalizeIconMode(mode), deviceIsDark);
  return useDark ? pairRes.dark : pairRes.light;
}

async function readEnabledAlternateIconName(): Promise<string | undefined> {
  if (deviceInfo.sdkApiVersion < 26) {
    return undefined;
  }
  try {
    const list: bundleManager.AlternateIconInfo[] = await bundleManager.getAlternateIcons();
    for (let i = 0; i < list.length; i++) {
      if (list[i].enabled) {
        return list[i].iconName;
      }
    }
    return '';
  } catch (_) {
    return undefined;
  }
}

async function applyMissionWindowIconDirect(
  context: common.UIAbilityContext,
  safePair: UscfIconPairId,
  safeMode: UscfIconMode,
  deviceIsDark: boolean
): Promise<boolean> {
  // HarmonyOS phones return 801 for setMissionWindowIcon; apply on tablet / 2in1 only.
  if (deviceInfo.deviceType === 'phone' || deviceInfo.deviceType === 'default') {
    return false;
  }
  try {
    const res = appIconResource(safePair, deviceIsDark, safeMode);
    const bytes = await context.resourceManager.getMediaContent(res.id);
    const buffer = bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength);
    const source = image.createImageSource(buffer);
    if (!source) {
      return false;
    }
    let pixelMap: image.PixelMap | undefined = undefined;
    try {
      pixelMap = await source.createPixelMap({
        desiredSize: { width: 192, height: 192 },
        desiredPixelFormat: image.PixelMapFormat.RGBA_8888
      });
      await context.setMissionWindowIcon(pixelMap);
      return true;
    } finally {
      if (pixelMap) {
        await pixelMap.release().catch(() => {});
      }
      await source.release().catch(() => {});
    }
  } catch (_) {
    return false;
  }
}

async function applyLauncherIconDirect(
  context: common.UIAbilityContext,
  safePair: UscfIconPairId,
  safeMode: UscfIconMode,
  deviceIsDark: boolean,
  allowFallback: boolean
): Promise<AppIconApplyResult> {
  let desktopUpdated = false;
  let errorCode = 0;
  const targetName = resolveTargetAlternateIconName(safePair, safeMode, deviceIsDark);

  if (deviceInfo.sdkApiVersion >= 26) {
    try {
      const activeName = await readEnabledAlternateIconName();
      if (activeName === targetName) {
        desktopUpdated = true;
      } else if (activeName !== undefined || allowFallback) {
        await bundleManager.setAlternateIcon(targetName);
        desktopUpdated = true;
        AppLogger.info(`Alternate icon applied: pair=${safePair} mode=${safeMode} dark=${deviceIsDark} target=${targetName || 'default(b4_light)'}`);
      }
    } catch (error) {
      const code = (error as BusinessError | undefined)?.code ?? 0;
      if (code === ERR_NO_ALTERNATE_ICON_ENABLED && targetName === '') {
        desktopUpdated = true;
      } else {
        errorCode = code;
        const activeName = await readEnabledAlternateIconName();
        if (activeName === targetName) {
          desktopUpdated = true;
          errorCode = 0;
        } else {
          AppLogger.warn(`setAlternateIcon(${targetName || 'default(b4_light)'}) failed: code=${code}`);
        }
      }
    }
  }

  if (allowFallback && !desktopUpdated && canIUse('SystemCapability.AppGalleryService.AppInfoManager') && deviceInfo.deviceType !== 'tv') {
    try {
      if (targetName === '') {
        await appInfoManager.disableDynamicIcon();
        desktopUpdated = true;
      } else {
        const dynamicIcons = await appInfoManager.queryDynamicIcons();
        let exactId = '';
        for (let i = 0; i < dynamicIcons.length; i++) {
          if (dynamicIcons[i].iconId === targetName) {
            exactId = dynamicIcons[i].iconId;
            break;
          }
        }
        if (exactId.length > 0) {
          await appInfoManager.selectDynamicIcon(exactId);
          desktopUpdated = true;
        }
      }
      if (desktopUpdated) {
        errorCode = 0;
      }
    } catch (fallbackErr) {
      const fbCode = (fallbackErr as BusinessError | undefined)?.code ?? 0;
      AppLogger.warn(`appInfoManager fallback(${targetName || 'default'}) failed: code=${fbCode}`);
      if (errorCode === 0) {
        errorCode = fbCode;
      }
    }
  }

  const resolvedDark = deviceIsDark !== undefined
    ? deviceIsDark
    : (context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
  const missionUpdated = await applyMissionWindowIconDirect(context, safePair, safeMode, resolvedDark);
  return {
    desktopUpdated: desktopUpdated,
    missionUpdated: missionUpdated,
    errorCode: errorCode,
    targetName: targetName
  };
}

export function syncAppIconForColorMode(
  context: common.UIAbilityContext,
  pairId: string,
  iconMode: string,
  deviceIsDark: boolean
): Promise<AppIconApplyResult> {
  const safePair = normalizeIconPairId(pairId);
  const safeMode = normalizeIconMode(iconMode);
  return enqueueIconOp(async (): Promise<AppIconApplyResult> => {
    return applyLauncherIconDirect(context, safePair, safeMode, deviceIsDark, false);
  });
}

export function syncSavedAppIconOnLaunch(
  context: common.UIAbilityContext,
  pairId: string,
  iconMode: string,
  deviceIsDark: boolean
): Promise<void> {
  const safePair = normalizeIconPairId(pairId);
  const safeMode = normalizeIconMode(iconMode);
  return enqueueIconOp(async (): Promise<void> => {
    await applyLauncherIconDirect(context, safePair, safeMode, deviceIsDark, false);
  });
}

export function applyAppIconSelection(
  context: common.UIAbilityContext,
  pairId: string,
  iconMode: string,
  deviceIsDark: boolean
): Promise<AppIconApplyResult> {
  const safePair = normalizeIconPairId(pairId);
  const safeMode = normalizeIconMode(iconMode);
  return enqueueIconOp(async (): Promise<AppIconApplyResult> => {
    return applyLauncherIconDirect(context, safePair, safeMode, deviceIsDark, true);
  });
}
