#include "ui.h"
#include "app.h"
#include "wifi.h"
#include <stdint.h>
#include <string.h>
		
		void wifi_page_dispaly(void)			
		{
			static const char * ssid =WIFI_SSID;
			uint16_t startx = 0;
			int ssid_len = strlen(ssid) * font24_maple_bold.size / 2 ;
			if(ssid_len<UI_WIDTH)
			startx = (UI_WIDTH-ssid_len+1)/2;
			
			static uint16_t color_black = mkcolor(0,0,0);
			static uint16_t color_white = mkcolor(255,255,255);
			static uint16_t color_white_bule = mkcolor(63,177,175);
			static uint16_t color_bule = mkcolor(80,246,242);

			ui_fill_color(0,0,UI_WIDTH-1,UI_HEIGHT-1,color_black);
		  ui_draw_image(36,20, &wifi_connect_page);
			
			ui_write_string(72,176,"WIFI",color_bule,color_black,&font_cute48);
			ui_write_string(startx,240,WIFI_SSID,color_white,color_black,&font24_maple_bold);
			ui_write_string(84,280,"连接中",color_white_bule,color_black,&font24_maple_bold);
		}

