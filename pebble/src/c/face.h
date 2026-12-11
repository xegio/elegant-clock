#pragma once
#include <pebble.h>

// Size tiers for the numerals: the spotlight grows the numeral under the hour hand.
typedef enum { NUM_SMALL = 0, NUM_MEDIUM = 1, NUM_LARGE = 2 } NumeralTier;

typedef struct {
  int32_t angle;        // where the numeral sits, TRIG units, 0 = 12 o'clock, clockwise
  uint8_t r, g, b;      // spec color before palette reduction
  NumeralTier tier;
} NumeralState;

typedef struct {
  int32_t hour_a;       // hour hand (the red arm), TRIG units
  int32_t min_a;        // minute hand
  int32_t sec_a;        // second hand
  int32_t dial_a;       // dial rotation (counterclockwise, so it is -hour_a)
  uint8_t glow_gb;      // green/blue of the glowing hands: 255 = white, 70 = full red
  NumeralState numerals[12];   // index 0 is numeral 1
} FaceState;

// All of the clock math, from elegant-clock-spec.md. No drawing.
void face_state(const struct tm *t, FaceState *out);

// Frees the fonts face_draw loads. Call when the window unloads.
void face_deinit(void);

// Draws the whole face into bounds.
void face_draw(GContext *ctx, GRect bounds, const struct tm *t, bool show_seconds);
