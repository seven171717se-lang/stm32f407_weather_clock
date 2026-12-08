#include "ui.h"

void welcome_page_dispaly(void)			
{
	static uint16_t color_black = mkcolor(0,0,0);
	static uint16_t color_white = mkcolor(255,255,255);
	static uint16_t color_yellow = mkcolor(252,207,106);
	static uint16_t color_brown = mkcolor(135,101,33);
	ui_fill_color(0,0,UI_WIDTH-1,UI_HEIGHT-1,color_black);
    ui_draw_image(55,20, &image_apple);
	ui_write_string(48,160,"嵌入式",color_brown,color_black,&font_cute48);
	ui_write_string(24,208,"天气时钟",color_yellow,color_black,&font_cute48);
	ui_write_string(66,288,"Loding...",color_white,color_black,&font24_maple_bold);
}

