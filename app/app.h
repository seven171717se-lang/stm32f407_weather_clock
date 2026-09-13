#ifndef __APP_H__
#define __APP_H__

#define APP_VERSION "V1.0"
/* WiFi 与天气 API 凭据统一在 app_config.h 中配置（该文件不提交 Git） */
#include "app_config.h"


#include <stdbool.h>

void wifi_init(void);
void wifi_wait_connect(void);

void main_loop_init(void);
void main_loop(void);
#endif /* __APP_H__ */


