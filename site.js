// Điều khiển menu di động, chuyển tab cài đặt và nút sao chép mã nguồn.
const menuButton = document.querySelector('[data-menu-toggle]');
const menu = document.getElementById('menu');
if (menuButton && menu) {
  menuButton.addEventListener('click', () => {
    const open = menuButton.getAttribute('aria-expanded') === 'true';
    menuButton.setAttribute('aria-expanded', String(!open));
    menuButton.setAttribute('aria-label', open ? 'Mở menu' : 'Đóng menu');
    menu.hidden = open;
  });
  menu.addEventListener('click', (event) => {
    if (event.target.closest('a')) {
      menu.hidden = true;
      menuButton.setAttribute('aria-expanded', 'false');
      menuButton.setAttribute('aria-label', 'Mở menu');
    }
  });
  document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && !menu.hidden) {
      menu.hidden = true;
      menuButton.setAttribute('aria-expanded', 'false');
      menuButton.focus();
    }
  });
}

for (const group of document.querySelectorAll('[data-tabs]')) {
  const tabs = [...group.querySelectorAll('[role="tab"]')];
  const select = (tab, focus) => {
    for (const t of tabs) {
      const selected = t === tab;
      t.setAttribute('aria-selected', String(selected));
      t.tabIndex = selected ? 0 : -1;
      const panel = document.getElementById(t.getAttribute('aria-controls'));
      if (panel) panel.hidden = !selected;
    }
    if (focus) tab.focus();
  };
  tabs.forEach((tab, i) => {
    tab.addEventListener('click', () => select(tab, false));
    tab.addEventListener('keydown', (event) => {
      const keys = { ArrowRight: i + 1, ArrowLeft: i - 1, Home: 0, End: tabs.length - 1 };
      if (event.key in keys) {
        event.preventDefault();
        select(tabs[(keys[event.key] + tabs.length) % tabs.length], true);
      }
    });
  });
}

for (const button of document.querySelectorAll('[data-copy]')) {
  button.addEventListener('click', async () => {
    const wrap = button.closest('.code-box') || button.parentElement.parentElement;
    const code = wrap ? wrap.querySelector('pre code') : null;
    if (!code) return;
    try {
      await navigator.clipboard.writeText(code.textContent);
      button.textContent = 'Đã chép';
      button.setAttribute('data-copied', '');
    } catch {
      button.textContent = 'Không chép được';
    }
    setTimeout(() => {
      button.textContent = 'Chép';
      button.removeAttribute('data-copied');
    }, 2000);
  });
}
