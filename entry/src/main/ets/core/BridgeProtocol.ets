import type { BridgeHttpResult, BridgeReadinessResult } from '../model/DiscourseModels';
import { asJsonMap, readBool, readNumber, readString } from './DiscourseParsers';

export const BRIDGE_PROXY_NAME: string = '__uscfBridge';
export const TARGET_ORIGIN: string = 'https://www.uscardforum.com';

export function detectCloudflareChallenge(status: number, contentType: string, body: string, title: string = ''): boolean {
  const lowerTitle = title.toLowerCase();
  if (lowerTitle.indexOf('just a moment') >= 0 || lowerTitle.indexOf('attention required') >= 0) {
    return true;
  }
  const lowerBody = body.slice(0, 2000).toLowerCase();
  if (lowerBody.indexOf('challenges.cloudflare.com') >= 0
    || lowerBody.indexOf('cf-browser-verification') >= 0
    || lowerBody.indexOf('cf-challenge') >= 0
    || lowerBody.indexOf('just a moment...') >= 0) {
    return true;
  }
  if (status === 403 && contentType.toLowerCase().indexOf('text/html') >= 0) {
    if (lowerBody.indexOf('cloudflare') >= 0 || lowerBody.indexOf('__cf_chl') >= 0) {
      return true;
    }
  }
  return false;
}

export function buildReadinessProbeScript(token: string, requestId: string): string {
  const tokenLit = JSON.stringify(token);
  const reqLit = JSON.stringify(requestId);
  return `(function(){
    var token = ${tokenLit};
    var reqId = ${reqLit};
    function reply(obj) {
      try {
        if (window.${BRIDGE_PROXY_NAME} && window.${BRIDGE_PROXY_NAME}.onBridgeMessage) {
          window.${BRIDGE_PROXY_NAME}.onBridgeMessage(token, reqId, JSON.stringify(obj));
        }
      } catch (e) {}
    }
    try {
      var href = String(location.href || '');
      var origin = String(location.origin || '');
      var title = String(document.title || '');
      var htmlHead = document.documentElement ? String(document.documentElement.innerHTML || '').slice(0, 1500) : '';
      var isCf = title.toLowerCase().indexOf('just a moment') >= 0
        || htmlHead.toLowerCase().indexOf('challenges.cloudflare.com') >= 0
        || htmlHead.toLowerCase().indexOf('cf-challenge') >= 0
        || !!document.getElementById('challenge-running');
      var onTarget = origin === '${TARGET_ORIGIN}';
      var metaCsrf = document.querySelector('meta[name="csrf-token"]');
      var csrfToken = metaCsrf ? String(metaCsrf.getAttribute('content') || '') : '';
      if (!onTarget || isCf) {
        reply({
          ready: false,
          challengeDetected: isCf,
          onTargetOrigin: onTarget,
          url: href,
          title: title,
          csrfToken: csrfToken,
          loggedIn: false,
          errorMessage: isCf ? 'Cloudflare verification required' : ('Not on target origin: ' + origin)
        });
        return;
      }
      var hasDiscourseDom = !!document.querySelector('meta[name="discourse_theme_id"], meta[name="discourse-username"], #data-preloaded, #main-outlet, .discourse-root');
      function probePublicEndpoint(urlPath) {
        return fetch(urlPath, {
          method: 'GET',
          credentials: 'include',
          headers: { 'Accept': 'application/json', 'X-Requested-With': 'XMLHttpRequest' }
        }).then(function(resp) {
          var ct = String(resp.headers.get('content-type') || '');
          var cfMit = String(resp.headers.get('cf-mitigated') || '');
          return resp.text().then(function(txt) {
            var lower = txt.slice(0, 1500).toLowerCase();
            var bodyCf = cfMit.toLowerCase().indexOf('challenge') >= 0
              || lower.indexOf('challenges.cloudflare.com') >= 0
              || lower.indexOf('just a moment') >= 0
              || (resp.status === 403 && ct.toLowerCase().indexOf('text/html') >= 0);
            var okJson = resp.ok && !bodyCf && (ct.toLowerCase().indexOf('json') >= 0 || txt.trim().charAt(0) === '{');
            return { ok: okJson, status: resp.status, ct: ct, bodyCf: bodyCf };
          });
        });
      }
      function checkLoggedIn() {
        return fetch('/session/current.json', {
          method: 'GET',
          credentials: 'include',
          headers: { 'Accept': 'application/json', 'X-Requested-With': 'XMLHttpRequest' }
        }).then(function(resp) {
          if (resp.status !== 200) {
            return false;
          }
          return resp.text().then(function(txt) {
            try {
              var parsed = JSON.parse(txt);
              return !!(parsed && parsed.current_user);
            } catch (e) {
              return false;
            }
          });
        }).catch(function() {
          return false;
        });
      }
      probePublicEndpoint('/site/basic-info.json').then(function(pub) {
        if (pub.ok || pub.bodyCf) {
          return pub;
        }
        return probePublicEndpoint('/latest.json?no_definitions=true&page=0');
      }).then(function(pub) {
        if (pub.bodyCf) {
          reply({
            ready: false,
            challengeDetected: true,
            onTargetOrigin: onTarget,
            url: href,
            title: title,
            csrfToken: csrfToken,
            loggedIn: false,
            errorMessage: 'Cloudflare challenge on API (' + pub.status + ')'
          });
          return;
        }
        var isReady = pub.ok || hasDiscourseDom;
        checkLoggedIn().then(function(loggedIn) {
          reply({
            ready: isReady,
            challengeDetected: false,
            onTargetOrigin: onTarget,
            url: href,
            title: title,
            csrfToken: csrfToken,
            loggedIn: loggedIn,
            errorMessage: isReady ? '' : ('Public probe status=' + pub.status + ' ct=' + pub.ct)
          });
        });
      }).catch(function(err) {
        reply({
          ready: hasDiscourseDom,
          challengeDetected: false,
          onTargetOrigin: onTarget,
          url: href,
          title: title,
          csrfToken: csrfToken,
          loggedIn: false,
          errorMessage: String(err && err.message ? err.message : err)
        });
      });
    } catch (e) {
      reply({
        ready: false,
        challengeDetected: false,
        onTargetOrigin: false,
        url: '',
        title: '',
        csrfToken: '',
        loggedIn: false,
        errorMessage: String(e && e.message ? e.message : e)
      });
    }
  })();`;
}

