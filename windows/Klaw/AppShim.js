(function () {
  if (window.__klawWinShim) return;
  window.__klawWinShim = true;

  var post = function (msg) {
    try { window.chrome && window.chrome.webview && window.chrome.webview.postMessage(msg); } catch (e) {}
  };

  // The shared Resources/index.html talks to `window.webkit.messageHandlers.klaw` (WKWebView).
  // Provide the same surface on WebView2 so the UI code stays untouched.
  window.webkit = window.webkit || {};
  window.webkit.messageHandlers = window.webkit.messageHandlers || {};
  window.webkit.messageHandlers.klaw = { postMessage: post };

  var LABELS = {
    th: { hook: 'ตัวดักฟังอินพุต', runAs: 'เรียกใช้ในโหมดผู้ดูแลระบบ', ready: 'พร้อม', notReady: 'ยังไม่พร้อม', min: 'ย่อหน้าต่าง', max: 'ขยายหน้าต่าง', restore: 'คืนขนาดหน้าต่าง', close: 'ปิด' },
    en: { hook: 'Input hooks', runAs: 'Run as administrator', ready: 'Ready', notReady: 'Not ready', min: 'Minimize', max: 'Maximize', restore: 'Restore', close: 'Close' },
    ja: { hook: '入力フック', runAs: '管理者として実行', ready: '準備完了', notReady: '未準備', min: '最小化', max: '最大化', restore: '元に戻す', close: '閉じる' },
    zh: { hook: '输入监听', runAs: '以管理员身份运行', ready: '已就绪', notReady: '未就绪', min: '最小化', max: '最大化', restore: '还原', close: '关闭' }
  };
  function lang() { try { return localStorage.getItem('klaw.lang') || 'th'; } catch (e) { return 'th'; } }
  function label(k) { var l = LABELS[lang()] || LABELS.en; return l[k] || LABELS.en[k]; }

  var minSvg = '<svg viewBox="0 0 12 12" width="11" height="11" aria-hidden="true"><path d="M2 6.2h8" stroke="currentColor" stroke-width="1.15" stroke-linecap="round"/></svg>';
  var maxSvg = '<svg viewBox="0 0 12 12" width="11" height="11" aria-hidden="true"><rect x="1.6" y="1.6" width="8.8" height="8.8" rx="1.6" fill="none" stroke="currentColor" stroke-width="1.1"/></svg>';
  var restoreSvg = '<svg viewBox="0 0 12 12" width="11" height="11" aria-hidden="true"><rect x="1.4" y="3.2" width="7.4" height="7.4" rx="1.4" fill="none" stroke="currentColor" stroke-width="1.1"/><path d="M3.8 3V2.6A1.2 1.2 0 0 1 5 1.4h4.2a1.2 1.2 0 0 1 1.2 1.2V7a1.2 1.2 0 0 1-1.2 1.2h-.6" fill="none" stroke="currentColor" stroke-width="1.1"/></svg>';
  var closeSvg = '<svg viewBox="0 0 12 12" width="11" height="11" aria-hidden="true"><path d="M2.6 2.6l6.8 6.8M9.4 2.6L2.6 9.4" stroke="currentColor" stroke-width="1.15" stroke-linecap="round"/></svg>';

  var caps = null, maxBtn = null, maximized = false;

  function updateMaxIcon() {
    if (!maxBtn) return;
    maxBtn.innerHTML = maximized ? restoreSvg : maxSvg;
    maxBtn.title = maximized ? label('restore') : label('max');
  }

  function applyLabels() {
    var l = LABELS[lang()] || LABELS.en;
    var ax = document.getElementById('axState');
    if (ax) {
      var rowLabel = ax.previousElementSibling;
      if (rowLabel) rowLabel.textContent = l.hook;
      // The shared page writes Thai "พร้อม / ยังไม่พร้อม"; translate it for the active UI language.
      var t = ax.textContent || '';
      if (t === 'พร้อม' || t === 'Ready' || t === '準備完了' || t === '已就绪') { if (t !== l.ready) ax.textContent = l.ready; }
      else if (t === 'ยังไม่พร้อม' || t === 'Not ready' || t === '未準備' || t === '未就绪') { if (t !== l.notReady) ax.textContent = l.notReady; }
    }
    var axBtn = document.getElementById('openAxBtn'); if (axBtn) axBtn.textContent = l.runAs;
    var imBtn = document.getElementById('openImBtn'); if (imBtn) imBtn.style.display = 'none';
    if (caps) { caps.min.title = l.min; caps.close.title = l.close; }
    updateMaxIcon();
  }

  function makeCaption() {
    var header = document.querySelector('.header');
    if (!header || header.querySelector('.win-caption')) return;
    var style = document.createElement('style');
    style.textContent =
      '.header{padding-left:12px !important;padding-right:2px !important;user-select:none;-webkit-user-select:none}' +
      '.win-caption{display:flex;align-items:center;gap:2px;flex:0 0 auto}' +
      '.win-cap{width:30px;height:28px;border-radius:9px;display:grid;place-items:center;color:var(--muted);background:transparent;transition:background .15s ease,color .15s ease}' +
      '.win-cap:hover{background:var(--panel-2);color:var(--ink)}' +
      '.win-cap.close:hover{background:#E5484D;color:#fff}' +
      '.brand,.tabs,.status{flex-shrink:0}';
    document.head.appendChild(style);
    var box = document.createElement('div'); box.className = 'win-caption no-drag';
    var minB = document.createElement('button'); minB.className = 'win-cap'; minB.type = 'button'; minB.innerHTML = minSvg;
    maxBtn = document.createElement('button'); maxBtn.className = 'win-cap'; maxBtn.type = 'button'; maxBtn.innerHTML = maxSvg;
    var closeB = document.createElement('button'); closeB.className = 'win-cap close'; closeB.type = 'button'; closeB.innerHTML = closeSvg;
    minB.addEventListener('click', function (e) { e.stopPropagation(); post({ type: 'window', action: 'minimize' }); });
    maxBtn.addEventListener('click', function (e) { e.stopPropagation(); post({ type: 'window', action: 'maximize' }); });
    closeB.addEventListener('click', function (e) { e.stopPropagation(); post({ type: 'window', action: 'close' }); });
    box.appendChild(minB); box.appendChild(maxBtn); box.appendChild(closeB);
    header.appendChild(box);
    caps = { min: minB, close: closeB };

    // Dragging: left-button mousedown on empty header space hands over to the native window move loop.
    header.addEventListener('mousedown', function (e) {
      if (e.button !== 0) return;
      if (e.target.closest && e.target.closest('button,input,.no-drag,.win-caption')) return;
      e.preventDefault();
      if (e.detail >= 2) post({ type: 'window', action: 'maximize' });
      else post({ type: 'window', action: 'drag' });
    });
    header.addEventListener('dblclick', function (e) { e.preventDefault(); });
  }

  // Resizing: the borderless WebView fills the window, so edge presses inside the page trigger the native resize loop.
  document.addEventListener('mousedown', function (e) {
    if (e.button !== 0 || maximized) return;
    if (e.target.closest && e.target.closest('button,input,select,textarea,a,.win-caption,.header')) return;
    var w = window.innerWidth, h = window.innerHeight, x = e.clientX, y = e.clientY, E = 6, edge = '';
    if (x < E) edge += 'l'; else if (x > w - E) edge += 'r';
    if (y < E) edge += 't'; else if (y > h - E) edge += 'b';
    if (edge) { e.preventDefault(); post({ type: 'window', action: 'resize', edge: edge }); }
  }, true);

  if (window.chrome && window.chrome.webview) {
    window.chrome.webview.addEventListener('message', function (e) {
      var msg = e.data;
      if (!msg || typeof msg !== 'object') return;
      if (msg.type === 'winState') { maximized = !!msg.maximized; updateMaxIcon(); return; }
      if (window.klaw && typeof window.klaw.receive === 'function') {
        try { window.klaw.receive(msg); } catch (err) {}
        if (msg.type === 'state') applyLabels();
      }
    });
  }

  function boot() {
    makeCaption();
    applyLabels();
    var seg = document.getElementById('langSeg');
    if (seg) seg.addEventListener('click', function () { setTimeout(function () { applyLabels(); updateMaxIcon(); }, 0); });
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot);
  else boot();
})();
