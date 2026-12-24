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
