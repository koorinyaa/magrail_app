// 成交行依次为角色 ID、名称、日期、单价和股数
Recap.auctionSummary = function (records) {
  const characters = new Map();
  let largest,
    shares = 0,
    cents = 0;
  for (const [id, name, date, price, qty] of records) {
    const cost = Math.round(price * 100) * qty;
    const item = characters.get(id) ?? { id, name, count: 0, qty: 0, cost: 0 };
    item.count++;
    item.qty += qty;
    item.cost += cost;
    characters.set(id, item);
    if (!largest || cost > largest.cost)
      largest = { id, name, date, price, qty, cost };
    shares += qty;
    cents += cost;
  }
  const top = (key) =>
    Array.from(characters.values()).reduce((a, b) =>
      a[key] >= b[key] ? a : b,
    );
  return {
    shares,
    cents,
    characters: characters.size,
    highlights: [largest, top("qty"), top("cost")],
  };
};

Recap.showAuction = function (data, summary, images) {
  const { $, fmt } = Recap;
  const panel = $("#detail");
  panel.className = "auction";
  panel.innerHTML = `
    <div class="auction-panel">
      <div class="lots"><button type="button">最高单笔</button><button type="button">竞得最多</button><button type="button">累计最高</button></div>
      <div class="auction-highlight" aria-live="polite">
        <div class="auction-highlight-name"></div>
        <div class="auction-highlight-meta"></div>
        <div class="auction-highlight-stat"></div>
      </div>
      <button type="button" class="ledger">查看全部 ${fmt(data.records.length)} 笔成交 ${Recap.arrow("diagonal")}</button>
    </div>`;
  const tabs = [...panel.querySelectorAll(".lots button")];
  tabs.forEach((button, i) => {
    button.onclick = () => {
      tabs.forEach((t) => t.setAttribute("aria-pressed", t === button));
      const item = summary.highlights[i];
      const artKey = data.art[item.id];
      const src = images[artKey];
      const meta =
        i === 0
          ? `✦　${item.date} 落槌　·　每股 ${fmt(item.price)} cc`
          : `✦　全年竞得 ${item.count} 次　·　${i === 1 ? "按股数" : "按金额"}`;
      const stat = `${fmt(item.qty)} 股　/　${fmt(item.cost / 100)} cc`;
      Recap.setHero({
        src,
        alt: item.name,
      });
      panel.querySelector(".auction-highlight-name").textContent = item.name;
      panel.querySelector(".auction-highlight-meta").textContent = meta;
      panel.querySelector(".auction-highlight-stat").textContent = stat;
    };
  });
  tabs[0].click();
  panel.querySelector(".ledger").onclick = () => {
    const dialog = document.createElement("dialog");
    dialog.className = "auction-history";
    dialog.innerHTML = `<button class="close" type="button" aria-label="关闭">×</button>
      <h2>拍卖成交记录</h2>
      <input type="search" aria-label="搜索角色" placeholder="搜索角色名" autofocus>
      <p aria-live="polite"></p><div class="receipts"></div>`;
    const input = dialog.querySelector("input");
    dialog.querySelector(".close").onclick = () => dialog.close();
    const receipts = dialog.querySelector(".receipts");
    input.oninput = () => {
      const query = input.value.trim().toLowerCase();
      const matches = data.records.filter(([, name]) =>
        name.toLowerCase().includes(query),
      );
      dialog.querySelector("p").textContent =
        `共 ${matches.length} 笔 · 按成交时间倒序`;
      receipts.replaceChildren(
        ...matches.map(([, name, date, price, qty]) => {
          const row = document.createElement("div");
          const text = document.createElement("span");
          text.textContent = `${date}　${name}`;
          const detail = document.createElement("small");
          detail.textContent = `${fmt(price)} cc × ${fmt(qty)} 股`;
          row.append(text, detail);
          return row;
        }),
      );
      receipts.scrollTop = 0;
    };
    input.oninput();
    document.body.append(dialog);
    dialog.onclose = () => dialog.remove();
    dialog.showModal();
  };
};
