/**
 * 비 오는 날 제주 여행 불편 설문 — 가상 응답 50개 자동 제출 + 응답 내려받기 (※ 테스트용 더미 데이터)
 *
 *  - submitFake50()   : 폼에 가상 응답 50개를 제출 (이미 50개 이상이면 멈춤. 도중에 끊기면 다시 실행해 나머지만 채움)
 *  - dumpResponses()  : 폼에 쌓인 응답을 로그에 한 줄씩(JSON 배열) 출력 → 엑셀·리포트 만들 때 사용
 *  - 같은 난수 씨앗(SEED)을 쓰므로 다시 실행해도 같은 응답이 만들어집니다.
 *  - 응답 삭제: 폼 "응답" 탭 → ⋮ → "모든 응답 삭제"
 */
var FORM_ID = '1-WoTZLogK5MEC44kgOWv035RBp6ESaRL9O7Lp3ylAYs';
var COUNT = 50;
var SEED = 20261216;

// 문항 번호 → 보기별 가중치 (보기 순서는 설문지 그대로). max: 체크박스 최대 선택 수, excl: 단독으로만 고르는 보기(없다/해당 없음) 위치
var Q = {
  1: { w: [6, 20, 24, 22, 28] },
  3: { w: [12, 40, 34, 14] },
  4: { w: [26, 22, 22, 14, 8, 5, 3], max: 2 },
  5: { w: [28, 30, 22, 16, 12], max: 3, excl: 4 },
  6: { w: [36, 40, 14, 10] },
  7: { w: [14, 24, 16, 18, 22, 6], max: 2, excl: 5 },
  8: { w: [26, 14, 18, 34, 8], max: 2, excl: 4 },
  9: { w: [30, 38, 20, 8, 4] }
};
// Q2 동행(보기 5개: 혼자/친구·연인/아이 동반 가족/성인 가족·부모님/기타) 와 Q1 연령대(보기 5개)는 여행자 유형으로 정함
var PERSONAS = [
  { n: 16, comp: 1, age: [1, 2] },        // 친구·연인, 20~30대
  { n: 11, comp: 2, age: [2, 3] },        // 아이 동반 가족, 30~40대
  { n: 9,  comp: 3, age: [3, 4] },        // 성인 가족·부모님, 40~50대+
  { n: 11, comp: 0, age: [1, 2, 3] },     // 혼자
  { n: 3,  comp: 4, age: [0, 1, 4] }      // 기타
];
var COMMENTS = [
  '비 오는 날 갈 만한 실내 장소를 한곳에 모아서 보여 주는 지도가 있으면 좋겠어요.',
  '비 오는 날 갈 곳 정보가 거의 없어서 숙소에서만 보냈어요. 날씨별 추천 코스가 필요해요.',
  '버스 정류장에서 비를 맞으며 오래 기다렸어요. 정류장 쉼터와 실시간 도착 정보가 있으면 좋겠습니다.',
  '아이와 함께라 비가 오면 갈 곳이 마땅치 않았어요. 아이와 갈 수 있는 우천 코스를 알려 주세요.',
  '안개 낀 숲길이 정말 좋았어요. 비 오는 날만 가능한 코스를 알려 주면 더 좋았겠어요.',
  '우비나 우산을 빌릴 수 있는 곳이 관광지에 있었으면 좋겠어요.',
  '강풍 주의보가 떠서 일정을 전부 바꿨어요. 안전한 대체 코스를 바로 알려 주면 좋겠어요.',
  '비 오는 날 카페에서 쉬는 것도 좋았는데, 자리가 없어서 한참 기다렸어요. 혼잡도 정보가 있으면 좋겠습니다.',
  '부모님 모시고 왔는데 비 때문에 계단 많은 곳은 못 갔어요. 접근성 정보가 있었으면 해요.',
  '비 온 날만큼 쿠폰을 주는 아이디어가 재미있어요. 다음 여행 때 꼭 쓰고 싶어요.',
  '렌터카 운전이 무서웠어요. 비 오는 날 위험한 도로를 미리 알려 주면 좋겠습니다.',
  '비 오는 날 폭포를 볼 수 있다는 걸 몰랐어요. 이런 정보가 알림으로 오면 좋겠어요.'
];

function rng() { // 씨앗 고정 난수 (mulberry32)
  SEED |= 0; SEED = (SEED + 0x6D2B79F5) | 0;
  var t = Math.imul(SEED ^ (SEED >>> 15), 1 | SEED);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}
function weighted(w, skip) {
  var sum = 0, i;
  for (i = 0; i < w.length; i++) if (!skip || skip.indexOf(i) < 0) sum += w[i];
  var r = rng() * sum;
  for (i = 0; i < w.length; i++) {
    if (skip && skip.indexOf(i) >= 0) continue;
    r -= w[i];
    if (r < 0) return i;
  }
  return w.length - 1;
}
function pickMany(cfg) {
  var n = 1 + Math.floor(rng() * cfg.max), got = [], k;
  if (cfg.excl !== undefined && rng() < cfg.w[cfg.excl] / 100) return [cfg.excl];
  var skip = cfg.excl !== undefined ? [cfg.excl] : [];
  while (got.length < n) { k = weighted(cfg.w, skip.concat(got)); got.push(k); }
  return got;
}
function qNo(item) { var m = item.getTitle().match(/^Q(\d+)\./); return m ? +m[1] : 0; }

