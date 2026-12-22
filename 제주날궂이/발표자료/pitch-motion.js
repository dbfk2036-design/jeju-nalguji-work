// 발표용 5장의 움직임. viewer.js 다음에 불러와요.
// - 장이 화면에 절반 이상 보이면 그 장의 움직임이 시작돼요(스크롤 보기·발표 모드 모두).
// - 4장: 발표 모드에서 → / Space 를 누를 때마다 앱 화면이 하나씩 커져요(4번 + 돌아오기 1번).
(function () {
  var secs = Array.prototype.slice.call(document.querySelectorAll('.deck section'));
  if (secs.length < 5) return;
  var reduce = window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches;
  secs.forEach(function (s, i) { s.setAttribute('data-s', i + 1); });
  var q = function (s, sel) { return s.querySelector(sel); };
  var all = function (s, sel) { return Array.prototype.slice.call(s.querySelectorAll(sel)); };
  function rise(el, i) { if (!el) return; el.classList.add('rise'); el.style.setProperty('--i', i); }

  // ── 준비: 장마다 나타나는 순서 정하기 ──
  var s1 = secs[0], s2 = secs[1], s3 = secs[2], s4 = secs[3], s5 = secs[4];
  var mg = q(s1, 'h2 svg'); if (mg) mg.classList.add('mg');
  var h2 = q(s1, 'h2');
  if (h2) {
    var tn = Array.prototype.slice.call(h2.childNodes).filter(function (n) { return n.nodeType === 3 && n.textContent.trim(); })[0];
    if (tn) { var sp = document.createElement('span'); sp.className = 'ttl'; sp.textContent = tn.textContent; h2.replaceChild(sp, tn); rise(sp, 3); }
  }
  rise(q(s1, '.sub'), 5); rise(q(s1, '.txt'), 7);
  rise(q(s2, '.sub'), 0);
  all(s2, '.card').forEach(function (c, j) { c.style.setProperty('--i', 6 + j); });
  rise(q(s3, '.sub'), 0);
  all(s3, '.card').forEach(function (c, j) { c.style.setProperty('--i', 2 + j * 2); });
  var c4 = all(s2, '.card')[3];
  if (c4 && mg) {
    var pop = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    pop.setAttribute('viewBox', '0 0 96 82'); pop.setAttribute('class', 'pop'); pop.setAttribute('aria-hidden', 'true');
    pop.innerHTML = mg.innerHTML; c4.appendChild(pop);
  }
  var contact = q(s5, '.contact'); if (contact) contact.style.setProperty('--i', 6);
  var mg5 = q(s5, 'svg[aria-label="몽이"]'); if (mg5) mg5.classList.add('sway');

  // 4장: 앱 화면 4개
  var items = all(s4, '.step');
  var frameEl = q(s4, 'iframe');
  var APP = function () { try { return frameEl.contentWindow; } catch (e) { return null; } };
  function clickText(w, t) {
    try { var b = [].slice.call(w.document.querySelectorAll('button')).filter(function (x) { return x.textContent.indexOf(t) >= 0; })[0]; if (b) { b.click(); return true; } } catch (e) {}
    return false;
  }
  function driveApp(k) {
    var w = APP(); if (!w) return;
    try {
      if (k <= 1) { clickText(w, '로그인 없이'); setTimeout(function () { w.location.hash = '#/who'; }, 400); }
      else if (k === 2) { clickText(w, '연인'); setTimeout(function () { w.location.hash = '#/home'; }, 500); }
      else if (k === 3) { w.location.hash = '#/place/' + encodeURIComponent('협재굴·쌍용굴 (한림공원)').replace(/%20/g, '%20'); }
      else if (k === 4) { w.location.hash = '#/home'; setTimeout(function () { clickText(w, '몽이'); }, 600); setTimeout(function () { try { var i = w.document.getElementById('chatin'); i.value = '배고파'; i.dispatchEvent(new Event('input', { bubbles: true })); } catch (e) {} }, 1800); setTimeout(function () { try { w.document.getElementById('chatsend').click(); } catch (e) {} }, 2800); }
    } catch (e) {}
  }

  if (!reduce) document.body.classList.add('motion');

  // ── 4장 확대 ──
  var stage = 0, timers = [];
  function clear() { timers.forEach(clearTimeout); timers = []; }
  function later(fn, ms) { timers.push(setTimeout(fn, ms)); }
  function pos(el) { var x = 0, y = 0; while (el && el !== s4) { x += el.offsetLeft; y += el.offsetTop; el = el.offsetParent; } return { x: x, y: y }; }
  function setStep(k) {
    items.forEach(function (it, j) {
      it.classList.toggle('sel', k > 0 && j === k - 1);
      it.classList.toggle('dim', k > 0 && j !== k - 1);
    });
    var sh = all(s4, '.shot'); sh.forEach(function (e, j) { e.classList.toggle('on', j === Math.max(k, 1) - 1); });
  }
  function goStage(n) { stage = n; setStep(n === 6 ? 0 : n); }


  // ── 숫자 올라가기(2장) ──
  var nEl = q(s2, '.stat .n'), nFinal = nEl ? nEl.textContent : '';
  function countUp() {
    if (!nEl || reduce) return;
    var t0 = null;
    nEl.textContent = '약 0~0일';
    function f(ts) {
      if (!s2.classList.contains('go')) return;
      if (!t0) t0 = ts;
      var p = Math.max(0, Math.min(1, (ts - t0 - 450) / 1500)), e = 1 - Math.pow(1 - p, 3);
      nEl.textContent = '약 ' + Math.round(150 * e) + '~' + Math.round(165 * e) + '일';
      if (p < 1) requestAnimationFrame(f);
    }
    requestAnimationFrame(f);
  }

  // ── 3장 카드 차례로 강조 ──
  function cardTour(sec, t) {
    var cards = all(sec, '.card'), box3 = q(sec, '.cards');
    if (!box3 || reduce) return;
    cards.forEach(function (c, j) {
      later(function () { box3.classList.add('hi'); cards.forEach(function (x) { x.classList.remove('cur'); }); c.classList.add('cur'); }, t + j * 1500);
    });
    later(function () { box3.classList.remove('hi'); }, t + cards.length * 1500);
  }

  // ── 발표 모드: → 키를 누를 때마다 번호 순서대로 하나씩 ──
  var cards3 = all(s3, '.card'), box3 = q(s3, '.cards');
  var cards2 = all(s2, '.card'), box2 = q(s2, '.cards');
  var STEPS = [
    [[mg], [q(s1, '.ttl')], [q(s1, '.sub'), q(s1, '.txt')]],
    [[q(s2, '.sub')], [q(s2, '.stat')], [q(s2, '.quote')]].concat(cards2.map(function (c) { return [c]; })),
    cards3.map(function (c) { return [c]; }),
    null,
    [[q(s5, 'h1')], [q(s5, '.sub')], [q(s5, '.contact'), q(s5, '.qr')]]
  ];
  var COUNT = [3, 7, 4, 6, 3], step = [0, 0, 0, 0, 0], dir = 'fwd';
  STEPS.forEach(function (sl) {
    if (!sl) return;
    sl.forEach(function (g, k) { g.forEach(function (e) { if (e) { e.classList.add('stp'); e.setAttribute('data-step', k + 1); } }); });
  });
  function apply(i, n, instant) {
    var prev = step[i]; step[i] = n;
    if (STEPS[i]) STEPS[i].forEach(function (g, k) { g.forEach(function (e) { if (e) e.classList.toggle('shown', k < n); }); });
    if (i === 1 && nEl) {
      if (n >= 2 && prev < 2 && !instant) countUp(); else nEl.textContent = nFinal;
      cards2.forEach(function (c, j) { c.classList.toggle('cur', n >= 4 && j === n - 4); }); if (box2) box2.classList.toggle('hi', n >= 4);
    }
    if (i === 2) { cards3.forEach(function (c, j) { c.classList.toggle('cur', j === n - 1); }); if (box3) box3.classList.toggle('hi', n > 0); }
    if (i === 3) goStage(n);
  }
  document.addEventListener('keydown', function (e) {
    var fwd = ['ArrowRight', ' ', 'PageDown'].indexOf(e.key) >= 0;
    var back = ['ArrowLeft', 'PageUp'].indexOf(e.key) >= 0;
    dir = back ? 'back' : 'fwd';
    if (!document.body.classList.contains('present')) return;
    var on = document.querySelector('.frame.on');
    if (!on) return;
    var i = secs.indexOf(on.firstElementChild);
    if (i < 0) return;
    if (fwd && step[i] < COUNT[i]) { e.preventDefault(); e.stopPropagation(); clear(); apply(i, step[i] + 1); }
    else if (back && step[i] > 0) { e.preventDefault(); e.stopPropagation(); clear(); apply(i, step[i] - 1); }
  }, true);

  // ── 장이 보이면 시작, 사라지면 처음으로 ──
  function enter(s) {
    if (s.classList.contains('go')) return;
    s.classList.add('go');
    if (document.body.classList.contains('present')) { var si = secs.indexOf(s); apply(si, dir === 'back' ? COUNT[si] : 0, true); return; }
    if (s === s2) { countUp(); cardTour(s2, 4200); }
    if (s === s3) cardTour(s3, 3000);
    if (s === s4) {
      goStage(0);
      if (!reduce) {
        for (var i = 1; i <= 6; i++) (function (n) { later(function () { goStage(n); }, 3000 + (n - 1) * 5000); })(i);
      }
    }
  }
  function leave(s) {
    if (!s.classList.contains('go')) return;
    s.classList.remove('go');
    if (s === s2 && nEl) nEl.textContent = nFinal;
    if (s === s2 || s === s3) { clear(); var b = q(s, '.cards'); if (b) b.classList.remove('hi'); all(s, '.card').forEach(function (c) { c.classList.remove('cur'); }); }
    if (s === s4) { clear(); goStage(0); }
  }
  // 발표 모드: 화면에 나온(on) 장은 바로 시작해요
  var frames = Array.prototype.slice.call(document.querySelectorAll('.frame'));
  var mo = new MutationObserver(function (ms) {
    if (!document.body.classList.contains('present')) return;
    ms.forEach(function (m) {
      var f = m.target, s = f.firstElementChild;
      if (f.classList.contains('on')) { leave(s); enter(s); } else leave(s);
    });
  });
  frames.forEach(function (f) { mo.observe(f, { attributes: true, attributeFilter: ['class'] }); });
  var io = null;
  function watch() {
    if (!('IntersectionObserver' in window)) { secs.forEach(enter); return; }
    if (io) io.disconnect();
    io = new IntersectionObserver(function (es) {
      es.forEach(function (en) {
        if (document.body.classList.contains('present')) return;
        if (en.isIntersecting && en.intersectionRatio >= 0.5) enter(en.target);
        else if (en.intersectionRatio < 0.1) leave(en.target);
      });
    }, { threshold: [0, 0.1, 0.5, 0.75] });
    secs.forEach(function (s) { io.observe(s); });
  }
  watch();
  // 발표 모드를 끝내면 스크롤 보기 상태로 되돌려요
  new MutationObserver(function () {
    if (document.body.classList.contains('present')) return;
    secs.forEach(function (s) { s.classList.remove('go'); });
    if (nEl) nEl.textContent = nFinal;
    cards3.concat(cards2).forEach(function (c) { c.classList.remove('cur'); }); if (box3) box3.classList.remove('hi'); if (box2) box2.classList.remove('hi');
    goStage(0); step = [0, 0, 0, 0, 0];
    watch();
  }).observe(document.body, { attributes: true, attributeFilter: ['class'] });
  secs.forEach(function (s, i) { s.setAttribute('data-pg', ('0' + (i + 1)).slice(-2)); });
})();
