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

// Offset from c by r along angle and w sideways (positive w = clockwise side).
static GPoint prv_at(GPoint c, int32_t angle, int32_t r, int32_t w) {
  int32_t x = sin_lookup(angle) * r + sin_lookup(angle + DEG(90)) * w;
  int32_t y = -cos_lookup(angle) * r - cos_lookup(angle + DEG(90)) * w;
  x = (x >= 0 ? x + TRIG_MAX_RATIO / 2 : x - TRIG_MAX_RATIO / 2) / TRIG_MAX_RATIO;
  y = (y >= 0 ? y + TRIG_MAX_RATIO / 2 : y - TRIG_MAX_RATIO / 2) / TRIG_MAX_RATIO;
  return GPoint(c.x + x, c.y + y);
}

static void prv_poly(GContext *ctx, GPoint *pts, uint32_t n, GColor color) {
  GPathInfo info = { .num_points = n, .points = pts };
  GPath *path = gpath_create(&info);
  if (!path) {
    return;
  }
  graphics_context_set_fill_color(ctx, color);
  gpath_draw_filled(ctx, path);
  gpath_destroy(path);
}

// A faceted blade: pointed tip at len, widest (half-width w) at `shoulder` px from the
// center, a short point at tail px behind the center. The counterclockwise facet is lit,
// the clockwise facet is in shade, which reads as a ridge down the middle of the hand.
static void prv_blade(GContext *ctx, GPoint c, int32_t a, int32_t len, int32_t tail,
                      int32_t shoulder, int32_t w, GColor lit, GColor shade) {
  GPoint tip = prv_at(c, a, len, 0);
  GPoint back = prv_at(c, a, -tail, 0);
  GPoint left[3] = { back, prv_at(c, a, shoulder, -w), tip };
  GPoint right[3] = { back, prv_at(c, a, shoulder, w), tip };
  prv_poly(ctx, left, 3, lit);
  prv_poly(ctx, right, 3, shade);
}

static void prv_line(GContext *ctx, GPoint a, GPoint b, int width, GColor color) {
  graphics_context_set_stroke_color(ctx, color);
  graphics_context_set_stroke_width(ctx, width);
  graphics_draw_line(ctx, a, b);
}

// ---------------------------------------------------------------------------
// Fonts: Inter SemiBold digits, three sizes per screen class (see package.json).

static const char *const NUMERAL_TEXT[12] = {
  "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12"
};

typedef struct {
  uint32_t resource;
  int size;          // px
  GFont font;
} NumFont;

static NumFont s_big[3] = {
  { RESOURCE_ID_NUM_18, 18, NULL }, { RESOURCE_ID_NUM_22, 22, NULL }, { RESOURCE_ID_NUM_30, 30, NULL }
};
static NumFont s_small[3] = {
  { RESOURCE_ID_NUM_14, 14, NULL }, { RESOURCE_ID_NUM_17, 17, NULL }, { RESOURCE_ID_NUM_22, 22, NULL }
};

static GFont prv_font(NumFont *f) {
  if (!f->font) {
    f->font = fonts_load_custom_font(resource_get_handle(f->resource));
  }
  return f->font;
}

void face_deinit(void) {
  for (int i = 0; i < 3; i++) {
    if (s_big[i].font) { fonts_unload_custom_font(s_big[i].font); s_big[i].font = NULL; }
    if (s_small[i].font) { fonts_unload_custom_font(s_small[i].font); s_small[i].font = NULL; }
  }
}

// Text box for a numeral centered on p. Digits are centered about 0.6 of the font size
// below the top of the box (checked against emulator screenshots).
static GRect prv_num_box(GPoint p, int size) {
  return GRect(p.x - 24, p.y - size * 6 / 10, 48, size + 6);
}

// ---------------------------------------------------------------------------

