# oss-audit: contrast and motion, every page

Measured 2026-12-31 at commit `216c3491a53e`, with `ariadne pages`.

**Passes.** 4 pages, 390 and 1280 px wide, light and dark.

| Figure | Value |
|---|---|
| Text checked for contrast | 2458 |
| Contrast failures | 0 |
| Text over pictures or gradients | 2: 2 pass against the pixels behind, 0 fail, 0 not readable by the tool |
| Things that move on load | 9 |
| Longest animation | 1390 ms |
| Longest transition | 420 ms |
| Endless loops | 0 |
| Left with reduced motion | 0 movements, 0 endless loops |

## Open findings

None.

## Contrast

Failing text of all text checked, by width and theme.

| Page | 390 light | 390 dark | 1280 light | 1280 dark |
|---|---|---|---|---|
| site/ | 0 of 190 | 0 of 190 | 0 of 200 | 0 of 200 |
| site/404.html | 0 of 20 | 0 of 20 | 0 of 24 | 0 of 24 |
| site/quickstart.html | 0 of 119 | 0 of 119 | 0 of 127 | 0 of 127 |
| site/report.html | 0 of 268 | 0 of 268 | 0 of 281 | 0 of 281 |

## Motion

| Page | Moves on load | On scroll or click | Longest transition | Endless loops | Layout shift | Left with reduced motion |
|---|---|---|---|---|---|---|
| site/ | `stamp` on `span.verdict.nogo`, 1390 ms; `flow-in` on `div.flow-col` ×7, 1260 ms; `ln-in` on `span.ln` ×10, 985 ms; `opacity` on `div.section-head.pre` ×17, 770 ms; 1 more | `stamp` on `span.verdict.nogo`, 1390 ms; `draw` on `path` ×3, 1280 ms; `ln-in` on `span.ln` ×10, 985 ms; `opacity` on `div.section-head` ×17, 770 ms; 1 more | 420 ms, `opacity` on `div.section-head` | none | 0.001 | nothing |
| site/404.html | `opacity` on `div.pre` ×2, 630 ms; `transform` on `div.pre` ×2, 630 ms | `opacity` on `div` ×2, 630 ms; `transform` on `div` ×2, 630 ms | 420 ms, `opacity` on `div.section-head` | none | 0.001 | nothing |
| site/quickstart.html | nothing | `opacity` on `div.callout` ×5, 770 ms; `transform` on `div.callout` ×5, 770 ms; `background-color` on `a` ×3, 120 ms; `border-bottom-color` on `a` ×3, 120 ms; 16 more | 420 ms, `opacity` on `div.callout` | none | 0 | nothing |
| site/report.html | `opacity` on `div.foot-brand.pre` ×4, 630 ms; `transform` on `div.foot-brand.pre` ×4, 630 ms | `opacity` on `div.foot-brand` ×4, 630 ms; `transform` on `div.foot-brand` ×4, 630 ms; `background-color` on `a` ×3, 120 ms; `border-bottom-color` on `a` ×3, 120 ms; 10 more | 420 ms, `opacity` on `div.foot-brand` | none | 0 | nothing |

## How it was measured

Each page was loaded in Chromium. Contrast is axe-core's WCAG 2 rule with reduced motion, after scrolling the whole page. Where axe can't decide, because a picture or gradient is behind the text, the tool compares the text colour with the pixels behind the letters. Motion was watched on every frame from the start of the load, then while scrolling, then for one second at rest. These are measurements, not an Ariadne score. The figures for every page are in `results.json`.
