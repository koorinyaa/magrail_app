"use strict";

// 按图片实际尺寸调整头图取景，切章后忽略上一张图片的加载结果
(() => {
  let renderToken = 0;

  Recap.clearHero = function () {
    renderToken++;
    const stage = document.querySelector("#hero-stage");
    const page = document.querySelector(".page");
    const main = document.querySelector("main");
    page?.classList.remove("hero-page");
    main?.classList.remove("hero-chapter");
    if (stage) {
      stage.hidden = true;
      stage.className = "";
      stage.innerHTML = "";
    }
  };

  Recap.setHero = function ({ src, alt }) {
    const token = ++renderToken;
    const stage = document.querySelector("#hero-stage");
    const page = document.querySelector(".page");
    const main = document.querySelector("main");
    if (!stage || !page || !main) return;

    page.classList.add("hero-page");
    main.classList.add("hero-chapter");
    stage.hidden = false;
    stage.className = "";

    const media = document.createElement("div");
    media.className = "hero-media";

    const fade = document.createElement("div");
    fade.className = "hero-fade";
    fade.setAttribute("aria-hidden", "true");

    stage.replaceChildren(media, fade);

    if (!src) {
      const fallback = document.createElement("div");
      fallback.className = "hero-fallback";
      fallback.setAttribute("aria-hidden", "true");
      fallback.textContent = "✦";
      media.append(fallback);
      return;
    }

    const backdrop = document.createElement("img");
    backdrop.className = "hero-backdrop";
    backdrop.alt = "";
    backdrop.setAttribute("aria-hidden", "true");
    backdrop.src = src;

    const img = document.createElement("img");
    img.className = "hero-img";
    img.alt = alt || "";
    img.src = src;

    const skeleton = document.createElement("div");
    skeleton.className = "hero-skeleton";
    skeleton.setAttribute("aria-hidden", "true");

    media.append(backdrop, img, skeleton);

    const applyMetrics = () => {
      if (token !== renderToken) return;
      const w = img.naturalWidth;
      const h = img.naturalHeight;
      if (w > 0 && h > 0) {
        const ratio = w / h;
        // 仅依据真实尺寸与宽高比微调焦点，不按格式或章节推断
        if (ratio < 0.55) stage.classList.add("is-tall");
        else if (w <= 240) stage.classList.add("is-lowres");
        else if (ratio > 1.0) stage.classList.add("is-wide");
      }
      img.classList.add("is-loaded");
      skeleton.setAttribute("hidden", "");
    };

    const showFallback = () => {
      if (token !== renderToken) return;
      const fallback = document.createElement("div");
      fallback.className = "hero-fallback";
      fallback.setAttribute("aria-hidden", "true");
      fallback.textContent = "✦";
      media.replaceChildren(fallback);
    };

    img.addEventListener("load", applyMetrics, { once: true });
    img.addEventListener("error", showFallback, { once: true });
    if (img.complete) {
      if (img.naturalWidth > 0) applyMetrics();
      else showFallback();
    }
  };
})();
