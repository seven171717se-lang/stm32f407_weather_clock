#include "stm32f4xx.h"
#include "stdio.h"
#include "stdint.h"
#include "cpu_tick.h"
#include "console.h"
#include "st7789.h"
#include "aht20.h"
#include "rtc.h"

static uint8_t rtc_clock_fallback;


void board_lowlevel_init(void)
{
    RCC_AHB1PeriphClockCmd(RCC_AHB1Periph_GPIOA, ENABLE);
    RCC_AHB1PeriphClockCmd(RCC_AHB1Periph_GPIOB, ENABLE);
    RCC_AHB1PeriphClockCmd(RCC_AHB1Periph_GPIOC, ENABLE);
	  RCC_AHB1PeriphClockCmd(RCC_AHB1Periph_GPIOD, ENABLE);
    RCC_AHB1PeriphClockCmd(RCC_AHB1Periph_GPIOE, ENABLE);
    RCC_APB2PeriphClockCmd(RCC_APB2Periph_USART1, ENABLE);
    RCC_APB1PeriphClockCmd(RCC_APB1Periph_USART2, ENABLE);
    RCC_APB1PeriphClockCmd(RCC_APB1Periph_SPI2, ENABLE);
	  RCC_APB1PeriphClockCmd(RCC_APB1Periph_I2C2, ENABLE);

    RCC_APB1PeriphClockCmd(RCC_APB1Periph_PWR, ENABLE);
    PWR_BackupAccessCmd(ENABLE);
    RCC_LSEConfig(RCC_LSE_ON);
    for (uint32_t t = 0; t < 36000000u; t++)
    {
        if (RCC_GetFlagStatus(RCC_FLAG_LSERDY) != RESET)
            break;
    }
    if (RCC_GetFlagStatus(RCC_FLAG_LSERDY) != RESET)
    {
        RCC_RTCCLKConfig(RCC_RTCCLKSource_LSE);
    }
    else
    {
        RCC_LSEConfig(RCC_LSE_OFF);
        RCC_LSICmd(ENABLE);
        for (uint32_t t = 0; t < 8000000u; t++)
        {
            if (RCC_GetFlagStatus(RCC_FLAG_LSIRDY) != RESET)
                break;
        }
        RCC_BackupResetCmd(ENABLE);
        RCC_BackupResetCmd(DISABLE);
        RCC_RTCCLKConfig(RCC_RTCCLKSource_LSI);
        rtc_clock_fallback = 1;
    }
}

void board_init(void)
{
    cpu_tick_init();
	  rtc_init();
	  st7789_init();
	  aht20_init();
    console_init();
	  printf("[SYS] Bulid Date:%s %s\n",__DATE__,__TIME__);
    if (rtc_clock_fallback)
        printf("[RTC] LSE not ready, fallback to LSI\n");
}
int fputc(int ch, FILE *f)
{
    USART_SendData(USART1, (uint8_t)ch);
    while (USART_GetFlagStatus(USART1, USART_FLAG_TXE) == RESET);
    return ch;
}