export function buildApiFetchScript(
  token: string,
  requestId: string,
  method: string,
  path: string,
  bodyJson: string,
  csrfToken: string
): string {
  const tokenLit = JSON.stringify(token);
  const reqLit = JSON.stringify(requestId);
  const methodLit = JSON.stringify(method.toUpperCase());
  const pathLit = JSON.stringify(path);
  const bodyLit = JSON.stringify(bodyJson);
  const csrfLit = JSON.stringify(csrfToken);

  return `(function(){
    var token = ${tokenLit};
    var reqId = ${reqLit};
    var method = ${methodLit};
    var path = ${pathLit};
    var bodyStr = ${bodyLit};
    var csrf = ${csrfLit};
    function reply(obj) {
      try {
        if (window.${BRIDGE_PROXY_NAME} && window.${BRIDGE_PROXY_NAME}.onBridgeMessage) {
          window.${BRIDGE_PROXY_NAME}.onBridgeMessage(token, reqId, JSON.stringify(obj));
        }
      } catch (e) {}
    }
    try {
      if (String(location.origin || '') !== '${TARGET_ORIGIN}') {
        reply({ ok: false, status: 0, contentType: '', body: '', challengeDetected: false, errorMessage: 'Bridge not on target origin' });
        return;
      }
      var headers = {
        'Accept': 'application/json, text/javascript, */*; q=0.01',
        'X-Requested-With': 'XMLHttpRequest'
      };
      if (csrf && csrf.length > 0) {
        headers['X-CSRF-Token'] = csrf;
      } else {
        var metaCsrf = document.querySelector('meta[name="csrf-token"]');
        if (metaCsrf) {
          var mc = metaCsrf.getAttribute('content');
          if (mc) headers['X-CSRF-Token'] = mc;
        }
      }
      var opts = { method: method, credentials: 'include', headers: headers };
      if (bodyStr && bodyStr.length > 0 && method !== 'GET' && method !== 'HEAD') {
        headers['Content-Type'] = 'application/json; charset=UTF-8';
        opts.body = bodyStr;
      }
      fetch(path, opts).then(function(resp) {
        var ct = String(resp.headers.get('content-type') || '');
        var cfMit = String(resp.headers.get('cf-mitigated') || '');
        return resp.text().then(function(txt) {
          var isCf = cfMit.toLowerCase().indexOf('challenge') >= 0
            || (resp.status === 403 && ct.toLowerCase().indexOf('text/html') >= 0 && (
              txt.slice(0, 2000).toLowerCase().indexOf('cloudflare') >= 0 ||
              txt.slice(0, 2000).toLowerCase().indexOf('just a moment') >= 0
            ));
          reply({
            ok: resp.ok && !isCf,
            status: resp.status,
            contentType: ct,
            body: txt,
            challengeDetected: isCf,
            errorMessage: resp.ok ? '' : ('HTTP ' + resp.status)
          });
        });
      }).catch(function(err) {
        reply({
          ok: false,
          status: 0,
          contentType: '',
          body: '',
          challengeDetected: false,
          errorMessage: String(err && err.message ? err.message : err)
        });
      });
    } catch (e) {
      reply({
        ok: false,
        status: 0,
        contentType: '',
        body: '',
        challengeDetected: false,
        errorMessage: String(e && e.message ? e.message : e)
      });
    }
  })();`;
}

