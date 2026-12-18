/* AI 연결 설정 — AI 관련 설정은 이 파일 한 곳에서만 바꿔요.
   지금은 '연습용(mock)'이라 외부로 아무것도 보내지 않아요. 여행 패스 흐름을 눌러 보기 위한 시연 설정이에요.

   mode
     'off'   : 연결 안 함 (규칙 추천만)
     'mock'  : 연습용 가짜 AI. 외부로 아무것도 보내지 않고, 규칙 추천 결과로 AI 답 형식을 흉내 내요 (화면·형식 확인용)
     'proxy' : endpoint 주소로 요청을 보내요. 아래 '주의' 참고

   주의: API 키를 이 파일에 쓰지 마세요. 이 앱은 공개 저장소에 올라가서 파일 내용이 누구에게나 보여요.
         키는 직접 만든 서버(프록시)에만 두고, 여기에는 그 서버 주소만 넣어요. (docs/AI연결구조.md 참고) */
window.AI_CONFIG = {
  mode: 'mock',
  endpoint: '',                                // 예: 'https://내-서버.example/recommend'  (mode가 'proxy'일 때만 써요)
  headers: {},                                 // 서버가 요구하는 공개해도 되는 헤더만 (비밀 값 금지)
  timeoutMs: 15000,                            // 이 시간 안에 답이 없으면 규칙 추천으로 대신해요
  systemPromptUrl: 'prompts/system-prompt.md'  // AI에게 매번 똑같이 보낼 고정 지시
};

/* 추천 의견(👍/👎) 설정 — 추천 카드마다 좋아요·싫어요를 받고, 그 의견으로 다음 추천을 저절로 고쳐요.
   설명은 docs/추천규칙.md의 '여행자 의견으로 바뀌는 점수'.

   mode     'off'    : 의견 버튼 없음
            'local'  : 내 의견만 이 기기에 저장해 내 다음 추천에 반영. 밖으로 아무것도 보내지 않아요 (GitHub 웹에서 바로 됨)
            'server' : 모든 사람의 의견을 endpoint 서버에 이름 없이 모아 모두의 추천에 반영 (서버가 따로 있어야 해요)
   endpoint server 모드에서 의견을 보내고(POST) 모은 결과를 받아 올(GET) 주소. 예: tools/ai-test-server.ps1 의 '/feedback'
   minVotes 한 오름에 의견이 이만큼 모이기 전에는 모두의 점수를 바꾸지 않아요 (몇 명 의견에 휘둘리지 않게)
   maxShift 모두의 의견으로 더하거나 빼는 점수의 최대 크기 (규칙 점수 최고 11점 중) */
window.FEEDBACK_CONFIG = {
  mode: 'local',
  endpoint: '',
  minVotes: 3,
  maxShift: 2
};

/* 수익 설정 — 여행 패스(유료)와 하단 제휴 칸. 설명은 docs/수익모델.md
   결제는 붙어 있지 않아요. 'demo'는 "시연으로 켜 보기" 버튼만 있고 돈이 오가지 않아요.

   pass        'off'  : 패스 없음 (AI 포함 모두 무료)
               'demo' : 패스 화면·잠금을 보여 주고, 시연용으로 켜 볼 수 있음
   freeAiTries AI 맞춤 코스를 패스 없이 써 볼 수 있는 횟수 (이 기기 기준)
   partnerSlot 'on' / 'off' : 장소 상세·추천 결과·완료 화면 맨 아래 제휴 카드 1장
   stormNoAds  true면 천둥·번개 날씨에 제휴 카드를 끔
   prices      패스 화면에 보이는 가격 — 모두 예시 값이에요 */
window.MONEY_CONFIG = {
  pass: 'demo',
  freeAiTries: 1,
  partnerSlot: 'on',
  stormNoAds: true,
  prices: [
    { id: 'day',  name: '하루 패스',      days: 1, price: '1,900원', note: '비가 하루만 온다면' },
    { id: 'trip', name: '여행 패스 (4일)', days: 4, price: '3,900원', note: '가장 많이 고를 것 같은 상품', best: true }
  ]
};

/* 오름 도우미(챗봇) 설정 — 대화창은 홈의 '오름 도우미'에서 열어요. 설명은 docs/AI연결구조.md의 '오름 도우미'.
   mode     'mock'  : 이 기기 안에서 oreums.json을 찾아 답해요. 밖으로 아무것도 보내지 않아요 (GitHub 웹에서 바로 됨)
            'proxy' : endpoint 서버로 {system, question}을 보내고, 서버가 oreums.json만 보고 쓴 답(글)을 받아 보여 줘요
   systemPromptUrl 챗봇에게 매번 똑같이 보낼 고정 지시 (역할: 질문에 답만 하기, 자료에 없으면 '저장된 정보에는 없어요.') */
window.CHAT_CONFIG = {
  mode: 'mock',
  endpoint: '',                                  // 예: '/chat'  (mode가 'proxy'일 때만 써요)
  timeoutMs: 15000,
  systemPromptUrl: 'prompts/chatbot-prompt.md'
};

/* 가입·로그인 설정 — 처음 화면에서 '로그인 없이 쓰기' / '로그인하고 쓰기'를 골라요.
   endpoint          가입·로그인을 받는 서버 주소 (예: tools/ai-test-server.ps1 의 '/auth'). 비워 두면 로그인은 못 하고 '로그인 없이 쓰기'만 돼요.
   recordsEndpoint   로그인한 사람의 기록(몽이에게 한 질문·일정에 담은 곳·👍👎)을 저장하는 주소.
   가입자 정보(아이디와 비밀번호 해시)와 기록은 서버의 JSON 파일에만 저장돼요. 이 앱(브라우저)에는 로그인 확인용 임시 열쇠만 있고, 창을 닫으면 사라져요.
   비밀번호는 서버에서 PBKDF2-SHA256으로 해시해 저장해요. 실제로 서비스할 땐 반드시 https 주소를 쓰세요. */
window.AUTH_CONFIG = {
  /* Supabase 연결 — 가입자·기록·관리자 데이터를 Supabase(서울 지역)에 저장해요. 표와 접근 규칙: docs/supabase-schema.sql
     url   프로젝트 주소(공개되어도 돼요)
     key   '공개용(publishable)' 키. 브라우저에 있어도 안전하도록 만들어진 키예요. 남의 데이터를 못 보게 막는 건 Supabase 접근 규칙(RLS)이에요.
     ⚠ 관리자용 키(secret / service_role)는 절대 여기나 GitHub에 넣지 마세요. */
  supabase: {
    url: 'https://eksqdcljnuboasrwphhv.supabase.co',
    key: 'sb_publishable_H2aKXLEU9NTP1CwdcSqrUw_WdwRpcjE'
  },
  // 아래 네 개는 '연결됨' 표시용 이름이에요. Supabase 를 쓰면 실제 주소가 아니라 앱 안에서 Supabase 요청으로 바뀌어요.
  endpoint: '/auth',
  recordsEndpoint: '/records',
  recsEndpoint: '/recs',
  adminEndpoint: '/admin'
};
