// 구글 폼의 '질문 유형' 드롭다운은 사람이 직접 누른 클릭(신뢰된 이벤트)만 받습니다.
// 그래서 해당 단계에서만 chrome.debugger 로 실제 마우스 클릭을 보냅니다.
// (작업 중에는 크롬 상단에 "디버깅 중" 안내 줄이 잠시 표시됩니다 — 정상입니다.)

async function ensureAttached(tabId) {
  try {
    await chrome.debugger.attach({ tabId: tabId }, '1.3');
  } catch (e) {
    if (!/already attached/i.test(String(e && e.message))) throw e;
  }
}

async function trustedClick(tabId, x, y) {
  await ensureAttached(tabId);
  var target = { tabId: tabId };
  var base = { x: x, y: y, button: 'left', clickCount: 1 };
  await chrome.debugger.sendCommand(target, 'Input.dispatchMouseEvent', { type: 'mouseMoved', x: x, y: y });
  await chrome.debugger.sendCommand(target, 'Input.dispatchMouseEvent', Object.assign({ type: 'mousePressed', buttons: 1 }, base));
  await chrome.debugger.sendCommand(target, 'Input.dispatchMouseEvent', Object.assign({ type: 'mouseReleased', buttons: 0 }, base));
}

chrome.runtime.onMessage.addListener(function (msg, sender, sendResponse) {
  if (!sender.tab) return;
  if (msg && msg.type === 'TRUSTED_CLICK') {
    trustedClick(sender.tab.id, msg.x, msg.y).then(
      function () { sendResponse({ ok: true }); },
      function (e) { sendResponse({ ok: false, error: String(e && e.message) }); }
    );
    return true; // 비동기 응답
  }
  if (msg && msg.type === 'OPEN_URL' && /^https:\/\/docs\.google\.com\/forms\//.test(msg.url)) {
    chrome.tabs.create({ url: msg.url, active: true, openerTabId: sender.tab.id }).then(
      function () { sendResponse({ ok: true }); },
      function (e) { sendResponse({ ok: false, error: String(e && e.message) }); }
    );
    return true;
  }
  if (msg && msg.type === 'DETACH') {
    chrome.debugger.detach({ tabId: sender.tab.id }).then(
      function () { sendResponse({ ok: true }); },
      function () { sendResponse({ ok: true }); }
    );
    return true;
  }
});

function badge(tabId, text, color) {
  chrome.action.setBadgeBackgroundColor({ color: color, tabId: tabId });
  chrome.action.setBadgeText({ text: text, tabId: tabId });
  setTimeout(function () { chrome.action.setBadgeText({ text: '', tabId: tabId }); }, 4000);
}

// 툴바 아이콘 클릭: 패널 열기. 화면에 스크립트가 아직 없으면(확장 설치/새로고침 직후 등) 직접 넣고 다시 시도.
chrome.action.onClicked.addListener(async function (tab) {
  if (tab.id == null) return;
  if (!/^https:\/\/docs\.google\.com\/forms\/(u\/\d+\/)?d\/[^/]+\/edit/.test(tab.url || '')) {
    badge(tab.id, '폼?', '#c00'); // 구글 폼 "편집" 화면이 아님
    return;
  }
  try {
    await chrome.tabs.sendMessage(tab.id, { type: 'TOGGLE_PANEL' });
  } catch (e) {
    try {
      await chrome.scripting.executeScript({ target: { tabId: tab.id }, files: ['parser.js', 'xlsx.js', 'content.js'] });
      await new Promise(function (r) { setTimeout(r, 300); });
      await chrome.tabs.sendMessage(tab.id, { type: 'TOGGLE_PANEL' });
    } catch (e2) {
      badge(tab.id, '오류', '#c00');
    }
  }
});

// 툴바 아이콘에 마우스를 올리면 현재 버전이 보이게 함
function setVersionTitle() {
  var v = chrome.runtime.getManifest().version;
  chrome.action.setTitle({ title: '폼 빌더 v' + v + ' — 설문지(.md · .xlsx) 를 올려서 구글 폼 만들기' });
}
chrome.runtime.onInstalled.addListener(setVersionTitle);
chrome.runtime.onStartup.addListener(setVersionTitle);
setVersionTitle();
