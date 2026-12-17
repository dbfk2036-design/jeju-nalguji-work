// 덱 보기 화면: 슬라이드를 화면 폭에 맞추고, 발표 노트를 펼침 메뉴로 보여주고, 발표 모드를 켭니다.
// 발표 모드: P 키(또는 슬라이드 더블클릭) → ←/→, Space 로 넘기기, Esc 로 나가기
(function () {
  var deck = document.querySelector('.deck');
  var slides = Array.prototype.slice.call(deck.querySelectorAll(':scope > section'));
  var frames = slides.map(function (s) {
    var f = document.createElement('div');
    f.className = 'frame';
    s.parentNode.insertBefore(f, s);
    f.appendChild(s);
    var a = s.querySelector('aside');
    if (a) {
      var d = document.createElement('details');
      d.className = 'notes';
      d.innerHTML = '<summary>발표 노트</summary>';
      var p = document.createElement('p');
      p.textContent = a.textContent;
      d.appendChild(p);
      f.after(d);
    }
    return f;
  });
  var help = document.createElement('p');
  help.className = 'help';
  help.textContent = 'P 키 또는 슬라이드 더블클릭: 발표 모드 (← → 넘기기, Esc 나가기) · 인쇄하면 한 장에 한 슬라이드';
  deck.prepend(help);

  function fit() {
    frames.forEach(function (f) {
      var s = f.firstElementChild;
      s.style.transform = 'scale(' + (f.clientWidth / 1920) + ')';
    });
  }
  var cur = 0;
  function show(i) {
    cur = Math.max(0, Math.min(frames.length - 1, i));
    frames.forEach(function (f, k) { f.classList.toggle('on', k === cur); });
    fit();
  }
  function present(on) {
    document.body.classList.toggle('present', on);
    if (on) show(cur); else { frames.forEach(function (f) { f.classList.remove('on'); }); fit(); frames[cur].scrollIntoView(); }
  }
  frames.forEach(function (f, k) { f.addEventListener('dblclick', function () { cur = k; present(!document.body.classList.contains('present')); }); });
  document.addEventListener('keydown', function (e) {
    var on = document.body.classList.contains('present');
    if (e.key === 'p' || e.key === 'P') present(!on);
    else if (on && e.key === 'Escape') present(false);
    else if (on && (e.key === 'ArrowRight' || e.key === ' ' || e.key === 'PageDown')) { e.preventDefault(); show(cur + 1); }
    else if (on && (e.key === 'ArrowLeft' || e.key === 'PageUp')) { e.preventDefault(); show(cur - 1); }
  });
  window.addEventListener('resize', fit);
  fit();
})();
