/* AI 연결 설정 — AI 관련 설정은 이 파일 한 곳에서만 바꿔요.
   지금은 '연결 안 함'이라 앱은 규칙 추천(docs/추천규칙.md)만 써요.

   mode
     'off'   : 연결 안 함 (기본값)
     'mock'  : 연습용 가짜 AI. 외부로 아무것도 보내지 않고, 규칙 추천 결과로 AI 답 형식을 흉내 내요 (화면·형식 확인용)
     'proxy' : endpoint 주소로 요청을 보내요. 아래 '주의' 참고

   주의: API 키를 이 파일에 쓰지 마세요. 이 앱은 공개 저장소에 올라가서 파일 내용이 누구에게나 보여요.
         키는 직접 만든 서버(프록시)에만 두고, 여기에는 그 서버 주소만 넣어요. (docs/AI연결구조.md 참고) */
window.AI_CONFIG = {
  mode: 'off',
  endpoint: '',                                // 예: 'https://내-서버.example/recommend'  (mode가 'proxy'일 때만 써요)
  headers: {},                                 // 서버가 요구하는 공개해도 되는 헤더만 (비밀 값 금지)
  timeoutMs: 15000,                            // 이 시간 안에 답이 없으면 규칙 추천으로 대신해요
  systemPromptUrl: 'prompts/system-prompt.md'  // AI에게 매번 똑같이 보낼 고정 지시
};
