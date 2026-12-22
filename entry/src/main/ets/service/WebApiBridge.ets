import { webview } from '@kit.ArkWeb';
import { AppLogger } from '../core/AppLogger';
import {
  BRIDGE_PROXY_NAME,
  buildApiFetchScript,
  buildImageDataUriScript,
  buildMultipartUploadScript,
  buildReadinessProbeScript,
  buildUploadChunkScript,
  parseBridgeHttpResult,
  parseBridgeReadinessResult,
  TARGET_ORIGIN
} from '../core/BridgeProtocol';
import { asJsonMap, readString } from '../core/DiscourseParsers';
import { BridgeHttpResult, BridgeReadinessResult, BridgeState, USCF_BASE_URL } from '../model/DiscourseModels';

interface PendingCall {
  token: string;
  resolve: (payload: string) => void;
  reject: (err: Error) => void;
  timerId: number;
}

export interface BridgeListener {
  onStateChanged: (state: BridgeState, message: string) => void;
  onChallengeDetected: () => void;
  onLoginStateChanged: (loggedIn: boolean) => void;
}

class NativeBridgeProxy {
  private owner: WebApiBridge;

  constructor(owner: WebApiBridge) {
    this.owner = owner;
  }

  onBridgeMessage(token: string, requestId: string, payloadJson: string): void {
    this.owner.handleIncomingMessage(token, requestId, payloadJson);
  }
}

export const USCF_IDLE_BRIDGE_URL: string = `${USCF_BASE_URL}/robots.txt`;

export class WebApiBridge {
  private static instance: WebApiBridge | undefined = undefined;

  public readonly controller: webview.WebviewController = new webview.WebviewController();
  public readonly proxyObject: NativeBridgeProxy;

  private pendingCalls: Map<string, PendingCall> = new Map<string, PendingCall>();
  private listeners: BridgeListener[] = [];
  private requestCounter: number = 0;
  private sessionSeed: string = `${Date.now()}_${Math.floor(Math.random() * 1000000)}`;
  private csrfToken: string = '';
  private currentState: BridgeState = BridgeState.IDLE;
  private lastUrl: string = USCF_IDLE_BRIDGE_URL;
  private controllerAttached: boolean = false;
  private parkingIdle: boolean = false;

  // Bounded LRU-like cache for same-origin image DataURIs (used when CF blocks direct Image fetch)
  private imageCache: Map<string, string> = new Map<string, string>();
  private imageInFlight: Map<string, Promise<string>> = new Map<string, Promise<string>>();

  private constructor() {
    this.proxyObject = new NativeBridgeProxy(this);
  }

  public static getInstance(): WebApiBridge {
    if (!WebApiBridge.instance) {
      WebApiBridge.instance = new WebApiBridge();
    }
    return WebApiBridge.instance;
  }

  public getProxyName(): string {
    return BRIDGE_PROXY_NAME;
  }

  public getState(): BridgeState {
    return this.currentState;
  }

  public getLastUrl(): string {
    return this.lastUrl;
  }

  public setControllerAttached(attached: boolean): void {
    this.controllerAttached = attached;
  }

  public addListener(listener: BridgeListener): void {
    this.listeners.push(listener);
  }

  public removeListener(listener: BridgeListener): void {
    const next: BridgeListener[] = [];
    for (let i = 0; i < this.listeners.length; i++) {
      if (this.listeners[i] !== listener) {
        next.push(this.listeners[i]);
      }
    }
    this.listeners = next;
  }

  private emitState(state: BridgeState, message: string = ''): void {
    this.currentState = state;
    for (let i = 0; i < this.listeners.length; i++) {
      this.listeners[i].onStateChanged(state, message);
    }
  }

  private emitChallenge(): void {
    this.emitState(BridgeState.CHALLENGE_REQUIRED, '需要完成 Cloudflare 安全验证');
    for (let i = 0; i < this.listeners.length; i++) {
      this.listeners[i].onChallengeDetected();
    }
  }

