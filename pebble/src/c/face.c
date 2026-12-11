// Elegant Clock (24-Hour Convergence Clock) for Pebble.
// The math follows elegant-clock-spec.md and the web version: hour hand +15 deg/h,
// dial -15 deg/h, so all three hands land on the current hour's numeral at hh:00:00.
#include "face.h"

#define FULL TRIG_MAX_ANGLE              // 360 degrees
#define HALF (TRIG_MAX_ANGLE / 2)        // 180 degrees
#define DEG(d) ((int32_t)(d) * TRIG_MAX_ANGLE / 360)

static int32_t prv_norm(int32_t a) {
  a %= FULL;
  return a < 0 ? a + FULL : a;
}

// Shortest angular distance between two angles, 0..HALF.
static int32_t prv_dist(int32_t a, int32_t b) {
  int32_t d = prv_norm(a - b);
  return d > HALF ? FULL - d : d;
}

static int32_t prv_clamp(int32_t v, int32_t lo, int32_t hi) {
  return v < lo ? lo : (v > hi ? hi : v);
}

void face_state(const struct tm *t, FaceState *s) {
  const int32_t sec_of_day = t->tm_hour * 3600 + t->tm_min * 60 + t->tm_sec;
  const int32_t sec_of_hour = t->tm_min * 60 + t->tm_sec;

  // 15 deg per hour = one lap per 86400 s. FULL/86400 = 512/675 keeps this in 32 bits.
  s->hour_a = prv_norm(sec_of_day * 512 / 675);
  // Minute hand gains 360 deg per hour on the hour hand: FULL/3600 = 4096/225.
  s->min_a = prv_norm(s->hour_a + sec_of_hour * 4096 / 225);
  // Second hand gains 360 deg per minute on the hour hand: FULL/60 = 16384/15.
  s->sec_a = prv_norm(s->hour_a + t->tm_sec * 16384 / 15);
  s->dial_a = prv_norm(-s->hour_a);

  // Glow: full red on the hour, linear fade to white one minute either side.
  int32_t from_hour = sec_of_hour > 1800 ? 3600 - sec_of_hour : sec_of_hour;
  int32_t glow256 = from_hour <= 60 ? (60 - from_hour) * 256 / 60 : 0;
  s->glow_gb = (uint8_t)(255 - 185 * glow256 / 256);

  for (int n = 1; n <= 12; n++) {
    NumeralState *m = &s->numerals[n - 1];
    m->angle = prv_norm(DEG(30 * n) + s->dial_a);
    const int32_t d = prv_dist(m->angle, s->hour_a);

    // base = 85 + 35 cos(d): 120 under the hour hand, 50 opposite.
    int32_t base = 85 + 35 * cos_lookup(d) / TRIG_MAX_RATIO;
    int32_t red = base, gb = base;
    if (d <= DEG(60)) {
      int32_t f256 = (DEG(60) - d) * 256 / DEG(60);   // 1 at the hand, 0 at 60 deg
      red += 135 * f256 / 256;
      gb -= 50 * f256 / 256;
    }
    m->r = (uint8_t)prv_clamp(red, 50, 255);
    m->g = m->b = (uint8_t)prv_clamp(gb, 50, 255);

    // Spec: font scale = max(0.15, 1 - 0.85 d/180). Pebble has a few fixed font
    // sizes, so the scale picks one of three.
    int32_t scale1000 = 1000 - 850 * d / HALF;
    m->tier = scale1000 >= 900 ? NUM_LARGE : (scale1000 >= 600 ? NUM_MEDIUM : NUM_SMALL);
  }
}

// ---------------------------------------------------------------------------
// Drawing

static GPoint prv_polar(GPoint c, int32_t angle, int32_t r) {
  // 0 = 12 o'clock, clockwise. Round to the nearest pixel.
  int32_t x = sin_lookup(angle) * r;
  int32_t y = -cos_lookup(angle) * r;
  x = (x >= 0 ? x + TRIG_MAX_RATIO / 2 : x - TRIG_MAX_RATIO / 2) / TRIG_MAX_RATIO;
  y = (y >= 0 ? y + TRIG_MAX_RATIO / 2 : y - TRIG_MAX_RATIO / 2) / TRIG_MAX_RATIO;
  return GPoint(c.x + x, c.y + y);
}

// Pebble color has two bits per channel (0, 85, 170, 255). Round to the nearest level,
// so the spec's dim grays stay visible instead of truncating to black.
static GColor prv_color(int r, int g, int b) {
#ifdef PBL_COLOR
  #define Q(v) ((((v) + 42) / 85) * 85)
  return GColorFromRGB(Q(r), Q(g), Q(b));
  #undef Q
#else
  (void)r; (void)g; (void)b;
  return GColorWhite;
#endif
}

