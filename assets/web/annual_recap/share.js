"use strict";

// 在当前文档内合并同编号取图请求，并缓存成功返回的图片 data URL
(() => {
  const sources = new Map();
  const waiting = [];
  let active = 0;
  Recap.prioritizePosterImage = function (key) {
    const item = sources.get(Number(key));
    const index = waiting.indexOf(item);
    if (index >= 0) {
      waiting.splice(index, 1);
      waiting.unshift(item);
    }
  };
  function source(key, prefetch) {
    const previous = sources.get(key);
    if (previous) {
      if (!prefetch) Recap.prioritizePosterImage(key);
      return previous.promise;
    }
    let finish;
    const item = { promise: new Promise((resolve) => { finish = resolve; }) };
    item.start = async () => {
      active++;
      let result = null;
      try {
        const value = await Recap.request("image", { key });
        if (typeof value === "string" &&
            /^data:image\/(?:png|jpeg|gif|webp);base64,/.test(value)) result = value;
      } catch { /* 单图失败交给调用方使用圣杯图案 */ }
      if (!result) sources.delete(key);
      finish(result);
      active--;
      waiting.shift()?.start();
    };
    sources.set(key, item);
    // 当前卡片排在相邻预取之前，同编号尚在排队时直接提升优先级
    if (active < 2) item.start();
    else if (prefetch) waiting.push(item);
    else waiting.unshift(item);
    return item.promise;
  }
  Recap.loadPosterImage = async function (key, { prefetch = false } = {}) {
    if (!Number.isInteger(Number(key)) || Number(key) < 0 || Number(key) > 12)
      return null;
    const data = await source(Number(key), prefetch);
    if (!data) return null;
    try {
      // 仅缓存编码字节，不长期持有所有角色的解码位图
      const image = new Image();
      image.src = data;
      await image.decode();
      return image;
    } catch {
      sources.delete(Number(key));
      return null;
    }
  };
  // 浏览章节时仅预取编码字节，避免解码和高清绘制抢占触摸响应
  Recap.prefetchPosterImages = async function (keys, session) {
    for (const key of keys) {
      if (!Recap.isCurrent(session)) return;
      await source(key, true);
    }
  };
})();

// 保存始终使用桥接生成的递增编号，导出失败也由 App 统一反馈
Recap.saveCanvas = async function (canvas, name = "annual_recap") {
  let data = "";
  try {
    data = canvas.toDataURL("image/png").split(",")[1];
    if (!data || data.length > (12 * 1024 * 1024 * 4) / 3) data = "";
  } catch { /* 空数据用于触发原生生成失败提示 */ }
  return Recap.request("save", { data, name });
};

// 保留章节标题与正文的金色强调、加粗及数字字号，并按实际行宽换行
Recap.drawShareText = function (ctx, html, y, options) {
  const { size, color, family, lineHeight, maxWidth = 920, bold = false } = options;
  const root = document.createElement("div");
  root.innerHTML = html;
  const lines = [[]];
  let width = 0;
  function visit(node, style) {
    if (node.nodeType === Node.TEXT_NODE) {
      for (const character of node.textContent) {
        ctx.font = `${style.bold ? "bold " : ""}${style.size}px ${family}`;
        const advance = ctx.measureText(character).width;
        if (width + advance > maxWidth && lines[lines.length - 1].length) {
          lines.push([]);
          width = 0;
        }
        lines[lines.length - 1].push({ character, advance, ...style });
        width += advance;
      }
    } else if (node.nodeName === "BR") {
      lines.push([]);
      width = 0;
    } else {
      const emphasis = ["B", "EM", "STRONG"].includes(node.nodeName);
      const next = emphasis
        ? { color: "#ffdb95", size: node.nodeName === "B" && !bold ? size * 1.2 : size, bold: true }
        : style;
      for (const child of node.childNodes) visit(child, next);
    }
  }
  visit(root, { color, size, bold });
  for (const line of lines) {
    let x = (1080 - line.reduce((sum, item) => sum + item.advance, 0)) / 2;
    for (const item of line) {
      ctx.font = `${item.bold ? "bold " : ""}${item.size}px ${family}`;
      ctx.fillStyle = item.color;
      ctx.textAlign = "left";
      ctx.fillText(item.character, x, y);
      x += item.advance;
    }
    y += lineHeight;
  }
  return y;
};

// 使用直线和圆弧构建圆角矩形路径，兼容不支持 roundRect 的 WebKit
Recap.roundedSharePath = function (ctx, x, y, width, height, radius) {
  ctx.moveTo(x + radius, y);
  ctx.lineTo(x + width - radius, y);
  ctx.arcTo(x + width, y, x + width, y + radius, radius);
  ctx.lineTo(x + width, y + height - radius);
  ctx.arcTo(x + width, y + height, x + width - radius, y + height, radius);
  ctx.lineTo(x + radius, y + height);
  ctx.arcTo(x, y + height, x, y + height - radius, radius);
  ctx.lineTo(x, y + radius);
  ctx.arcTo(x, y, x + radius, y, radius);
  ctx.closePath();
};

