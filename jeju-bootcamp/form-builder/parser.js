/**
 * 설문지 마크다운 파서 (여러 형식의 설문지 .md 를 읽도록 느슨하게 만든 버전)
 *
 * ■ 제목·설명
 *   # 설문 제목                  → 폼 제목 (첫 번째 # 줄)
 *   소개 문장…                   → 첫 섹션·문항이 나오기 전의 글은 폼 설명
 *
 * ■ 섹션(페이지)
 *   ## 기본 정보  /  ### 2부. …   → 문항 모양이 아닌 ##~###### 제목은 모두 섹션
 *
 * ■ 문항 (아래 중 아무 모양이나 인식)
 *   **Q1. 질문**   Q1. 질문   Q1) 질문   ### Q1. 질문   질문 1. 질문   문항1. 질문
 *   **1. 질문**    ### 1. 질문            1. 질문 (줄 맨 앞, 들여쓰기 없음, 선택지는 - 로 쓴 경우)
 *
 * ■ 선택지
 *   - 보기  * 보기  + 보기  - ① 보기  - [ ] 보기  ① 보기  ㄱ. 보기  a) 보기  (들여쓴 1. 보기)
 *   앞의 번호·기호(①, 1., a), [ ])는 자동으로 뺍니다.
 *
 * ■ 문항 유형 (문항 줄의 괄호 안 문구로 판단 — 제목에는 그대로 남겨 응답자에게도 안내가 됩니다)
 *   (복수 선택) (중복 선택) (모두 선택) (체크박스) (최대 N개 선택)   → 체크박스
 *   (주관식) (서술형) (자유 응답) (장문)                            → 장문형
 *   (단답형) (단답)                                                 → 단답형
 *   (단일 선택) (하나만 선택) (객관식)                              → 객관식
 *   문구가 없으면: 선택지가 있으면 객관식, 없으면 장문형
 * ■ 필수 여부
 *   (선택 사항) (선택) (응답 선택)  → 필수 아님      (필수)  → 필수
 *   문구가 없으면: 객관식·체크박스는 필수, 장문형·단답형은 선택
 */