static void prv_line(GContext *ctx, GPoint c, int32_t angle, int32_t len, int width, GColor color) {
  graphics_context_set_stroke_color(ctx, color);
  graphics_context_set_stroke_width(ctx, width);
  graphics_draw_line(ctx, c, prv_polar(c, angle, len));
}

// A long arm plus a short tail (15% of its length).
static void prv_pointer(GContext *ctx, GPoint c, int32_t angle, int32_t len, int width, GColor color) {
  graphics_context_set_stroke_color(ctx, color);
  graphics_context_set_stroke_width(ctx, width);
  graphics_draw_line(ctx, prv_polar(c, angle + HALF, len * 15 / 100), prv_polar(c, angle, len));
}

static const char *const NUMERAL_TEXT[12] = {
  "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12"
};

typedef struct {
  const char *key;
  int size;        // nominal font height in px
} FontDef;

void face_draw(GContext *ctx, GRect bounds, const struct tm *t, bool show_seconds) {
  FaceState s;
  face_state(t, &s);

  const GPoint c = grect_center_point(&bounds);
  const int32_t short_side = bounds.size.w < bounds.size.h ? bounds.size.w : bounds.size.h;
  const int32_t R = short_side / 2 - 2;
  const bool big = R >= 95;               // emery and gabbro

#ifdef PBL_COLOR
  graphics_context_set_antialiased(ctx, true);
#endif

  graphics_context_set_fill_color(ctx, GColorBlack);
  graphics_fill_rect(ctx, bounds, 0, GCornerNone);

  // Rim and the twelve hour dots, which ride the rotating dial. On black-and-white
  // screens the rim would be full white, so it is left out there.
#ifdef PBL_COLOR
  graphics_context_set_stroke_color(ctx, prv_color(68, 68, 68));
  graphics_context_set_stroke_width(ctx, 1);
  graphics_draw_circle(ctx, c, R);
#endif

  graphics_context_set_fill_color(ctx, prv_color(102, 102, 102));
  for (int i = 0; i < 12; i++) {
    graphics_fill_circle(ctx, prv_polar(c, s.dial_a + DEG(30 * i), R * 95 / 100), big ? 2 : 1);
  }

  // Numerals at 85% of the radius, colored and sized by distance from the hour hand.
  static const FontDef fonts_big[3] = {
    { FONT_KEY_GOTHIC_18_BOLD, 18 }, { FONT_KEY_GOTHIC_24_BOLD, 24 }, { FONT_KEY_GOTHIC_28_BOLD, 28 }
  };
  static const FontDef fonts_small[3] = {
    { FONT_KEY_GOTHIC_14_BOLD, 14 }, { FONT_KEY_GOTHIC_18_BOLD, 18 }, { FONT_KEY_GOTHIC_24_BOLD, 24 }
  };
  const FontDef *fonts = big ? fonts_big : fonts_small;
  const int32_t num_r = R * 85 / 100;

  for (int n = 1; n <= 12; n++) {
    const NumeralState *m = &s.numerals[n - 1];
    const FontDef *f = &fonts[m->tier];

    GPoint p = prv_polar(c, m->angle, num_r);
    // Gothic digits sit about 5/8 of the font height below the top of the text box.
    GRect box = GRect(p.x - 20, p.y - f->size * 5 / 8, 40, f->size + 4);
    graphics_context_set_text_color(ctx, prv_color(m->r, m->g, m->b));
    graphics_draw_text(ctx, NUMERAL_TEXT[n - 1], fonts_get_system_font(f->key), box,
                       GTextOverflowModeWordWrap, GTextAlignmentCenter, NULL);
  }

  // Hands, back to front. The glow color turns white hands red near the hour.
  const GColor hand = prv_color(255, s.glow_gb, s.glow_gb);
  const GColor hour_red = PBL_IF_COLOR_ELSE(GColorRed, GColorWhite);

  if (show_seconds) {
    prv_pointer(ctx, c, s.sec_a, R * 90 / 100, 1, hand);
  }
  prv_pointer(ctx, c, s.min_a, R * 75 / 100, 3, hand);
  prv_line(ctx, c, s.hour_a, R * 55 / 100, big ? 7 : 5, hour_red);
  for (int k = 1; k <= 3; k++) {
    prv_line(ctx, c, s.hour_a + DEG(90 * k), R * 90 / 100, 1, hand);
  }

  // Center cap: red with a white outline.
  const int cap = big ? 4 : 3;
  graphics_context_set_fill_color(ctx, hour_red);
  graphics_fill_circle(ctx, c, cap);
  graphics_context_set_stroke_color(ctx, GColorWhite);
  graphics_context_set_stroke_width(ctx, 1);
  graphics_draw_circle(ctx, c, cap);
}
