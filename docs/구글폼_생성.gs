/**
 * 제주 여행자 불편 사항 설문 — 구글 폼 자동 생성 스크립트
 *
 * 사용법
 * 1. https://script.google.com 접속 → [새 프로젝트]
 * 2. 기본 코드를 지우고 이 파일 내용을 전부 붙여넣기
 * 3. 상단 함수 선택에서 createJejuSurveyForm 선택 → [실행]
 * 4. 처음 실행하면 권한 승인 창이 뜹니다 (내 구글 계정으로 폼을 만들기 위한 권한)
 * 5. 실행 로그(Ctrl+Enter)에 나온 '응답 링크'를 공유하면 됩니다
 */
function createJejuSurveyForm() {
  var form = FormApp.create('제주 여행자 불편 사항 설문');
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
