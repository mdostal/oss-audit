/* oss-audit Pages site: motion. Loaded after site.js. Nothing here carries content: with this file removed, or
   with prefers-reduced-motion on, the page is complete and still. Each effect has one job:
   - theme wipe   the new theme spreads from the toggle (one control, one effect)
   - terminal     the sample run prints line by line, then the verdict stamps on (explains what happened)
   - replay       run that again, on request
   - reveal       sections below the fold ease in as they arrive
   - flow         the how-it-works diagram builds left to right
   The DOM is built with createElement/createElementNS only; no HTML strings are parsed. */
(() => {
  'use strict';
  const root = document.documentElement;
  const NS = 'http://www.w3.org/2000/svg';
  const reduce = matchMedia('(prefers-reduced-motion: reduce)');
  const $ = (s, c = document) => c.querySelector(s);
  const $$ = (s, c = document) => [...c.querySelectorAll(s)];
  const motionOK = () => !reduce.matches;

  /* ---------- theme wipe (View Transitions) ---------- */
  window.ossMotion = {
    themeWipe(apply, ev) {
      if (!motionOK() || !document.startViewTransition) return apply();
      const r = ev && ev.currentTarget ? ev.currentTarget.getBoundingClientRect() : null;
      const keyboard = !ev || ev.detail === 0;
      const x = keyboard || !r ? (r ? r.left + r.width / 2 : innerWidth - 40) : ev.clientX;
      const y = keyboard || !r ? (r ? r.top + r.height / 2 : 30) : ev.clientY;
      const radius = Math.hypot(Math.max(x, innerWidth - x), Math.max(y, innerHeight - y));
      const vt = document.startViewTransition(apply);
      vt.ready.then(() => {
        root.animate({ clipPath: [`circle(0px at ${x}px ${y}px)`, `circle(${radius}px at ${x}px ${y}px)`] },
          { duration: 520, easing: 'cubic-bezier(.2,.8,.2,1)', pseudoElement: '::view-transition-new(root)' });
      }).catch(() => {});
    },
  };

  /* ---------- sample terminal: stream lines, stamp the verdict ---------- */
  const preview = $('#preview');
  if (preview) {
    /* Wrap each output line in <span class="ln" style="--i:n"> by moving the existing nodes. */
    const wrapLines = (term) => {
      if (term.dataset.lines) return;
      const nodes = [...term.childNodes]; term.replaceChildren();
      let n = 0, line = null;
      const open = () => { line = document.createElement('span'); line.className = 'ln'; line.style.setProperty('--i', String(n)); term.append(line); n += 1; };
      open();
      nodes.forEach((node) => {
        if (node.nodeType !== 3) { line.append(node); return; }
        node.textContent.split('\n').forEach((piece, k) => {
          if (k > 0) { term.append(document.createTextNode('\n')); open(); }
          if (piece) line.append(document.createTextNode(piece));
        });
      });
      term.dataset.lines = String(n);
    };
    const play = (sample) => {
      if (!motionOK()) return;
      const term = $('.term', sample), verdict = $('.verdict', sample); if (!term) return;
      wrapLines(term);
      term.classList.remove('play'); void term.offsetWidth; term.classList.add('play');
      if (verdict) {
        verdict.classList.remove('stamp'); void verdict.offsetWidth;
        verdict.style.animationDelay = `${Number(term.dataset.lines) * 85 + 120}ms`;
        verdict.classList.add('stamp');
      }
    };
    const replayIcon = () => {
      const s = document.createElementNS(NS, 'svg'); s.setAttribute('viewBox', '0 0 24 24'); s.setAttribute('aria-hidden', 'true');
      const p = document.createElementNS(NS, 'path'); p.setAttribute('d', 'M4 12a8 8 0 108-8H8M8 4L5 7l3 3'); s.append(p); return s;
    };
    /* the hero card prints its own run once on load */
    const hc = $('.hero-card');
    if (hc) setTimeout(() => play(hc), 250);
    $$('.sample', preview).forEach((s) => {
      const head = $('.sample-head', s), verdict = $('.verdict', s);
      const tools = document.createElement('div'); tools.className = 'sample-tools';
      const btn = document.createElement('button'); btn.type = 'button'; btn.className = 'replay';
      const label = document.createElement('span'); label.textContent = 'Replay run';
      btn.append(replayIcon(), label);
      btn.addEventListener('click', () => play(s));
      head.append(tools); tools.append(btn, verdict);
    });
    let first = true;
    preview.addEventListener('oss:sample', (e) => {
      const s = e.detail.sample;
      if (!first) { s.classList.remove('enter'); void s.offsetWidth; s.classList.add('enter'); play(s); }
    });
    if ('IntersectionObserver' in window) {
      const io = new IntersectionObserver((en) => {
        if (en[0].isIntersecting) { io.disconnect(); first = false; play($('.sample:not([hidden])', preview)); }
      }, { threshold: 0.35 });
      io.observe(preview);
    } else first = false;
  }

  /* ---------- scroll reveal and the flow build ---------- */
  if ('IntersectionObserver' in window) {
    const vh = innerHeight;
    const rev = new IntersectionObserver((entries) => {
      entries.forEach((en) => { if (en.isIntersecting) { en.target.classList.remove('pre'); rev.unobserve(en.target); } });
    }, { rootMargin: '0px 0px -8% 0px', threshold: 0.08 });
    $$('.card, .steps > li, .section-head, .foot-grid > div, .callout').forEach((t) => {
      const idx = [...t.parentElement.children].indexOf(t);
      t.setAttribute('data-reveal', ''); t.style.setProperty('--i', String(Math.min(idx, 5)));
      if (t.getBoundingClientRect().top > vh) { t.classList.add('pre'); rev.observe(t); }
    });
    const flow = $('.flow');
    if (flow) {
      [...flow.children].forEach((c, i) => c.style.setProperty('--i', String(i)));
      const fo = new IntersectionObserver((en) => { if (en[0].isIntersecting) { flow.classList.add('is-in'); fo.disconnect(); } }, { threshold: 0.25 });
      fo.observe(flow);
    }
  } else { const f = $('.flow'); if (f) f.classList.add('is-in'); }
})();
