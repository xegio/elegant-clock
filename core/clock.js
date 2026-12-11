// Elegant Clock: the shared clock math. Every version (web, Pebble, Garmin, and later
// iOS, macOS, PC, Apple Watch) must match this, checked against test-vectors.json.
// Taken from the web version's clockState(); see spec/elegant-clock-spec.md.
// Angles are degrees, 0 = 12 o'clock, clockwise.

export function norm(a) { return ((a % 360) + 360) % 360; }
export function angDist(a, b) { const d = Math.abs(a - b) % 360; return Math.min(d, 360 - d); }
const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));

// hours 0-23, minutes 0-59, seconds 0-59.999
export function clockState(hours, minutes, seconds) {
  const total = hours + minutes / 60 + seconds / 3600;   // hours since midnight

  const hourA = norm(15 * total);                         // red arm, +15 deg/h
  const minA = norm(15 * total + 6 * (minutes + seconds / 60));
  const secA = norm(15 * total + 6 * seconds);
  const dialA = norm(-15 * total);                        // dial turns the other way

  // Glow: 1.0 on the hour, fading to 0 one minute either side.
  let mf = (minutes + seconds / 60) % 60;
  if (mf > 30) mf = 60 - mf;
  const glow = mf <= 1 ? 1 - mf : 0;
  const glowGB = Math.trunc(255 - 185 * glow);            // hands: (255, glowGB, glowGB)

  const numerals = [];
  for (let n = 1; n <= 12; n++) {
    const angle = norm(n * 30 + dialA);
    const dist = angDist(angle, hourA);
    const base = Math.trunc(85 + 35 * Math.cos(dist * Math.PI / 180));
    const boost = dist <= 60 ? 135 * (1 - dist / 60) : 0;
    const drop = dist <= 60 ? 50 * (1 - dist / 60) : 0;
    numerals.push({
      n,
      angle,
      rgb: [clamp(Math.trunc(base + boost), 50, 255), clamp(Math.trunc(base - drop), 50, 255),
            clamp(Math.trunc(base - drop), 50, 255)],
      scale: Math.max(0.15, 1 - (dist / 180) * 0.85),    // font scale, 1 at the hour
    });
  }
  return { hourA, minA, secA, dialA, glowGB, numerals };
}
