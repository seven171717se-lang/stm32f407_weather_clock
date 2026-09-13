#ifndef __APP_CONFIG_H__
#define __APP_CONFIG_H__

/*
 * 模板文件：复制为 app_config.h 后填写你自己的配置
 *   1. 复制本文件为同目录下的 app_config.h
 *   2. 把下面的值替换成你自己的 WiFi 与天气 API 凭据
 * 说明：app_config.h 已加入 .gitignore，不会提交到 Git。
 */

/* ---- WiFi 名称与密码（ESP8266 仅支持 2.4GHz 频段） ---- */
#define WIFI_SSID       "your_wifi_ssid"
#define WIFI_PASSWORD   "your_wifi_password"

/* ---- 心知天气（Seniverse）API Key，免费申请：https://www.seniverse.com ---- */
#define SENIVERSE_KEY   "your_seniverse_key"

/* ---- 城市：心知天气 location 参数，支持拼音或 Location ID ---- */
#define WEATHER_CITY    "Yibin"

/* ---- 由上面两项拼出请求地址（相邻字符串字面量会自动拼接） ---- */
#define WEATHER_API_URL "https://api.seniverse.com/v3/weather/now.json?key=" SENIVERSE_KEY \
                        "&location=" WEATHER_CITY "&language=en&unit=c"

#endif /* __APP_CONFIG_H__ */
