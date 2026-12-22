// 발표용 10장의 순서 넘기기. viewer.js 다음에 불러와요.
// - 발표 모드에서 → 를 누르면 그 장의 data-step 1, 2, 3… 이 차례로 나타나고, 다 나오면 다음 장으로 가요.
// - 시연 장(data-demo)은 1단계가 켜진 채로 시작하고, → 마다 다음 화면으로 바뀌어요. 줄을 눌러도 바뀌어요.
(function () {
  var secs = [].slice.call(document.querySelectorAll('.deck section'));
  var at = secs.map(function () { return 0; });
  var back = false;

  function count(s) {
    if (s.hasAttribute('data-demo')) return s.querySelectorAll('.dm li').length - 1;
    return [].reduce.call(s.querySelectorAll('[data-step]'), function (m, e) { return Math.max(m, +e.dataset.step); }, 0);
  }
  function apply(i, n) {
    var s = secs[i]; at[i] = n;
    [].forEach.call(s.querySelectorAll('[data-step]'), function (e) { e.classList.toggle('shown', +e.dataset.step <= n); });
    if (s.hasAttribute('data-demo')) {
      [].forEach.call(s.querySelectorAll('.dm li'), function (e, j) { e.classList.toggle('sel', j === n); });
      [].forEach.call(s.querySelectorAll('.sc'), function (e, j) { e.classList.toggle('on', j === n); });
    }
  }
  function presenting() { return document.body.classList.contains('present'); }

  document.addEventListener('keydown', function (e) {
    if (!presenting()) return;
    var fwd = ['ArrowRight', ' ', 'PageDown'].indexOf(e.key) >= 0, bwd = ['ArrowLeft', 'PageUp'].indexOf(e.key) >= 0;
    if (!fwd && !bwd) return;
    back = bwd;
    var on = document.querySelector('.frame.on'), i = on ? secs.indexOf(on.firstElementChild) : -1;
    if (i < 0) return;
    var n = at[i] + (fwd ? 1 : -1);
    if (n < 0 || n > count(secs[i])) return; // 이 장이 끝났으면 viewer.js 가 장을 넘겨요
    e.preventDefault(); e.stopPropagation(); apply(i, n);
  }, true);

  // 새 장이 나오면: 앞으로 왔으면 처음부터, 뒤로 왔으면 다 나온 상태로
  secs.forEach(function (s, i) {
    var f = s.parentNode, was = false;
    new MutationObserver(function () {
      var on = f.classList.contains('on');
      if (on && !was) { apply(i, back ? count(s) : 0); back = false; }
      was = on;
    }).observe(f, { attributes: true, attributeFilter: ['class'] });
    [].forEach.call(s.querySelectorAll('.dm li'), function (li, j) { li.addEventListener('click', function () { apply(i, j); }); });
    s.setAttribute('data-pg', ('0' + (i + 1)).slice(-2));
    apply(i, 0);
  });
})();
