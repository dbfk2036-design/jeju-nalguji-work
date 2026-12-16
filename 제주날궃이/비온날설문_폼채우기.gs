/**
 * 비 오는 날 제주 여행 불편 설문 — 구글 폼 문항 채우기 + 응답 시트 연결
 * (docs/설문지.md 와 같은 내용)
 *
 * 사용법: 구글 폼 ⋮ 메뉴 → [스크립트 편집기] → 이 코드를 붙여넣고
 *         함수 fillRainSurvey 를 선택해 [실행]. 처음 한 번 권한 승인이 필요합니다.
 * 다시 실행해도 문항이 중복되지 않습니다(기존 문항을 지우고 새로 채움).
 * 응답 시트는 폼에 이미 연결된 것이 있으면 그대로 쓰고, 없으면 새로 만들어 연결합니다.
 */
// 폼에 묶인 스크립트(⋮ → Apps Script)로 실행하면 비워 두세요.
// script.google.com 에서 새 프로젝트로 실행할 때는 폼 주소의 /d/ 와 /edit 사이 ID 를 넣으세요.
var FORM_ID = '';

function fillRainSurvey() {
  var form = FORM_ID ? FormApp.openById(FORM_ID) : FormApp.getActiveForm();

  // 기존 문항 정리 (재실행해도 중복 방지)
  form.getItems().forEach(function (it) { form.deleteItem(it); });

  form.setTitle('비 오는 날 제주 여행 불편 설문');
  form.setDescription(
    '맑은 날 제주는 누구나 봤지만, 비 오는 날의 제주는 아직 낯설죠.\n' +
    '비 때문에 겪은 불편과 비 덕분에 만난 좋은 순간을 들려주세요.\n\n' +
    '비 오는 날 제주를 여행 중이거나 다녀온 분이라면 누구나 참여할 수 있어요. ' +
    '총 10문항, 약 2분이 걸리며 정답은 없어요.\n' +
    '🔒 응답은 서비스 기획에만 쓰여요.'
  );
  form.setConfirmationMessage('감사합니다. 소중한 응답이 비 오는 날의 제주를 더 즐거운 곳으로 바꾸는 데 쓰여요. ☔ 비 오면, 진짜 제주!');
  form.setProgressBar(true);
  form.setCollectEmail(false);
  form.setAllowResponseEdits(false);
  form.setShowLinkToRespondAgain(false);

  // ── 기본 정보 ──
  form.addSectionHeaderItem().setTitle('기본 정보');
  single(form, 'Q1. 연령대를 선택해 주세요.',
    ['10대 이하', '20대', '30대', '40대', '50대 이상']);
  single(form, 'Q2. 이번 제주 여행은 누구와 함께 오셨나요?',
    ['혼자', '친구·연인', '아이를 동반한 가족', '성인 가족·부모님', '기타']);

  // ── 비 오는 날 불편 ──
  form.addPageBreakItem().setTitle('비 오는 날 불편');
  single(form, 'Q3. 비 때문에 여행 일정이 얼마나 바뀌었나요?',
    ['바뀐 것이 없다', '일부 바뀌었다', '대부분 바뀌었다', '일정을 거의 포기했다']);
  multi(form, 'Q4. 비 오는 날 가장 불편했던 점은 무엇인가요?',
    ['갈 만한 실내 장소가 부족하다',
     '비 오는 날 갈 곳 정보를 찾기 어렵다',
     '이동이 힘들다 (버스·택시 대기, 운전 부담)',
     '우산·우비 등 비 대비가 번거롭다',
     '안개·시야 문제로 야외 명소를 볼 수 없다',
     '안전이 걱정된다 (강풍, 도로, 해안)',
     '기타'], 2);

  // ── 비 오는 날의 가능성 ──
  form.addPageBreakItem().setTitle('비 오는 날의 가능성');
  multi(form, 'Q5. 비가 와서 오히려 좋았던 순간이 있었나요?',
    ['빗속 숲·오름의 분위기',
     '빗소리와 함께 쉬는 카페·숙소의 여유',
     '사람이 적어 한적했던 명소',
     '안개 낀 풍경 사진',
     '없었다'], 0);
  single(form, 'Q6. 지금 제주에 비가 오니 우천 한정 코스와 혜택이 열렸다는 알림이 온다면 어떨 것 같나요?',
    ['꼭 받고 싶다', '혜택이 괜찮으면 받겠다', '별로 필요 없다', '알림이 부담스럽다']);
  multi(form, 'Q7. 비 오는 날에만 열리는 경험 중 가장 가 보고 싶은 것은 무엇인가요?',
    ['큰비가 와야 물이 떨어지는 폭포 (예: 엉또폭포)',
     '우비를 빌려 걷는 빗속 숲길',
     '안개 낀 날에만 보이는 오름 풍경',
     '빗소리를 들으며 귤 따기',
     '비·바람·안개를 체험하는 실내 전시·워크숍',
     '없다'], 2);

  // ── 다시 오고 싶게 하는 것 ──
  form.addPageBreakItem().setTitle('다시 오고 싶게 하는 것');
  multi(form, 'Q8. 다음 중 제주를 다시 찾게 만들 것 같은 것은 무엇인가요?',
    ['비 오는 날 도착하면 받는 한정 우비',
     '젖으면 무늬가 피는 우산 등 날씨 한정 굿즈',
     '비·바람·안개·눈 날씨 도장 모으기',
     '비 온 날만큼 다음 여행에서 쓰는 쿠폰',
     '해당 없음'], 2);
  single(form, 'Q9. 비 온 날만큼 다음 제주 여행 쿠폰을 받는다면 다시 방문할 의향이 있나요?',
    ['매우 있다', '있는 편이다', '보통이다', '없는 편이다', '전혀 없다']);

  // ── 자유 의견 ──
  form.addPageBreakItem().setTitle('자유 의견');
  form.addParagraphTextItem()
    .setTitle('Q10. 비 오는 날 제주에 이런 곳이나 서비스가 있었다면 좋았겠다 싶은 것을 자유롭게 적어 주세요.')
    .setRequired(false);

  // ── 응답 시트 연결 ──
  var sheetUrl;
  var destId = null;
  try { destId = form.getDestinationId(); } catch (e) {}
  if (destId) {
    sheetUrl = SpreadsheetApp.openById(destId).getUrl();
  } else {
    var ss = SpreadsheetApp.create('비 오는 날 제주 여행 설문 (응답)');
    form.setDestination(FormApp.DestinationType.SPREADSHEET, ss.getId());
    sheetUrl = ss.getUrl();
  }

  Logger.log('문항 수: %s', form.getItems().length);
  Logger.log('응답 링크: %s', form.getPublishedUrl());
  Logger.log('편집 링크: %s', form.getEditUrl());
  Logger.log('응답 시트: %s', sheetUrl);
}

// 단일 선택 (필수)
function single(form, title, choices) {
  var item = form.addMultipleChoiceItem().setTitle(title).setRequired(true);
  item.setChoiceValues(choices);
  return item;
}

// 복수 선택 (필수). max > 0 이면 최대 선택 개수 제한
function multi(form, title, choices, max) {
  var item = form.addCheckboxItem().setTitle(title).setRequired(true);
  item.setChoiceValues(choices);
  if (max > 0) {
    try {
      item.setValidation(
        FormApp.createCheckboxValidation()
          .requireSelectAtMost(max)   // 주의: requireSelectedAtMost 가 아니라 requireSelectAtMost
          .setHelpText('최대 ' + max + '개까지 선택할 수 있어요.')
          .build()
      );
    } catch (e) {
      // 개수 제한을 걸 수 없으면 제한 없이 두고, 안내 문구만 남김
      Logger.log('선택 개수 제한 실패(' + title.slice(0, 4) + '): ' + e);
      item.setHelpText('최대 ' + max + '개까지 선택해 주세요.');
    }
  }
  return item;
}
