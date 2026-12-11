// Elegant Clock watch face: window, timers and the seconds policy.
//
// Battery: redrawing every second is the most expensive thing a watch face does, so the
// second hand is shown only when it matters:
//   * the convergence window, hh:59:00 through hh:00:59, when the hands glow and meet
//   * for SECONDS_BURST_MS after a wrist flick (accelerometer tap)
// The rest of the time the face redraws once a minute and the second hand is hidden.
// Build with ELEGANT_ALWAYS_SECONDS=1 (see wscript) to show seconds all the time.
#include <pebble.h>
#include "face.h"

#ifndef ELEGANT_ALWAYS_SECONDS
#define ELEGANT_ALWAYS_SECONDS 0
#endif

#define SECONDS_BURST_MS 30000

static Window *s_window;
static Layer *s_face_layer;
static struct tm s_now;
static TimeUnits s_units;
static bool s_burst;
static AppTimer *s_burst_timer;

#ifdef ELEGANT_DEMO_START
// Demo build for screenshots: start at a fixed time of day, then run in real time
// (or hold still, with ELEGANT_DEMO_FREEZE).
static time_t s_demo_base;
#endif

static void prv_read_time(void) {
  time_t now = time(NULL);
#ifdef ELEGANT_DEMO_START
#ifdef ELEGANT_DEMO_FREEZE
  (void)now;
  int32_t sod = ELEGANT_DEMO_START;
#else
  int32_t sod = (ELEGANT_DEMO_START + (int32_t)(now - s_demo_base)) % 86400;
#endif
  s_now.tm_hour = sod / 3600;
  s_now.tm_min = (sod / 60) % 60;
  s_now.tm_sec = sod % 60;
#else
  s_now = *localtime(&now);
#endif
}

static bool prv_want_seconds(void) {
  if (ELEGANT_ALWAYS_SECONDS || s_burst) {
    return true;
  }
  return s_now.tm_min == 59 || s_now.tm_min == 0;
}

static void prv_tick(struct tm *tick_time, TimeUnits units_changed);

static void prv_refresh(void) {
  prv_read_time();
  TimeUnits want = prv_want_seconds() ? SECOND_UNIT : MINUTE_UNIT;
  if (want != s_units) {
    s_units = want;
    tick_timer_service_subscribe(want, prv_tick);
  }
  layer_mark_dirty(s_face_layer);
}

static void prv_tick(struct tm *tick_time, TimeUnits units_changed) {
  prv_refresh();
}

static void prv_burst_end(void *context) {
  s_burst_timer = NULL;
  s_burst = false;
  prv_refresh();
}

static void prv_tap(AccelAxisType axis, int32_t direction) {
  s_burst = true;
  if (s_burst_timer) {
    app_timer_reschedule(s_burst_timer, SECONDS_BURST_MS);
  } else {
    s_burst_timer = app_timer_register(SECONDS_BURST_MS, prv_burst_end, NULL);
  }
  prv_refresh();
}

// Unused on aplite, where the unobstructed-area service does nothing.
__attribute__((unused)) static void prv_unobstructed_change(AnimationProgress progress, void *context) {
  layer_mark_dirty(s_face_layer);
}

static void prv_update_proc(Layer *layer, GContext *ctx) {
  face_draw(ctx, layer_get_unobstructed_bounds(layer), &s_now, prv_want_seconds());
}

static void prv_window_load(Window *window) {
  Layer *root = window_get_root_layer(window);
  s_face_layer = layer_create(layer_get_bounds(root));
  layer_set_update_proc(s_face_layer, prv_update_proc);
  layer_add_child(root, s_face_layer);
}

static void prv_window_unload(Window *window) {
  layer_destroy(s_face_layer);
  face_deinit();
}

static void prv_init(void) {
#ifdef ELEGANT_DEMO_START
  s_demo_base = time(NULL);
#endif
  s_window = window_create();
  window_set_background_color(s_window, GColorBlack);
  window_set_window_handlers(s_window, (WindowHandlers) {
    .load = prv_window_load,
    .unload = prv_window_unload,
  });
  window_stack_push(s_window, true);

  s_units = 0;   // forces the first subscribe in prv_refresh
  prv_refresh();

  accel_tap_service_subscribe(prv_tap);
  unobstructed_area_service_subscribe((UnobstructedAreaHandlers) {
    .change = prv_unobstructed_change,
  }, NULL);
}

static void prv_deinit(void) {
  unobstructed_area_service_unsubscribe();
  accel_tap_service_unsubscribe();
  tick_timer_service_unsubscribe();
  if (s_burst_timer) {
    app_timer_cancel(s_burst_timer);
  }
  window_destroy(s_window);
}

int main(void) {
  prv_init();
  app_event_loop();
  prv_deinit();
}
