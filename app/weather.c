 #include <stdbool.h>
#include <stdint.h>
#include <string.h>
#include <stdlib.h>
#include <stdio.h>
#include "weather.h"

bool parse_seniverse_response(const char *response, weather_info_t *info)
{
	response = strstr(response, "\"results\":");
	if (response == NULL)
		return false;

	const char *location_response = strstr(response, "\"location\":");
	if (location_response == NULL)
		return false;

	const char *name_response = strstr(location_response, "\"name\":");
	if (name_response == NULL || sscanf(name_response, "\"name\":\"%31[^\"]\"", info->city) != 1)
	{
		return false;
	}

	const char *path_response = strstr(location_response, "\"path\":");
	if (path_response)
	{
		sscanf(path_response, "\"path\":\"%127[^\"]\"", info->loaction);
	}

	const char *now_response = strstr(response, "\"now\":");
	if (now_response == NULL)
		return false;

	const char *text_response = strstr(now_response, "\"text\":");
	if (text_response == NULL || sscanf(text_response, "\"text\":\"%15[^\"]\"", info->weather) != 1)
	{
		return false;
	}

	const char *code_response = strstr(now_response, "\"code\":");
	if (code_response == NULL || sscanf(code_response, "\"code\":\"%d\"", &info->weather_code) != 1)
	{
		return false;
	}

	char temperature_str[16] = { 0 };
	const char *temperature_response = strstr(now_response, "\"temperature\":");
	if (temperature_response == NULL || sscanf(temperature_response, "\"temperature\":\"%15[^\"]\"", temperature_str) != 1)
	{
		return false;
	}
	info->temperature = atof(temperature_str);

	return true;
}
