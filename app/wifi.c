#include "esp_at.h"
#include "stdio.h"
#include "page.h"
#include <stdint.h>
#include "cpu_tick.h"
#include "app.h"

void wifi_init(void)
{
    if (!esp_at_init())
    {
        printf("[AT] init failed\n");
        goto err;
    }
    printf("[AT] inited\n");
    
    if (!esp_at_wifi_init())
    {
        printf("[WIFI] init failed\n");
        goto err;
    }
    printf("[WIFI] inited\n");
    
    
    if (!esp_at_sntp_init())
    {
        printf("[SNTP] init failed\n");
        goto err;
    }
    printf("[SNTP] inited\n");
		
		return;
		err:
		error_page_display("WIFI Init Failed");
    while (1)
    {
			;
    }
}
 

void wifi_wait_connect(void)
{  
 	 printf("[WIFI] connecting\n");
   esp_at_connect_wifi(WIFI_SSID,WIFI_PASSWORD,NULL);


   for(uint32_t i = 0;i < 10 * 1000; i += 100)
	{ 
		cpu_delay_ms(100);
		esp_wifi_info_t wifi = { 0 };
		
    if (esp_at_get_wifi_info(&wifi) && wifi.connected)
    {
      printf(" [WIFI] connected\n");
			printf(" [WIFI] SSID:%s, BSSID: %s, Channel: %d, RSSI: %d\n"
			,wifi.ssid,wifi.bssid,wifi.channel,wifi.rssi);
        return;
    }
	}
		printf(" [WIFI] Connection Timeout\n");
		error_page_display("Connect WIFI Failed");
    while (1)
    {
			;
    }      

}
