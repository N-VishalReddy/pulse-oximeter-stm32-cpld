/*
 * spo2.c
 *
 *  Created on: Nov 27, 2025
 *      Author: xieha
 */


#include "spo2.h"


// GLOBALS
volatile led_t current_led = LED_RED;
volatile uint32_t led_switch_count = 0;
volatile led_t last_led = LED_IR;

uint16_t tia_red_buf[N_SAMPLES];
uint16_t tia_ir_buf[N_SAMPLES];
uint16_t vamp_red_buf[N_SAMPLES];
uint16_t vamp_ir_buf[N_SAMPLES];

volatile uint16_t idx_red = 0;
volatile uint16_t idx_ir  = 0;

volatile uint16_t last_tia = 0;
volatile uint16_t last_vamp = 0;

volatile uint8_t spo2_ready = 0;

// INITIALISATION
void SpO2_Init(void)
{
    idx_red = 0;
    idx_ir = 0;
    spo2_ready = 0;
}

// CALLBACKS
void SpO2_PWM_Callback(TIM_HandleTypeDef *htim)
{
    led_t new_led;

    if (htim->Instance == TIM3) {
        new_led = LED_RED;
        HAL_GPIO_TogglePin(GPIOB, GPIO_PIN_3);
    }
    else if (htim->Instance == TIM2) {
        new_led = LED_IR;
        HAL_GPIO_TogglePin(GPIOB, GPIO_PIN_4);
    }
    else {
        return;
    }

    // Count only when switching LED state
    if (new_led != last_led) {
        led_switch_count++;
        last_led = new_led;
    }

    current_led = new_led;
}

void SpO2_ADC_Callback(ADC_HandleTypeDef *hadc)
{
    if (hadc->Instance == ADC1) {
        last_tia = HAL_ADC_GetValue(hadc);
        adc1_count++;
    }
    else if (hadc->Instance == ADC2) {
        last_vamp = HAL_ADC_GetValue(hadc);
        adc2_count++;

        if (current_led == LED_RED && idx_red < N_SAMPLES) {
            tia_red_buf[idx_red]  = last_tia;
            vamp_red_buf[idx_red] = last_vamp;
            idx_red++;
        }
        else if (current_led == LED_IR && idx_ir < N_SAMPLES) {
            tia_ir_buf[idx_ir]  = last_tia;
            vamp_ir_buf[idx_ir] = last_vamp;
            idx_ir++;
        }

        if (idx_red >= N_SAMPLES && idx_ir >= N_SAMPLES) {
            spo2_ready = 1;
        }
    }
}

// MATHS
float compute_dc(uint16_t *buf, int n) {
    uint32_t sum = 0;
    for (int i=0;i<n;i++) sum += buf[i];
    return (float)sum / n;
}

float compute_ac(uint16_t *buf, int n) {
    uint16_t min = 0xFFFF, max = 0;
    for (int i=0;i<n;i++){
        if (buf[i] < min) min = buf[i];
        if (buf[i] > max) max = buf[i];
    }
    return (float)(max - min);
}

float compute_spo2(float ACred, float DCred, float ACir, float DCir)
{
    float R = (ACred/DCred) / (ACir/DCir);
    return 110.0f - 25.0f * R;
}
