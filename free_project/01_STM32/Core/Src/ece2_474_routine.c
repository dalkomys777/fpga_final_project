/* Live sensor: PA0=ADC1_IN1, PB0=active-high transistor LED control.
 * ADC values are raw codes, not calibrated voltages. Invalid pairs are not sent.
 */
#include "ece2_474.h"
#include "main.h"
#include <stdio.h>
#define BRIGHT_RAISES_ADC 1
static ADC_HandleTypeDef adc;
static uint32_t start,last,record;
static uint8_t seq,ready;
volatile uint32_t sensor_adc_errors,sensor_spi_errors;
volatile uint16_t sensor_ambient,sensor_illuminated,sensor_difference;
static HAL_StatusTypeDef adc_init(void) {
 GPIO_InitTypeDef g={0}; ADC_ChannelConfTypeDef c={0};
 __HAL_RCC_GPIOA_CLK_ENABLE(); __HAL_RCC_ADC12_CLK_ENABLE();
 HAL_NVIC_DisableIRQ(EXTI0_IRQn); HAL_GPIO_DeInit(GPIOA,GPIO_PIN_0);
 g.Pin=GPIO_PIN_0; g.Mode=GPIO_MODE_ANALOG; g.Pull=GPIO_NOPULL; HAL_GPIO_Init(GPIOA,&g);
 adc.Instance=ADC1; adc.Init.ClockPrescaler=ADC_CLOCK_SYNC_PCLK_DIV4;
 adc.Init.Resolution=ADC_RESOLUTION_12B; adc.Init.DataAlign=ADC_DATAALIGN_RIGHT;
 adc.Init.ScanConvMode=ADC_SCAN_DISABLE; adc.Init.EOCSelection=ADC_EOC_SINGLE_CONV;
 adc.Init.NbrOfConversion=1; adc.Init.ExternalTrigConv=ADC_SOFTWARE_START;
 adc.Init.ExternalTrigConvEdge=ADC_EXTERNALTRIGCONVEDGE_NONE;
 adc.Init.Overrun=ADC_OVR_DATA_OVERWRITTEN;
 if(HAL_ADC_Init(&adc)!=HAL_OK) return HAL_ERROR;
 c.Channel=ADC_CHANNEL_1; c.Rank=ADC_REGULAR_RANK_1;
 c.SamplingTime=ADC_SAMPLETIME_247CYCLES_5; c.SingleDiff=ADC_SINGLE_ENDED;
 c.OffsetNumber=ADC_OFFSET_NONE;
 if(HAL_ADC_ConfigChannel(&adc,&c)!=HAL_OK) return HAL_ERROR;
 return HAL_ADCEx_Calibration_Start(&adc,ADC_SINGLE_ENDED);
}
static HAL_StatusTypeDef read_adc(uint16_t *v) {
 HAL_StatusTypeDef s=HAL_ADC_Start(&adc);
 if(s==HAL_OK) s=HAL_ADC_PollForConversion(&adc,5);
 if(s==HAL_OK) *v=(uint16_t)HAL_ADC_GetValue(&adc);
 HAL_StatusTypeDef stop=HAL_ADC_Stop(&adc); return s==HAL_OK ? stop : s;
}
static HAL_StatusTypeDef send(uint16_t v) {
 uint8_t p[5]={0xA5,seq++,(uint8_t)(v>>8),(uint8_t)v,0}; p[4]=p[0]^p[1]^p[2]^p[3];
 HAL_GPIO_WritePin(SPI_CS_ece2_GPIO_Port,SPI_CS_ece2_Pin,GPIO_PIN_RESET);
 HAL_StatusTypeDef s=HAL_SPI_Transmit(&hspi1,p,5,5);
 HAL_GPIO_WritePin(SPI_CS_ece2_GPIO_Port,SPI_CS_ece2_Pin,GPIO_PIN_SET); return s;
}
void ece2_474_init(void) {
 /* PA1 / CN8 A1: FPGA endpoint_out, sampled input (not EXTI). */
 __HAL_RCC_GPIOA_CLK_ENABLE();
 HAL_NVIC_DisableIRQ(EXTI1_IRQn);
 HAL_GPIO_DeInit(GPIOA,GPIO_PIN_1);
 GPIO_InitTypeDef ep_gpio={0};
 ep_gpio.Pin=GPIO_PIN_1; ep_gpio.Mode=GPIO_MODE_INPUT;
 ep_gpio.Pull=GPIO_PULLDOWN; HAL_GPIO_Init(GPIOA,&ep_gpio);
 HAL_GPIO_WritePin(GPIOB,GPIO_PIN_0,GPIO_PIN_RESET);
 HAL_GPIO_WritePin(SPI_CS_ece2_GPIO_Port,SPI_CS_ece2_Pin,GPIO_PIN_SET);
 huart2.Init.BaudRate=115200; if(HAL_UART_Init(&huart2)!=HAL_OK) Error_Handler();
 record=0; seq=0; sensor_adc_errors=0; sensor_spi_errors=0;
 ready=(adc_init()==HAL_OK); start=last=HAL_GetTick();
 printf("#SENSOR_LOG_V2\r\n");
 printf("record,elapsed_ms,ambient,illuminated,difference,adc_ok,spi_status,clipped,adc_errors,spi_errors,endpoint,endpoint_ms\r\n");
 if(!ready) printf("#ERROR ADC initialization failed; SPI disabled\r\n");
}
void polling_routine(void) {
 uint32_t now=HAL_GetTick(); if((uint32_t)(now-last)<20U) return; last=now;
 uint16_t off=0,on=0,diff=0; unsigned ok=0,clipped=0,status=255;
 if(ready) {
  HAL_GPIO_WritePin(GPIOB,GPIO_PIN_0,GPIO_PIN_RESET); HAL_Delay(2);
  HAL_StatusTypeDef a=read_adc(&off);
  HAL_GPIO_WritePin(GPIOB,GPIO_PIN_0,GPIO_PIN_SET); HAL_Delay(2);
  HAL_StatusTypeDef b=read_adc(&on);
  HAL_GPIO_WritePin(GPIOB,GPIO_PIN_0,GPIO_PIN_RESET); ok=(a==HAL_OK && b==HAL_OK);
 }
 if(ok) {
#if BRIGHT_RAISES_ADC
  diff=on>off ? on-off : 0;
#else
  diff=off>on ? off-on : 0;
#endif
  clipped=(off>=4090 || on>=4090);
  if(!clipped) { status=(unsigned)send(diff); if(status!=HAL_OK) sensor_spi_errors++; }
 } else sensor_adc_errors++;
 /* Timestamp is polling observation, not exact FPGA edge time. */
 unsigned ep=(HAL_GPIO_ReadPin(GPIOA,GPIO_PIN_1)==GPIO_PIN_SET);
 uint32_t ep_ms=HAL_GetTick()-start;
 sensor_ambient=off; sensor_illuminated=on; sensor_difference=diff;
 printf("%lu,%lu,%u,%u,%u,%u,%u,%u,%lu,%lu,%u,%lu\r\n",(unsigned long)record++,
 (unsigned long)(now-start),(unsigned)off,(unsigned)on,(unsigned)diff,ok,status,clipped,
 (unsigned long)sensor_adc_errors,(unsigned long)sensor_spi_errors,ep,(unsigned long)ep_ms);
}
