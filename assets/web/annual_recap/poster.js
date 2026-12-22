"use strict";

// 图片裁剪、描边及加载骨架共用同一条海报坐标路径
Recap.posterFramePath = "M125 640 A415 415 0 0 1 955 640 L955 1220 L125 1220 Z";

// 预取与末页轮播复用相同候选顺序，不重复维护图片编号
Recap.posterChoices = function (recap, data, auction) {
  const choices = [
    [5, recap.bigName, "年度最大成交"],
    [10, auction?.highlights[0]?.name, "最高单笔拍卖"],
    [9, recap.hero, "并肩作战"],
    [0, recap.favorites[0]?.[0], "买入最多次"],
    [4, recap.holder, "持股最多"],
    [6, recap.giftName, "最大单次献祭"],
    [7, recap.star, "造星计划"],
    [3, recap.first, "年度首单"],
    [8, recap.lucky, "幸运相遇"],
    [1, recap.favorites[1]?.[0], "买入榜第二"],
    [2, recap.favorites[2]?.[0], "买入榜第三"],
  ].filter(([key, who]) => who && data.images[key]);
  choices.push([-1, "小圣杯", "星空纪念版"]);

  return choices;
};

Recap.setupPoster = function ({
  recap,
  data,
  auction,
  badges,
  getBadge,
  onReplay,
  session,
}) {
  const { $ } = Recap;
  const choices = Recap.posterChoices(recap, data, auction);

  let selectedIndex = 0;
  const detail = $("#detail");
  detail.innerHTML = "";
  const carousel = document.createElement("div");
  carousel.className = "poster-carousel";
  const slides = [];
  const canvases = [];
  const skeletons = [];
  choices.forEach(([key, who, why], index) => {
    const slide = document.createElement("div");
    slide.className = "poster-slide";
    const c = document.createElement("canvas");
    // 先显示背景和文字，仅源图区域等待加载
    c.width = 270;
    c.height = 480;
    c.setAttribute("aria-label", `${who} 年度分享海报预览`);
    Recap.drawPoster(c, null, who, why, false, recap, badges[getBadge()], true);
    const skeleton = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    skeleton.setAttribute("viewBox", "0 0 1080 1920");
    skeleton.innerHTML = `<defs><linearGradient id="poster-loading-${index}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#304969"/><stop offset=".6" stop-color="#304969"/><stop offset=".88" stop-color="#304969" stop-opacity="0"/></linearGradient></defs><path d="${Recap.posterFramePath}" fill="url(#poster-loading-${index})"/>`;
    skeleton.setAttribute("class", "poster-image-skeleton");
    skeleton.toggleAttribute("hidden", key < 0);
    skeletons.push(skeleton);
    const surface = document.createElement("div");
    surface.className = "poster-surface";
    surface.append(c, skeleton);
    slide.append(surface);
    carousel.append(slide);
    slides.push(slide);
    canvases.push(c);
  });
  const dots = document.createElement("div");
  dots.className = "poster-dots";
  const dotEls = choices.map(() => {
    const dot = document.createElement("span");
    dots.append(dot);
    return dot;
  });
  detail.append(carousel, dots);

  const actions = document.createElement("div");
  actions.className = "poster-actions";
  const save = document.createElement("button");
  save.className = "poster-pill primary";
  save.type = "button";
  save.textContent = "保存海报";
  save.disabled = true;
  const replay = document.createElement("button");
  replay.className = "poster-pill";
  replay.type = "button";
  replay.textContent = "再看一次";
  replay.onclick = () => onReplay?.();
  actions.append(save, replay);
  $("footer").append(actions);

  const drawing = new Map();
  const rendered = new Set();
  let revision = 0;
  let saving = false;
  let moving = false;
  let settling;
  const settled = [];
  const waitUntilSettled = () => moving
    ? new Promise((resolve) => settled.push(resolve)) : Promise.resolve();
  const active = () => carousel.isConnected && Recap.isCurrent(session);

  const updateDots = () => {
    dotEls.forEach((d, idx) =>
      d.setAttribute("aria-current", idx === selectedIndex),
    );
  };

  const drawSlide = (idx, prefetch = false) => {
    if (rendered.has(idx)) return Promise.resolve();
    if (drawing.has(idx)) {
      if (!prefetch && choices[idx][0] >= 0) {
        Recap.prioritizePosterImage(choices[idx][0]);
      }
      return drawing.get(idx);
    }
    const pending = draw(idx, prefetch).finally(() => drawing.delete(idx));
    drawing.set(idx, pending);
    return pending;
  };

  const draw = async (idx, prefetch) => {
    if (idx < 0 || idx >= choices.length) return;
    const [key, who, why] = choices[idx];
    const canvas = canvases[idx];
    let image = null;
    if (key >= 0) {
      try {
        image = await Recap.loadPosterImage(key, { prefetch });
      } catch {
        image = null;
      }
    }
    const isCup = !image;
    if (isCup) {
      image = new Image();
      image.src =
        "data:image/svg+xml," +
        encodeURIComponent(Recap.grailArtwork(recap.active).cup);
      try {
        await image.decode();
      } catch {
        image = null;
      }
    }
    await waitUntilSettled();
    if (!active() || Math.abs(idx - selectedIndex) > 1) return;
    canvas.width = 1080;
    canvas.height = 1920;
    Recap.drawPoster(canvas, image, who, why, isCup, recap, badges[getBadge()]);
    skeletons[idx].setAttribute("hidden", "");
    rendered.add(idx);
  };

  const render = async () => {
    const current = ++revision;
    const index = selectedIndex;
    updateDots();
    canvases.forEach((canvas, idx) => {
      if (Math.abs(idx - index) > 1 && rendered.delete(idx)) {
        const preview = document.createElement("canvas");
        preview.width = 270;
        preview.height = 480;
        preview.getContext("2d").drawImage(canvas, 0, 0, 270, 480);
        canvas.width = 270;
        canvas.height = 480;
        canvas.getContext("2d").drawImage(preview, 0, 0);
        // 已完成的图片保留缩略预览，返回查看时不再退回骨架
        skeletons[idx].setAttribute("hidden", "");
      }
    });
    save.disabled = saving || !rendered.has(index);
    await drawSlide(index);
    if (current !== revision || !active()) return;
    save.disabled = saving || !rendered.has(selectedIndex);
    // 预绘相邻卡片，左右滑动时可直接显示
    [selectedIndex - 1, selectedIndex + 1].forEach((n) => {
      if (n >= 0 && n < choices.length && !rendered.has(n)) {
        drawSlide(n, true).catch(() => {});
      }
    });
  };

  const selectAtCenter = () => {
    const center = carousel.scrollLeft + carousel.clientWidth / 2;
    let best = 0;
    let minDist = Infinity;
    slides.forEach((slide, idx) => {
      const distance = Math.abs(slide.offsetLeft + slide.offsetWidth / 2 - center);
      if (distance < minDist) { minDist = distance; best = idx; }
    });
    if (best !== selectedIndex) { selectedIndex = best; updateDots(); }
    save.disabled = saving || moving || !rendered.has(selectedIndex);
  };
  const finishScroll = () => {
    clearTimeout(settling);
    if (!active()) return;
    moving = false;
    selectAtCenter();
    settled.splice(0).forEach((resolve) => resolve());
    render().catch(() => {});
  };
  carousel.addEventListener("touchstart", () => {
    clearTimeout(settling);
    moving = true;
    save.disabled = true;
  }, { passive: true });
  carousel.addEventListener("scroll", () => {
    moving = true;
    save.disabled = true;
    clearTimeout(settling);
    // 滚动时更新选中项和圆点并禁用保存，停稳后再执行高清绘制与画布释放
    selectAtCenter();
    settling = setTimeout(finishScroll, 140);
  }, { passive: true });
  carousel.addEventListener("touchend", () => {
    clearTimeout(settling);
    settling = setTimeout(finishScroll, 140);
  }, { passive: true });
  carousel.addEventListener("touchcancel", finishScroll, { passive: true });

  save.onclick = async () => {
    if (saving || save.disabled || !active()) return;
    saving = true;
    save.disabled = true;
    save.textContent = "正在保存…";
    try {
      const canvas = canvases[selectedIndex];
      await Recap.saveCanvas(canvas, choices[selectedIndex][1]);
    } catch {
      // 导出失败也经桥接报告，状态提示沿用 App 组件
      if (active()) await Recap.request("save", { data: "" }).catch(() => {});
    } finally {
      saving = false;
      if (active()) {
        save.textContent = "保存海报";
        save.disabled = !rendered.has(selectedIndex);
      }
    }
  };
  render();
};