  private emitLoginState(loggedIn: boolean): void {
    for (let i = 0; i < this.listeners.length; i++) {
      this.listeners[i].onLoginStateChanged(loggedIn);
    }
  }

  private nextRequestId(): string {
    this.requestCounter++;
    return `req_${this.requestCounter}`;
  }

  private nextToken(): string {
    return `${this.sessionSeed}_${this.requestCounter}_${Math.floor(Math.random() * 100000000)}`;
  }

  public handleIncomingMessage(token: string, requestId: string, payloadJson: string): void {
    const pending = this.pendingCalls.get(requestId);
    if (!pending) {
      return;
    }
    if (pending.token !== token) {
      return;
    }
    clearTimeout(pending.timerId);
    this.pendingCalls.delete(requestId);
    pending.resolve(payloadJson);
  }

  private invokeScript(script: string, requestId: string, token: string, timeoutMs: number): Promise<string> {
    if (!this.controllerAttached) {
      return Promise.reject(new Error('WebView 桥接尚未就绪'));
    }
    return new Promise<string>((resolve: (v: string) => void, reject: (e: Error) => void) => {
      const timerId = setTimeout(() => {
        if (this.pendingCalls.has(requestId)) {
          this.pendingCalls.delete(requestId);
          reject(new Error('请求超时，请检查网络或重新验证'));
        }
      }, timeoutMs);

      const entry: PendingCall = {
        token: token,
        resolve: resolve,
        reject: reject,
        timerId: timerId
      };
      this.pendingCalls.set(requestId, entry);

      try {
        this.controller.runJavaScript(script).catch((err: Object) => {
          if (this.pendingCalls.has(requestId)) {
            clearTimeout(timerId);
            this.pendingCalls.delete(requestId);
            reject(new Error(`执行桥接脚本失败: ${String(err)}`));
          }
        });
      } catch (err) {
        if (this.pendingCalls.has(requestId)) {
          clearTimeout(timerId);
          this.pendingCalls.delete(requestId);
          reject(new Error(`调用 WebView 失败: ${String(err)}`));
        }
      }
    });
  }

  public loadUrl(url: string): void {
    this.parkingIdle = false;
    this.lastUrl = url;
    if (!this.controllerAttached) {
      return;
    }
    try {
      this.controller.loadUrl(url);
    } catch (_) {
      // Ignore if controller is transitioning
    }
  }

  // Parks the hidden ArkWeb on a 1.5KB static same-origin /robots.txt document so Discourse's Ember SPA,
  // MessageBus polling, ad scripts, and JS timers stop consuming CPU/modem/battery while hidden.
  public parkOnIdleOrigin(): void {
    if (!this.controllerAttached || this.lastUrl === USCF_IDLE_BRIDGE_URL) {
      return;
    }
    this.parkingIdle = true;
    this.lastUrl = USCF_IDLE_BRIDGE_URL;
    AppLogger.info('Parking hidden ArkWeb on static /robots.txt to minimize CPU/thermal load');
    try {
      this.controller.loadUrl(USCF_IDLE_BRIDGE_URL);
    } catch (_) {
      this.parkingIdle = false;
    }
  }

  public reload(): void {
    if (!this.controllerAttached) {
      return;
    }
    try {
      this.controller.refresh();
    } catch (_) {
      this.loadUrl(USCF_IDLE_BRIDGE_URL);
    }
  }

