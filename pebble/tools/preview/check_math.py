"""Checks the Pebble watch face's integer math against the shared test vectors.

Usage: python3 check_math.py path/to/preview_binary path/to/core/test-vectors.json
Fails if any hand is more than 0.1 degree off, any numeral color more than 2 units off,
or the three hands do not meet the right numeral at the top of every hour.
"""
import json
import subprocess
import sys


def ang_dist(a, b):
    d = abs(a - b) % 360
    return min(d, 360 - d)


def to_deg(trig):
    return trig * 360 / 65536


def main(binary, vectors_path):
    with open(vectors_path) as f:
        vectors = json.load(f)
    worst = {'angle': 0.0, 'color': 0, 'glow': 0}
    failures = 0
    for v in vectors:
        h, m, s = v['t']
        out = json.loads(subprocess.check_output([binary, 'state', str(h), str(m), str(s)]))
        for mine, ref in ((out['hour'], v['hourA']), (out['min'], v['minA']),
                          (out['sec'], v['secA']), (out['dial'], v['dialA'])):
            worst['angle'] = max(worst['angle'], ang_dist(to_deg(mine), ref))
        worst['glow'] = max(worst['glow'], abs(out['glow_gb'] - v['glowGB']))
        for got, ref in zip(out['numerals'], v['numerals']):
            worst['angle'] = max(worst['angle'], ang_dist(to_deg(got['angle']), ref['angle']))
            worst['color'] = max(worst['color'], *(abs(a - b) for a, b in zip(got['rgb'], ref['rgb'])))
        if worst['angle'] > 0.1 or worst['color'] > 2 or worst['glow'] > 2:
            failures += 1
            if failures < 5:
                print('MISMATCH at %02d:%02d:%02d' % (h, m, s), worst)
    print('checked %d times; worst angle error %.4f deg, worst numeral color error %d, worst glow error %d'
          % (len(vectors), worst['angle'], worst['color'], worst['glow']))
    for h in range(24):
        out = json.loads(subprocess.check_output([binary, 'state', str(h), '0', '0']))
        numeral = 12 if h % 12 == 0 else h % 12
        spread = max(ang_dist(to_deg(out['hour']), to_deg(out[k])) for k in ('min', 'sec'))
        off = ang_dist(to_deg(out['hour']), to_deg(out['numerals'][numeral - 1]['angle']))
        if spread > 0.01 or off > 0.1:
            failures += 1
            print('no convergence at %02d:00:00 (hands spread %.3f, numeral off %.3f)' % (h, spread, off))
    print('convergence checked at all 24 hours')
    print('PASS' if failures == 0 else 'FAIL (%d)' % failures)
    return 0 if failures == 0 else 1


if __name__ == '__main__':
    sys.exit(main(sys.argv[1], sys.argv[2]))