Recap.drawPoster = function (canvas, img, who, why, isCup, data, badge, loading = false) {
  const c = canvas.getContext("2d"),
    gold = "#ffdc9d",
    white = "#fff9ed";
  c.save();
  c.scale(canvas.width / 1080, canvas.height / 1920);
  const label = (
    str,
    y,
    size,
    color = white,
    x = 540,
    font = "Georgia, SimSun, serif",
  ) => {
    c.fillStyle = color;
    c.font = "bold " + size + "px " + font;
    c.textAlign = "center";
    c.fillText(str, x, y, 910);
  };
  const bg = c.createRadialGradient(500, 640, 50, 540, 800, 1080);
  bg.addColorStop(0, "#416796");
  bg.addColorStop(1, "#060d21");
  c.fillStyle = bg;
  c.fillRect(0, 0, 1080, 1920);
  for (let i = 1; i < 680; i++) {
    c.fillStyle = i % 3 ? "#ffffff70" : "#f8d9a5aa";
    c.fillRect(
      540 + Math.sin(i * 113.9) * 540,
      (i * 113) % 1920,
      1 + (i % 4),
      1 + (i % 4),
    );
  }
  c.strokeStyle = gold;
  c.lineWidth = 2;
  c.strokeRect(33, 33, 1014, 1854);
  c.strokeRect(43, 43, 994, 1834);
  label("小 圣 杯     ✦     2 0 2 6", 109, 36, gold);
  label(data.nickname, 187, 68, white);
  const frame = new Path2D(Recap.posterFramePath);
  c.save();
  c.clip(frame);
  if (img && isCup) c.drawImage(img, 125, 265, 830, 830);
  else if (img) {
    const w = img.naturalWidth,
      h = img.naturalHeight;
    c.fillStyle = "#faf9f7";
    c.fillRect(125, 225, 830, 995);
    const ratio = w / h;
    const s = ratio > 1.5 ? 995 / h : Math.min(830 / w, 1100 / h);
    c.drawImage(
      img,
      540 - (w * s) / 2,
      225 + Math.max(0, (995 - h * s) / 2),
      w * s,
      h * s,
    );
  } else if (!loading) label("✦", 790, 320, gold);
  const veil = c.createLinearGradient(0, 825, 0, 1220);
  veil.addColorStop(0, "#08132b00");
  veil.addColorStop(0.75, "#08132bea");
  veil.addColorStop(1, "#08132b");
  c.fillStyle = veil;
  c.fillRect(125, 825, 830, 395);
  c.restore();
  c.lineWidth = 4;
  c.stroke(frame);
  label("✦", 245, 66, gold);
  label(who, 1100, 62);
  label(why, 1172, 36, gold);
  label(badge[0], 1390, 100, gold);
  label(badge[1], 1484, 39);
  [
    [data.active, "成交天数"],
    [Recap.fmt(Recap.sum(data.monthly)), "市场成交"],
    [Recap.fmt(data.ico), "参与 ICO"],
  ].forEach(([n, t], i) => {
    label(n, 1630, 67, gold, 240 + i * 300);
    label(t, 1695, 34, white, 240 + i * 300);
  });
  label(
    `2026.01.01   —   ${data.through}     /     个人年度回顾`,
    1815,
    32,
    gold,
  );
  c.restore();
};