export function buildUploadChunkScript(uploadId: string, chunkBase64: string, reset: boolean): string {
  const idLit = JSON.stringify(uploadId);
  const chunkLit = JSON.stringify(chunkBase64);
  return `(function(){
    window.__uscfUploads = window.__uscfUploads || {};
    var id = ${idLit};
    if (${reset ? 'true' : 'false'} || !window.__uscfUploads[id]) {
      window.__uscfUploads[id] = [];
    }
    window.__uscfUploads[id].push(${chunkLit});
  })();`;
}

export function buildMultipartUploadScript(
  token: string,
  requestId: string,
  uploadId: string,
  filename: string,
  mimeType: string,
  csrfToken: string
): string {
  const tokenLit = JSON.stringify(token);
  const reqLit = JSON.stringify(requestId);
  const idLit = JSON.stringify(uploadId);
  const nameLit = JSON.stringify(filename);
  const mimeLit = JSON.stringify(mimeType);
  const csrfLit = JSON.stringify(csrfToken);

  return `(function(){
    var token = ${tokenLit};
    var reqId = ${reqLit};
    var upId = ${idLit};
    var filename = ${nameLit};
    var mime = ${mimeLit};
    var csrf = ${csrfLit};
    function reply(obj) {
      try {
        if (window.${BRIDGE_PROXY_NAME} && window.${BRIDGE_PROXY_NAME}.onBridgeMessage) {
          window.${BRIDGE_PROXY_NAME}.onBridgeMessage(token, reqId, JSON.stringify(obj));
        }
      } catch (e) {}
    }
    try {
      if (String(location.origin || '') !== '${TARGET_ORIGIN}') {
        reply({ ok: false, status: 0, contentType: '', body: '', challengeDetected: false, errorMessage: 'Bridge not on target origin' });
        return;
      }
      var parts = (window.__uscfUploads && window.__uscfUploads[upId]) ? window.__uscfUploads[upId] : [];
      if (window.__uscfUploads) { delete window.__uscfUploads[upId]; }
      var b64 = parts.join('');
      if (!b64) {
        reply({ ok: false, status: 0, contentType: '', body: '', challengeDetected: false, errorMessage: 'Empty upload buffer' });
        return;
      }
      var binStr = atob(b64);
      var bytes = new Uint8Array(binStr.length);
      for (var i = 0; i < binStr.length; i++) {
        bytes[i] = binStr.charCodeAt(i);
      }
      var blob = new Blob([bytes], { type: mime || 'image/jpeg' });
      var form = new FormData();
      form.append('file', blob, filename || 'upload.jpg');
      form.append('type', 'composer');
      form.append('synchronous', 'true');

      var headers = {
        'Accept': 'application/json',
        'X-Requested-With': 'XMLHttpRequest'
      };
      if (csrf && csrf.length > 0) {
        headers['X-CSRF-Token'] = csrf;
      } else {
        var metaCsrf = document.querySelector('meta[name="csrf-token"]');
        if (metaCsrf) {
          var mc = metaCsrf.getAttribute('content');
          if (mc) headers['X-CSRF-Token'] = mc;
        }
      }
      fetch('/uploads.json', {
        method: 'POST',
        credentials: 'include',
        headers: headers,
        body: form
      }).then(function(resp) {
        var ct = String(resp.headers.get('content-type') || '');
        var cfMit = String(resp.headers.get('cf-mitigated') || '');
        return resp.text().then(function(txt) {
          var isCf = cfMit.toLowerCase().indexOf('challenge') >= 0
            || (resp.status === 403 && ct.toLowerCase().indexOf('text/html') >= 0 && (
              txt.slice(0, 2000).toLowerCase().indexOf('cloudflare') >= 0 ||
              txt.slice(0, 2000).toLowerCase().indexOf('just a moment') >= 0
            ));
          reply({
            ok: resp.ok && !isCf,
            status: resp.status,
            contentType: ct,
            body: txt,
            challengeDetected: isCf,
            errorMessage: resp.ok ? '' : ('HTTP ' + resp.status)
          });
        });
      }).catch(function(err) {
        reply({ ok: false, status: 0, contentType: '', body: '', challengeDetected: false, errorMessage: String(err && err.message ? err.message : err) });
      });
    } catch (e) {
      reply({ ok: false, status: 0, contentType: '', body: '', challengeDetected: false, errorMessage: String(e && e.message ? e.message : e) });
    }
  })();`;
}