(function (root) {
  'use strict';

  var CIRCLED = '①②③④⑤⑥⑦⑧⑨⑩⑪⑫⑬⑭⑮⑯⑰⑱⑲⑳';

  function cleanInline(s) {
    return String(s)
      .replace(/&nbsp;/g, ' ')
      .replace(/\*\*|__/g, '')
      .replace(/`/g, '')
      .replace(/\[([^\]]+)\]\([^)]*\)/g, '$1')   // [글자](링크) → 글자
      .replace(/\s+/g, ' ')
      .trim();
  }

  // 선택지 앞의 번호·체크 기호 제거
  function stripOptionMark(s) {
    s = s.trim();
    s = s.replace(/^\[[ xX]?\]\s*/, '');                 // [ ] / [x]
    if (s.length && CIRCLED.indexOf(s.charAt(0)) !== -1) return s.slice(1).trim();
    s = s.replace(/^\(?[가-힣ㄱ-ㅎ]\)\s+/, '');          // 가) 나)
    s = s.replace(/^[ㄱ-ㅎ][.)]\s+/, '');                 // ㄱ. ㄴ.
    s = s.replace(/^\(?[A-Za-z][.)]\s+/, '');            // a) A.
    s = s.replace(/^\(?\d{1,2}[.)]\s+/, '');             // 1. 1) (1)
    return s.trim();
  }

  // 문항 줄인지 판단. 맞으면 {no, text} 를 돌려줌.
  //   mode: 'strict' = Q1./질문1./굵은 번호/제목 번호만,  'loose' = 줄 맨 앞 "1. " 도 문항으로 봄
  function matchQuestion(rawLine, mode) {
    var line = rawLine.trim();
    var heading = /^#{1,6}\s+/.test(line);
    var body = line.replace(/^#{1,6}\s+/, '').replace(/^>\s*/, '');
    var bold = /^(\*\*|__)/.test(body);
    var t = body.replace(/^(\*\*|__)\s*/, '');

    // Q1.  Q1)  Q 1.  질문1.  질문 1)  문항1.  문1.
    var m = /^(?:Q|q|질문|문항|문)\s*(\d+)\s*[.):：]\s*(.+)$/.exec(t);
    if (m) return { no: parseInt(m[1], 10), text: m[2] };

    // 굵은 글씨 / 제목 안의 "1. 질문"
    m = /^(\d{1,3})\s*[.)]\s+(.+)$/.exec(t);
    if (m && (bold || heading)) return { no: parseInt(m[1], 10), text: m[2] };

    // 일반 줄의 "1. 질문" (들여쓰기가 없을 때만)
    if (mode === 'loose' && !/^\s/.test(rawLine) && !bold && !heading) {
      m = /^(\d{1,3})\s*[.)]\s+(.+)$/.exec(t);
      if (m) return { no: parseInt(m[1], 10), text: m[2] };
    }
    return null;
  }

  // 문서가 "- 보기" 같은 글머리로 선택지를 쓰는지 → 그렇다면 줄 맨 앞 "1. " 은 문항으로 볼 수 있음
  function usesBulletOptions(lines) {
    for (var i = 0; i < lines.length; i++) {
      if (/^\s*[-*+]\s+\S/.test(lines[i]) || /^\s*[①-⑳]/.test(lines[i])) return true;
    }
    return false;
  }

  function detectType(text) {
    var hint = { type: null, max: null, required: null };
    var mx = /최대\s*(\d+)\s*개/.exec(text);
    if (mx) { hint.type = 'checkbox'; hint.max = parseInt(mx[1], 10); }
    if (/복수|중복|다중|모두\s*선택|해당.{0,6}모두|체크\s*박스|여러\s*개/.test(text)) hint.type = 'checkbox';
    if (!hint.type) {
      if (/주관식|서술|장문|자유\s*(응답|의견|기술)|직접\s*(입력|작성)/.test(text)) hint.type = 'paragraph';
      else if (/단답/.test(text)) hint.type = 'short';
      else if (/단일|하나만|객관식|택\s*1|1개\s*선택/.test(text)) hint.type = 'radio';
    }
    if (/선택\s*사항|응답\s*선택|\(\s*선택\s*\)|\(\s*옵션\s*\)|optional/i.test(text)) hint.required = false;
    else if (/\(\s*필수\s*\)|필수\s*응답/.test(text)) hint.required = true;
    return hint;
  }

  /**
   * @returns {{title:string, description:string, items:Array, warnings:string[]}}
   *   items: {kind:'section', title} | {kind:'question', no, title, type:'radio'|'checkbox'|'paragraph'|'short', options:[], max, required}
   */
  function parse(md) {
    var lines = String(md).replace(/^﻿/, '').replace(/\r\n?/g, '\n').split('\n');
    var mode = usesBulletOptions(lines) ? 'loose' : 'strict';
    var result = { title: '', description: '', items: [], warnings: [] };
    var descLines = [];
    var inBody = false;     // 첫 섹션·문항이 나오면 true
    var inFence = false;
    var cur = null;
    var autoNo = 0;

    function flush() {
      if (!cur) return;
      var hint = detectType(cur.title);
      var hasOpts = cur.options.length > 0;
      var type = hint.type || (hasOpts ? 'radio' : 'paragraph');
      if ((type === 'radio' || type === 'checkbox') && !hasOpts) {
        result.warnings.push('Q' + cur.no + ': 선택지가 없어 장문형으로 만들어요.');
        type = 'paragraph';
      }
      if ((type === 'paragraph' || type === 'short') && hasOpts) {
        result.warnings.push('Q' + cur.no + ': ' + (type === 'short' ? '단답형' : '장문형') + '인데 선택지가 있어 선택지는 무시해요.');
        cur.options = [];
      }
      if (type === 'checkbox' && cur.options.length < 2) {
        result.warnings.push('Q' + cur.no + ': 체크박스인데 선택지가 2개 미만이에요.');
      }
      if (type === 'checkbox' && !hint.max) hint.max = null;
      cur.type = type;
      cur.max = type === 'checkbox' ? hint.max : null;
      cur.required = hint.required !== null ? hint.required : (type === 'radio' || type === 'checkbox');
      // 중복 선택지 정리
      var seen = {}; cur.options = cur.options.filter(function (o) { if (seen[o]) return false; seen[o] = 1; return true; });
      result.items.push(cur);
      cur = null;
    }

    for (var i = 0; i < lines.length; i++) {
      var raw = lines[i];
      var line = raw.trim();

      if (/^(```|~~~)/.test(line)) { inFence = !inFence; continue; }
      if (inFence) continue;
      if (!line || line === '---' || line === '***' || /^&nbsp;$/.test(line) || /^<!--.*-->$/.test(line)) continue;

      // # 제목 (첫 번째만)
      var h1 = /^#\s+(.+)$/.exec(line);
      if (h1 && !result.title) { result.title = cleanInline(h1[1]); continue; }

      // 문항
      var q = matchQuestion(raw, mode);
      if (q) {
        flush();
        inBody = true;
        autoNo = q.no;
        cur = { kind: 'question', no: q.no, title: 'Q' + q.no + '. ' + cleanInline(q.text), type: 'radio', options: [], max: null, required: true };
        continue;
      }

      // 섹션 (## 이상). 문항이 아닌 제목 줄
      var hs = /^#{1,6}\s+(.+)$/.exec(line);
      if (hs) {
        flush();
        inBody = true;
        result.items.push({ kind: 'section', title: cleanInline(hs[1]) });
        continue;
      }

      // 선택지
      if (cur) {
        var opt = /^[-*+]\s+(.+)$/.exec(line);
        if (!opt && /^[①-⑳]/.test(line)) opt = [null, line];
        if (!opt && /^\s+\d{1,2}[.)]\s+/.test(raw)) opt = [null, line];       // 들여쓴 "1. 보기"
        if (!opt && /^(?:[가-힣ㄱ-ㅎ]|[A-Za-z])[.)]\s+\S/.test(line)) opt = [null, line]; // a) 가)
        if (opt) {
          var o = stripOptionMark(cleanInline(opt[1]));
          if (o) cur.options.push(o);
          continue;
        }
      }

      // 소개 문장 → 폼 설명
      if (!inBody) {
        if (/^>/.test(line)) line = line.replace(/^>\s*/, '');
        var d = cleanInline(line);
        if (d) descLines.push(d);
      }
      // 그 외(문항 아래 설명, 맺음말 등)는 무시
    }
    flush();

    result.description = descLines.join('\n');
    var qCount = result.items.filter(function (x) { return x.kind === 'question'; }).length;
    if (qCount === 0) result.warnings.push('문항을 찾지 못했어요. "**Q1. 질문**" 또는 "1. 질문" 모양인지 확인해 주세요.');
    if (!result.title) result.warnings.push('제목(# 제목) 줄이 없어 폼 제목은 비워 둬요.');
    return result;
  }

  /* ───────── 표(엑셀 .xlsx / .csv) 형식 ─────────
   * 열: 구분 | 번호 | 내용 | 유형 | 필수 | 최대선택 | 보기1 … 보기N
   * 구분: 폼제목 / 폼설명 / 섹션 / 질문   (머리글 줄에 "구분", "내용" 열이 있어야 함)
   * 유형: 객관식 / 체크박스 / 장문형(주관식) / 단답형 — 비우면 보기가 있으면 객관식, 없으면 장문형
   * 필수: 예 / 아니오 — 비우면 객관식·체크박스는 예, 장문형·단답형은 아니오
   */
  var KIND = {
    '폼제목': 'title', '제목': 'title', 'title': 'title',
    '폼설명': 'desc', '설명': 'desc', 'description': 'desc', 'desc': 'desc',
    '섹션': 'section', '구역': 'section', '페이지': 'section', 'section': 'section',
    '질문': 'question', '문항': 'question', 'question': 'question', 'q': 'question'
  };
  var TYPE = {
    '척도': 'scale', '선형배율': 'scale', 'scale': 'scale', '객관식': 'radio', '객관식질문': 'radio', '라디오': 'radio', '단일선택': 'radio', 'radio': 'radio', 'multiplechoice': 'radio',
    '체크박스': 'checkbox', '복수선택': 'checkbox', '다중선택': 'checkbox', 'checkbox': 'checkbox', 'checkboxes': 'checkbox',
    '장문형': 'paragraph', '장문': 'paragraph', '주관식': 'paragraph', '서술형': 'paragraph', 'paragraph': 'paragraph',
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

  // 단순 양식: 문항 번호 | 문항 유형 | 질문 | 선택지(쉼표로 구분) | 필수 여부
  function parseSimple(rows, h, idx) {
    var result = { title: '', description: '', items: [], warnings: [] };
    var lastNo = 0;
    for (var r = h + 1; r < rows.length; r++) {
      var row = rows[r], where = '표 ' + (r + 1) + '번째 줄';
      var text = cell(row, idx.text), typeRaw = cell(row, idx.type);
      if (!text) { if (typeRaw) result.warnings.push(where + ': 질문이 비어 있어 건너뛰었어요.'); continue; }
      if (norm(typeRaw) === '섹션') { result.items.push({ kind: 'section', title: text }); continue; }
      var noRaw = parseInt(cell(row, idx.no), 10), no = isNaN(noRaw) ? lastNo + 1 : noRaw;
      lastNo = no;
      var options = cell(row, idx.opts).split(/[,，、\n]/).map(function (s) { return s.trim(); }).filter(Boolean);
      var type = TYPE[norm(typeRaw)];
      if (typeRaw && !type) result.warnings.push(where + ' (Q' + no + '): 유형 "' + typeRaw + '" 을(를) 알 수 없어 선택지 유무로 판단했어요.');
      if (!type) type = /최대\s*\d+\s*개/.test(text) && options.length ? 'checkbox' : (options.length ? 'radio' : 'paragraph');
      if ((type === 'radio' || type === 'checkbox') && !options.length) { result.warnings.push(where + ' (Q' + no + '): 선택지가 없어 장문으로 바꿨어요.'); type = 'paragraph'; }
      var scale = null;
      if (type === 'scale') {
        var m = (cell(row, idx.opts) || '').match(/([01])\s*[~\-–]\s*(\d{1,2})/);
        scale = { min: m ? +m[1] : 1, max: m ? +m[2] : 5, low: options[1] || '', high: options[2] || '' };
        if (scale.max < 2 || scale.max > 10) { scale.max = 5; }
        options = [];
      } else if ((type === 'paragraph' || type === 'short') && options.length) {
        result.warnings.push(where + ' (Q' + no + '): 단답·장문에는 선택지를 쓸 수 없어 무시했어요.'); options = [];
      }
      var mx = (text.match(/최대\s*(\d+)\s*개/) || [])[1];
      var title = /^Q\s*\d+\s*[.)]/i.test(text) ? text : 'Q' + no + '. ' + text;
      var req = parseYesNo(cell(row, idx.req));
      if (req === null) req = (type === 'radio' || type === 'checkbox' || type === 'scale');
      result.items.push({ kind: 'question', no: no, title: title, type: type, options: options, max: mx ? +mx : null, scale: scale, required: req });
    }
    if (!result.items.some(function (x) { return x.kind === 'question'; })) result.warnings.push('질문을 찾지 못했습니다.');
    return result;
  }

  function parseRows(rows) {
    var result = { title: '', description: '', items: [], warnings: [] };
    rows = (rows || []).filter(function (r) { return r && r.some(function (c) { return String(c == null ? '' : c).trim() !== ''; }); });

    for (var s = 0; s < rows.length; s++) {
      if (rows[s].some(function (c) { return norm(c) === '문항유형'; })) {
        var sx = { no: -1, type: -1, text: -1, opts: -1, req: -1 };
        rows[s].forEach(function (c, ci) { var n = norm(c); if (n.indexOf('문항번호') === 0) sx.no = ci; else if (n === '문항유형') sx.type = ci; else if (n === '질문') sx.text = ci; else if (n.indexOf('선택지') === 0) sx.opts = ci; else if (n.indexOf('필수') === 0) sx.req = ci; });
        return parseSimple(rows, s, sx);
      }
    }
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
      var where = '표 ' + (r + 1) + '번째 줄';
      if (!kindRaw && !text) continue;
      if (!kind) {
        if (text) result.warnings.push(where + ': 구분 "' + kindRaw + '" 을(를) 알 수 없어 건너뛰었어요.');
        continue;
      }
      if (kind === 'title') { result.title = text; continue; }
      if (kind === 'desc') { result.description = String(row[idx.text] == null ? '' : row[idx.text]).replace(/\r\n?/g, '\n').trim(); continue; }
      if (kind === 'section') {
        if (!text) { result.warnings.push(where + ': 섹션 이름이 비어 있어 건너뛰었어요.'); continue; }
        result.items.push({ kind: 'section', title: text });
        continue;
      }
      if (!text) { result.warnings.push(where + ': 질문 내용이 비어 있어 건너뛰었어요.'); continue; }
      var noRaw = parseInt(cell(row, idx.no), 10);
      var no = isNaN(noRaw) ? lastNo + 1 : noRaw;
      lastNo = no;
      var options = [];
      idx.opts.forEach(function (ci) { var o = cell(row, ci); if (o) options.push(o); });
      var typeRaw = cell(row, idx.type);
      var type = TYPE[norm(typeRaw)];
      if (typeRaw && !type) result.warnings.push(where + ' (Q' + no + '): 유형 "' + typeRaw + '" 을(를) 알 수 없어 보기 유무로 판단했어요.');
      if (!type) type = options.length ? 'radio' : 'paragraph';
      if ((type === 'radio' || type === 'checkbox') && options.length === 0) {
        result.warnings.push(where + ' (Q' + no + '): 보기가 없어 장문형으로 바꿨어요.');
        type = 'paragraph';
      }
      if ((type === 'paragraph' || type === 'short') && options.length) {
        result.warnings.push(where + ' (Q' + no + '): ' + (type === 'short' ? '단답형' : '장문형') + '에는 보기를 쓸 수 없어 보기는 무시했어요.');
        options = [];
      }
      var max = parseInt(cell(row, idx.max), 10);
      if (isNaN(max) || type !== 'checkbox') max = null;
      var title = text;
      // 번호가 없으면 Q번호를 붙여 마크다운과 모양을 맞춤
      if (!/^Q\s*\d+\s*[.)]/i.test(title)) title = 'Q' + no + '. ' + title;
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
  root.JejuFormParser = api;
})(typeof window !== 'undefined' ? window : this);
