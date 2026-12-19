#include <stdint.h>
#include <stdbool.h>
#include "console.h"

#define ENV_AI_BASE       0xC0008000UL
#define REG_CONTROL       (*(volatile uint32_t *)(ENV_AI_BASE + 0x00))
#define REG_STATUS        (*(volatile uint32_t *)(ENV_AI_BASE + 0x04))
#define REG_HAZARD_SELECT (*(volatile uint32_t *)(ENV_AI_BASE + 0x08))
#define REG_INPUT(i)      (*(volatile uint32_t *)(ENV_AI_BASE + 0x10 + ((i) * 4)))
#define REG_RESULT        (*(volatile uint32_t *)(ENV_AI_BASE + 0x40))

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

static uint32_t run_inference(uint32_t hazard_sel, const uint32_t *inputs, int n) {
    REG_HAZARD_SELECT = hazard_sel;
    for (int i = 0; i < n; i++) {
        REG_INPUT(i) = inputs[i];
    }
    REG_CONTROL = 1;                 // Start inference
    while ((REG_STATUS & 1) == 0);   // Wait for done bit
    return REG_RESULT;
}

int main(void) {
    console_init();

    // Sample vectors for Pollution & Flood (replace later with real test vector rows if needed)
    uint32_t pollution_vec[5] = { 10, 20, 30, 40, 50 };
    uint32_t flood_vec[5]     = { 100, 200, 150, 80, 60 };

    // Real quantized vectors from Wildfire/vectors/test_vectors.csv
    uint32_t wf_crit[12] = { 954, 1999, 6793, 5933, 200, 15000, 4600, 230, 70, 4658, 8844, 182 }; // exp 1
    uint32_t wf_non[12]  = { 971, 2000, 7900, 8500, 15000, 2600, 200, 17, 213, 5373, 8820, 253 }; // exp 0

    uint32_t p_res  = run_inference(0, pollution_vec, 5);
    uint32_t f_res  = run_inference(1, flood_vec, 5);
    uint32_t w_crit = run_inference(2, wf_crit, 12);
    uint32_t w_non  = run_inference(2, wf_non, 12);

    print_result("Pollution result:              ", p_res);
    print_result("Flood result:                  ", f_res);
    print_result("Wildfire Critical (exp 1):     ", w_crit);
    print_result("Wildfire Non-Critical (exp 0): ", w_non);

    if (w_crit == 1 && w_non == 0) {
        print_str("Wildfire Check: PASS (1/0)\n");
    } else {
        print_str("Wildfire Check: FAIL\n");
    }

    while (1);
    return 0;
}