void face_draw(GContext *ctx, GRect bounds, const struct tm *t, bool show_seconds) {
  FaceState s;
  face_state(t, &s);

  const GPoint c = grect_center_point(&bounds);
  const int32_t short_side = bounds.size.w < bounds.size.h ? bounds.size.w : bounds.size.h;
  const int32_t R = short_side / 2 - 2;
  const bool big = R >= 95;               // emery and gabbro
  const int32_t glow256 = (255 - s.glow_gb) * 256 / 185;   // 0 = no glow, 256 = full red

#ifdef PBL_COLOR
  graphics_context_set_antialiased(ctx, true);
#endif

  graphics_context_set_fill_color(ctx, GColorBlack);
  graphics_fill_rect(ctx, bounds, 0, GCornerNone);

  // Bezel: a fine ring just outside the dots. On black-and-white screens it is left out.
#ifdef PBL_COLOR
  graphics_context_set_stroke_color(ctx, GColorDarkGray);
  graphics_context_set_stroke_width(ctx, 1);
  graphics_draw_circle(ctx, c, R);
#endif

  // Hour markers ride the rotating dial: short radial bars, with the one at the
  // current hour's numeral picking up the spotlight color.
  for (int i = 0; i < 12; i++) {
    const int32_t a = s.dial_a + DEG(30 * i);
    const NumeralState *m = &s.numerals[(i + 11) % 12];   // marker i sits on numeral i (12 at i = 0)
    GColor col = m->tier == NUM_LARGE ? prv_color(m->r, m->g, m->b)
                                      : PBL_IF_COLOR_ELSE(GColorLightGray, GColorWhite);
    prv_line(ctx, prv_at(c, a, R * 93 / 100, 0), prv_at(c, a, R * 97 / 100, 0), big ? 3 : 2, col);
  }

  // Numerals at 85% of the radius, colored and sized by distance from the hour hand.
  // The hour's own numeral gets a dark red halo, like a soft glow.
  NumFont *fonts = big ? s_big : s_small;
  const int32_t num_r = R * 82 / 100;
  for (int n = 1; n <= 12; n++) {
    const NumeralState *m = &s.numerals[n - 1];
    NumFont *f = &fonts[m->tier];
    GFont font = prv_font(f);
    GPoint p = prv_at(c, m->angle, num_r, 0);
#ifdef PBL_COLOR
    if (m->tier == NUM_LARGE) {
      graphics_context_set_text_color(ctx, GColorBulgarianRose);
      static const int8_t off[8][2] = { {-1,-1}, {0,-1}, {1,-1}, {-1,0}, {1,0}, {-1,1}, {0,1}, {1,1} };
      for (int k = 0; k < 8; k++) {
        GPoint q = GPoint(p.x + off[k][0], p.y + off[k][1]);
        graphics_draw_text(ctx, NUMERAL_TEXT[n - 1], font, prv_num_box(q, f->size),
                           GTextOverflowModeWordWrap, GTextAlignmentCenter, NULL);
      }
    }
#endif
    graphics_context_set_text_color(ctx, prv_color(m->r, m->g, m->b));
    graphics_draw_text(ctx, NUMERAL_TEXT[n - 1], font, prv_num_box(p, f->size),
                       GTextOverflowModeWordWrap, GTextAlignmentCenter, NULL);
  }

  // Colors. Hands are white with a light-gray shaded facet; the quarter arms are a
  // quieter gray so the minute hand leads. Near the hour everything warms to red.
  const int gb = s.glow_gb;
  const GColor hand_lit = prv_color(255, gb, gb);
  const GColor hand_shade = prv_color(170 + 85 * glow256 / 256, gb * 2 / 3, gb * 2 / 3);
  const GColor arm = prv_color(170 + 85 * glow256 / 256, 170 - 100 * glow256 / 256,
                               170 - 100 * glow256 / 256);
  const GColor red = PBL_IF_COLOR_ELSE(GColorRed, GColorWhite);
  const GColor red_shade = PBL_IF_COLOR_ELSE(GColorDarkCandyAppleRed, GColorWhite);

  // Quarter arms (the hour hand's cross): thin, stopping short of the numerals.
  for (int k = 1; k <= 3; k++) {
    const int32_t a = s.hour_a + DEG(90 * k);
    prv_line(ctx, prv_at(c, a, big ? 9 : 7, 0), prv_at(c, a, R * 72 / 100, 0), 1, arm);
  }

  // Hour arm: a broad red blade, lit and shaded.
  prv_blade(ctx, c, s.hour_a, R * 58 / 100, big ? 6 : 4, R * 12 / 100, big ? 6 : 4, red, red_shade);

  // Minute hand: a long slim blade with a short counterweight.
  prv_blade(ctx, c, s.min_a, R * 78 / 100, R * 14 / 100, R * 10 / 100, big ? 4 : 3, hand_lit, hand_shade);

  // Second hand: a hairline with a round counterweight.
  if (show_seconds) {
    prv_line(ctx, prv_at(c, s.sec_a, -R * 18 / 100, 0), prv_at(c, s.sec_a, R * 90 / 100, 0), 1, hand_lit);
    graphics_context_set_fill_color(ctx, hand_lit);
    graphics_fill_circle(ctx, prv_at(c, s.sec_a, -R * 14 / 100, 0), big ? 3 : 2);
  }

  // Center jewel: dark red ring, red disc, white pinpoint.
  const int cap = big ? 6 : 5;
  graphics_context_set_fill_color(ctx, red_shade);
  graphics_fill_circle(ctx, c, cap);
  graphics_context_set_fill_color(ctx, red);
  graphics_fill_circle(ctx, c, cap - 2);
  graphics_context_set_fill_color(ctx, PBL_IF_COLOR_ELSE(GColorWhite, GColorBlack));
  graphics_fill_circle(ctx, c, 1);
}
