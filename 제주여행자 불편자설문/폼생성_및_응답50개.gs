/**
 * 제주여행자 불편자설문 — 새 구글 폼 생성 + 가상 응답 50개 자동 제출 (※ 테스트용 더미 데이터)
 * script.google.com → 새 프로젝트 → 붙여넣기 → main 실행 (처음이면 권한 허용은 본인이 직접)
 * 한 번만 실행하세요. 다시 실행하면 폼이 하나 더 생기고 응답도 새로 50개 들어갑니다.
 */
function main() {
  var form = createJejuSurveyForm();
  submitFakeResponses(form);
}

function createJejuSurveyForm() {
  var form = FormApp.create('제주여행자 불편자설문');
  form.setDescription(
    '안녕하세요. 제주 여행 중 겪는 불편을 알아보고, 여행자에게 꼭 필요한 앱을 만들기 위한 설문입니다.\n' +
    '응답은 약 3분 걸리며, 개인을 식별하는 정보는 수집하지 않습니다.'
  );
  form.setConfirmationMessage('설문에 참여해 주셔서 감사합니다. 🍊 혼저옵서예, 또 만나요!');
  form.setProgressBar(true);          // 진행 바
  form.setCollectEmail(false);        // 이메일 수집 안 함
  form.setAllowResponseEdits(false);

  // ── 1부. 기본 정보 ──
  form.addSectionHeaderItem().setTitle('1부. 기본 정보');
  single(form, '연령대를 선택해 주세요.',
    ['10대 이하', '20대', '30대', '40대', '50대', '60대 이상']);
  single(form, '누구와 함께 여행 중이신가요?',
    ['혼자', '연인 / 친구', '가족 (아이 동반)', '가족 (성인 가족)', '단체 / 모임']);

  // ── 2부. 여행 중 불편 사항 ──
  form.addPageBreakItem().setTitle('2부. 여행 중 불편 사항');
  single(form, '제주에서 주로 이용하는 이동 수단은 무엇인가요?',
    ['렌터카', '택시', '버스 (시내·시외)', '자전거 / 전동킥보드', '도보', '기타']);
  multi(form, '이동할 때 가장 불편한 점은 무엇인가요? (최대 2개)',
    ['버스 배차 간격이 길고 도착 시간을 알기 어렵다',
     '택시를 잡기 어렵거나 오래 걸린다',
     '주차 공간 찾기가 어렵다',
     '관광지 간 거리가 멀어 일정 짜기 어렵다',
     '길 찾기가 부정확하거나 헷갈린다',
     '특별히 불편한 점 없음'], 2);
  multi(form, '여행 정보를 찾을 때 가장 불편한 점은 무엇인가요? (최대 2개)',
    ['정보가 여러 앱·사이트에 흩어져 있다',
     '후기·정보가 광고성이거나 믿기 어렵다',
     '운영시간·휴무일 등 최신 정보가 맞지 않는다',
     '내 일정과 취향에 맞는 장소를 고르기 어렵다',
     '한국어 외 언어 정보가 부족하다',
     '특별히 불편한 점 없음'], 2);
  single(form, '식당·카페를 이용할 때 가장 불편한 점은 무엇인가요?',
    ['대기 시간이 길다',
     '예약 방법이 번거롭다',
     '가격이 비싸거나 메뉴 가격 정보를 알기 어렵다',
     '휴무·브레이크타임 때문에 헛걸음한다',
     '혼자 먹기 어려운 메뉴가 많다',
     '특별히 불편한 점 없음']);
  single(form, '날씨나 현지 상황 때문에 일정이 틀어진 경험이 있나요?',
    ['자주 있다 (비·바람·안개 등)', '가끔 있다', '거의 없다', '전혀 없다']);
  single(form, '여행 중 비상 상황(분실, 응급, 차량 고장 등)에서 대처하기 어려웠던 적이 있나요?',
    ['있다 — 도움받을 곳을 몰라 당황했다',
     '있다 — 해결은 했지만 오래 걸렸다',
     '없지만 걱정된 적은 있다',
     '없다']);
  multi(form, '여행 앱에 가장 있었으면 하는 기능은 무엇인가요? (최대 2개)',
    ['실시간 버스·교통 정보',
     '날씨에 따른 일정 추천',
     '지도 기반 관광지·맛집 통합 검색',
     '실시간 혼잡도·대기 현황',
     '다국어 지원 / 통역',
     '응급·분실 시 도움받을 곳 안내',
     '기타'], 2);

  // ── 3부. 자유 의견 ──
  form.addPageBreakItem().setTitle('3부. 자유 의견');
  form.addParagraphTextItem()
    .setTitle('제주 여행 중 겪은 가장 불편했던 경험과, 앱이 있었다면 어떻게 해결해 주길 바라는지 자유롭게 적어 주세요.')
    .setRequired(false);

  Logger.log('응답 링크(공유용): ' + form.getPublishedUrl());
  Logger.log('편집 링크(내 전용): ' + form.getEditUrl());
  return form;
}

