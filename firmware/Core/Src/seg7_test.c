/*
 * 7seg_test.c
 *
 *  Created on: Nov 27, 2025
 *      Author: xieha
 */
#include "seg7_test.h"
#include "main.h"

extern UART_HandleTypeDef huart1;

void Send_Sp02_7Seg_Init(void){

}

void Send_Sp02_7Seg(uint8_t spo2){
	uint8_t tens = spo2 / 10;
	uint8_t ones = spo2 % 10;
	uint8_t tx = (tens << 4) | ones;

	HAL_UART_Transmit(&huart1, &tx, 1, HAL_MAX_DELAY);
}
