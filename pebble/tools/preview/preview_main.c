// Desktop harness for the preview renderer and the math check.
//   preview draw  W H HH MM SS SHOW_SECONDS   -> JSON drawing commands on stdout
//   preview state HH MM SS                    -> FaceState as JSON on stdout
#include <math.h>
#include <stdlib.h>
#include <string.h>
#include "pebble.h"
#include "../../src/c/face.h"

struct GContext { int unused; };

static void color(const char *what, GColor c) {
  printf("{\"op\":\"%s\",\"rgb\":[%d,%d,%d]}\n", what, c.r * 85, c.g * 85, c.b * 85);
}

int32_t sin_lookup(int32_t a) { return (int32_t)lround(sin(a * 2.0 * M_PI / TRIG_MAX_ANGLE) * TRIG_MAX_RATIO); }
int32_t cos_lookup(int32_t a) { return (int32_t)lround(cos(a * 2.0 * M_PI / TRIG_MAX_ANGLE) * TRIG_MAX_RATIO); }
GPoint grect_center_point(const GRect *r) { return GPoint(r->origin.x + r->size.w / 2, r->origin.y + r->size.h / 2); }
GFont fonts_get_system_font(const char *key) { return key; }

void graphics_context_set_antialiased(GContext *ctx, bool on) { printf("{\"op\":\"aa\",\"on\":%d}\n", on); }
void graphics_context_set_stroke_color(GContext *ctx, GColor c) { color("stroke", c); }
void graphics_context_set_fill_color(GContext *ctx, GColor c) { color("fill", c); }
void graphics_context_set_text_color(GContext *ctx, GColor c) { color("text_color", c); }
void graphics_context_set_stroke_width(GContext *ctx, uint8_t w) { printf("{\"op\":\"width\",\"w\":%d}\n", w); }
void graphics_fill_rect(GContext *ctx, GRect r, uint16_t radius, GCornerMask m) {
  printf("{\"op\":\"fill_rect\",\"r\":[%d,%d,%d,%d]}\n", r.origin.x, r.origin.y, r.size.w, r.size.h);
}
void graphics_draw_line(GContext *ctx, GPoint a, GPoint b) {
  printf("{\"op\":\"line\",\"a\":[%d,%d],\"b\":[%d,%d]}\n", a.x, a.y, b.x, b.y);
}
void graphics_draw_circle(GContext *ctx, GPoint c, uint16_t r) { printf("{\"op\":\"circle\",\"c\":[%d,%d],\"r\":%d}\n", c.x, c.y, r); }
void graphics_fill_circle(GContext *ctx, GPoint c, uint16_t r) { printf("{\"op\":\"disc\",\"c\":[%d,%d],\"r\":%d}\n", c.x, c.y, r); }
void graphics_draw_text(GContext *ctx, const char *text, GFont font, GRect b,
                        GTextOverflowMode o, GTextAlignment al, GTextAttributes at) {
  printf("{\"op\":\"text\",\"s\":\"%s\",\"font\":\"%s\",\"r\":[%d,%d,%d,%d]}\n",
         text, font, b.origin.x, b.origin.y, b.size.w, b.size.h);
}

int main(int argc, char **argv) {
  if (argc >= 8 && strcmp(argv[1], "draw") == 0) {
    struct tm t = {0};
    t.tm_hour = atoi(argv[4]); t.tm_min = atoi(argv[5]); t.tm_sec = atoi(argv[6]);
    struct GContext ctx;
    face_draw(&ctx, GRect(0, 0, atoi(argv[2]), atoi(argv[3])), &t, atoi(argv[7]) != 0);
    return 0;
  }
  if (argc >= 5 && strcmp(argv[1], "state") == 0) {
    struct tm t = {0};
    t.tm_hour = atoi(argv[2]); t.tm_min = atoi(argv[3]); t.tm_sec = atoi(argv[4]);
    FaceState s;
    face_state(&t, &s);
    printf("{\"hour\":%d,\"min\":%d,\"sec\":%d,\"dial\":%d,\"glow_gb\":%d,\"numerals\":[",
           s.hour_a, s.min_a, s.sec_a, s.dial_a, s.glow_gb);
    for (int i = 0; i < 12; i++) {
      printf("%s{\"angle\":%d,\"rgb\":[%d,%d,%d],\"tier\":%d}", i ? "," : "",
             s.numerals[i].angle, s.numerals[i].r, s.numerals[i].g, s.numerals[i].b, s.numerals[i].tier);
    }
    printf("]}\n");
    return 0;
  }
  fprintf(stderr, "usage: preview draw W H HH MM SS SHOW | preview state HH MM SS\n");
  return 2;
}