  public async onWebPageFinished(url: string): Promise<BridgeReadinessResult> {
    this.lastUrl = url;
    if (this.parkingIdle && url.indexOf('/robots.txt') >= 0 && this.currentState === BridgeState.READY) {
      this.parkingIdle = false;
      AppLogger.info('Hidden ArkWeb parked cleanly on /robots.txt (0% SPA load)');
      return {
        ready: true,
        challengeDetected: false,
        onTargetOrigin: true,
        url: url,
        title: '',
        csrfToken: this.csrfToken,
        loggedIn: true,
        errorMessage: ''
      };
    }
    this.parkingIdle = false;
    AppLogger.info(`onWebPageFinished url=${url}`);
    const probe = await this.probeReadiness();
    AppLogger.info(
      `probeReadiness ready=${probe.ready} cf=${probe.challengeDetected} origin=${probe.onTargetOrigin} loggedIn=${probe.loggedIn} title=${probe.title} err=${probe.errorMessage}`
    );
    if (probe.csrfToken.length > 0) {
      this.csrfToken = probe.csrfToken;
    }
    if (probe.challengeDetected) {
      this.emitChallenge();
    } else if (probe.ready) {
      try {
        webview.WebCookieManager.saveCookieAsync().catch(() => {});
      } catch (_) {
        // Ignore cookie persistence errors
      }
      this.emitState(BridgeState.READY, '');
      this.emitLoginState(probe.loggedIn);
    } else if (probe.onTargetOrigin) {
      this.emitState(BridgeState.CONNECTING, '正在初始化论坛会话...');
    }
    return probe;
  }

  public async probeReadiness(): Promise<BridgeReadinessResult> {
    const reqId = this.nextRequestId();
    const token = this.nextToken();
    const script = buildReadinessProbeScript(token, reqId);
    try {
      const raw = await this.invokeScript(script, reqId, token, 12000);
      return parseBridgeReadinessResult(raw);
    } catch (err) {
      return {
        ready: false,
        challengeDetected: false,
        onTargetOrigin: false,
        url: this.lastUrl,
        title: '',
        csrfToken: '',
        loggedIn: false,
        errorMessage: err instanceof Error ? err.message : String(err)
      };
    }
  }

  public async ensureCsrfToken(forceRefresh: boolean = false): Promise<string> {
    if (!forceRefresh && this.csrfToken.length > 0) {
      return this.csrfToken;
    }
    const resp = await this.rawRequest('GET', '/session/csrf.json', '', false);
    if (resp.ok && resp.body.length > 0) {
      try {
        const obj = asJsonMap(JSON.parse(resp.body) as Object);
        const token = readString(obj, 'csrf');
        if (token.length > 0) {
          this.csrfToken = token;
          return token;
        }
      } catch (_) {
        // Ignore parse error
      }
    }
    return this.csrfToken;
  }

  private async rawRequest(
    method: string,
    path: string,
    bodyJson: string,
    attachCsrf: boolean
  ): Promise<BridgeHttpResult> {
    const reqId = this.nextRequestId();
    const token = this.nextToken();
    const csrf = attachCsrf ? this.csrfToken : '';
    const script = buildApiFetchScript(token, reqId, method, path, bodyJson, csrf);
    const payload = await this.invokeScript(script, reqId, token, 18000);
    const result = parseBridgeHttpResult(payload);
    AppLogger.info(`API ${method} ${path} -> status=${result.status} ok=${result.ok} cf=${result.challengeDetected} len=${result.body.length}`);
    if (result.challengeDetected) {
      this.emitChallenge();
    }
    return result;
  }

  public async request(method: string, path: string, bodyJson: string = ''): Promise<BridgeHttpResult> {
    const upper = method.toUpperCase();
    const isWrite = upper !== 'GET' && upper !== 'HEAD';
    if (isWrite) {
      await this.ensureCsrfToken(false);
    }
    let result = await this.rawRequest(upper, path, bodyJson, isWrite);
    // Retry once if CSRF token expired (non-Cloudflare 403)
    if (isWrite && !result.ok && result.status === 403 && !result.challengeDetected) {
      await this.ensureCsrfToken(true);
      result = await this.rawRequest(upper, path, bodyJson, true);
    }
    if (!result.ok && !result.challengeDetected && result.errorMessage === 'Bridge not on target origin') {
      this.loadUrl(USCF_IDLE_BRIDGE_URL);
    }
    return result;
  }

