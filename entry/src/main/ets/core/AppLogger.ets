import { hilog } from '@kit.PerformanceAnalysisKit';

const LOG_DOMAIN: number = 0x0000;
const LOG_TAG: string = 'USCF';

export class AppLogger {
  public static info(msg: string): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '%{public}s', msg);
  }

  public static warn(msg: string): void {
    hilog.warn(LOG_DOMAIN, LOG_TAG, '%{public}s', msg);
  }

  public static error(msg: string): void {
    hilog.error(LOG_DOMAIN, LOG_TAG, '%{public}s', msg);
  }
}
