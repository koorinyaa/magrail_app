"use strict";

// 只压缩当前章节的插画，达到下限后保留正文滚动，避免缩小文字或裁掉操作
(() => {
  const main = document.querySelector("main");
  const story = document.querySelector("#story");
  let frame;
  Recap.fitContent = function () {
    const visual = main.querySelector(
      "#art:not([hidden]), #detail figure, #detail .bars, #detail .lot, #detail .avatars",
    );
    if (!visual) return;
    visual.style.removeProperty("--fit-height");
    visual.style.removeProperty("--fit-width");
    if (!matchMedia("(max-width: 800px)").matches) return;
    const bounds = visual.getBoundingClientRect();
    const overflow = main.scrollHeight - main.clientHeight;
    const minimum = parseFloat(
      getComputedStyle(visual).getPropertyValue("--visual-min"),
    );
    if (overflow <= 1 || !Number.isFinite(minimum)) return;
    const height = Math.max(minimum, bounds.height - overflow - 1);
    visual.style.setProperty("--fit-height", height + "px");
    // 项目头像以百分比定位，缩放整个分布区域以保持头像和轨道比例
    if (visual.classList.contains("avatars")) {
      visual.style.setProperty(
        "--fit-width",
        (bounds.width * height) / bounds.height + "px",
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
