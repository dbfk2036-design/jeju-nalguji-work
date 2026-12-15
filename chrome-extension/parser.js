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

  var api = { parse: parse };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  root.SurveyMdParser = api;
})(typeof window !== 'undefined' ? window : this);
