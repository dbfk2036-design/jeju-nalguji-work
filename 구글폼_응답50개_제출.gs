/**
 * 구글 폼에 가상 응답 50개를 자동 제출하는 Apps Script  (※ 테스트용 더미 데이터)
 *
 * 사용법
 *  1) 대상 구글 폼 편집 화면 → 오른쪽 위 ⋮ → "Apps Script" (폼에 연결된 스크립트가 열림)
 *  2) 기존 코드를 지우고 이 파일 전체를 붙여넣기 → 저장
 *  3) 함수 선택 칸에서 submitFakeResponses 를 고르고 [실행] → 처음이면 권한 허용(본인이 직접)
 *  4) 폼의 "응답" 탭에서 50개가 들어왔는지 확인
 *
 * 특징
 *  - 폼의 질문을 직접 읽어서 만들기 때문에 제주 여행자 설문 / 오름 설문 어느 쪽에도 동작합니다.
 *  - 객관식·체크박스는 보기 중에서 고르고(체크박스는 "최대 N개" 문구 반영), 연령대·동행 질문은 페르소나에 맞춰 고릅니다.
 *  - 주관식은 여행자 유형별 예시 문장(외국인은 영어)을 넣습니다.
 *  - 두 번 실행하면 100개가 되니 한 번만 실행하세요. (이미 응답이 있으면 로그에 알려 줍니다)
 *  - 응답 삭제는 폼 "응답" 탭 → ⋮ → "모든 응답 삭제".
 */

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

function submitFakeResponses() {
  var form = FormApp.getActiveForm();
  if (!form) throw new Error('폼에 연결된 Apps Script 에서 실행해 주세요. (폼 편집 화면 → ⋮ → Apps Script)');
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
