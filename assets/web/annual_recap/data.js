"use strict";

const Recap = {
  $: (selector) => document.querySelector(selector),
  fmt: (value) =>
    (value ?? 0).toLocaleString("en-US", { maximumFractionDigits: 2 }),
  sum: (values) => values.reduce((total, value) => total + value, 0),
  // 方向由页面内部指定，所有按钮共用相同线宽和圆角端点
  arrow(direction = "right") {
    const rotation = { right: 0, down: 90, left: 180, up: 270 }[direction];
    const path = direction === "diagonal"
      ? '<path d="M6 18 18 6M6 6h12v12"/>'
      : `<path d="m9 6 6 6-6 6" transform="rotate(${rotation ?? 0} 12 12)"/>`;
    return `<svg class="arrow" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${path}</svg>`;
  },
  escapeText(value) {
    return String(value ?? "").replace(
      /[&<>"']/g,
      (character) =>
        ({
          "&": "&amp;",
          "<": "&lt;",
          ">": "&gt;",
          '"': "&quot;",
          "'": "&#39;",
        })[character],
    );
  },
  imageUrl(value) {
    if (typeof value !== "string" || !value) return "";
    if (
      /^data:image\/(?:png|jpeg|gif|webp);base64,[A-Za-z0-9+/=]+$/.test(value)
    )
      return value;
    try {
      const url = new URL(value.startsWith("//") ? "https:" + value : value);
      if (url.protocol === "http:") url.protocol = "https:";
      return url.protocol === "https:" && !url.username && !url.password
        ? url.href
        : "";
    } catch {
      return "";
    }
  },
};

// 校验年度回顾必需字段，缺失或格式无效时抛出异常
Recap.validate = function (value) {
  const object = (entry) =>
    entry !== null && typeof entry === "object" && !Array.isArray(entry);
  const number = (entry) => typeof entry === "number" && Number.isFinite(entry);
  const text = (entry) => typeof entry === "string";
  const require = (valid) => {
    if (!valid) throw new Error("回顾数据格式无效");
  };
  require(object(value));
  for (const key of ["nickname", "through", "asOf", "source"])
    require(text(value[key]));
  for (const key of [
    "active",
    "elapsed",
    "buys",
    "bought",
    "sold",
    "characters",
    "ico",
    "sacrificed",
    "temples",
    "age",
    "quantity",
    "price",
    "investment",
    "bigQuantity",
    "bigTrade",
    "newTemples",
    "upgraded",
    "maxGift",
    "offerings",
    "gifts",
    "holdings",
    "value",
    "dividends",
    "weeks",
    "listed",
    "pending",
    "funding",
    "stake",
    "issued",
    "tickets",
    "prizes",
    "won",
    "prize",
    "ties",
    "wins",
    "losses",
    "draws",
    "ranked",
    "plays",
    "heroWins",
  ])
    require(number(value[key]));
  require(value.holding === null || number(value.holding));
  for (const [key, length] of [
    ["monthly", 12],
    ["cash", 13],
    ["magic", 3],
  ]) {
    require(
      Array.isArray(value[key]) &&
        value[key].length === length &&
        value[key].every(number),
    );
  }
  for (const key of [
    "registered",
    "first",
    "firstTime",
    "holder",
    "oldest",
    "since",
    "invested",
    "bigDay",
    "bigName",
    "giftName",
    "giftDay",
    "biggest",
    "star",
    "lucky",
    "hero",
  ])
    require(value[key] == null || text(value[key]));
  require(
    typeof value.firstBuy === "boolean" && typeof value.bigBuy === "boolean",
  );
  require(Array.isArray(value.favorites));
  for (const row of value.favorites) {
    require(
      Array.isArray(row) &&
        row.length >= 4 &&
        text(row[0]) &&
        row.slice(1, 4).every(number),
    );
  }
  require(
    object(value.auction) &&
      Array.isArray(value.auction.records) &&
      object(value.auction.art),
  );
  for (const key of ["bids", "edits", "cancels"])
    require(number(value.auction[key]));
  for (const row of value.auction.records) {
    require(
      Array.isArray(row) &&
        row.length >= 5 &&
        number(row[0]) &&
        text(row[1]) &&
        text(row[2]) &&
        number(row[3]) &&
        number(row[4]),
    );
  }
  require(Array.isArray(value.projects));
  for (const project of value.projects) {
    require(
      object(project) &&
        text(project.name) &&
        number(project.amount) &&
        Number.isInteger(project.state),
    );
  }
  require(object(value.images) || Array.isArray(value.images));
  const images = Object.fromEntries(
    Object.entries(value.images).map(([key, url]) => [
      key,
      Recap.imageUrl(url),
    ]),
  );
  return {
    ...value,
    images,
    projects: value.projects.map((project) => ({
      ...project,
      icon: Recap.imageUrl(project.icon),
    })),
  };
};