function single(form, title, choices) {
  form.addMultipleChoiceItem().setTitle(title).setChoiceValues(choices).setRequired(true);
}

function multi(form, title, choices, maxCount) {
  var item = form.addCheckboxItem().setTitle(title).setChoiceValues(choices).setRequired(true);
  item.setValidation(
    FormApp.createCheckboxValidation()
      .setHelpText('최대 ' + maxCount + '개까지 선택할 수 있어요.')
      .requireSelectAtMost(maxCount)
      .build()
  );
}


var COUNT = 50;

// 여행자 유형(가중치 = 인원수). 합계 50
var TYPES = [
  { key: '커플20대', n: 12, ages: ['20대'],                companion: ['연인'] },
  { key: '가족_아이', n: 9,  ages: ['30대', '40대'],        companion: ['아이 동반'] },
  { key: '가족_성인', n: 5,  ages: ['40대', '50대', '60대'], companion: ['성인'] },
  { key: '혼자',     n: 10, ages: ['20대', '30대', '40대'], companion: ['혼자'] },
  { key: '외국인',   n: 8,  ages: ['20대', '30대', '40대'], companion: ['혼자', '연인', '친구'] },
  { key: '친구모임', n: 4,  ages: ['20대', '30대', '50대'], companion: ['연인/친구', '친구', '연인'] },
  { key: '단체',     n: 2,  ages: ['40대', '50대'],         companion: ['단체'] }
];

var COMMENTS = {
  '커플20대': [
    '버스가 언제 오는지 몰라서 한참 기다렸어요. 실시간 도착 정보가 정확했으면 좋겠어요.',
    '사진 찍기 좋은 곳을 찾느라 인스타를 계속 뒤졌어요. 한곳에 모아 보여 주면 좋겠어요.',
    '렌터카 없이 다니니 동선 짜기가 너무 어려웠어요. 이동 시간까지 계산해 주는 일정표가 있으면 좋겠습니다.',
    '맛집마다 웨이팅이 길어서 일정이 밀렸어요. 대기 인원을 미리 알 수 있으면 좋겠어요.'
  ],
  '가족_아이': [
    '아이와 함께라 화장실, 수유실, 유모차 가능한 곳을 미리 알고 싶었어요.',
    '비가 오면 갈 만한 실내 장소를 빨리 찾기 어려웠어요. 날씨별 추천이 있으면 좋겠어요.',
    '주차장이 협소하고 어디가 비는지 몰라 돌고 또 돌았습니다.',
    '아이가 걷기 힘든 코스인지 난이도 표시가 있으면 좋겠어요.'
  ],
  '가족_성인': [
    '부모님 모시고 왔는데 계단이 많은 곳을 몰라서 고생했어요. 접근성 정보가 필요합니다.',
    '글씨가 작은 앱이 많아 어른들이 쓰기 어려워요. 큰 글씨 모드가 있으면 좋겠습니다.',
    '택시가 잘 안 잡혀서 오래 기다렸습니다. 호출 가능한 곳을 알려 주면 좋겠어요.'
  ],
  '혼자': [
    '혼자 다니니 식당에서 1인 손님을 받는 곳을 찾기 어려웠어요.',
    '버스 배차가 길어서 일정이 자꾸 어긋났어요. 환승 포함 최적 경로를 알려 주면 좋겠습니다.',
    '해가 지면 외진 곳은 무서워서 안전 정보나 마지막 버스 시간 알림이 있으면 좋겠어요.',
    '숙소 근처 가볼 만한 곳을 한눈에 보여 주는 지도가 있으면 좋겠어요.'
  ],
  '외국인': [
    'Hard to find English information. Bus apps were mostly in Korean only.',
    'I could not use Google Maps for walking directions, it was not accurate. A local-friendly map app would help.',
    'Taxi drivers did not speak English. A translation or call-a-taxi feature would be great.',
    'I wanted to know the story behind each place but there was little in English.'
  ],
  '친구모임': [
    '여럿이 움직이니 택시 한 대로는 부족해서 이동이 번거로웠어요.',
    '인원 많은 식당 예약 가능 여부를 미리 알 수 있으면 좋겠어요.'
  ],
  '단체': [
    '단체 버스 주차 가능한 곳 정보가 부족했습니다.',
    '일정이 날씨에 따라 바뀌어서 대안 코스를 바로 알려 주면 좋겠어요.'
  ]
};

