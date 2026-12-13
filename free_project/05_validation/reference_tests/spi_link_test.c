/* Temporary STM32-to-FPGA SPI link test. Do not compile alongside
 * ece2_474_routine.c because both define ece2_474_init/polling_routine.
 * Temporarily use this file instead of that routine in the STM32 project.
 */
#include "ece2_474.h"
#include "main.h"
#include <stdint.h>
#include <stdio.h>

extern SPI_HandleTypeDef hspi1;

#define SPI_TEST_HIGH 2500U
#define SPI_TEST_LOW   500U
#define SPI_TEST_HOLD_MS 3000U

static uint8_t sequence_number;
static uint32_t last_send_ms;
static uint32_t mode_change_ms;
static uint8_t high_mode = 1U;

static HAL_StatusTypeDef send_test_packet(uint16_t sample)
{
    uint8_t packet[5];
    sample &= 0x0FFFU;
    packet[0] = 0xA5U;
    packet[1] = sequence_number++;
    packet[2] = (uint8_t)((sample >> 8) & 0x0FU);
    packet[3] = (uint8_t)(sample & 0xFFU);
    packet[4] = packet[0] ^ packet[1] ^ packet[2] ^ packet[3];

    HAL_GPIO_WritePin(SPI_CS_ece2_GPIO_Port, SPI_CS_ece2_Pin, GPIO_PIN_RESET);
    HAL_StatusTypeDef status = HAL_SPI_Transmit(&hspi1, packet,
                                                sizeof(packet), 100U);
    HAL_GPIO_WritePin(SPI_CS_ece2_GPIO_Port, SPI_CS_ece2_Pin, GPIO_PIN_SET);
    return status;
}

void ece2_474_init(void)
{
    sequence_number = 0U;
    high_mode = 1U;
    mode_change_ms = HAL_GetTick();
    last_send_ms = mode_change_ms;
    HAL_GPIO_WritePin(SPI_CS_ece2_GPIO_Port, SPI_CS_ece2_Pin, GPIO_PIN_SET);
    printf("SPI link test: 2500 then 500, 20 ms period\r\n");
}

void polling_routine(void)
{
    uint32_t now = HAL_GetTick();
    if ((now - mode_change_ms) >= SPI_TEST_HOLD_MS) {
        high_mode = (uint8_t)!high_mode;
        mode_change_ms = now;
        printf("SPI test level: %u\r\n",
               (unsigned)(high_mode ? SPI_TEST_HIGH : SPI_TEST_LOW));
    }
    if ((now - last_send_ms) >= 20U) {
        last_send_ms = now;
        uint16_t sample = high_mode ? SPI_TEST_HIGH : SPI_TEST_LOW;
        if (send_test_packet(sample) != HAL_OK)
            printf("SPI transmit error\r\n");
    }
}
