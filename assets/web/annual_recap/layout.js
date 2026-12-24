"use strict";

// 按正文实际可用高度收紧图文布局，达到下限后保留正文滚动
(() => {
  const main = document.querySelector("main");
  const story = document.querySelector("#story");
  let frame;
  Recap.fitContent = function () {
    main.style.removeProperty("--hero-fit-reduction");
    main.style.removeProperty("--fit-height");
    main.style.removeProperty("--fit-width");

    const overflow = main.scrollHeight - main.clientHeight;
    if (overflow <= 0) return;

    if (main.classList.contains("hero-chapter")) {
      if (!matchMedia("(orientation: portrait)").matches) return;
      const contentTop = parseFloat(getComputedStyle(main).paddingTop);
      // 最多收紧头图过渡区的 1/4，为角色主体保留空间
      const reduction = Math.min(overflow + 1, contentTop / 4);
      main.style.setProperty("--hero-fit-reduction", `${reduction}px`);
      return;
    }

    if (!matchMedia("(max-width: 800px)").matches) return;
    const visual = main.querySelector(
      "#art:not([hidden]), #detail .bars, #detail .avatars, #detail .poster-surface",
    );
    if (!visual) return;
    const minimum = parseFloat(
      getComputedStyle(visual).getPropertyValue("--visual-min"),
    );
    const originalHeight = visual.offsetHeight;
    if (!Number.isFinite(minimum) || originalHeight <= minimum) return;
    const height = Math.max(minimum, originalHeight - overflow - 1);
    main.style.setProperty("--fit-height", `${height}px`);
    // 项目头像区和海报预览按原比例缩放
    if (visual.matches(".avatars, .poster-surface")) {
      main.style.setProperty(
        "--fit-width",
        `${(visual.offsetWidth * height) / originalHeight}px`,
      );
    }
  };
  const schedule = () => {
    cancelAnimationFrame(frame);
    frame = requestAnimationFrame(Recap.fitContent);
  };
  const resize = new ResizeObserver(schedule);
  resize.observe(main);
  resize.observe(story);
  new MutationObserver(schedule).observe(main, {
    childList: true,
    subtree: true,
    characterData: true,
  });
  main.addEventListener("load", schedule, true);
  document.fonts.ready.then(schedule);
})();