export function buildImageDataUriScript(token: string, requestId: string, imageUrl: string): string {
  const tokenLit = JSON.stringify(token);
  const reqLit = JSON.stringify(requestId);
  const urlLit = JSON.stringify(imageUrl);
  return `(function(){
    var token = ${tokenLit};
    var reqId = ${reqLit};
    var imgUrl = ${urlLit};
    function reply(obj) {
      try {
        if (window.${BRIDGE_PROXY_NAME} && window.${BRIDGE_PROXY_NAME}.onBridgeMessage) {
          window.${BRIDGE_PROXY_NAME}.onBridgeMessage(token, reqId, JSON.stringify(obj));
        }
      } catch (e) {}
    }
    try {
      fetch(imgUrl, { credentials: 'include' }).then(function(resp) {
        if (!resp.ok) {
          reply({ ok: false, status: resp.status, contentType: '', body: '', challengeDetected: false, errorMessage: 'HTTP ' + resp.status });
          return;
        }
        return resp.blob().then(function(blob) {
          var btype = String(blob.type || '').toLowerCase();
          if (btype.length > 0 && btype.indexOf('image/') !== 0) {
            reply({ ok: false, status: 415, contentType: btype, body: '', challengeDetected: false, errorMessage: 'Non-image response: ' + btype });
            return;
          }
          if (blob.size <= 0 || blob.size > 3145728) {
            reply({ ok: false, status: 413, contentType: '', body: '', challengeDetected: false, errorMessage: 'Invalid image size' });
            return;
          }
          var reader = new FileReader();
          reader.onloadend = function() {
            reply({ ok: true, status: 200, contentType: blob.type || 'image/png', body: String(reader.result || ''), challengeDetected: false, errorMessage: '' });
          };
          reader.onerror = function() {
            reply({ ok: false, status: 0, contentType: '', body: '', challengeDetected: false, errorMessage: 'FileReader failed' });
          };
          reader.readAsDataURL(blob);
        });
      }).catch(function(err) {
        reply({ ok: false, status: 0, contentType: '', body: '', challengeDetected: false, errorMessage: String(err) });
      });
    } catch (e) {
      reply({ ok: false, status: 0, contentType: '', body: '', challengeDetected: false, errorMessage: String(e) });
    }
  })();`;
}

export function parseBridgeHttpResult(payloadJson: string): BridgeHttpResult {
  try {
    const map = asJsonMap(JSON.parse(payloadJson) as Object);
    const status = readNumber(map, 'status');
    const ct = readString(map, 'contentType');
    const body = readString(map, 'body');
    const reportedCf = readBool(map, 'challengeDetected');
    const cf = reportedCf || detectCloudflareChallenge(status, ct, body);
    return {
      ok: readBool(map, 'ok') && !cf,
      status: status,
      contentType: ct,
      body: body,
      challengeDetected: cf,
      errorMessage: readString(map, 'errorMessage')
    };
  } catch (e) {
    return {
      ok: false,
      status: 0,
      contentType: '',
      body: '',
      challengeDetected: false,
      errorMessage: `Bridge parse error: ${String(e)}`
    };
  }
}

export function parseBridgeReadinessResult(payloadJson: string): BridgeReadinessResult {
  try {
    const map = asJsonMap(JSON.parse(payloadJson) as Object);
    const title = readString(map, 'title');
    const reportedCf = readBool(map, 'challengeDetected');
    const cf = reportedCf || detectCloudflareChallenge(0, '', '', title);
    return {
      ready: readBool(map, 'ready') && !cf,
      challengeDetected: cf,
      onTargetOrigin: readBool(map, 'onTargetOrigin'),
      url: readString(map, 'url'),
      title: title,
      csrfToken: readString(map, 'csrfToken'),
      loggedIn: readBool(map, 'loggedIn'),
      errorMessage: readString(map, 'errorMessage')
    };
  } catch (e) {
    return {
      ready: false,
      challengeDetected: false,
      onTargetOrigin: false,
      url: '',
      title: '',
      csrfToken: '',
      loggedIn: false,
      errorMessage: `Readiness parse error: ${String(e)}`
    };
  }
}
