/* 구글 폼 편집 화면에서 동작하는 스크립트: 설문지.md 를 읽어 질문을 자동으로 입력합니다. */
(function () {
  'use strict';
  if (window.__jejuFormBuilder) return;
  window.__jejuFormBuilder = true;

  var L = {
    addQuestion: /^(질문 추가|Add question)$/i,
    addSection: /^(섹션 추가|Add section)$/i,
    addTitle: /^(제목 및 설명 추가|Add title and description)$/i,
    required: /^(필수|Required)$/i,
    del: /^(질문 삭제|Delete)$/i
  };

  var TYPE_VALUE = { radio: '2', checkbox: '4', paragraph: '1', short: '0', scale: '5' }; // 구글 폼 내부 유형 코드

  /* ───────── 유틸 ───────── */
  var sleep = function (ms) { return new Promise(function (r) { setTimeout(r, ms); }); };
  var visible = function (el) { return !!el && !!(el.offsetWidth || el.offsetHeight || el.getClientRects().length); };

  async function waitFor(fn, timeout, interval) {
    timeout = timeout || 6000; interval = interval || 100;
    var t0 = Date.now();
    while (Date.now() - t0 < timeout) {
      var v = fn();
      if (v) return v;
      await sleep(interval);
    }
    return null;
  }

  function press(el) {
    var r = el.getBoundingClientRect();
    var o = { bubbles: true, cancelable: true, view: window, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2, button: 0, buttons: 1 };
    el.dispatchEvent(new MouseEvent('mousedown', o));
    o.buttons = 0;
    el.dispatchEvent(new MouseEvent('mouseup', o));
    el.dispatchEvent(new MouseEvent('click', o));
  }

  function byLabel(re, root) {
    return Array.prototype.slice.call((root || document).querySelectorAll('[aria-label]'))
      .find(function (e) { return re.test((e.getAttribute('aria-label') || '').trim()) && visible(e); });
  }

  function allCEs() {
    return Array.prototype.slice.call(document.querySelectorAll('[role="textbox"][contenteditable="true"]'));
  }

  // 빈 칸에서도 동작하도록 Range 로 전체 선택 후 입력
  function setCE(el, text) {
    el.scrollIntoView({ block: 'center' });
    el.focus();
    var sel = window.getSelection();
    var range = document.createRange();
    range.selectNodeContents(el);
    sel.removeAllRanges();
    sel.addRange(range);
    var lines = String(text).split('\n');
    document.execCommand('delete', false, null);
    lines.forEach(function (line, i) {
      if (i > 0) document.execCommand('insertLineBreak', false, null);
      if (line) document.execCommand('insertText', false, line);
    });
  }

  function typeIn(input, text) {
    input.scrollIntoView({ block: 'center' });
    input.focus();
    input.select();
    document.execCommand('insertText', false, text);
  }

  function send(msg) {
    return new Promise(function (resolve) {
      try {
        chrome.runtime.sendMessage(msg, function (res) {
          if (chrome.runtime.lastError) resolve({ ok: false, error: chrome.runtime.lastError.message });
          else resolve(res || { ok: false, error: '응답 없음' });
        });
      } catch (e) { resolve({ ok: false, error: String(e && e.message) }); }
    });
  }

  /* ───────── 폼 조작 ───────── */
  function typeListbox() {
    // '질문 유형' 드롭다운: 보기에 내부 코드 4(체크박스)와 5(선형 배율)가 있는 listbox (현재 선택된 질문 카드에만 보임)
    return Array.prototype.slice.call(document.querySelectorAll('[role="listbox"]')).find(function (lb) {
      return visible(lb) && lb.querySelector('[role="option"][data-value="4"]') && lb.querySelector('[role="option"][data-value="5"]');
    });
  }

  function hasRequiredToggle(node) {
    return Array.prototype.slice.call(node.querySelectorAll('[role="checkbox"]')).some(function (e) {
      return L.required.test((e.getAttribute('aria-label') || '').trim());
    });
  }

  // 현재 선택된(편집 중인) 질문 카드 = '질문 유형' 드롭다운에서 위로 올라가며 처음 만나는 '필수' 스위치 포함 요소.
  // 구글 폼은 제목을 확정할 때 카드를 다시 그리는 경우가 있어, 요소를 붙잡아 두지 않고 매번 새로 찾습니다.
  function activeCard() {
    var lb = typeListbox();
    if (!lb) return null;
    var n = lb;
    while (n && n !== document.body) {
      if (hasRequiredToggle(n)) return n;
      n = n.parentElement;
    }
    return null;
  }

  function hasOptionList(card) {
    var list = card && card.querySelector('[role="list"]');
    return !!(list && list.querySelector('input[type="text"]'));
  }

  async function addItem(buttonRe, fallbackIndex) {
    var before = new Set(allCEs());
    var btn = byLabel(buttonRe);
    if (!btn) throw new Error('추가 버튼을 찾지 못했습니다. (구글 폼 화면이 바뀌었을 수 있어요)');
    press(btn);
    var ce = await waitFor(function () {
      return allCEs().find(function (e) { return !before.has(e) && visible(e); });
    }, 6000);
    if (!ce) throw new Error('새 항목이 생기지 않았습니다.');
    await sleep(350);
    return ce;
  }

  async function setType(titleEl, value) {
    var lb = typeListbox();
    if (!lb) throw new Error('질문 유형 드롭다운을 찾지 못했습니다.');
    press(lb);
    await sleep(500);
    var opt = lb.querySelector('[role="option"][data-value="' + value + '"]');
    if (!opt) throw new Error('질문 유형 항목을 찾지 못했습니다.');
    var target = opt.querySelector('span') || opt;
    // 메뉴 애니메이션이 끝나 위치가 고정될 때까지 대기
    var prev = '', stable = 0;
    for (var i = 0; i < 20 && stable < 3; i++) {
      var r = target.getBoundingClientRect();
      var key = [r.left, r.top].join(',');
      stable = key === prev ? stable + 1 : 0;
      prev = key;
      await sleep(80);
    }
    var rr = target.getBoundingClientRect();
    var res = await send({ type: 'TRUSTED_CLICK', x: rr.left + rr.width / 2, y: rr.top + rr.height / 2 });
    if (!res.ok) throw new Error('유형 선택 클릭 실패: ' + res.error);
    await sleep(900);
  }

  function findAddInput(card) {
    var list = card.querySelector('[role="list"]');
    if (!list) return null;
    return Array.prototype.slice.call(card.querySelectorAll('input[type="text"]')).find(function (i) {
      return visible(i) && !list.contains(i) && (list.compareDocumentPosition(i) & Node.DOCUMENT_POSITION_FOLLOWING);
    });
  }

  function currentOptions() {
    var card = activeCard();
    var list = card && card.querySelector('[role="list"]');
    return list ? Array.prototype.slice.call(list.querySelectorAll('input[type="text"]')).map(function (x) { return x.value; }) : [];
  }

  async function fillOptions(options) {
    // 값이 들어가고 유지될 때까지 재시도 (제목 확정 직후 카드가 다시 그려지면 첫 입력이 사라질 수 있음)
    for (var attempt = 0; attempt < 5; attempt++) {
      var card = activeCard();
      if (!card) throw new Error('질문 카드를 찾지 못했습니다.');
      var list = card.querySelector('[role="list"]');
      var first = list && list.querySelector('input[type="text"]');
      if (!first) throw new Error('보기 입력칸을 찾지 못했습니다.');
      typeIn(first, options[0]);
      await sleep(900);
      if (currentOptions()[0] === options[0]) break;
    }
    for (var i = 1; i < options.length; i++) {
      var c = activeCard();
      var add = c && findAddInput(c);
      if (!add) throw new Error('보기 추가 입력칸을 찾지 못했습니다.');
      add.focus();
      document.execCommand('insertText', false, options[i]);
      await sleep(400);
    }
    var got = currentOptions();
    return { ok: got.length === options.length && got.every(function (v, k) { return v === options[k]; }), got: got };
  }

  async function ensureRequired(want) {
    var card = activeCard();
    var cb = card && Array.prototype.slice.call(card.querySelectorAll('[role="checkbox"]')).find(function (e) {
      return L.required.test((e.getAttribute('aria-label') || '').trim());
    });
    if (!cb) return false;
    if (want && cb.getAttribute('aria-checked') !== 'true') { press(cb); await sleep(500); }
    return true;
  }

  /* ───────── 실행 ───────── */
  var cancelled = false;

  async function run(parsed, opts, log) {
    cancelled = false;
    var problems = [];

    // 새로 만든 빈 폼이면 기본으로 들어 있는 빈 질문 1개를 먼저 지움
    var ces = allCEs();
    var fresh = ces.length === 3 && ces[2].textContent.trim() === '';
    if (opts.clearBlank && fresh) {
      var card0 = activeCard();
      var del = card0 && byLabel(L.del, card0);
      if (del) {
        press(del);
        await waitFor(function () { return allCEs().length < 3; }, 3000);
        log('빈 질문 1개를 지웠어요.');
      }
    }

    // 폼 제목·설명
    if (opts.setHeader) {
      var head = allCEs();
      if (head[0] && parsed.title) { setCE(head[0], parsed.title); await sleep(300); }
      if (head[1] && parsed.description) { setCE(head[1], parsed.description); await sleep(300); }
      log('폼 제목·설명 입력 완료');
    } else if (allCEs()[1]) {
      // 위치를 맨 위 제목으로 맞춰 둠
      allCEs()[0].focus();
    }

    var seenQuestion = false, qDone = 0, qTotal = parsed.items.filter(function (x) { return x.kind === 'question'; }).length;
    for (var i = 0; i < parsed.items.length; i++) {
      if (cancelled) { log('⏹ 사용자가 중지했어요.'); break; }
      var it = parsed.items[i];
      try {
        if (it.kind === 'section') {
          var asBlock = !seenQuestion && i === 0;
          var tEl = await addItem(asBlock ? L.addTitle : L.addSection);
          setCE(tEl, it.title);
          await sleep(300);
          log('§ ' + it.title);
        } else {
          seenQuestion = true;
          var qEl = await addItem(L.addQuestion);
          setCE(qEl, it.title);
          qEl.blur(); // 제목 확정 → 구글 폼이 카드를 다시 그릴 때까지 대기
          await sleep(1500);
          // 구글 폼이 제목을 보고 유형을 멋대로 바꾼 경우(보기 목록이 사라짐)도 여기서 바로잡음
          var needType = it.type !== 'radio' || !hasOptionList(activeCard());
          if (needType) {
            try { await setType(qEl, TYPE_VALUE[it.type]); }
            catch (e) { problems.push('Q' + it.no + ' 유형: ' + e.message); log('⚠ Q' + it.no + ' 유형 변경 실패 — 직접 바꿔 주세요.'); }
          }
          if (it.type === 'radio' || it.type === 'checkbox') {
            var res = await fillOptions(it.options);
            if (!res.ok) problems.push('Q' + it.no + ' 보기가 일부 다르게 입력됨');
          }
          if (it.type === 'scale') log('ℹ Q' + it.no + ' 척도는 기본 1~5로 만들어져요' + (it.scale && (it.scale.max !== 5 || it.scale.min !== 1 || it.scale.low) ? ' — 범위·라벨(' + it.scale.min + '~' + it.scale.max + (it.scale.low ? ', ' + it.scale.low + ' / ' + it.scale.high : '') + ')은 폼에서 직접 맞춰 주세요.' : '.'));
          await ensureRequired(it.required);
          qDone++;
          log('✓ Q' + it.no + ' (' + qDone + '/' + qTotal + ')');
        }
      } catch (e) {
        problems.push((it.kind === 'section' ? it.title : 'Q' + it.no) + ': ' + e.message);
        log('✗ ' + (it.kind === 'section' ? it.title : 'Q' + it.no) + ' 실패: ' + e.message);
      }
    }
    await send({ type: 'DETACH' });
    return problems;
  }

  /* ───────── 화면(Shadow DOM 패널) ───────── */
  var host = document.createElement('div');
  host.style.cssText = 'all:initial;position:fixed;z-index:2147483646;left:16px;bottom:16px;';
  var root = host.attachShadow({ mode: 'open' });
  root.innerHTML =
    '<style>' +
    ':host{all:initial}*{box-sizing:border-box;font-family:system-ui,"Malgun Gothic",sans-serif}' +
    '.fab{border:0;border-radius:999px;padding:12px 16px;background:#0e7c86;color:#fff;font-size:14px;font-weight:700;cursor:pointer;box-shadow:0 4px 14px rgba(0,0,0,.3)}' +
    '.panel{display:none;width:340px;max-height:80vh;overflow:auto;background:#fff;border:1px solid #ddd;border-radius:14px;box-shadow:0 8px 30px rgba(0,0,0,.3);padding:14px;margin-bottom:10px;color:#222;font-size:13px}' +
    '.panel.open{display:block}' +
    'h3{margin:0 0 8px;font-size:15px}' +
    '.row{margin:8px 0}' +
    '.prev{background:#f6f3ea;border-radius:8px;padding:8px;max-height:150px;overflow:auto;font-size:12px;line-height:1.5}' +
    '.go{width:100%;border:0;border-radius:10px;padding:10px;background:#f58a1f;color:#fff;font-weight:700;font-size:14px;cursor:pointer}' +
    '.go:disabled{background:#ccc;cursor:not-allowed}' +
    '.dl{width:100%;border:1.5px solid #0e7c86;border-radius:10px;padding:8px;background:#e8f6f6;color:#0a5a63;font-weight:700;font-size:13px;cursor:pointer}' +
    '.dl{width:100%;border:1.5px solid #0e7c86;border-radius:10px;padding:8px;background:#e8f6f6;color:#0a5a63;font-weight:700;font-size:13px;cursor:pointer}' +
    '.stop{width:100%;border:1px solid #ccc;border-radius:10px;padding:8px;background:#fff;cursor:pointer;margin-top:6px;display:none}' +
    '.log{background:#111;color:#cfe;border-radius:8px;padding:8px;font:12px/1.5 monospace;max-height:160px;overflow:auto;white-space:pre-wrap;display:none;margin-top:8px}' +
    '.note{color:#a33;font-size:12px;line-height:1.5}' +
    'label{display:flex;gap:6px;align-items:flex-start;line-height:1.4}' +
    '</style>' +
    '<div class="panel" id="panel">' +
    '<h3>📋 폼 빌더 <span id="ver" style="display:inline-block;margin-left:4px;padding:2px 8px;border-radius:999px;background:#e8f6f6;color:#0a5a63;font-size:11px;font-weight:700"></span></h3>' +
    '<div class="row" id="status" style="font-size:12px;line-height:1.5"></div>' +
    '<div class="row"><button class="dl" id="dl">📥 엑셀 양식 다운로드</button></div>' +
    '<div class="row"><input type="file" id="file" accept=".md,.markdown,.txt,.xlsx,.csv"></div>' +
    '<div class="row"><textarea id="paste" placeholder="(선택) 파일 대신 마크다운 내용을 여기에 붙여넣어도 됩니다" style="width:100%;height:48px;font-size:12px;border:1px solid #ccc;border-radius:8px;padding:6px"></textarea></div>' +
    '<div class="row prev" id="prev" style="display:none"></div>' +
    '<div class="row"><label><input type="checkbox" id="hdr" checked> 폼 제목·설명도 입력</label>' +
    '<label><input type="checkbox" id="clr" checked> 새 폼이면 기본 빈 질문은 지우기</label>' +
    '<label><input type="checkbox" id="opn" checked> 입력이 끝나면 폼 화면(미리보기) 새 탭으로 열기</label></div>' +
    '<div class="row note" id="warn">이미 질문이 있는 폼에는 <b>지금 선택된 항목 바로 아래</b>에 이어서 들어갑니다. 같은 질문이 중복되지 않게 주의하세요.</div>' +
    '<button class="go" id="go" disabled>폼에 입력하기</button>' +
    '<button class="stop" id="stop">중지</button>' +
    '<div class="log" id="log"></div>' +
    '</div>' +
    '<button class="fab" id="fab">📋 폼 빌더</button>';
  document.documentElement.appendChild(host);

  var $ = function (id) { return root.getElementById(id); };
  var parsed = null;

  function togglePanel() { $('panel').classList.toggle('open'); }
  $('fab').addEventListener('click', togglePanel);
  chrome.runtime.onMessage.addListener(function (m) { if (m && m.type === 'TOGGLE_PANEL') togglePanel(); });

  function logLine(s) {
    var el = $('log');
    el.style.display = 'block';
    el.textContent += s + '\n';
    el.scrollTop = el.scrollHeight;
  }

  function setStatus(msg, isError) {
    var s = $('status');
    s.textContent = msg;
    s.style.color = isError ? '#c00' : '#0a5a63';
  }

  var VERSION = (function () { try { return chrome.runtime.getManifest().version; } catch (e) { return '?'; } })();

  // result: 파서가 돌려준 {title, description, items, warnings}
  function accept(result, label) {
    parsed = result;
    renderParsed();
    var q = parsed.items.filter(function (x) { return x.kind === 'question'; }).length;
    if (q === 0) {
      $('go').disabled = true;
      setStatus('질문을 찾지 못했어요. ' + label + ' 형식을 확인해 주세요.', true);
    } else {
      setStatus('✔ 읽기 완료: 질문 ' + q + '개' + (parsed.warnings.length ? ' (확인 필요 ' + parsed.warnings.length + '건)' : '') + '. 아래 [폼에 입력하기]를 눌러 주세요.');
    }
  }

  function showParsed(text, kind) {
    try {
      if (!window.JejuFormParser) throw new Error("parser.js 가 로드되지 않았어요. chrome://extensions 에서 확장 프로그램을 새로고침(↻)한 뒤 이 페이지도 새로고침해 주세요.");
      var P = window.JejuFormParser;
      if (kind === 'csv') accept(P.parseRows(P.parseCsv(String(text))), 'CSV 표');
      else accept(P.parse(String(text)), '마크다운(**Q1. …** / - 보기)');
    } catch (e) {
      parsed = null;
      $('go').disabled = true;
      setStatus('✗ 읽기 실패: ' + e.message, true);
    }
  }

  function readTextFile(f, kind) {
    var rd = new FileReader();
    rd.onerror = function () { setStatus('✗ 파일을 읽지 못했어요: ' + (rd.error && rd.error.message), true); };
    rd.onload = function () {
      var text = String(rd.result);
      // UTF-8 이 아니면 한국어 윈도우 기본 인코딩(EUC-KR)으로 한 번 더 시도
      if (text.indexOf('�') !== -1) {
        var rd2 = new FileReader();
        rd2.onload = function () { showParsed(String(rd2.result), kind); };
        rd2.readAsText(f, 'euc-kr');
      } else {
        showParsed(text, kind);
      }
    };
    rd.readAsText(f, 'UTF-8');
  }

  function readFile(f) {
    setStatus('파일 읽는 중… ' + f.name);
    var name = f.name.toLowerCase();
    if (/\.xlsx$/.test(name)) {
      f.arrayBuffer().then(function (buf) {
        if (!window.SurveyXlsx) throw new Error('xlsx.js 가 로드되지 않았어요. 확장 프로그램을 새로고침(↻)해 주세요.');
        return window.SurveyXlsx.readRows(buf, '설문');
      }).then(function (rows) {
        accept(window.JejuFormParser.parseRows(rows), '엑셀 양식');
      }).catch(function (e) {
        parsed = null; $('go').disabled = true;
        setStatus('✗ 엑셀을 읽지 못했어요: ' + e.message, true);
      });
    } else if (/\.xls$/.test(name)) {
      setStatus('✗ .xls(옛 형식)는 읽을 수 없어요. 엑셀에서 "다른 이름으로 저장" → .xlsx 로 저장해 주세요.', true);
    } else if (/\.csv$/.test(name)) {
      readTextFile(f, 'csv');
    } else {
      readTextFile(f, 'md');
    }
  }

  $('file').addEventListener('change', function () {
    var f = this.files && this.files[0];
    if (f) readFile(f);
  });
  $('paste').addEventListener('input', function () {
    if (this.value.trim()) showParsed(this.value, 'md');
  });


  // 엑셀 양식 내려받기: 확장 프로그램에 들어 있는 양식을 파일로 저장
  $('dl').addEventListener('click', function () {
    fetch(chrome.runtime.getURL('template/survey-template.xlsx'))
      .then(function (r) { if (!r.ok) throw new Error('양식 파일을 찾지 못했어요 (HTTP ' + r.status + ')'); return r.blob(); })
      .then(function (blob) {
        var a = document.createElement('a');
        a.href = URL.createObjectURL(blob);
        a.download = '설문양식.xlsx';
        document.body.appendChild(a); a.click(); a.remove();
        setTimeout(function () { URL.revokeObjectURL(a.href); }, 2000);
        setStatus('📥 설문양식.xlsx 를 내려받았어요. 엑셀로 고친 뒤 아래에서 선택해 주세요.');
      })
      .catch(function (e) { setStatus('✗ 양식 다운로드 실패: ' + e.message, true); });
  });

  $('ver').textContent = 'v' + VERSION;
  $('fab').textContent = '📋 폼 빌더 v' + VERSION;
  setStatus('준비됨 — 설문지 .md 또는 엑셀(.xlsx) 파일을 선택하세요. (양식이 필요하면 위 버튼으로 내려받기)');

  function renderParsed() {
    {
      var qn = parsed.items.filter(function (x) { return x.kind === 'question'; });
      var sn = parsed.items.filter(function (x) { return x.kind === 'section'; });
      var icon = { radio: '◉', checkbox: '☑', paragraph: '¶', short: '▭', scale: '⇿' };
      var prev = $('prev');
      prev.style.display = 'block';
      prev.textContent = '';
      var head = document.createElement('div');
      head.style.fontWeight = '700';
      head.textContent = (parsed.title || '(제목 없음)') + ' — 섹션 ' + sn.length + ' · 질문 ' + qn.length;
      prev.appendChild(head);
      parsed.items.forEach(function (x) {
        var d = document.createElement('div');
        d.textContent = x.kind === 'section'
          ? '§ ' + x.title
          : icon[x.type] + ' Q' + x.no + ' ' + x.title + (x.options.length ? ' (보기 ' + x.options.length + ')' : '');
        prev.appendChild(d);
      });
      parsed.warnings.forEach(function (w) {
        var d = document.createElement('div'); d.style.color = '#a33'; d.textContent = '⚠ ' + w; prev.appendChild(d);
      });
      $('go').disabled = qn.length === 0;
    }
  }

  // 이 폼의 응답 화면(미리보기) 주소: …/forms/d/<ID>/edit → …/forms/d/<ID>/viewform
  function openForm() {
    var m = /^(\/forms\/(?:u\/\d+\/)?d\/[^/]+)\/edit/.exec(location.pathname);
    if (!m) { logLine('⚠ 폼 주소를 알 수 없어 새 탭을 열지 못했어요.'); return; }
    chrome.runtime.sendMessage({ type: 'OPEN_URL', url: location.origin + m[1] + '/viewform' }, function (r) {
      var err = chrome.runtime.lastError;
      if (err || !r || !r.ok) logLine('⚠ 폼 화면을 열지 못했어요: ' + ((r && r.error) || (err && err.message) || ''));
      else logLine('🔗 폼 화면을 새 탭으로 열었어요.');
    });
  }

  $('go').addEventListener('click', async function () {
    if (!parsed) return;
    var btn = $('go');
    btn.disabled = true; btn.textContent = '입력 중… (페이지를 건드리지 마세요)';
    $('stop').style.display = 'block';
    $('log').textContent = '';
    try {
      var problems = await run(parsed, { setHeader: $('hdr').checked, clearBlank: $('clr').checked }, logLine);
      if ($('opn').checked) openForm();
      logLine(problems.length ? '\n완료 (문제 ' + problems.length + '건):\n- ' + problems.join('\n- ') : '\n✅ 모두 입력했어요. 폼에서 내용을 확인해 주세요.');
    } catch (e) {
      logLine('✗ 중단됨: ' + e.message);
    }
    $('stop').style.display = 'none';
    btn.disabled = false; btn.textContent = '폼에 입력하기';
  });

  $('stop').addEventListener('click', function () { cancelled = true; });
})();
