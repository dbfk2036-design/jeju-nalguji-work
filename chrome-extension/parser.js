/**
 * 설문지.md 파서
 *
 * 인식하는 형식 (docs/설문지.md 와 같은 형식)
 *   # 설문 제목
 *   소개 문장 (--- 또는 첫 ## 전까지가 설명)
 *   ## 1부. 기본 정보          → 섹션(페이지)
 *   **Q1. 질문 내용**          → 질문
 *   - ① 보기                  → 선택지 (①, 1., 1) 같은 번호는 자동 제거)
 *   (최대 2개 선택)            → 질문 줄에 "최대 N개" 가 있으면 체크박스
 *   보기가 없는 질문           → 장문형(주관식, 선택 응답)
 */
(function (root) {
  'use strict';

  var CIRCLED = '①②③④⑤⑥⑦⑧⑨⑩⑪⑫⑬⑭⑮⑯⑰⑱⑲⑳';

  function stripOptionNumber(s) {
    s = s.trim();
    // ①, ② ...
    if (s.length && CIRCLED.indexOf(s.charAt(0)) !== -1) return s.slice(1).trim();
    // 1. / 1) / (1)
    return s.replace(/^\(?\d{1,2}[.)]\s+/, '').trim();
  }

  function cleanInline(s) {
    return s.replace(/\*\*/g, '').replace(/__/g, '').trim();
  }

  /**
   * @param {string} md
   * @returns {{title:string, description:string, items:Array, warnings:string[]}}
   *   items: {kind:'section', title} | {kind:'question', no, title, type:'radio'|'checkbox'|'paragraph', options:[], max, required}
   */
  function parse(md) {
    var lines = String(md).replace(/^﻿/, '').split(/\r?\n/);
    var result = { title: '', description: '', items: [], warnings: [] };
    var descLines = [];
    var state = 'intro'; // intro → body
    var cur = null;

    function flush() {
      if (!cur) return;
      if (cur.options.length === 0) {
        cur.type = 'paragraph';
        cur.required = false;
      } else if (cur.max) {
        cur.type = 'checkbox';
        cur.required = true;
      } else {
        cur.type = 'radio';
        cur.required = true;
      }
      if (cur.type === 'checkbox' && cur.options.length < 2) {
        result.warnings.push('Q' + cur.no + ': 체크박스인데 보기가 2개 미만입니다.');
      }
      result.items.push(cur);
      cur = null;
    }

    for (var i = 0; i < lines.length; i++) {
      var raw = lines[i];
      var line = raw.trim();

      // # 제목
      var h1 = /^#\s+(.+)$/.exec(line);
      if (h1 && !result.title) {
        result.title = cleanInline(h1[1]);
        continue;
      }

      // ## 섹션
      var h2 = /^##\s+(.+)$/.exec(line);
      if (h2) {
        flush();
        state = 'body';
        result.items.push({ kind: 'section', title: cleanInline(h2[1]) });
        continue;
      }

      // **Q1. 질문**  (뒤에 (최대 2개 선택) 같은 문구가 붙어도 인식)
      var q = /^\*{0,2}\s*Q\s*(\d+)\s*[.)]\s*(.+?)\s*$/.exec(line);
      if (q && /^\*\*/.test(line)) {
        flush();
        state = 'body';
        var text = cleanInline(q[2]);
        var maxMatch = /\(?\s*최대\s*(\d+)\s*개[^)]*\)?/.exec(text);
        var max = null;
        if (maxMatch) {
          max = parseInt(maxMatch[1], 10);
          // 제목은 그대로 두고(응답자에게 안내가 됨), 유형 판단에만 사용
        }
        cur = { kind: 'question', no: parseInt(q[1], 10), title: text, type: 'radio', options: [], max: max, required: true };
        continue;
      }

      // - ① 보기
      var opt = /^[-*]\s+(.+)$/.exec(line);
      if (opt && cur) {
        var o = stripOptionNumber(cleanInline(opt[1]));
        if (o) cur.options.push(o);
        continue;
      }

      // 소개 문장
      if (state === 'intro') {
        if (line === '---') { state = 'body'; continue; }
        if (line) descLines.push(cleanInline(line));
      }
      // 그 외 줄(빈 줄, 구분선, 맺음말, 답안 칸)은 무시
    }
    flush();

    result.description = descLines.join('\n');
    // "## 1부" 처럼 첫 항목이 섹션이 아니면 경고만
    var qCount = result.items.filter(function (x) { return x.kind === 'question'; }).length;
    if (qCount === 0) result.warnings.push('질문(**Q1. ...** 형식)을 찾지 못했습니다.');
    return result;
  }

  /* ───────── 표(엑셀/CSV) 형식 ─────────
   * 열: 구분 | 번호 | 내용 | 유형 | 필수 | 최대선택 | 보기1 … 보기N
   * 구분: 폼제목 / 폼설명 / 섹션 / 질문
   */
  var KIND = {
    '폼제목': 'title', '제목': 'title', 'title': 'title',
    '폼설명': 'desc', '설명': 'desc', 'description': 'desc', 'desc': 'desc',
    '섹션': 'section', '구역': 'section', 'section': 'section',
    '질문': 'question', 'question': 'question', 'q': 'question'
  };
  var TYPE = {
    '객관식': 'radio', '객관식질문': 'radio', '라디오': 'radio', '단일선택': 'radio', 'radio': 'radio', 'multiplechoice': 'radio',
    '체크박스': 'checkbox', '복수선택': 'checkbox', '다중선택': 'checkbox', 'checkbox': 'checkbox', 'checkboxes': 'checkbox',
    '장문형': 'paragraph', '장문': 'paragraph', '주관식': 'paragraph', 'paragraph': 'paragraph',
    '단답형': 'short', '단답': 'short', 'short': 'short', 'shortanswer': 'short'
  };

  function norm(s) { return String(s == null ? '' : s).replace(/\s+/g, '').toLowerCase(); }
  function cell(row, i) { return i >= 0 && i < row.length && row[i] != null ? String(row[i]).trim() : ''; }

  function parseYesNo(s) {
    var v = norm(s);
    if (!v) return null;
    if (/^(예|네|y|yes|o|true|1|필수|필요)$/.test(v)) return true;
    if (/^(아니오|아니요|아님|n|no|x|false|0|선택|없음)$/.test(v)) return false;
    return null;
  }

  function parseRows(rows) {
    var result = { title: '', description: '', items: [], warnings: [] };
    rows = (rows || []).filter(function (r) { return r && r.some(function (c) { return String(c == null ? '' : c).trim() !== ''; }); });

    // 머리글 줄 찾기
    var h = -1, idx = { kind: 0, no: 1, text: 2, type: 3, req: 4, max: 5, opts: [] };
    for (var i = 0; i < rows.length; i++) {
      if (rows[i].some(function (c) { return norm(c) === '구분'; })) { h = i; break; }
    }
    if (h >= 0) {
      idx = { kind: -1, no: -1, text: -1, type: -1, req: -1, max: -1, opts: [] };
      rows[h].forEach(function (c, ci) {
        var n = norm(c);
        if (n === '구분') idx.kind = ci;
        else if (n === '번호') idx.no = ci;
        else if (n.indexOf('내용') === 0) idx.text = ci;
        else if (n === '유형') idx.type = ci;
        else if (n === '필수') idx.req = ci;
        else if (n === '최대선택' || n === '최대') idx.max = ci;
        else if (n.indexOf('보기') === 0 || n.indexOf('선택지') === 0) idx.opts.push(ci);
      });
      if (idx.kind < 0 || idx.text < 0) { result.warnings.push('머리글에 "구분"과 "내용" 열이 필요합니다.'); return result; }
    } else {
      result.warnings.push('머리글 줄(구분 | 번호 | 내용 | 유형 | …)을 찾지 못해 기본 열 순서로 읽었어요.');
      for (var k = 6; k < 40; k++) idx.opts.push(k);
    }

    var lastNo = 0;
    for (var r = h + 1; r < rows.length; r++) {
      var row = rows[r];
      var kindRaw = cell(row, idx.kind);
      var text = cell(row, idx.text);
      var kind = KIND[norm(kindRaw)];
      var line = '엑셀 ' + (r + 1) + '번째 줄';
      if (!kindRaw && !text) continue;
      if (!kind) {
        if (text) { result.warnings.push(line + ': 구분 "' + kindRaw + '" 을(를) 알 수 없어 건너뛰었어요.'); }
        continue;
      }
      if (kind === 'title') { result.title = text; continue; }
      if (kind === 'desc') { result.description = String(row[idx.text] == null ? '' : row[idx.text]).replace(/\r\n?/g, '\n').trim(); continue; }
      if (kind === 'section') {
        if (!text) { result.warnings.push(line + ': 섹션 이름이 비어 있어 건너뛰었어요.'); continue; }
        result.items.push({ kind: 'section', title: text });
        continue;
      }
      // 질문
      if (!text) { result.warnings.push(line + ': 질문 내용이 비어 있어 건너뛰었어요.'); continue; }
      var noRaw = parseInt(cell(row, idx.no), 10);
      var no = isNaN(noRaw) ? lastNo + 1 : noRaw;
      lastNo = no;
      var options = [];
      idx.opts.forEach(function (ci) { var o = cell(row, ci); if (o) options.push(o); });
      var typeRaw = cell(row, idx.type);
      var type = TYPE[norm(typeRaw)];
      if (typeRaw && !type) result.warnings.push(line + ' (Q' + no + '): 유형 "' + typeRaw + '" 을(를) 알 수 없어 보기 유무로 판단했어요.');
      if (!type) type = options.length ? 'radio' : 'paragraph';
      if ((type === 'radio' || type === 'checkbox') && options.length === 0) {
        result.warnings.push(line + ' (Q' + no + '): 보기가 없어 장문형으로 바꿨어요.');
        type = 'paragraph';
      }
      if ((type === 'paragraph' || type === 'short') && options.length) {
        result.warnings.push(line + ' (Q' + no + '): ' + (type === 'short' ? '단답형' : '장문형') + '에는 보기를 쓸 수 없어 보기는 무시했어요.');
        options = [];
      }
      var max = parseInt(cell(row, idx.max), 10);
      if (isNaN(max) || type !== 'checkbox') max = null;
      var title = text;
      if (max && !/최대/.test(title)) title += ' (최대 ' + max + '개 선택)';
      var req = parseYesNo(cell(row, idx.req));
      if (req === null) req = (type === 'radio' || type === 'checkbox');
      result.items.push({ kind: 'question', no: no, title: title, type: type, options: options, max: max, required: req });
    }
    var qCount = result.items.filter(function (x) { return x.kind === 'question'; }).length;
    if (qCount === 0) result.warnings.push('질문(구분이 "질문"인 줄)을 찾지 못했습니다.');
    return result;
  }

  // CSV → 2차원 배열 (따옴표, 줄바꿈 포함 셀, UTF-8 BOM 지원)
  function parseCsv(text) {
    text = String(text).replace(/^﻿/, '');
    var rows = [], row = [], field = '', inQ = false;
    for (var i = 0; i < text.length; i++) {
      var ch = text.charAt(i);
      if (inQ) {
        if (ch === '"') { if (text.charAt(i + 1) === '"') { field += '"'; i++; } else inQ = false; }
        else field += ch;
      } else if (ch === '"') inQ = true;
      else if (ch === ',') { row.push(field); field = ''; }
      else if (ch === '\n' || ch === '\r') {
        if (ch === '\r' && text.charAt(i + 1) === '\n') i++;
        row.push(field); rows.push(row); row = []; field = '';
      } else field += ch;
    }
    if (field !== '' || row.length) { row.push(field); rows.push(row); }
    return rows;
  }

  var api = { parse: parse, parseRows: parseRows, parseCsv: parseCsv };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  root.SurveyMdParser = api;
})(typeof window !== 'undefined' ? window : this);