function submitFake50() {
  var form = FormApp.openById(FORM_ID);
  if (!form.isAcceptingResponses()) form.setAcceptingResponses(true);
  var before = form.getResponses().length;
  if (before >= COUNT) { Logger.log('이미 응답이 ' + before + '개 있어 실행을 멈췄어요. (중복 제출 방지)'); return; }
  SEED += before; // 중간에 끊겨 일부만 제출된 경우 나머지만 이어서 제출
  var people = [];
  PERSONAS.forEach(function (p) { for (var i = 0; i < p.n; i++) people.push(p); });
  people = people.slice(before, COUNT);
  var items = form.getItems(), ok = 0;
  people.forEach(function (p, idx) {
    var resp = form.createResponse();
    items.forEach(function (item) {
      var no = qNo(item);
      if (!no) return;
      var type = item.getType();
      if (type === FormApp.ItemType.MULTIPLE_CHOICE) {
        var mc = item.asMultipleChoiceItem(), cs = mc.getChoices().map(function (c) { return c.getValue(); }), k;
        if (no === 1) k = p.age[Math.floor(rng() * p.age.length)];
        else if (no === 2) k = rng() < 0.9 ? p.comp : weighted([1, 1, 1, 1, 1]);
        else k = weighted(Q[no].w);
        resp.withItemResponse(mc.createResponse(cs[Math.min(k, cs.length - 1)]));
      } else if (type === FormApp.ItemType.CHECKBOX) {
        var cb = item.asCheckboxItem(), cv = cb.getChoices().map(function (c) { return c.getValue(); });
        var ks = pickMany(Q[no]);
        resp.withItemResponse(cb.createResponse(ks.map(function (j) { return cv[j]; })));
      } else if (type === FormApp.ItemType.PARAGRAPH_TEXT) {
        if (rng() < 0.8) resp.withItemResponse(item.asParagraphTextItem().createResponse(COMMENTS[Math.floor(rng() * COMMENTS.length)]));
      }
    });
    resp.submit(); ok++;
    Utilities.sleep(300);
  });
  Logger.log('완료: ' + ok + '개 제출 (폼 응답 총 ' + form.getResponses().length + '개)');
}

// 응답을 한 줄에 하나씩 JSON 배열로 출력: [제출시각, Q1, Q2, …, Q10]
function dumpResponses() {
  var form = FormApp.openById(FORM_ID), items = form.getItems().filter(function (i) { return qNo(i); });
  var head = ['제출시각'].concat(items.map(function (i) { return i.getTitle(); }));
  Logger.log('H' + JSON.stringify(head));
  form.getResponses().forEach(function (r, n) {
    var row = [Utilities.formatDate(r.getTimestamp(), 'Asia/Seoul', 'yyyy-MM-dd HH:mm:ss')];
    items.forEach(function (it) {
      var ir = r.getResponseForItem(it), v = ir ? ir.getResponse() : '';
      row.push(v instanceof Array ? v.join(', ') : v);
    });
    Logger.log('R' + JSON.stringify(row));
  });
}

/**
 * 서로 다른 여행자 50명을 더 제출 (20대 커플·가족·혼자·외국인·친구모임 섞음)
 *  - 이미 50개가 있는 폼에 추가로 50개를 넣어 총 100개로 만듭니다. (100개 이상이면 멈춤, 도중에 끊기면 다시 실행해 나머지만 채움)
 */
