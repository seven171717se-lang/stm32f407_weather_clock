#ifndef __WIFI_H__
#define __WIFI_H__

/* WIFI_SSID / WIFI_PASSWORD live in app_config.h (untracked, see .gitignore). */
#include "app_config.h"

void wifi_init(void);
void wifi_wait_connect(void);


#endif /* __WIFI_H__ */
