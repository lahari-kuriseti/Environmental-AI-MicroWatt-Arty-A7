#include <stdint.h>
#include <stdbool.h>
#include "console.h"

/* -------------------------------------------------------------------------
 * Set to 0 for simulation / current bitstream (no physical sensors wired).
 * Set to 1 once I2C/XADC/GPIO/UART sensor drivers are mapped in Microwatt.
 * ------------------------------------------------------------------------- */
#define USE_LIVE_SENSORS  0

/* Shared Environmental AI Peripheral (Wishbone MMIO) */
#define ENV_AI_BASE       0xC0008000UL
#define REG_CONTROL       (*(volatile uint32_t *)(ENV_AI_BASE + 0x00))
#define REG_STATUS        (*(volatile uint32_t *)(ENV_AI_BASE + 0x04))
#define REG_HAZARD_SELECT (*(volatile uint32_t *)(ENV_AI_BASE + 0x08))
#define REG_INPUT(i)      (*(volatile uint32_t *)(ENV_AI_BASE + 0x10 + ((i) * 4)))
#define REG_RESULT        (*(volatile uint32_t *)(ENV_AI_BASE + 0x40))

/* Helper: clamp integer to uint16 range [0..65535] */
static uint32_t clamp_u16(int32_t v) {
    if (v < 0) return 0U;
    if (v > 65535) return 65535U;
    return (uint32_t)v;
}

static void print_str(const char *s) {
    while (*s) {
        putchar(*s++);
    }
}

static void print_result(const char *label, uint32_t val) {
    print_str(label);
    putchar('0' + (val & 0xF));
    putchar('\n');
}

/* Busy-wait delay (approximate; calibrate to your SoC clock frequency) */
static void sleep_seconds(uint32_t sec) {
#if USE_LIVE_SENSORS
    volatile uint32_t cycles = sec * 10000000UL;
    while (cycles--) {
        __asm__ volatile ("nop");
    }
#else
    (void)sec;
#endif
}

static uint32_t run_inference(uint32_t hazard_sel, const uint32_t *inputs, int n) {
    REG_HAZARD_SELECT = hazard_sel;
    for (int i = 0; i < n; i++) {
        REG_INPUT(i) = inputs[i];
    }
    REG_CONTROL = 1;                 // Start inference
    while ((REG_STATUS & 1) == 0);   // Wait for done bit
    return REG_RESULT;
}

/* -------------------------------------------------------------------------
 * 1. Pollution sensors (5 inputs: C6H6, NOx, NO2, CO, O3)
 * ------------------------------------------------------------------------- */
static void read_gas_sensors(uint32_t out[5]) {
#if USE_LIVE_SENSORS
    /* Replace with XADC / I2C / SPI reads scaled to UCI training units */
    out[0] = 0; /* C6H6 */
    out[1] = 0; /* NOx  */
    out[2] = 0; /* NO2  */
    out[3] = 0; /* PT08.S1(CO) */
    out[4] = 0; /* PT08.S5(O3) */
#else
    static const uint32_t sample[5] = { 10, 20, 30, 40, 50 };
    for (int i = 0; i < 5; i++) out[i] = sample[i];
#endif
}

/* -------------------------------------------------------------------------
 * 2. Flood rain gauge (5 inputs: May-Sep monthly rainfall, mm * 10)
 * ------------------------------------------------------------------------- */
static void read_rain_gauge(uint32_t out[5]) {
#if USE_LIVE_SENSORS
    /* Replace with accumulated rain-gauge pulse totals (mm * 10) */
    out[0] = 0; /* May */
    out[1] = 0; /* Jun */
    out[2] = 0; /* Jul */
    out[3] = 0; /* Aug */
    out[4] = 0; /* Sep */
#else
    static const uint32_t sample[5] = { 100, 200, 150, 80, 60 };
    for (int i = 0; i < 5; i++) out[i] = sample[i];
#endif
}

