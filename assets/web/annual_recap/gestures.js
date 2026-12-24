"use strict";

// 各区块依次淡入，单独使用 translate 避免覆盖插画自身的定位和循环动画
Recap.enterChapter = function () {
  Recap.cancelChapterEntrance?.();
  if (matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  const visual = document.querySelector('#hero-stage:not([hidden]), #art:not([hidden]), #detail:not([hidden])');
  const elements = [visual, ...document.querySelectorAll('#story .eyebrow, #story h1, #story p'),
    document.querySelector('#swipe-guide:not([hidden]), .poster-actions')].filter(Boolean);
  const animations = elements.map((element, index) => {
    const isVisual = element === visual;
    return element.animate([
      { opacity: 0, translate: isVisual ? "0 24px" : "0 18px",
        scale: isVisual ? "0.97" : "1" },
      { opacity: 1, translate: "0 0", scale: "1" },
    ], { duration: 240, delay: index * 50,
      easing: "cubic-bezier(.2,.7,.3,1)", fill: "backwards" });
  });
  Recap.cancelChapterEntrance = () => animations.forEach((item) => item.cancel());
};

// 仅在正文开始于滚动边缘时接管纵向拖动，横滑海报和表单继续使用原生手势
Recap.bindChapterSwipe = function (main, getIndex, count, show) {
  let touch = null;
  let animation = null;
  const reset = () => {
    touch = null;
    main.style.removeProperty("transform");
    main.style.removeProperty("will-change");
  };
  main.addEventListener("touchstart", (event) => {
    if (animation || event.touches.length !== 1 ||
        document.querySelector("dialog[open]") ||
        event.target.closest("input, button, .poster-carousel")) return;
    Recap.cancelChapterEntrance?.();
    const point = event.touches[0];
    touch = {
      x: point.clientX, y: point.clientY, time: performance.now(), offset: 0,
      index: getIndex(), top: main.scrollTop <= 4,
      bottom: main.scrollTop + main.clientHeight >= main.scrollHeight - 4,
      claimed: false,
    };
  }, { passive: true });
  main.addEventListener("touchmove", (event) => {
    if (!touch || event.touches.length !== 1) return;
    const point = event.touches[0];
    const dy = point.clientY - touch.y;
    const dx = point.clientX - touch.x;
    if (!touch.claimed) {
      if (Math.abs(dx) > 8 && Math.abs(dx) > Math.abs(dy)) { reset(); return; }
      if (Math.abs(dy) < 8) return;
      if ((dy < 0 && !touch.bottom) || (dy > 0 && !touch.top)) { reset(); return; }
      touch.claimed = true;
      main.style.willChange = "transform";
    }
    if (event.cancelable) event.preventDefault();
    const blocked = (dy > 0 && touch.index === 0) ||
      (dy < 0 && touch.index === count - 1);
    touch.offset = blocked ? dy * 0.18 : dy;
    main.style.transform = `translateY(${touch.offset}px)`;
  }, { passive: false });
  const finish = async (cancelled) => {
    if (!touch) return;
    const drag = touch;
    touch = null;
    if (!drag.claimed) { reset(); return; }
    const direction = drag.offset < 0 ? 1 : -1;
    const next = drag.index + direction;
    const distance = Math.abs(drag.offset);
    const speed = distance / Math.max(1, performance.now() - drag.time);
    const commit = !cancelled && getIndex() === drag.index && next >= 0 &&
      next < count && (distance > Math.min(100, main.clientHeight * 0.18) ||
        (distance > 24 && speed > 0.45));
    const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches;
    try {
      const end = commit ? -direction * main.clientHeight : 0;
      animation = main.animate([
        { transform: `translateY(${drag.offset}px)` },
        { transform: `translateY(${end}px)` },
      ], { duration: reduced ? 0 : 150, easing: "ease-out", fill: "forwards" });
      await animation.finished;
      animation.cancel();
      if (commit && getIndex() === drag.index) {
        main.style.removeProperty("transform");
        show(next);
      }
    } catch { /* 关闭网页或取消动画时不再切章 */ }
    finally { animation?.cancel(); animation = null; reset(); }
  };
  main.addEventListener("touchend", () => { finish(false); }, { passive: true });
  main.addEventListener("touchcancel", () => { finish(true); }, { passive: true });
};
