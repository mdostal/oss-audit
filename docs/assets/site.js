/* oss-audit Pages site: behaviour. No dependencies. Everything here is an enhancement: without JavaScript the
   page is a complete, readable document (both sample runs are shown stacked, every command is selectable).
   The DOM is built with createElement/createElementNS only; no HTML strings are parsed. */
(() => {
  'use strict';
  const root = document.documentElement;
  const NS = 'http://www.w3.org/2000/svg';
  const $ = (s, c = document) => c.querySelector(s);
  const $$ = (s, c = document) => [...c.querySelectorAll(s)];
  const el = (tag, cls, text) => { const e = document.createElement(tag); if (cls) e.className = cls; if (text != null) e.textContent = text; return e; };
  const svg = (paths, cls) => {
    const s = document.createElementNS(NS, 'svg'); s.setAttribute('viewBox', '0 0 24 24'); s.setAttribute('aria-hidden', 'true'); if (cls) s.setAttribute('class', cls);
    paths.forEach((d) => { const p = document.createElementNS(NS, 'path'); p.setAttribute('d', d); s.append(p); });
    return s;
  };
  const ICON = {
    copy: ['M9 9h9a2 2 0 012 2v9a2 2 0 01-2 2H9a2 2 0 01-2-2v-9a2 2 0 012-2z', 'M5 15V6a2 2 0 012-2h9'],
    tick: ['M5 12.5l4.5 4.5L19 7.5'],
    cross: ['M6 6l12 12M18 6L6 18'],
    chev: ['M6 9l6 6 6-6'],
  };

  /* ---------- theme ---------- */
  const KEY = 'oss-audit-theme';
  const lightMQ = matchMedia('(prefers-color-scheme: light)');
  const toggle = $('.theme-toggle');
  const theme = () => root.dataset.theme || (lightMQ.matches ? 'light' : 'dark');
  const paintToggle = () => { if (!toggle) return; const t = theme(); toggle.dataset.theme = t; toggle.setAttribute('aria-label', t === 'dark' ? 'Switch to light theme' : 'Switch to dark theme'); };
  const applyTheme = (t) => { root.dataset.theme = t; try { localStorage.setItem(KEY, t); } catch (e) { /* private mode */ } paintToggle(); };
  if (toggle) {
    toggle.hidden = false; paintToggle();
    toggle.addEventListener('click', (ev) => {
      const next = theme() === 'dark' ? 'light' : 'dark';
      const run = () => applyTheme(next);
      if (window.ossMotion && window.ossMotion.themeWipe) window.ossMotion.themeWipe(run, ev); else run();
    });
    lightMQ.addEventListener('change', paintToggle);
  }

  /* ---------- mobile menu ---------- */
  const menuBtn = $('.menu-btn'), nav = $('#site-nav');
  if (menuBtn && nav) {
    menuBtn.hidden = false;
    const set = (open) => { nav.classList.toggle('open', open); menuBtn.setAttribute('aria-expanded', String(open)); };
    menuBtn.addEventListener('click', () => set(!nav.classList.contains('open')));
    nav.addEventListener('click', (e) => { if (e.target.closest('a')) set(false); });
    document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && nav.classList.contains('open')) { set(false); menuBtn.focus(); } });
    matchMedia('(min-width: 721px)').addEventListener('change', (e) => { if (e.matches) set(false); });
  }

  /* ---------- copy buttons ---------- */
  const live = el('div', 'visually-hidden'); live.setAttribute('role', 'status'); document.body.append(live);
  async function writeClipboard(text) {
    try { await navigator.clipboard.writeText(text); return true; } catch (e) {
      const ta = el('textarea'); ta.value = text; ta.style.cssText = 'position:fixed;opacity:0'; document.body.append(ta); ta.select();
      let ok = false; try { ok = document.execCommand('copy'); } catch (e2) { ok = false; } ta.remove(); return ok;
    }
  }
  const setCopyFace = (btn, icon, label) => { btn.replaceChildren(svg(ICON[icon]), el('span', null, label)); };
  $$('.cmd, .code').forEach((box) => {
    const pre = $('pre', box); if (!pre) return;
    box.classList.add('has-copy');
    const btn = el('button', 'copy'); btn.type = 'button'; btn.setAttribute('aria-label', 'Copy command'); setCopyFace(btn, 'copy', 'Copy');
    btn.addEventListener('click', async () => {
      const clone = pre.cloneNode(true); $$('.p', clone).forEach((n) => n.remove());
      const text = clone.textContent.replace(/^[ \t]+/gm, '').trim() + '\n';
      const ok = await writeClipboard(text);
      btn.classList.toggle('done', ok); setCopyFace(btn, ok ? 'tick' : 'copy', ok ? 'Copied' : 'Press Ctrl+C');
      live.textContent = ok ? 'Copied to clipboard' : 'Copy failed. Select the text and press Ctrl+C.';
      setTimeout(() => { btn.classList.remove('done'); setCopyFace(btn, 'copy', 'Copy'); live.textContent = ''; }, 1800);
    });
    box.append(btn);
  });

  /* ---------- sample preview: tabs + disclosures ---------- */
  const preview = $('#preview');
  if (preview) {
    const samples = $$('.sample', preview);
    samples.forEach((s) => {
      const dims = $$('.dim', s); if (!dims.length) return;
      const wrap = el('div', 'dims'); dims[0].before(wrap);
      dims.forEach((d, i) => {
        wrap.append(d);
        const h = $('h4', d), body = el('div', 'dim-body'), inner = el('div'), id = `${s.id}-${(h.textContent.trim().match(/[A-Za-z]+/) || ['dim'])[0].toLowerCase()}`;
        while (h.nextSibling) inner.append(h.nextSibling);
        body.append(inner); body.id = id; d.append(body);
        const btn = el('button', 'dim-toggle'); btn.type = 'button'; btn.setAttribute('aria-controls', id);
        const lab = el('span', 'lab'); const first = h.firstChild;
        if (first && first.nodeType === 3) { lab.append(el('span', null, first.textContent.trim())); first.remove(); }
        while (h.firstChild) lab.append(h.firstChild);
        btn.append(lab, svg(ICON.chev, 'chev')); h.append(btn);
        const set = (open) => { btn.setAttribute('aria-expanded', String(open)); body.classList.toggle('open', open); body.inert = !open; };
        set(s.dataset.verdict === 'NO-GO' && i === 0);
        btn.addEventListener('click', () => {
          const open = btn.getAttribute('aria-expanded') !== 'true'; set(open); syncAll();
          if (open && history.replaceState) history.replaceState(null, '', '#' + id);
        });
        s._sets = (s._sets || []); s._sets.push({ btn, set, id });
      });
      /* one control to open or close every dimension of this run */
      const all = el('button', 'btn expand-all'); all.type = 'button';
      const syncAll = () => { const open = s._sets.every((x) => x.btn.getAttribute('aria-expanded') === 'true'); all.textContent = open ? 'Collapse all' : 'Expand all'; all.dataset.open = String(open); };
      all.addEventListener('click', () => { const to = all.dataset.open !== 'true'; s._sets.forEach((x) => x.set(to)); syncAll(); });
      wrap.prepend(all); syncAll();
    });
    const bar = el('div', 'seg'); bar.setAttribute('role', 'tablist'); bar.setAttribute('aria-label', 'Choose a sample run');
    const tabs = samples.map((s) => {
      const b = el('button'); b.type = 'button'; b.id = `tab-${s.id}`; b.setAttribute('role', 'tab'); b.setAttribute('aria-controls', s.id);
      b.append(svg(s.dataset.verdict === 'GO' ? ICON.tick : ICON.cross), el('span', null, s.dataset.short), el('span', 'tag', s.dataset.verdict));
      s.setAttribute('role', 'tabpanel'); s.setAttribute('aria-labelledby', b.id);
      bar.append(b); return b;
    });
    preview.prepend(bar);
    const select = (i, focus) => {
      samples.forEach((s, j) => { s.hidden = j !== i; tabs[j].setAttribute('aria-selected', String(j === i)); tabs[j].tabIndex = j === i ? 0 : -1; });
      if (focus) tabs[i].focus();
      if (history.replaceState && (focus || location.hash.startsWith('#sample-'))) history.replaceState(null, '', '#' + samples[i].id);
      preview.dispatchEvent(new CustomEvent('oss:sample', { detail: { sample: samples[i] } }));
    };
    tabs.forEach((b, i) => {
      b.addEventListener('click', () => select(i));
      b.addEventListener('keydown', (e) => {
        const k = { ArrowRight: 1, ArrowLeft: -1 }[e.key];
        if (k) { e.preventDefault(); select((i + k + tabs.length) % tabs.length, true); }
        else if (e.key === 'Home') { e.preventDefault(); select(0, true); }
        else if (e.key === 'End') { e.preventDefault(); select(tabs.length - 1, true); }
      });
    });
    /* #sample-go opens that tab; #sample-nogo-secrets also opens that disclosure */
    const fromHash = (h = location.hash.slice(1)) => {
      if (!h) return;
      const i = samples.findIndex((x) => h === x.id || h.startsWith(x.id + '-'));
      if (i < 0) return;
      select(i);
      const d = (samples[i]._sets || []).find((x) => x.id === h);
      if (d) { d.set(true); d.btn.scrollIntoView({ block: 'center' }); }
    };
    const first = location.hash.slice(1);
    select(0); fromHash(first);
    addEventListener('hashchange', () => fromHash());
  }

  /* ---------- table of contents: mark the section being read ---------- */
  const toc = $('.toc');
  if (toc && 'IntersectionObserver' in window) {
    const links = new Map($$('a[href^="#"]', toc).map((a) => [a.getAttribute('href').slice(1), a]));
    const io = new IntersectionObserver((entries) => {
      entries.forEach((en) => {
        if (!en.isIntersecting) return;
        links.forEach((a) => a.removeAttribute('aria-current'));
        const a = links.get(en.target.id); if (a) a.setAttribute('aria-current', 'location');
      });
    }, { rootMargin: '-90px 0px -70% 0px' });
    $$('main h2[id]').forEach((h) => io.observe(h));
  }
})();
