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

    // Sample vectors (replace with vectors from your test vector files)
    uint32_t pollution_vec[5] = { 10, 20, 30, 40, 50 };
    uint32_t flood_vec[5]     = { 100, 200, 150, 80, 60 };
    uint32_t wildfire_vec[12] = { 0, 0, 1, 2, 1, 0, 0, 5, 0, 30, 35, 10 };

    uint32_t p_res = run_inference(0, pollution_vec, 5);
    uint32_t f_res = run_inference(1, flood_vec, 5);
    uint32_t w_res = run_inference(2, wildfire_vec, 12);

    print_result("Pollution result: ", p_res);
    print_result("Flood result:     ", f_res);
    print_result("Wildfire result:  ", w_res);

    while (1);
    return 0;
}
