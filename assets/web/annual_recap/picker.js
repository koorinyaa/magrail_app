"use strict";

// 选择菜单使用同一套弹层样式，焦点和 Escape 关闭沿用原生 dialog
Recap.createPicker = function ({ label, options, selectedIndex = 0 }) {
  const element = document.createElement("button");
  element.type = "button";
  element.className = "picker";
  element.setAttribute("aria-label", label);
  element.setAttribute("aria-haspopup", "dialog");
  element.setAttribute("aria-expanded", "false");
  const text = document.createElement("span");
  const arrow = document.createElement("span");
  arrow.className = "picker-arrow";
  arrow.innerHTML = Recap.arrow("down");
  element.append(text, arrow);
  let selected = Math.max(0, Math.min(selectedIndex, options.length - 1));
  const picker = {
    element,
    get value() {
      return options[selected]?.value;
    },
    get selectedIndex() {
      return selected;
    },
    onChange: null,
  };
  text.textContent = options[selected]?.label ?? "";
  element.disabled = options.length === 0;
  element.onclick = () => {
    if (document.querySelector("dialog[open]")) return;
    const dialog = document.createElement("dialog");
    dialog.className = "picker-dialog";
    dialog.setAttribute("aria-label", label);
    const heading = document.createElement("h2");
    heading.textContent = label;
    const close = document.createElement("button");
    close.className = "close";
    close.type = "button";
    close.setAttribute("aria-label", "关闭");
    close.textContent = "×";
    close.onclick = () => dialog.close();
    const list = document.createElement("div");
    list.className = "picker-options";
    const buttons = options.map((option, index) => {
      const button = document.createElement("button");
      button.type = "button";
      button.className = "picker-option";
      button.setAttribute("aria-pressed", index === selected);
      const name = document.createElement("span");
      name.textContent = option.label;
      const check = document.createElement("span");
      check.className = "picker-check";
      check.textContent = index === selected ? "✓" : "";
      check.setAttribute("aria-hidden", "true");
      button.append(name, check);
      button.onclick = () => {
        const changed = selected !== index;
        selected = index;
        text.textContent = option.label;
        dialog.close();
        if (changed) picker.onChange?.();
      };
      return button;
    });
    list.append(...buttons);
    dialog.append(close, heading, list);
    dialog.onclick = (event) => {
      if (event.target !== dialog) return;
      const bounds = dialog.getBoundingClientRect();
      if (
        event.clientX < bounds.left ||
        event.clientX > bounds.right ||
        event.clientY < bounds.top ||
        event.clientY > bounds.bottom
      )
        dialog.close();
    };
    dialog.onkeydown = (event) => {
      const index = buttons.indexOf(document.activeElement);
      const target = {
        ArrowDown: (index + 1) % buttons.length,
        ArrowUp: (index - 1 + buttons.length) % buttons.length,
        Home: 0,
        End: buttons.length - 1,
      }[event.key];
      if (target === undefined) return;
      event.preventDefault();
      buttons[target].focus();
    };
    dialog.onclose = () => {
      element.setAttribute("aria-expanded", "false");
      dialog.remove();
      if (element.isConnected) element.focus({ preventScroll: true });
    };
    document.body.append(dialog);
    element.setAttribute("aria-expanded", "true");
    dialog.showModal();
    buttons[selected]?.focus({ preventScroll: true });
    buttons[selected]?.scrollIntoView({ block: "nearest" });
  };
  return picker;
};
