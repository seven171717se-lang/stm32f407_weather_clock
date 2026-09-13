#include "st7789.h"
#include "font.h"
#include "image.h"
#include <stdint.h>
#include <string.h>

void error_page_display(const char *msg)
{
			static uint16_t color_black = mkcolor(0,0,0);
			static uint16_t color_white = mkcolor(255,255,255);

			st7789_fill_color(0,0,ST7789_WIDTH-1,ST7789_HEIGHT-1,color_black);
		  st7789_draw_image(40,30, &image_err);
	    uint16_t startx = 0;
	    int len =  strlen(msg) * font24_maple_bold.size /2 ;
	    if(len<ST7789_WIDTH)
				startx = (ST7789_WIDTH-len+1)/2;
			
			st7789_write_string(startx,240,msg,color_white,color_black,&font24_maple_bold);
}
