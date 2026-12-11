// Writes core/test-vectors.json: clockState() at every minute of the day plus every
// second from hh:59:00 to hh:00:59. Run: node core/make-vectors.mjs
import { writeFileSync } from 'node:fs';
import { clockState } from './clock.js';

const times = [];
for (let h = 0; h < 24; h++) for (let m = 0; m < 60; m++) times.push([h, m, 0]);
for (let h = 0; h < 24; h++) for (let s = 0; s < 60; s++) { times.push([h, 59, s]); times.push([h, 0, s]); }

const r = (v) => Math.round(v * 10000) / 10000;
const vectors = times.map(([h, m, s]) => {
  const c = clockState(h, m, s);
  return {
    t: [h, m, s], hourA: r(c.hourA), minA: r(c.minA), secA: r(c.secA), dialA: r(c.dialA), glowGB: c.glowGB,
    numerals: c.numerals.map((x) => ({ angle: r(x.angle), rgb: x.rgb, scale: r(x.scale) })),
  };
});
writeFileSync(new URL('./test-vectors.json', import.meta.url), JSON.stringify(vectors) + '\n');
console.log(`wrote ${vectors.length} vectors`);
