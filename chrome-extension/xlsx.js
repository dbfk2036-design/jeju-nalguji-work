/**
 * 아주 작은 .xlsx 읽기 도구 (외부 라이브러리 없음)
 * - .xlsx 는 zip 파일이므로 zip 을 풀고(DecompressionStream) 시트 XML 의 셀 값을 2차원 배열로 돌려줍니다.
 * - 수식 결과가 아니라 '저장된 값'을 읽습니다. 첫 시트가 아니라 이름이 "설문"인 시트를 우선 읽습니다.
 */
(function (root) {
  'use strict';

  async function inflateRaw(u8) {
    var ds = new DecompressionStream('deflate-raw');
    var stream = new Blob([u8]).stream().pipeThrough(ds);
    return new Uint8Array(await new Response(stream).arrayBuffer());
  }

  function readZipDirectory(buf) {
    var dv = new DataView(buf), u8 = new Uint8Array(buf);
    var i = u8.length - 22;
    for (; i >= 0; i--) { if (dv.getUint32(i, true) === 0x06054b50) break; }
    if (i < 0) throw new Error('엑셀(.xlsx) 파일이 아닌 것 같아요. (zip 구조를 찾지 못함)');
    var total = dv.getUint16(i + 10, true);
    var p = dv.getUint32(i + 16, true);
    var dec = new TextDecoder('utf-8');
    var entries = {};
    for (var k = 0; k < total; k++) {
      if (dv.getUint32(p, true) !== 0x02014b50) break;
      var method = dv.getUint16(p + 10, true);
      var csize = dv.getUint32(p + 20, true);
      var nlen = dv.getUint16(p + 28, true), elen = dv.getUint16(p + 30, true), clen = dv.getUint16(p + 32, true);
      var lho = dv.getUint32(p + 42, true);
      var name = dec.decode(u8.subarray(p + 46, p + 46 + nlen));
      entries[name] = { method: method, csize: csize, lho: lho };
      p += 46 + nlen + elen + clen;
    }
    return entries;
  }

  async function extractText(buf, entries, name) {
    var e = entries[name];
    if (!e) return null;
    var dv = new DataView(buf), u8 = new Uint8Array(buf);
    var nlen = dv.getUint16(e.lho + 26, true), elen = dv.getUint16(e.lho + 28, true);
    var start = e.lho + 30 + nlen + elen;
    var data = u8.subarray(start, start + e.csize);
    if (e.method === 8) data = await inflateRaw(data);
    else if (e.method !== 0) throw new Error('지원하지 않는 zip 압축 방식입니다: ' + e.method);
    return new TextDecoder('utf-8').decode(data);
  }

  function xml(text) {
    var doc = new DOMParser().parseFromString(text, 'application/xml');
    if (doc.getElementsByTagName('parsererror').length) throw new Error('엑셀 내부 XML 을 읽지 못했어요.');
    return doc;
  }

  function texts(node) {
    // <t> 들의 글자를 이어 붙임 (서식이 섞인 셀은 <r><t>…</t></r> 로 쪼개져 있음). 한글 독음(rPh)은 제외.
    var out = '';
    var ts = node.getElementsByTagName('t');
    for (var i = 0; i < ts.length; i++) {
      var anc = ts[i].parentNode, skip = false;
      while (anc && anc !== node) { if (anc.nodeName === 'rPh') { skip = true; break; } anc = anc.parentNode; }
      if (!skip) out += ts[i].textContent;
    }
    return out;
  }

  function colIndex(ref) {
    var m = /^([A-Z]+)/.exec(ref), n = 0;
    if (!m) return 0;
    for (var i = 0; i < m[1].length; i++) n = n * 26 + (m[1].charCodeAt(i) - 64);
    return n - 1;
  }

  function normPath(target) {
    if (target.charAt(0) === '/') return target.slice(1);
    return 'xl/' + target.replace(/^\.\//, '');
  }

  /** @returns {Promise<string[][]>} */
  async function readRows(arrayBuffer, preferredSheet) {
    var entries = readZipDirectory(arrayBuffer);

    // 시트 고르기
    var wbText = await extractText(arrayBuffer, entries, 'xl/workbook.xml');
    if (!wbText) throw new Error('엑셀 파일 안에서 workbook.xml 을 찾지 못했어요.');
    var wb = xml(wbText);
    var relsText = await extractText(arrayBuffer, entries, 'xl/_rels/workbook.xml.rels');
    var relMap = {};
    if (relsText) {
      var rels = xml(relsText).getElementsByTagName('Relationship');
      for (var i = 0; i < rels.length; i++) relMap[rels[i].getAttribute('Id')] = rels[i].getAttribute('Target');
    }
    var sheets = wb.getElementsByTagName('sheet');
    var pick = null;
    for (var s = 0; s < sheets.length; s++) {
      if (!pick) pick = sheets[s];
      if (preferredSheet && sheets[s].getAttribute('name') === preferredSheet) { pick = sheets[s]; break; }
    }
    if (!pick) throw new Error('시트가 없어요.');
    var target = relMap[pick.getAttribute('r:id')] || 'worksheets/sheet1.xml';
    var sheetText = await extractText(arrayBuffer, entries, normPath(target));
    if (!sheetText) throw new Error('시트 내용을 찾지 못했어요: ' + target);

    // 공유 문자열
    var shared = [];
    var ssText = await extractText(arrayBuffer, entries, 'xl/sharedStrings.xml');
    if (ssText) {
      var sis = xml(ssText).getElementsByTagName('si');
      for (var j = 0; j < sis.length; j++) shared.push(texts(sis[j]));
    }

    // 셀 읽기
    var rows = [];
    var cs = xml(sheetText).getElementsByTagName('c');
    for (var c = 0; c < cs.length; c++) {
      var cel = cs[c];
      var ref = cel.getAttribute('r') || '';
      var rowNo = parseInt(ref.replace(/^[A-Z]+/, ''), 10) - 1;
      if (isNaN(rowNo)) continue;
      var t = cel.getAttribute('t');
      var val = '';
      if (t === 'inlineStr') {
        var is = cel.getElementsByTagName('is')[0];
        val = is ? texts(is) : '';
      } else {
        var v = cel.getElementsByTagName('v')[0];
        val = v ? v.textContent : '';
        if (t === 's') val = shared[parseInt(val, 10)] || '';
        else if (t === 'b') val = val === '1' ? 'TRUE' : 'FALSE';
      }
      if (val === '') continue;
      while (rows.length <= rowNo) rows.push([]);
      var ci = colIndex(ref);
      while (rows[rowNo].length < ci) rows[rowNo].push('');
      rows[rowNo][ci] = val;
    }
    return rows;
  }

  root.SurveyXlsx = { readRows: readRows };
})(typeof window !== 'undefined' ? window : this);
