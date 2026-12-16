/* 네이버 블로그 글쓰기 화면(스마트에디터 ONE)에 떠 있는 패널.
 * 프로필(구옥고치기/뷰티초보)을 고르고 글을 붙여 넣으면 제목·본문을 자동 입력합니다.
 * 에디터는 mainFrame iframe 안에 있어서 all_frames 로 주입하고, 에디터가 있는 프레임에서만 패널을 띄웁니다. */
(function () {
  'use strict';
  if (window.__blogFiller) return;
  window.__blogFiller = true;

  var STORE_KEY = 'blogProfiles';
  var LAST_KEY = 'blogLastProfile';
  var sleep = function (ms) { return new Promise(function (r) { setTimeout(r, ms); }); };

  // 스마트에디터 ONE 의 제목/본문 영역 (네이버가 클래스명을 바꾸면 여기만 고치면 됩니다)
  var SEL = {
    title: '.se-documentTitle .se-text-paragraph, .se-title-text .se-text-paragraph',
    body: '.se-component.se-text .se-text-paragraph'
  };

  function findTitle() { return document.querySelector(SEL.title); }
  function findBody() {
    var list = Array.prototype.slice.call(document.querySelectorAll(SEL.body))
      .filter(function (p) { return !p.closest('.se-documentTitle') && !p.closest('.se-title-text'); });
    return list[0] || null;
  }

  async function waitFor(fn, timeout) {
    var t0 = Date.now();
    while (Date.now() - t0 < (timeout || 15000)) {
      var v = fn();
      if (v) return v;
      await sleep(250);
    }
    return null;
  }

  /* ───────── 저장소 ───────── */
  function getProfiles() {
    return new Promise(function (resolve) {
      chrome.storage.local.get([STORE_KEY, LAST_KEY], function (r) {
        var base = JSON.parse(JSON.stringify(window.__BLOG_DEFAULT_PROFILES));
        var saved = r[STORE_KEY] || {};
        Object.keys(base).forEach(function (k) { if (saved[k]) base[k] = Object.assign(base[k], saved[k]); });
        resolve({ profiles: base, last: r[LAST_KEY] || Object.keys(base)[0] });
      });
    });
  }

  /* ───────── 글 파싱 ─────────
   * 형식: 첫 줄 '# 제목' (없으면 첫 줄이 제목), '태그: a, b' 줄은 태그로 분리, 나머지는 본문 */
  function parsePost(text) {
    var lines = text.replace(/\r/g, '').split('\n');
    var title = '', tags = '', body = [];
    lines.forEach(function (ln) {
      var t = ln.trim();
      if (!title && /^#\s+/.test(t)) { title = t.replace(/^#\s+/, ''); return; }
      var m = t.match(/^(태그|tags?)\s*[:：]\s*(.+)$/i);
      if (m) { tags = m[2]; return; }
      body.push(ln);
    });
    if (!title) { // '#' 제목이 없으면 첫 비어있지 않은 줄을 제목으로
      var i = body.findIndex(function (l) { return l.trim(); });
      if (i >= 0) { title = body[i].trim(); body.splice(i, 1); }
    }
    return { title: title, tags: tags, body: body.join('\n').replace(/^\n+|\n+$/g, '') };
  }

  function normalizeTags(s) {
    return s.split(/[,\s#]+/).filter(Boolean).filter(function (v, i, a) { return a.indexOf(v) === i; });
  }

  /* ───────── 입력: 붙여넣기 이벤트로 넣어야 스마트에디터가 내부 상태를 갱신합니다 ───────── */
  function pasteInto(el, text) {
    el.scrollIntoView({ block: 'center' });
    el.focus();
    var sel = window.getSelection();
    var range = document.createRange();
    range.selectNodeContents(el);
    sel.removeAllRanges();
    sel.addRange(range);
    var dt = new DataTransfer();
    dt.setData('text/plain', text);
    el.dispatchEvent(new ClipboardEvent('paste', { clipboardData: dt, bubbles: true, cancelable: true }));
  }

  async function fill(profile, post) {
    var titleEl = await waitFor(findTitle);
    var bodyEl = await waitFor(findBody);
    if (!titleEl || !bodyEl) throw new Error('제목/본문 입력칸을 찾지 못했어요. 글쓰기 화면이 다 열린 뒤 다시 눌러 주세요.');

    pasteInto(titleEl, post.title);
    await sleep(300);

    var parts = [];
    if (profile.opening) parts.push(profile.opening);
    if (post.body) parts.push(post.body);
    if (profile.closing) parts.push(profile.closing);
    pasteInto(findBody() || bodyEl, parts.join('\n\n'));
    await sleep(300);

    var tags = normalizeTags((post.tags ? post.tags + ',' : '') + (profile.tags || ''))
      .map(function (t) { return '#' + t; }).join(' ');
    try { await navigator.clipboard.writeText(tags); } catch (e) { /* 클립보드 거부는 무시 */ }
    return tags;
  }

  /* ───────── UI ───────── */
  function el(tag, attrs, kids) {
    var e = document.createElement(tag);
    Object.keys(attrs || {}).forEach(function (k) {
      if (k === 'style') e.style.cssText = attrs[k]; else if (k === 'text') e.textContent = attrs[k]; else e[k] = attrs[k];
    });
    (kids || []).forEach(function (c) { e.appendChild(c); });
    return e;
  }

  async function buildPanel() {
    var data = await getProfiles();
    var profiles = data.profiles;

    var root = el('div', { style: 'position:fixed;right:16px;bottom:16px;z-index:2147483647;width:320px;background:#fff;border:1px solid #03c75a;border-radius:10px;box-shadow:0 4px 16px rgba(0,0,0,.2);font:13px/1.4 "Malgun Gothic",sans-serif;color:#222' });
    var head = el('div', { style: 'background:#03c75a;color:#fff;padding:8px 10px;border-radius:9px 9px 0 0;cursor:pointer;font-weight:bold', text: '✍ 블로그 자동 입력 (접기/펴기)' });
    var bodyBox = el('div', { style: 'padding:10px;display:block' });
    head.onclick = function () { bodyBox.style.display = bodyBox.style.display === 'none' ? 'block' : 'none'; };

    var sel = el('select', { style: 'width:100%;padding:4px;margin-bottom:6px' });
    Object.keys(profiles).forEach(function (k) {
      var o = el('option', { value: k, text: profiles[k].label });
      if (k === data.last) o.selected = true;
      sel.appendChild(o);
    });
    var info = el('div', { style: 'font-size:11px;color:#666;margin-bottom:6px;white-space:pre-wrap' });
    var showInfo = function () {
      var p = profiles[sel.value];
      info.textContent = '카테고리: ' + p.category + '\n' + p.note;
    };
    sel.onchange = function () {
      chrome.storage.local.set((function () { var o = {}; o[LAST_KEY] = sel.value; return o; })());
      showInfo();
    };
    showInfo();

    var ta = el('textarea', { placeholder: '# 제목\n본문...\n태그: 추가태그1, 추가태그2', style: 'width:100%;height:150px;box-sizing:border-box;font:12px/1.4 inherit;padding:4px;resize:vertical' });
    var status = el('div', { style: 'margin-top:6px;font-size:12px;min-height:16px;white-space:pre-wrap' });
    var go = el('button', { text: '글 입력하기', style: 'margin-top:6px;width:100%;padding:7px;background:#03c75a;color:#fff;border:0;border-radius:6px;font-weight:bold;cursor:pointer' });
    var edit = el('button', { text: '프로필 편집 (인사말·맺음말·태그)', style: 'margin-top:6px;width:100%;padding:5px;background:#f2f2f2;border:1px solid #ccc;border-radius:6px;cursor:pointer;font-size:12px' });

    go.onclick = async function () {
      status.style.color = '#222';
      var post = parsePost(ta.value);
      if (!post.title) { status.style.color = '#c00'; status.textContent = '제목이 없어요. 첫 줄에 "# 제목" 을 넣어 주세요.'; return; }
      go.disabled = true; status.textContent = '입력 중...';
      try {
        var tags = await fill(profiles[sel.value], post);
        status.style.color = '#080';
        status.textContent = '입력 완료! 내용을 확인하고 직접 발행하세요.\n태그는 클립보드에 복사됨 (발행 창 태그칸에 붙여넣기):\n' + tags;
      } catch (e) {
        status.style.color = '#c00'; status.textContent = e.message;
      }
      go.disabled = false;
    };

    edit.onclick = function () {
      var k = sel.value, p = profiles[k];
      var op = prompt('인사말 (글 맨 앞)', p.opening); if (op === null) return;
      var cl = prompt('맺음말 (글 맨 뒤, 줄바꿈은 \\n)', p.closing.replace(/\n/g, '\\n')); if (cl === null) return;
      var tg = prompt('기본 태그 (쉼표로 구분)', p.tags); if (tg === null) return;
      p.opening = op; p.closing = cl.replace(/\\n/g, '\n'); p.tags = tg;
      var o = {};
      chrome.storage.local.get(STORE_KEY, function (r) {
        var saved = r[STORE_KEY] || {};
        saved[k] = { opening: p.opening, closing: p.closing, tags: p.tags };
        o[STORE_KEY] = saved;
        chrome.storage.local.set(o, function () { status.style.color = '#080'; status.textContent = '프로필을 저장했어요.'; });
      });
    };

    [sel, info, ta, go, edit, status].forEach(function (n) { bodyBox.appendChild(n); });
    root.appendChild(head); root.appendChild(bodyBox);
    document.body.appendChild(root);
  }

  // 에디터가 있는 프레임에서만 패널을 띄움 (글쓰기 화면이 아니면 아무것도 안 함)
  (async function init() {
    var found = await waitFor(function () { return findTitle() && findBody(); }, 20000);
    if (found) buildPanel();
  })();
})();