var GROUPS = [
  { n: 12, comp: 1, age: [1, 1, 2], foreign: false,   // 20대 커플
    c: ['커플 여행인데 비가 와서 갈 곳이 없었어요. 둘이 갈 수 있는 실내 데이트 코스가 있으면 좋겠어요.',
        '비 오는 날 감성 카페를 찾았는데 대기가 너무 길었어요. 혼잡도 정보가 필요해요.',
        '비 오는 날에만 열리는 포토스팟 같은 걸 알려 주면 인스타에 올리기 좋을 것 같아요.'] },
  { n: 9, comp: 2, age: [2, 3], foreign: false,       // 아이 동반 가족
    c: ['아이와 함께라 비 오는 날 이동이 너무 힘들었어요. 유모차 가능한 실내 장소를 알려 주세요.',
        '아이가 지루해해서 체험 프로그램을 찾았는데 정보가 없었어요. 우천 시 체험 목록이 있으면 좋겠어요.',
        '우비를 아이 사이즈로 빌릴 수 있는 곳이 있으면 좋겠어요.'] },
  { n: 5, comp: 3, age: [3, 4], foreign: false,       // 성인 가족·부모님
    c: ['부모님이 비 오는 날 미끄러운 길을 힘들어하셨어요. 안전하고 평평한 코스 정보가 필요해요.',
        '비가 오면 렌터카 운전이 부담돼요. 택시나 셔틀로 갈 수 있는 곳을 알려 주면 좋겠어요.'] },
  { n: 9, comp: 0, age: [1, 2, 3], foreign: false,    // 혼자 여행
    c: ['혼자 여행이라 비 오는 날 숙소에만 있게 됐어요. 혼자 즐길 수 있는 우천 코스가 있으면 좋겠어요.',
        '혼자서 안개 낀 숲길을 걸었는데 정말 좋았어요. 안전 정보만 같이 알려 주면 좋겠어요.',
        '비 오는 날 혼밥 가능한 식당을 한눈에 볼 수 있으면 좋겠어요.'] },
  { n: 10, comp: 0, comp2: 1, age: [1, 2, 3], foreign: true,   // 외국인
    c: ['It was hard to find rainy-day activities in English. I stayed in my hotel most of the day.',
        'Buses were confusing in the rain and there was no English real-time info. I would love an English app.',
        'I loved the misty forest, but I did not know where it was safe to go on a rainy day.',
        'A rain-only waterfall trip sounds amazing. Please tell tourists about it in English!',
        'A free rain poncho at the airport would be a really nice welcome.'] },
  { n: 5, comp: 1, age: [1, 2, 4], foreign: false,    // 친구 모임
    c: ['친구들이랑 왔는데 비 때문에 야외 일정이 다 취소됐어요. 단체로 갈 수 있는 실내 체험이 있으면 좋겠어요.',
        '비 오는 날 여럿이 택시를 잡기가 정말 어려웠어요.'] }
];
// 외국인은 정보 접근이 가장 불편(Q4 ②), 한정 우비·날씨 도장 선호가 높게
var GW = { true: { 4: [14, 40, 18, 12, 8, 5, 3], 8: [34, 12, 30, 14, 10] } };

function submitMore50() {
  var form = FormApp.openById(FORM_ID), TOTAL = 100;
  var before = form.getResponses().length;
  if (before >= TOTAL) { Logger.log('이미 응답이 ' + before + '개 있어 실행을 멈췄어요.'); return; }
  SEED = 20270101 + before;
  var people = [], i, j, t;
  GROUPS.forEach(function (g) { for (i = 0; i < g.n; i++) people.push(g); });
  for (i = people.length - 1; i > 0; i--) { j = Math.floor(rng() * (i + 1)); t = people[i]; people[i] = people[j]; people[j] = t; }
  people = people.slice(Math.max(0, before - 50), TOTAL - 50);
  var items = form.getItems(), ok = 0;
  people.forEach(function (g) {
    var resp = form.createResponse();
    items.forEach(function (item) {
      var no = qNo(item);
      if (!no) return;
      var type = item.getType(), cfg = Q[no] ? { w: (GW[g.foreign] && GW[g.foreign][no]) || Q[no].w, max: Q[no].max, excl: Q[no].excl } : null;
      if (type === FormApp.ItemType.MULTIPLE_CHOICE) {
        var mc = item.asMultipleChoiceItem(), cs = mc.getChoices().map(function (c) { return c.getValue(); }), k;
        if (no === 1) k = g.age[Math.floor(rng() * g.age.length)];
        else if (no === 2) k = rng() < 0.9 ? (g.comp2 !== undefined && rng() < 0.5 ? g.comp2 : g.comp) : weighted([1, 1, 1, 1, 1]);
        else k = weighted(cfg.w);
        resp.withItemResponse(mc.createResponse(cs[Math.min(k, cs.length - 1)]));
      } else if (type === FormApp.ItemType.CHECKBOX) {
        var cb = item.asCheckboxItem(), cv = cb.getChoices().map(function (c) { return c.getValue(); });
        resp.withItemResponse(cb.createResponse(pickMany(cfg).map(function (x) { return cv[x]; })));
      } else if (type === FormApp.ItemType.PARAGRAPH_TEXT) {
        if (rng() < 0.85) resp.withItemResponse(item.asParagraphTextItem().createResponse(g.c[Math.floor(rng() * g.c.length)]));
      }
    });
    resp.submit(); ok++;
    Utilities.sleep(300);
  });
  Logger.log('완료: ' + ok + '개 제출 (폼 응답 총 ' + form.getResponses().length + '개)');
}

// 중복 실행 등으로 100개를 넘었을 때, 가장 늦게 제출된 것부터 지워 100개로 맞춤
function trimTo100() {
  var form = FormApp.openById(FORM_ID), rs = form.getResponses();
  rs.sort(function (a, b) { return a.getTimestamp() - b.getTimestamp(); });
  var extra = rs.length - 100;
  if (extra <= 0) { Logger.log('응답 ' + rs.length + '개 — 정리할 것이 없어요.'); return; }
  rs.slice(100).forEach(function (r) { form.deleteResponse(r.getId()); });
  Logger.log('초과 ' + extra + '개(가장 늦게 제출된 것)를 지웠어요. 현재 ' + form.getResponses().length + '개');
}
