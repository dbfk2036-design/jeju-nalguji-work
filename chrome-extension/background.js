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
  if (msg && msg.type === 'DETACH') {
    chrome.debugger.detach({ tabId: sender.tab.id }).then(
      function () { sendResponse({ ok: true }); },
      function () { sendResponse({ ok: true }); }
    );
    return true;
  }
});

chrome.action.onClicked.addListener(function (tab) {
  if (tab.id != null) chrome.tabs.sendMessage(tab.id, { type: 'TOGGLE_PANEL' }).catch(function () {});
});
