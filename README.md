# STM32F4 天气时钟（Weather Clock）

基于 **STM32F407VET6 + ST7789(240x320) + ESP8266(AT 固件) + AHT20** 的桌面天气时钟。
开机自动连接 WiFi、SNTP 网络对时，主页显示日期/星期/时间、室内温湿度与室外天气。

## 功能

- 时间与日期：STM32 内部 RTC（LSE 32.768kHz 晶振，VBAT 掉电走时）；LSE 起振失败时自动回退 LSI 并打印告警，屏幕仍可正常显示。
- 室内温湿度：AHT20（I2C2），约每 3 秒刷新一次。
- 室外天气：心知天气 now.json（1 分钟刷新），由 ESP8266 发起 HTTP 请求。
- 网络：ESP8266 AT 指令驱动 + SNTP 对时（失败自动重试）。
- 串口日志：USART1 115200，输出各模块状态，便于排查问题。

## 硬件与接线

| 模块 | 信号 | STM32 引脚 |
| --- | --- | --- |
| ST7789 | SPI2_SCK | PB13 |
| ST7789 | SPI2_MOSI | PC3 |
| ST7789 | SPI2_MISO | PC2（本驱动未使用） |
| ST7789 | CS | PE2 |
| ST7789 | RESET | PE3 |
| ST7789 | DC | PE4 |
| ST7789 | BLK 背光 | PE5 |
| ESP8266 | USART2_TX → 模块 RX | PA2 |
| ESP8266 | USART2_RX ← 模块 TX | PA3 |
| AHT20 | I2C2_SCL | PB10 |
| AHT20 | I2C2_SDA | PB11 |
| 调试串口 | USART1（115200） | PA9 / PA10 |

ESP8266 波特率 115200，AT 固件建议 ESP-AT 2.x（需支持 `AT+CWSTATE?`）。

## 克隆与快速开始

```
git clone https://github.com/seven171717se-lang/stm32f407_weather_clock.git
cd stm32f407_weather_clock

# 生成自己的配置文件（Windows: copy app\app_config.example.h app\app_config.h）
cp app/app_config.example.h app/app_config.h
```

填好 `app/app_config.h`（见下一节）后，用 Keil MDK5 打开 `mdk/stm32f407.uvprojx`，Rebuild 并下载，最后按 RST 复位。

## 配置（必读）

所有凭据都集中在 `app/app_config.h`，该文件已加入 `.gitignore`，不会提交到仓库；仓库里只保留模板 `app/app_config.example.h`。

需要填写的内容：

- `WIFI_SSID` / `WIFI_PASSWORD`：你的 2.4GHz WiFi 名称与密码（密码 8~63 位）。
- `SENIVERSE_KEY`：心知天气 API Key，免费注册 <https://www.seniverse.com>。
- `WEATHER_CITY`：城市，可用拼音（如 `Yibin`）或 Location ID。

## 编译与烧录

1. Keil MDK5 打开 `mdk/stm32f407.uvprojx`（外部晶振 8MHz，工程已定义 `HSE_VALUE=8000000`）。
2. `Project → Rebuild all target files`，确认无 error。
3. 用 ST-Link / J-Link 下载，然后按 RST 复位。

上电流程：欢迎页 → WiFi 连接页 → 主页面。

## 串口日志示例

```
[SYS] Bulid Date:... ...
[AT] inited
[WIFI] inited
[SNTP] inited
[WIFI] connecting
 [WIFI] connected
 [WIFI] SSID:xxx, BSSID: xx:xx:xx:xx:xx:xx, Channel: 6, RSSI: -47
[SNTP] sync time: ...
[AHT20] Temperature: 25.3, Humidity: 48.2
[WEATHER] Yibin, Qing, 22
```

## 目录结构

```
app/         应用层：main、主循环、页面(欢迎/错误/WiFi/主页)、WiFi 流程、天气解析
driver/      设备驱动：st7789、esp_at、aht20、rtc、console、cpu_tick
firmware/    ST 标准外设库 + CMSIS + 启动文件
mdk/         Keil 工程文件
third_lib/   预留
```

## 已知取舍

- 主循环里的 HTTP 请求是阻塞式的，最长约 20 秒（含重试），这段时间秒显示会停顿。
- WiFi 连接超时会停在错误页并原地循环，需要按 RST 重新上电；目前没有自动重连。
- RTC 默认使用 LSE；若晶振起振失败会自动回退到 LSI 继续运行（精度下降，靠每天 SNTP 对时纠正），不会黑屏。

## 注意事项

- 源码为 **GB2312/ANSI** 编码，请在 Keil 中保持该编码，不要另存为 UTF-8，否则汉字字模取字与显示会异常。GitHub 网页查看中文注释可能显示为乱码，属正常现象。
- ESP8266 仅支持 2.4GHz 频段，5GHz 热点无法连接。
- WiFi 名称/密码含中文时会与 GB2312 源码编码冲突（AT 指令按 UTF-8 解析），建议使用英文热点名与密码。
- 仓库不包含编译产物，`app/app_config.h` 需自行生成。

## 许可证

- `app/` 与 `driver/` 下的代码采用 **MIT** 许可证，详见 `LICENSE`。
- `firmware/` 下的 ST 标准外设库与 CMSIS 版权归 STMicroelectronics 所有，遵循其 BSD-3-Clause 许可，请保留原版权头。
- 本项目参考了教程配套代码（模板工程）与心知天气 API 文档。