Recap.drawChapterShare = async function ({
  recap, label, heading, body, imageKey, artwork, metrics, values, meters,
}) {
  const canvas = document.createElement("canvas");
  canvas.width = 1080;
  canvas.height = 1920;
  const ctx = canvas.getContext("2d");
  const bg = ctx.createRadialGradient(778, 806, 60, 540, 960, 1632);
  bg.addColorStop(0, "#1b6490");
  bg.addColorStop(0.45, "#0d1f3f");
  bg.addColorStop(1, "#060e21");
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, 1080, 1920);
  for (let i = 1; i < 420; i++) {
    ctx.fillStyle = i % 3 ? "#c1e4ff66" : "#ffdda066";
    ctx.fillRect(540 + Math.sin(i * 113.9) * 540, (i * 113) % 1920, 2, 2);
  }
  const bodyFont = '"Microsoft YaHei", sans-serif';
  const serif = 'Georgia, "Songti SC", SimSun, serif';
  const text = (value, y, size, color = "#e6d6b7") => {
    ctx.textAlign = "center";
    ctx.fillStyle = color;
    ctx.font = `600 ${size}px ${bodyFont}`;
    ctx.fillText(value, 540, y, 920);
  };
  text("小圣杯2026年度回顾", 120, 30);
  ctx.fillStyle = "#0a1731aa";
  ctx.strokeStyle = "#ffdb9566";
  ctx.lineWidth = 3;
  ctx.beginPath();
  Recap.roundedSharePath(ctx, 140, 210, 800, 660, 36);
  ctx.fill();
  ctx.stroke();
  if (values) {
    const min = Math.min(0, ...values), max = Math.max(1, ...values);
    const range = max - min;
    const zero = 760 - ((0 - min) / range) * 430;
    for (const [index, value] of values.entries()) {
      const y = 760 - ((value - min) / range) * 430;
      const x = 200 + index * 58;
      const gradient = ctx.createLinearGradient(x, 330, x, 760);
      gradient.addColorStop(0, "#ffdb95");
      gradient.addColorStop(1, "#1862b7");
      ctx.fillStyle = gradient;
      ctx.fillRect(x, Math.min(y, zero), 42, Math.max(2, Math.abs(y - zero)));
      ctx.font = "24px Georgia";
      ctx.textAlign = "center";
      ctx.fillStyle = "#c2d2e5";
      ctx.fillText(String(index + 1), x + 21, 810);
    }
  } else if (meters) {
    const names = ["虚空道标", "混沌魔方", "星光碎片"];
    for (const [index, value] of meters.entries()) {
      const y = 360 + index * 150;
      ctx.textAlign = "left";
      ctx.fillStyle = "#fff7e5";
      ctx.font = `32px ${bodyFont}`;
      ctx.fillText(names[index], 220, y);
      ctx.textAlign = "right";
      ctx.fillText(Recap.fmt(value) + " 次", 860, y);
      ctx.fillStyle = "#ffffff1f";
      ctx.fillRect(220, y + 26, 640, 22);
      ctx.fillStyle = "#ffdb95";
      ctx.fillRect(220, y + 26, 640 * value / Math.max(1, ...meters), 22);
    }
  } else {
    let image = imageKey == null ? null : await Recap.loadPosterImage(imageKey);
    const isCup = !image;
    if (!image) {
      image = new Image();
      image.src = "data:image/svg+xml," + encodeURIComponent(
        artwork || Recap.grailArtwork(recap.active).cup,
      );
      try { await image.decode(); } catch { image = null; }
    }
    if (image) {
      const height = metrics.length ? 440 : 600;
      const scale = Math.min(760 / image.naturalWidth, height / image.naturalHeight);
      ctx.save();
      ctx.beginPath();
      Recap.roundedSharePath(ctx, 160, 230, 760, height, 24);
      ctx.clip();
      if (!isCup) { ctx.fillStyle = "#faf9f7"; ctx.fillRect(160, 230, 760, height); }
      ctx.drawImage(image, 540 - image.naturalWidth * scale / 2,
        230 + (height - image.naturalHeight * scale) / 2,
        image.naturalWidth * scale, image.naturalHeight * scale);
      ctx.restore();
    }
    metrics.slice(0, 3).forEach(([name, value], index) => {
      ctx.font = `27px ${bodyFont}`;
      ctx.textAlign = "left";
      ctx.fillStyle = "#c2d2e5";
      ctx.fillText(name, 190, 730 + index * 47, 420);
      ctx.textAlign = "right";
      ctx.fillStyle = "#ffdb95";
      ctx.fillText(value, 890, 730 + index * 47, 280);
    });
  }
  text(`✦  2026 / ${label}`, 970, 32, "#ffdb95");
  // 长标题和说明按行数逐步减小，避免固定底部署名被挤出画布
  let size = 76;
  let end;
  do {
    ctx.clearRect(0, 1010, 1080, 745);
    ctx.fillStyle = bg;
    ctx.fillRect(0, 1010, 1080, 745);
    end = Recap.drawShareText(ctx, heading, 1110, {
      size, color: "#fff7e5", family: serif, lineHeight: size * 1.35, bold: true,
    });
    end = Recap.drawShareText(ctx, body, end + 40, {
      size: Math.max(28, size * 0.5), color: "#c2d2e5", family: bodyFont,
      lineHeight: Math.max(44, size * 0.78),
    });
    size -= 4;
  } while (end > 1730 && size >= 44);
  text(recap.nickname, 1800, 28, "#ffdb95");
  text(`2026.01.01 — ${recap.through}`, 1850, 24);
  return canvas;
};
