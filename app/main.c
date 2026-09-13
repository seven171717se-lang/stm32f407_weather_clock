#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include "page.h"
#include "app.h"
#include "page.h"
#include "cpu_tick.h"


// 天气 API 地址在 app_config.h 中通过 WEATHER_API_URL 配置
extern void  board_lowlevel_init(void);
extern void  board_init(void);

int main(void)
{
	  board_lowlevel_init();
    board_init();
	
		welcome_page_dispaly();
	  wifi_init();
	  wifi_page_dispaly();
	  wifi_wait_connect();

    main_loop_init();
	
		main_page_dispaly();


	  while(1)
		{	
		 main_loop();
		}

}



