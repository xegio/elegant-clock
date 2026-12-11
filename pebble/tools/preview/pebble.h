// Stand-in for the Pebble SDK header, just enough to compile src/c/face.c on a desktop.
// Every drawing call is written to stdout as one JSON line; render.py turns those into
// a PNG. This is a preview, not the real emulator: fonts and anti-aliasing are close
// approximations. Constants match the Pebble SDK.
#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <time.h>

#define TRIG_MAX_RATIO 0xffff
#define TRIG_MAX_ANGLE 0x10000

typedef struct { int16_t x, y; } GPoint;
typedef struct { int16_t w, h; } GSize;
typedef struct { GPoint origin; GSize size; } GRect;
typedef union { uint8_t argb; struct { uint8_t b:2, g:2, r:2, a:2; }; } GColor8;
typedef GColor8 GColor;
typedef struct GContext GContext;
typedef const char *GFont;
typedef int GTextOverflowMode;
typedef int GTextAlignment;
typedef int GCornerMask;
typedef void *GTextAttributes;

#define GPoint(x, y) ((GPoint){ (int16_t)(x), (int16_t)(y) })
#define GRect(x, y, w, h) ((GRect){ { (int16_t)(x), (int16_t)(y) }, { (int16_t)(w), (int16_t)(h) } })
#define GColorFromRGB(red, green, blue) ((GColor8){ .a = 3, .r = (uint8_t)(red) >> 6, .g = (uint8_t)(green) >> 6, .b = (uint8_t)(blue) >> 6 })
#define GColorBlack GColorFromRGB(0, 0, 0)
#define GColorWhite GColorFromRGB(255, 255, 255)
#define GColorRed GColorFromRGB(255, 0, 0)
#define GColorDarkCandyAppleRed GColorFromRGB(170, 0, 0)
#define GColorBulgarianRose GColorFromRGB(85, 0, 0)
#define GColorDarkGray GColorFromRGB(85, 85, 85)
#define GColorLightGray GColorFromRGB(170, 170, 170)
#define GTextOverflowModeWordWrap 0
#define GTextAlignmentCenter 1
#define GCornerNone 0

#ifdef PBL_COLOR
#define PBL_IF_COLOR_ELSE(a, b) (a)
#else
#define PBL_IF_COLOR_ELSE(a, b) (b)
#endif

#define FONT_KEY_GOTHIC_14_BOLD "GOTHIC_14_BOLD"
#define FONT_KEY_GOTHIC_18_BOLD "GOTHIC_18_BOLD"
#define FONT_KEY_GOTHIC_24_BOLD "GOTHIC_24_BOLD"
#define FONT_KEY_GOTHIC_28_BOLD "GOTHIC_28_BOLD"

typedef struct { uint32_t num_points; GPoint *points; } GPathInfo;
typedef struct GPath { GPathInfo info; } GPath;
GPath *gpath_create(const GPathInfo *init);
void gpath_destroy(GPath *path);
void gpath_draw_filled(GContext *ctx, GPath *path);

// Custom fonts: the resource id is the font size in px, the font is a name for render.py.
typedef uint32_t ResHandle;
#define RESOURCE_ID_NUM_14 14
#define RESOURCE_ID_NUM_17 17
#define RESOURCE_ID_NUM_18 18
#define RESOURCE_ID_NUM_22 22
#define RESOURCE_ID_NUM_30 30
ResHandle resource_get_handle(uint32_t resource_id);
GFont fonts_load_custom_font(ResHandle handle);
void fonts_unload_custom_font(GFont font);

int32_t sin_lookup(int32_t angle);
int32_t cos_lookup(int32_t angle);
GPoint grect_center_point(const GRect *rect);
GFont fonts_get_system_font(const char *key);

void graphics_context_set_antialiased(GContext *ctx, bool on);
void graphics_context_set_stroke_color(GContext *ctx, GColor c);
void graphics_context_set_fill_color(GContext *ctx, GColor c);
void graphics_context_set_text_color(GContext *ctx, GColor c);
void graphics_context_set_stroke_width(GContext *ctx, uint8_t w);
void graphics_fill_rect(GContext *ctx, GRect r, uint16_t radius, GCornerMask mask);
void graphics_draw_line(GContext *ctx, GPoint a, GPoint b);
void graphics_draw_circle(GContext *ctx, GPoint c, uint16_t r);
void graphics_fill_circle(GContext *ctx, GPoint c, uint16_t r);
void graphics_draw_text(GContext *ctx, const char *text, GFont font, GRect box,
                        GTextOverflowMode overflow, GTextAlignment align, GTextAttributes attrs);

// --- App, window, layer and service declarations, only so that src/c/main.c can be
// syntax-checked on a desktop (run.sh uses -fsyntax-only). Signatures follow the SDK docs.
typedef struct Window Window;
typedef struct Layer Layer;
typedef struct AppTimer AppTimer;
typedef void (*WindowHandler)(Window *window);
typedef struct { WindowHandler load, appear, disappear, unload; } WindowHandlers;
typedef void (*LayerUpdateProc)(Layer *layer, GContext *ctx);
typedef enum { SECOND_UNIT = 1 << 0, MINUTE_UNIT = 1 << 1, HOUR_UNIT = 1 << 2,
               DAY_UNIT = 1 << 3, MONTH_UNIT = 1 << 4, YEAR_UNIT = 1 << 5 } TimeUnits;
typedef void (*TickHandler)(struct tm *tick_time, TimeUnits units_changed);
typedef enum { ACCEL_AXIS_X = 0, ACCEL_AXIS_Y = 1, ACCEL_AXIS_Z = 2 } AccelAxisType;
typedef void (*AccelTapHandler)(AccelAxisType axis, int32_t direction);
typedef void (*AppTimerCallback)(void *data);
typedef int32_t AnimationProgress;
typedef struct {
  void (*will_change)(GRect final_unobstructed_screen_area, void *context);
  void (*change)(AnimationProgress progress, void *context);
  void (*did_change)(void *context);
} UnobstructedAreaHandlers;

Window *window_create(void);
void window_destroy(Window *window);
void window_set_background_color(Window *window, GColor color);
void window_set_window_handlers(Window *window, WindowHandlers handlers);
void window_stack_push(Window *window, bool animated);
Layer *window_get_root_layer(const Window *window);
Layer *layer_create(GRect frame);
void layer_destroy(Layer *layer);
GRect layer_get_bounds(const Layer *layer);
GRect layer_get_unobstructed_bounds(const Layer *layer);
void layer_set_update_proc(Layer *layer, LayerUpdateProc update_proc);
void layer_add_child(Layer *parent, Layer *child);
void layer_mark_dirty(Layer *layer);
void tick_timer_service_subscribe(TimeUnits tick_units, TickHandler handler);
void tick_timer_service_unsubscribe(void);
void accel_tap_service_subscribe(AccelTapHandler handler);
void accel_tap_service_unsubscribe(void);
AppTimer *app_timer_register(uint32_t timeout_ms, AppTimerCallback callback, void *callback_data);
bool app_timer_reschedule(AppTimer *timer_handle, uint32_t new_timeout_ms);
void app_timer_cancel(AppTimer *timer_handle);
void unobstructed_area_service_subscribe(UnobstructedAreaHandlers handlers, void *context);
void unobstructed_area_service_unsubscribe(void);
void app_event_loop(void);
