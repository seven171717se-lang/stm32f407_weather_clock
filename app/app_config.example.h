#ifndef __APP_CONFIG_H__
#define __APP_CONFIG_H__

/*
 * Template for app/app_config.h.
 *
 *   cp app/app_config.example.h app/app_config.h
 *
 * then replace the placeholder values below. app/app_config.h is listed in
 * .gitignore, so your real credentials are never committed.
 *
 * NOTE: keep this header ASCII-only, the values end up inside C string
 * literals and the Keil AC5 compiler on this project is configured for ASCII.
 */

/* Wi-Fi access point the board joins on boot. */
#define WIFI_SSID           "your-wifi-ssid"
#define WIFI_PASSWORD       "your-wifi-password"

/*
 * Seniverse (Xinzhi Weather) API key used by the outdoor weather widget.
 * Register at https://www.seniverse.com/ and copy the key from the console.
 */
#define WEATHER_API_KEY     "your-seniverse-api-key"

/*
 * City shown on the main page. Use the pinyin form ("Yibin", "Hefei") or the
 * Seniverse location id ("WTEMH46Z5N09"); the value is inserted into the
 * request URL verbatim, so non-ASCII names would need URL encoding.
 */
#define WEATHER_LOCATION    "Yibin"

#endif /* __APP_CONFIG_H__ */