/* -------------------------------------------------------------------------
 * 3. Wildfire weather sensors + NASA FIRMS hotspot feed (12 uint16 inputs)
 *    Quantization:
 *      in0  doy_cos           = round((val + 1.0) * 1000)
 *      in1  doy_sin           = round((val + 1.0) * 1000)
 *      in2  hotspots_14d_mean = round(val * 100)
 *      in3  hotspots_3d_mean  = round(val * 100)
 *      in4  hotspots_lag1     = round(val * 100)
 *      in5  hotspots_lag2     = round(val * 100)
 *      in6  prev_hotspots     = round(val * 100)
 *      in7  rain_7d_sum       = round(val * 100)
 *      in8  rain_mm           = round(val * 100)
 *      in9  rh_pct            = round(val * 100)
 *      in10 temp_c            = round((val + 50.0) * 100)
 *      in11 wind_mps          = round(val * 100)
 * ------------------------------------------------------------------------- */
static void read_weather_and_firms(uint32_t out[12], int cycle) {
#if USE_LIVE_SENSORS
    (void)cycle;
    /* Replace these with live BME280 / anemometer / rain gauge / FIRMS reads.
       Values below show the fixed-point scaling formulas using integer x100/x1000. */
    int32_t doy_cos_x1000  = 0;     /* [-1000 .. +1000] */
    int32_t doy_sin_x1000  = 0;     /* [-1000 .. +1000] */
    int32_t hs_14d_x100    = 0;
    int32_t hs_3d_x100     = 0;
    int32_t hs_lag1_x100   = 0;
    int32_t hs_lag2_x100   = 0;
    int32_t prev_hs_x100   = 0;
    int32_t rain_7d_x100   = 0;
    int32_t rain_mm_x100   = 0;
    int32_t rh_pct_x100    = 0;
    int32_t temp_c_x100    = 2500;  /* 25.00 C */
    int32_t wind_mps_x100  = 0;

    out[0]  = clamp_u16(doy_cos_x1000 + 1000);
    out[1]  = clamp_u16(doy_sin_x1000 + 1000);
    out[2]  = clamp_u16(hs_14d_x100);
    out[3]  = clamp_u16(hs_3d_x100);
    out[4]  = clamp_u16(hs_lag1_x100);
    out[5]  = clamp_u16(hs_lag2_x100);
    out[6]  = clamp_u16(prev_hs_x100);
    out[7]  = clamp_u16(rain_7d_x100);
    out[8]  = clamp_u16(rain_mm_x100);
    out[9]  = clamp_u16(rh_pct_x100);
    out[10] = clamp_u16(temp_c_x100 + 5000);
    out[11] = clamp_u16(wind_mps_x100);
#else
    /* Verified vectors from Wildfire/vectors/test_vectors.csv */
    static const uint32_t wf_crit[12] = { 954, 1999, 6793, 5933, 200, 15000, 4600, 230, 70, 4658, 8844, 182 }; // exp 1
    static const uint32_t wf_non[12]  = { 971, 2000, 7900, 8500, 15000, 2600, 200, 17, 213, 5373, 8820, 253 }; // exp 0
    const uint32_t *src = (cycle % 2 == 0) ? wf_crit : wf_non;
    for (int i = 0; i < 12; i++) out[i] = src[i];
#endif
}

static void send_alerts_over_uart_or_leds(uint32_t p_alert, uint32_t f_alert, uint32_t w_alert) {
    print_result("Pollution Alert: ", p_alert);
    print_result("Flood Alert:     ", f_alert);
    print_result("Wildfire Alert:  ", w_alert);
    print_str("---\n");
}

int main(void) {
    console_init();

    uint32_t pollution_vec[5];
    uint32_t flood_vec[5];
    uint32_t wildfire_vec[12];
    int cycle = 0;

    while (1) {
        read_gas_sensors(pollution_vec);            // scale to match training units
        read_rain_gauge(flood_vec);                 // May-Sep mm * 10
        read_weather_and_firms(wildfire_vec, cycle);// apply offsets (+50, +1) and *100/*1000

        uint32_t p_alert = run_inference(0, pollution_vec, 5);
        uint32_t f_alert = run_inference(1, flood_vec, 5);
        uint32_t w_alert = run_inference(2, wildfire_vec, 12);

        send_alerts_over_uart_or_leds(p_alert, f_alert, w_alert);
        cycle++;
        sleep_seconds(60);
    }

    return 0;
}