function submitFakeResponses(form) {
  if (!form.isAcceptingResponses()) form.setAcceptingResponses(true);

  var before = form.getResponses().length;
  if (before > 0) Logger.log('※ 이미 응답이 ' + before + '개 있습니다. 이번 실행으로 ' + COUNT + '개가 더 추가됩니다.');

  // 페르소나 50명 만들기 (순서를 섞음)
  var people = [];
  TYPES.forEach(function (t) {
    for (var i = 0; i < t.n; i++) people.push({ type: t, age: pick(t.ages), comp: pick(t.companion) });
  });
  shuffle(people);
  people = people.slice(0, COUNT);

  var items = form.getItems();
  var ok = 0, fail = 0;
  people.forEach(function (p, idx) {
    try {
      var resp = form.createResponse();
      items.forEach(function (item) {
        var r = answerFor(item, p);
        if (r) resp.withItemResponse(r);
      });
      resp.submit();
      ok++;
      Utilities.sleep(250); // 제출 속도 제한 방지
    } catch (e) {
      fail++;
      Logger.log('✗ ' + (idx + 1) + '번째 실패: ' + e.message);
    }
  });
  Logger.log('완료: 성공 ' + ok + '개, 실패 ' + fail + '개 (폼 응답 총 ' + form.getResponses().length + '개)');
}

function answerFor(item, p) {
  var type = item.getType();
  var title = item.getTitle();

  if (type === FormApp.ItemType.MULTIPLE_CHOICE) {
    var mc = item.asMultipleChoiceItem();
    var vals = mc.getChoices().map(function (c) { return c.getValue(); });
    return mc.createResponse(choose(vals, title, p));
  }
  if (type === FormApp.ItemType.LIST) {
    var li = item.asListItem();
    var lv = li.getChoices().map(function (c) { return c.getValue(); });
    return li.createResponse(choose(lv, title, p));
  }
  if (type === FormApp.ItemType.CHECKBOX) {
    var cb = item.asCheckboxItem();
    var cv = cb.getChoices().map(function (c) { return c.getValue(); });
    var m = /최대\s*(\d+)\s*개/.exec(title);
    var max = m ? parseInt(m[1], 10) : 3;
    var picked = sample(cv, 1 + Math.floor(Math.random() * Math.min(max, cv.length)));
    // "특별히 불편한 점 없음"류는 다른 보기와 함께 고르지 않음
    var none = picked.filter(function (v) { return /없음|없다|관심 없/.test(v); });
    if (none.length && picked.length > 1) picked = none.slice(0, 1);
    return cb.createResponse(picked);
  }
  if (type === FormApp.ItemType.PARAGRAPH_TEXT) {
    var pt = item.asParagraphTextItem();
    // 약 70%만 서술형에 응답 (선택 문항 가정)
    if (Math.random() > 0.7) return null;
    return pt.createResponse(pick(COMMENTS[p.type.key]));
  }
  if (type === FormApp.ItemType.TEXT) {
    var tx = item.asTextItem();
    return tx.createResponse(p.type.key === '외국인' ? 'Visitor' : '응답자');
  }
  return null; // 섹션, 제목 등
}

// 보기 중에서 고르기: 연령/동행 질문은 페르소나에 맞추고, 나머지는 앞쪽 보기에 약간 가중
function choose(values, title, p) {
  if (/연령|나이/.test(title)) {
    var a = values.filter(function (v) { return v.indexOf(p.age) === 0 || v.indexOf(p.age) > -1; });
    if (a.length) return a[0];
  }
  if (/누구와|동행|함께/.test(title)) {
    var c = values.filter(function (v) { return v.indexOf(p.comp) > -1; });
    if (c.length) return pick(c);
  }
  // 앞쪽 보기가 조금 더 자주 선택되도록 (현실감)
  var w = values.map(function (v, i) { return values.length - i + 1; });
  var total = w.reduce(function (s, x) { return s + x; }, 0);
  var r = Math.random() * total;
  for (var i = 0; i < values.length; i++) { r -= w[i]; if (r <= 0) return values[i]; }
  return values[0];
}

function pick(arr) { return arr[Math.floor(Math.random() * arr.length)]; }
function sample(arr, n) { return shuffle(arr.slice()).slice(0, n); }
function shuffle(a) {
  for (var i = a.length - 1; i > 0; i--) { var j = Math.floor(Math.random() * (i + 1)); var t = a[i]; a[i] = a[j]; a[j] = t; }
  return a;
}
