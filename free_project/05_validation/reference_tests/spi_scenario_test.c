/* Sensor-free endpoint experiment. One run, then hold low until STM reset.
 * Keep the FPGA at 50 MHz and all threshold DIP switches OFF.
 * Reset FPGA during the initial 10-second low phase.
 */
#include "ece2_474.h"
#include "main.h"
#include <stdint.h>
#include <stdio.h>

static uint8_t sequence_number;
static uint32_t last_send_ms;
static uint32_t sample_index;
static uint32_t start_ms;
static uint32_t record_number;
volatile uint32_t spi_test_tx_ok;
volatile uint32_t spi_test_tx_errors;
volatile uint16_t spi_test_sample;
volatile uint8_t spi_test_phase;

/* Times count successfully transmitted samples, at nominal 20 ms spacing.
 * 0-10s low; 10-15s high; 15-15.08s dip; 15.08-20s high;
 * 20-25s threshold noise; 25-30s high; 30-36s falling ramp;
 * 36-40s low; 40-45s recovered high; 45s onward low for clear test.
 */
static uint16_t scenario_sample(uint32_t n, uint8_t *phase)
{
    if (n < 500U)  { *phase=0U; return 500U; }
    if (n < 750U)  { *phase=1U; return 2500U; }
    if (n < 754U)  { *phase=2U; return 500U; }
    if (n < 1000U) { *phase=3U; return 2500U; }
    if (n < 1250U) { *phase=4U; return (n & 1U) ? 1700U : 1300U; }
    if (n < 1500U) { *phase=5U; return 2500U; }
    if (n < 1800U) { *phase=6U; return (uint16_t)(2500U-((n-1500U)*2000U)/299U); }
    if (n < 2000U) { *phase=7U; return 500U; }
    if (n < 2250U) { *phase=8U; return 2500U; }
    *phase=9U; return 500U;
}

static HAL_StatusTypeDef send_test_packet(uint16_t sample)
{
    uint8_t packet[5];
    packet[0]=0xA5U;
    packet[1]=sequence_number++;
    packet[2]=(uint8_t)((sample>>8)&0x0FU);
    packet[3]=(uint8_t)sample;
    packet[4]=packet[0]^packet[1]^packet[2]^packet[3];
    HAL_GPIO_WritePin(SPI_CS_ece2_GPIO_Port,SPI_CS_ece2_Pin,GPIO_PIN_RESET);
    HAL_StatusTypeDef status=HAL_SPI_Transmit(&hspi1,packet,sizeof(packet),100U);
    HAL_GPIO_WritePin(SPI_CS_ece2_GPIO_Port,SPI_CS_ece2_Pin,GPIO_PIN_SET);
    return status;
}

void ece2_474_init(void)
{
    sequence_number=0U;
    sample_index=0U;
    record_number=0U;
    spi_test_tx_ok=0U;
    spi_test_tx_errors=0U;
    spi_test_sample=500U;
    spi_test_phase=0U;
    /* 9600 baud would slow a 50 Hz text log. Only this test uses 115200. */
    huart2.Init.BaudRate=115200U;
    if (HAL_UART_Init(&huart2)!=HAL_OK) Error_Handler();
    start_ms=HAL_GetTick();
    last_send_ms=start_ms;
    HAL_GPIO_WritePin(SPI_CS_ece2_GPIO_Port,SPI_CS_ece2_Pin,GPIO_PIN_SET);
    printf("#SPI_LOG_V1\r\n");
    printf("record,elapsed_ms,phase,tx_sample,hal_status,tx_ok,tx_errors\r\n");
}

void polling_routine(void)
{
    uint32_t now=HAL_GetTick();
    if ((uint32_t)(now-last_send_ms)<20U) return;
    last_send_ms=now;
    uint8_t phase;
    uint16_t sample=scenario_sample(sample_index,&phase);
    spi_test_phase=phase;
    spi_test_sample=sample;
    HAL_StatusTypeDef status=send_test_packet(sample);
    if (status==HAL_OK) {
        spi_test_tx_ok++;
        if (sample_index<2250U) sample_index++;
    } else {
        spi_test_tx_errors++;
    }
    printf("%lu,%lu,%u,%u,%u,%lu,%lu\r\n",
           (unsigned long)record_number++, (unsigned long)(now-start_ms),
           (unsigned)phase,(unsigned)sample,(unsigned)status,
           (unsigned long)spi_test_tx_ok,(unsigned long)spi_test_tx_errors);
}
