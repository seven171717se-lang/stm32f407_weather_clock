# STM32F4 智能天气时钟（FreeRTOS）

基于 **STM32F407VET6 + ST7789（240×320）+ ESP32-C3（ESP-AT 固件）+ AHT20** 的桌面天气时钟。
开机自动连接 Wi-Fi、SNTP 网络对时，主页显示日期时间、室内温湿度与室外天气，全部界面在 FreeRTOS 上由一个 UI 线程串行刷新。

![状态](https://img.shields.io/badge/MCU-STM32F407VET6-blue) ![RTOS](https://img.shields.io/badge/RTOS-FreeRTOS-green) ![IDE](https://img.shields.io/badge/IDE-Keil%20MDK5-orange)

---

## 功能

| 模块 | 说明 |
|---|---|
| 时间 | STM32 内部 RTC（LSE 32.768 kHz + VBAT 掉电走时），每秒刷新 |
| 授时 | ESP-AT SNTP，每小时同步一次（时区 +8） |
| 室内环境 | AHT20（I2C2），每 3 秒采样一次温度与湿度 |
| 室外天气 | 心知天气 `now.json`，经 ESP-AT `AT+HTTPCLIENT` 走 HTTPS，每 1 分钟刷新 |
| 网络状态 | 每 5 秒查询 Wi-Fi 状态，SSID 变化时才重绘 |
| 界面 | 欢迎页 → Wi-Fi 连接页 → 主页面；初始化失败进入错误页 |
| 日志 | USART1（115200）+ DMA 输出，带 `[SYS] [AT] [SNTP] [WEATHER] [AHT20]` 标签 |

## 硬件

| 器件 | 型号 | 接口 |
|---|---|---|
| 主控 | STM32F407VET6（Cortex-M4，168 MHz） | — |
| 显示 | ST7789 240×320 IPS | SPI2，21 MHz（APB2 84 MHz ÷ 4） |
| 温湿度 | AHT20 | I2C2，100 kHz |
| 联网 | ESP32-C3（ESP-AT 2.x） | USART2，115200 |
| 调试串口 | USB-TTL | USART1，115200 |

### 引脚分配

| 功能 | 引脚 | 说明 |
|---|---|---|
| ST7789 SCL | PB13 | SPI2_SCK |
| ST7789 SDA | PC3 | SPI2_MOSI |
| ST7789 CS / RST / DC / BL | PE2 / PE3 / PE4 / PE5 | 软件片选 |
| AHT20 SCL / SDA | PB10 / PB11 | I2C2 |
| ESP32 TX / RX | PA2 / PA3 | USART2 |
| 日志 TX / RX | PA9 / PA10 | USART1 |
| 按键 | 见 `driver/key` | EXTI 上升沿 + 软件消抖 |

## 软件架构

```
┌──────────────── 5 个软件定时器（Tmr Svc，prio 9）────────────────┐
│  time_sync 1 h │ time_update 1 s │ inner 3 s │ wifi 5 s │ weather 1 min │
└────────┬──────────────────────────────────────────────────────────┘
         │ 回调只做投递，不在定时器里做耗时操作
         ▼
   workqueue 任务（prio 5，队列深 16）
         │ SNTP / HTTPS / AHT20 采样等阻塞业务
         ▼
   ui_fill_color / ui_write_string / ui_draw_image
         │ ui_queue（深 16，struct + union 消息体）
         ▼
   UI 任务（prio 8，栈 2048 word，唯一刷屏者）
         │ 独占 SPI2（21 MHz）
         ▼
   ST7789 240×320
```

| 任务 | 优先级 | 栈（word） | 职责 |
|---|---|---|---|
| init | 9 | 1024 | 板级初始化 + 页面引导，完成后自删 |
| ui | 8 | 2048 | 消费 UI 消息，独占显示总线 |
| workqueue | 5 | 1024 | 后台业务（授时、天气、传感器） |
| Tmr Svc | 9 | 128 | 软件定时器服务 |

RTOS 配置：tick 1 kHz、`configMAX_PRIORITIES = 10`、heap 92 KB。

## 关键设计

**1. UI 单线程 + 消息队列**
所有对 ST7789 的访问都收敛到 UI 任务，业务代码只投递消息。
消息体是 `struct + union`（刷色 / 写字 / 画图三选一），避免为每种操作定义一套接口；
字符串在投递时 `pvPortMalloc` 拷贝、由 UI 任务 `vPortFree` 释放，防止调用方栈上的临时缓冲被提前复用。

**2. 软件定时器只做“发布”，workqueue 做“执行”**
定时器回调要求快进快出，SNTP、HTTPS、AHT20 等待都属于阻塞操作，
统一丢给 workqueue 执行，定时器不阻塞、UI 不抢占。

**3. 字段级刷新 + memcmp 去重**
页面不是整屏重绘，而是按字段（时间 / 日期 / 室内温度 / 室内湿度 / 城市 / 天气 / 图标 / SSID）分别接口；
业务侧先与上一份数据 `memcmp`，相同则直接返回，数据没变就不占 SPI 带宽。

**4. ESP-AT 收发模型**
命令经 DMA（DMA1_Stream6）发送，接收走 USART2 中断逐行拼包；
`OK / ERROR / busy p... / ready` 四种应答匹配，命中即释放二值信号量，等待超时返回失败。
发送不等待 DMA 完成，超时时间覆盖整条命令链路；HTTP 请求单独给 15 秒超时。

**5. 字库结构体**
`font_t { ascii_map, ascii_model, chinese[], size }`：ASCII 用映射表反查字模偏移，中文按“字符 → 字模”查表；
渲染时用 `utf8_char_length()` 逐字节判定字符长度，再决定走 ASCII 还是中文分支，因此中英文混排不需要额外转码。
工程内置 10 档 Maple Mono 字号（16/20/24/32/54/64/76 等）与一套手写体大字号。

## 资源占用

| 项目 | 数值 |
|---|---|
| Flash（Code + RO + RW） | 264,164 B ≈ **258 KB**（F407VE 512 KB） |
| RAM（RW + ZI） | 110,848 B ≈ **108 KB**（可用 128 KB） |
| FreeRTOS heap | 92 KB |
| 应用与驱动代码 | 约 **2,100 行**（37 个 .c/.h，不含字模与图片数组） |

> 字模与图标以 C 数组形式编进固件，源码体积约 1.2 MB，是 Flash 占用的主要来源。

## 目录结构

```
app/            应用层
  main.c          创建 init 任务并启动调度器
  app.c           业务：5 个定时器 + 4 个业务函数
  ui.c            UI 线程与消息队列
  workqueue.c     后台任务队列
  board.c         时钟/外设/日志初始化、断言钩子
  wifi.c          Wi-Fi 与 SNTP 启动流程
  weather.c       心知天气 JSON 解析
  app_config.h            本地凭据（不入库，由模板复制而来）
  app_config.example.h    配置模板
  page/           欢迎页 / 连接页 / 主页 / 错误页
  font/           字模（Maple Mono 多字号）
  image/          图标与背景图
driver/         设备驱动
  st7789/ 显示    aht20/ 温湿度    esp_at/ AT 指令
  rtc/    时钟    console/ 日志    tim_delay/ 微秒延时
  key/ led/ 按键与指示灯
firmware/       ST 标准外设库 + CMSIS
third_lib/      FreeRTOS 内核与移植层
mdk/            Keil 工程
  .vscode/        编译/烧录/调试任务（tasks.json、launch.json、keil_build.ps1）
.gitignore      构建产物与本机凭据
LICENSE         MIT
```

## 编译与烧录

开发环境是 **VS Code + Keil AC5 工具链（UV4 命令行）+ ST-Link**，日常不用打开 uVision：
`mdk/.vscode/tasks.json` 把编译、烧录、清理都做成了任务，详见 `mdk/README_VSCODE.md`。

| 操作 | 快捷键 | 实际行为 |
|---|---|---|
| 增量编译 | `Ctrl+Shift+B` | `UV4 -b stm32f407.uvprojx` |
| 全量重编 | `Ctrl+Shift+P → Run Task` | `UV4 -r` |
| 烧录 | `Ctrl+Alt+F` | 先编译，再 `UV4 -f` 经 ST-Link 下载 |
| 烧录备用 | `Ctrl+Alt+G` | 先编译，再用 `STM32_Programmer_CLI` 下载并校验 |
| 调试 | `F5` | 下载后停在 `main` |

首次编译前：

1. 复制配置模板并填好自己的参数：

   ```bash
   cp app/app_config.example.h app/app_config.h
   ```

   在 `app/app_config.h` 里填 `WIFI_SSID` / `WIFI_PASSWORD`、心知天气 `WEATHER_API_KEY` 与城市 `WEATHER_LOCATION`。
   该文件已在 `.gitignore` 里，凭据不会被提交；仓库里只有 `app_config.example.h` 模板。
2. 编译确认 **0 error / 0 warning**；
3. 烧录后按 RST 复位。

> 也保留完整的 Keil 工程 `mdk/stm32f407.uvprojx`，习惯 uVision 的话直接打开即可，编译结果与命令行一致。
> 注意：`UV4` 任务运行期间不要同时用 uVision 打开同一工程，两者会抢 `Objects/` 下的中间文件和 ST-Link。

上电流程：欢迎页 → 连接 Wi-Fi（超时进错误页）→ SNTP 对时 → 主页面。

## 已知限制

- 天气固定 1 分钟轮询，没有退避与失败重试策略；
- Wi-Fi 断开只做状态检测与重绘，不会自动重连，需要复位；
- 无 OTA / Bootloader；
- 暂不支持低功耗待机。

## 后续计划

- [ ] Wi-Fi 断线自动重连（指数退避）
- [ ] 天气轮询失败退避，降低无效请求
- [ ] 增加 CAN / RS485 版本，适配工控场景
- [ ] 低功耗：STOP 模式 + RTC 唤醒

## 截图

> 待补充：主页面、连接页、错误页各一张实拍图。

| 主页面 | Wi-Fi 连接 | 错误页 |
|---|---|---|
| _待补_ | _待补_ | _待补_ |

## License

`app/` 与 `driver/` 下的代码为个人原创，采用 [MIT](LICENSE) 许可。

第三方组件保留各自许可：

| 目录 | 来源 | 许可 |
|---|---|---|
| `firmware/` | STMicroelectronics 标准外设库 + CMSIS | BSD-3-Clause |
| `third_lib/freertos/` | FreeRTOS Kernel | MIT |
| `app/font/` | 由 [Maple Mono](https://github.com/subframe7536/maple-font) 生成的 C 字模 | SIL OFL 1.1 |
| `app/image/` | 个人绘制/生成的图标与背景图 | 随本项目 MIT |