  public async uploadComposerImage(
    filename: string,
    mimeType: string,
    base64Data: string
  ): Promise<BridgeHttpResult> {
    if (!this.controllerAttached) {
      return {
        ok: false,
        status: 0,
        contentType: '',
        body: '',
        challengeDetected: false,
        errorMessage: 'WebView 桥接尚未就绪'
      };
    }
    await this.ensureCsrfToken(false);
    let result = await this.doMultipartUpload(filename, mimeType, base64Data);
    if (!result.ok && result.status === 403 && !result.challengeDetected) {
      await this.ensureCsrfToken(true);
      result = await this.doMultipartUpload(filename, mimeType, base64Data);
    }
    AppLogger.info(`API UPLOAD ${filename} -> status=${result.status} ok=${result.ok} len=${result.body.length}`);
    if (result.challengeDetected) {
      this.emitChallenge();
    }
    return result;
  }

  private async doMultipartUpload(
    filename: string,
    mimeType: string,
    base64Data: string
  ): Promise<BridgeHttpResult> {
    const uploadId = `up_${Date.now()}_${this.requestCounter + 1}`;
    const chunkSize = 200000;
    let offset = 0;
    let first = true;
    while (offset < base64Data.length) {
      const piece = base64Data.substring(offset, Math.min(base64Data.length, offset + chunkSize));
      const chunkScript = buildUploadChunkScript(uploadId, piece, first);
      await this.controller.runJavaScript(chunkScript);
      first = false;
      offset += chunkSize;
    }
    const reqId = this.nextRequestId();
    const token = this.nextToken();
    const uploadScript = buildMultipartUploadScript(
      token,
      reqId,
      uploadId,
      filename,
      mimeType,
      this.csrfToken
    );
    const payload = await this.invokeScript(uploadScript, reqId, token, 45000);
    return parseBridgeHttpResult(payload);
  }

  public async fetchSameOriginImageDataUri(imageUrl: string): Promise<string> {
    if (!imageUrl.startsWith(TARGET_ORIGIN)) {
      return '';
    }
    const cached = this.imageCache.get(imageUrl);
    if (cached) {
      return cached;
    }
    const existing = this.imageInFlight.get(imageUrl);
    if (existing) {
      return existing;
    }
    const promise = this.doFetchImageDataUri(imageUrl);
    this.imageInFlight.set(imageUrl, promise);
    try {
      const dataUri = await promise;
      if (dataUri.length > 0) {
        if (this.imageCache.size >= 60) {
          const firstKey = this.imageCache.keys().next().value as string | undefined;
          if (firstKey) {
            this.imageCache.delete(firstKey);
          }
        }
        this.imageCache.set(imageUrl, dataUri);
      }
      return dataUri;
    } finally {
      this.imageInFlight.delete(imageUrl);
    }
  }

  private async doFetchImageDataUri(imageUrl: string): Promise<string> {
    try {
      const reqId = this.nextRequestId();
      const token = this.nextToken();
      const script = buildImageDataUriScript(token, reqId, imageUrl);
      const payload = await this.invokeScript(script, reqId, token, 15000);
      const parsed = parseBridgeHttpResult(payload);
      if (parsed.ok && parsed.body.startsWith('data:image/')) {
        return parsed.body;
      }
      return '';
    } catch (_) {
      return '';
    }
  }

  public reportNetworkError(description: string): void {
    const msg = description.trim().length > 0 ? `网络连接失败: ${description}` : '网络连接失败，请检查网络后重试';
    this.emitState(BridgeState.ERROR, msg);
  }

  public setWebActive(active: boolean): void {
    if (!this.controllerAttached) {
      return;
    }
    try {
      if (active) {
        this.controller.onActive();
      } else {
        this.controller.onInactive();
      }
    } catch (_) {
      // Ignore lifecycle timing errors
    }
  }

  public clearSessionCache(): void {
    this.csrfToken = '';
    this.imageCache.clear();
  }

  public clearAllCookiesAndReload(): void {
    this.clearSessionCache();
    try {
      webview.WebCookieManager.clearAllCookiesSync();
      webview.WebCookieManager.saveCookieAsync().catch(() => {});
    } catch (_) {
      // Ignore
    }
    this.loadUrl(USCF_IDLE_BRIDGE_URL);
  }
}
