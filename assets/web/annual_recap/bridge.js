"use strict";

(() => {
  // 页面操作统一使用组件按钮，拦截浏览器的复制、长按菜单和图片拖拽
  for (const type of ["contextmenu", "selectstart", "copy", "cut", "paste", "dragstart"])
    document.addEventListener(type, (event) => event.preventDefault(), true);

  let session = null;
  let started = false;
  let failed = false;
  let nextId = 0;
  const pending = new Map();
  const send = (message) =>
    window.MagrailRecap?.postMessage(JSON.stringify(message));

  function fail() {
    if (failed) return;
    failed = true;
    send({ type: "error", session });
  }

  // 请求携带页面会话和递增编号，用于匹配响应并丢弃旧页面结果
  Recap.request = function (type, payload) {
    if (failed || session === null) return Promise.reject(new Error("页面已关闭"));
    const id = ++nextId;
    const currentSession = session;
    return new Promise((resolve, reject) => {
      const timer = setTimeout(
        () => {
          pending.delete(id);
          if (type === "image")
            send({ type: "cancelImage", session: currentSession, id });
          reject(new Error("请求等待超时"));
        },
        type === "image" ? 15000 : 120000,
      );
      pending.set(id, { type, resolve, timer, session: currentSession });
      send({ type, ...payload, session: currentSession, id });
    });
  };

  Recap.isCurrent = (value) => value === session && !failed;
  window.MagrailRecapPage = Object.freeze({
    start(data, value) {
      if (started || !Number.isInteger(value)) return;
      started = true;
      session = value;
      try {
        const report = Recap.validate(data);
        Recap.paintArtwork(report.active);
        const posterKeys = Recap.renderReport(report, session);
        document.documentElement.classList.add("recap-ready");
        // 首屏内容保持可见，经过绘制帧后再通知 App 移除加载层
        requestAnimationFrame(() => requestAnimationFrame(() => {
          if (!Recap.isCurrent(value)) return;
          send({ type: "rendered", session: value });
          // 先通知 App 首屏就绪，源图预取不参与首屏等待
          setTimeout(() => {
            if (Recap.isCurrent(value)) Recap.prefetchPosterImages(posterKeys, value);
          }, 0);
        }));
      } catch {
        fail();
      }
    },
    resolve(id, result, value) {
      const request = pending.get(id);
      if (!request || value !== session || value !== request.session) return;
      clearTimeout(request.timer);
      pending.delete(id);
      request.resolve(result);
    },
  });
  window.addEventListener(
    "error",
    (event) => {
      // 普通缺图由对应组件降级，脚本错误交给 App 展示重试入口
      if (event.target instanceof HTMLImageElement) return;
      fail();
    },
    true,
  );
  window.addEventListener("unhandledrejection", (event) => {
    event.preventDefault();
    fail();
  });
  window.addEventListener("pagehide", () => {
    for (const [id, request] of pending) {
      clearTimeout(request.timer);
      request.resolve(null);
      if (request.type === "image") send({ type: "cancelImage", session, id });
    }
    pending.clear();
    session = null;
  });
  window.addEventListener(
    "DOMContentLoaded",
    () => {
      send({ type: "ready" });
    },
    { once: true },
  );
})();
