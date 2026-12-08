# 用 VS Code 一键「编译 + 烧录」（Keil MDK 工程）

> 工程：`mdk/stm32f407.uvprojx`（相对仓库根目录）
> 芯片：**STM32F407VETx**（Cortex-M4，Flash 512K @0x08000000，SRAM 128K + CCM 64K）
> 调试器：工程里配的是 **ST-Link**（`STLink\ST-LINKIII-KEIL_SWO.dll`，烧录算法 `STM32F4xx_512.FLM`）

## 0. 一分钟上手

用 VS Code 打开仓库里的 `mdk` 文件夹，然后：

| 想干什么 | 按什么 |
| --- | --- |
| 编译（增量） | **`Ctrl+Shift+B`** 或 **`Ctrl+Alt+B`** |
| 烧录（自动先编译） | **`Ctrl+Alt+F`** |
| 烧录备用（Keil 的 ST-Link 驱动不灵时） | **`Ctrl+Alt+G`** |
| 调试（先编译，下载后停在 `main`） | **`F5`** |
| 看编译报错 | **`Ctrl+Shift+M`**（Problems 面板，双击跳行） |

> 烧录前**先关掉 Keil uVision**，否则 ST-Link 会被 uVision 占住。
> 烧录/调试都需要开发板连接并上电。

## 1. 本机环境（实测探测，非猜测）

| 项目 | 结果 |
| --- | --- |
| Keil MDK | v5.37，`D:\stm32\Tools\keil5\keil5_core\UV4\UV4.exe`（µVision 5.37.0.0） |
| 编译器 | **AC5** = ARMCC `V5.06 update 7 (build 960)`，`D:\stm32\Tools\keil5\keil5_core\ARM\ARMCC\Bin` |
| **Pack 根目录** | `D:\stm32\Tools\keil5\keil5_pack`（由 `keil5_core\TOOLS.INI` 里的 `RTEPATH=` 指定，**不是** `ARM\PACK`——那个目录里没装包） |
| 已装 DFP | `Keil\STM32F4xx_DFP\3.1.1`，烧录算法在 `...\3.1.1\CMSIS\Flash\STM32F4xx_512.FLM` |
| ST-Link 驱动 | `D:\stm32\Tools\keil5\keil5_core\ARM\STLink\ST-LINKIII-KEIL_SWO.dll` + `STLinkUSBDriver.dll` |
| 烧录工具 | ①工程自带的 Keil ST-Link 驱动（`UV4 -f` 直接用）②`D:\stm32\Tools\CubeProgrammer\bin\STM32_Programmer_CLI.exe`（v2.16.0）③STM32CubeIDE 1.19.0 里的 `ST-LINK_gdbserver.exe` / `openocd.exe` / `arm-none-eabi-gdb.exe` |
| 实际调试器 | ST-LINK，SN `37FF71064E57343615C51143`，FW `V2J46S7`，Device ID `0x413` = STM32F405/407xx，Flash 512KB |
| J-Link | `D:\stm32\Tools\keil5\keil5_core\ARM\Segger\JLink.exe`（Keil 自带的一份，**没接 J-Link 硬件**） |
| pyocd | 未安装 |

## 2. 方案：`.vscode/tasks.json` + `UV4.exe` 命令行

选的是**备选 B（纯 tasks.json 调 UV4.exe）**，没上 EIDE，理由：

- EIDE 要先装扩展、再走图形界面的「导入 µVision 工程」向导，还会自己生成一套 `.eide` 构建数据库；
  你的 `uvprojx` 才是唯一事实来源，两套配置以后容易对不上。
- 你机器上的 `UV4.exe` 命令行本来就可用，用的还是同一个 AC5 编译器，
  **编译结果和 Keil 里按 F7 完全一致**，不存在“VSCode 里过、Keil 里不过”的问题。
- 烧录也不需要 Keil GUI：`UV4 -f` 直接调工程里已经配好的 ST-Link 驱动和 Flash 算法，
  等于复用你在 Keil 里已经调通的下载设置。
- 全部配置都是文件，可回滚、可复现，不依赖点界面。

唯一的代价：**跑批处理时不要同时开着 Keil uVision 打开同一个工程**（两个进程会抢 `Objects\` 里的中间文件和调试器），烧录前尤其要先关掉 Keil。

## 3. 怎么用

两种打开方式，任选：

- **只要一键编译烧录**：用 VS Code 打开仓库里的 `mdk` 文件夹，`Ctrl+Shift+B` 直接就是编译，不用选。
- **想同时看 app/ driver/ firmware/ 全部源码**：用 VS Code 打开
  `STM32F4_weather_clock.code-workspace`（该文件里已经列好两个目录），
  任务仍然来自 `mdk\.vscode\tasks.json`。

### 5 个任务

| 任务名 | 干什么 | 快捷键 / 入口 |
| --- | --- | --- |
| `编译 (Build)` | `UV4 -b` 增量编译，只重编改动过的文件 | `Ctrl+Shift+B`（默认生成任务）、`Ctrl+Alt+B` |
| `重新编译 (Rebuild All)` | `UV4 -r` 全量重编 | `Ctrl+Shift+P` → `Tasks: Run Task` |
| `烧录 (Flash)` | **`dependsOn: 编译 (Build)`**，然后用 `UV4 -f` 经 ST-Link 下载 | `Ctrl+Alt+F` |
| `烧录备用 (STM32CubeProgrammer)` | **`dependsOn: 编译 (Build)`**，然后用 `STM32_Programmer_CLI` 下载+校验 | `Ctrl+Alt+G` |
| `清理 (Clean)` | `UV4 -c` 删中间文件 | `Tasks: Run Task` |

> `Ctrl+Alt+B` / `Ctrl+Alt+F` / `Ctrl+Alt+G` 写在用户快捷键文件
> `C:\Users\yiqi\AppData\Roaming\Code\User\keybindings.json` 里，是全局的；
> 不想用就删掉那几行，`Ctrl+Shift+B` 不受影响。

### 成功 / 失败怎么判断

任务输出会先打印 UV4 的命令行，再把 `-o` 日志文件的内容**原样贴出来**，最后一行是结论：

```
[UV4] 返回码 = 0 ，耗时 3.2 秒
[UV4] 日志摘要：0 error / 0 warning
[UV4] 结果：成功（0 error / 0 warning）
```

UV4 返回码：`0`=无警告无错误，`1`=只有警告，`2`=有错误，`3`=致命错误。
本工程把 **0/1 都当成功**（只有 warning 不挡住烧录），`>=2` 返回非零码 → VS Code 里任务显示失败。
烧录任务还会额外看日志：**即使 UV4 返回 0，只要日志里有 `Failed` / `No ST-LINK` 之类字样，也会判为失败**。

编译报错会自动进 **Problems 面板**（`Ctrl+Shift+M`），双击跳到出错的那一行。

#### 烧录会自动重试一次

`UV4 -f` 用的是 Keil 自带的 ST-Link 驱动，**偶发第一次连接握手失败**，日志长这样：

```
Erase Failed!Internal command error
Internal command error
Error: Flash Download failed  -  "Cortex-M4"
```

本机反复复现：这种失败**原样重跑一次就成功**。所以 `keil_build.ps1` 里内置了重试：
`-Action flash`（keil 路径）时若日志出现 `Internal command error` / `Erase Failed`，**隔 1.5 秒自动再来一次**，
两次都失败才报错。日志里会看到 `[FLASH] 第 1 次失败：… 1.5 秒后自动重试…`。

如果是 `No ST-LINK detected`（真的没插调试器）这种硬故障，**不会**盲目重试，直接报错退出。
`-FlashTool cube` 路径（STM32CubeProgrammer 自己会复位重连）不需要重试。
改重试次数：设环境变量 `KEIL_FLASH_ATTEMPTS`。

`tasks.json` 里配了 **4 个 problemMatcher**，分别认这四种格式：

| matcher | 认的格式 | 例子 |
| --- | --- | --- |
| 1 编译错误 | `文件(行号): error: #编号: 说明` | `..\app\weather.c(57): error:  #20: identifier "xxx" is undefined` |
| 2 编译警告 | `文件(行号): warning: #编号: 说明` | `..\app\board.c(63): warning:  #1-D: last line of file ends without a newline` |
| 3 链接错误 | `文件: Error: 编号: 说明`（无行号） | `.\Objects\stm32f407.axf: Error: L6200E: Symbol main multiply defined (by ...)` |
| 4 链接警告 | `文件: Warning: 编号: 说明`（无行号） | `.\Objects\stm32f407.axf: Warning: L63xx: ...` |

> 这里必须用 4 个 matcher：VS Code 里 `pattern` 写成**数组**表示“多行顺序匹配”（第 1 行匹配 A、第 2 行匹配 B…），
> **不是“或”**。要表达“或”就得写成 `problemMatcher` 数组里的多个 matcher。

## 4. F5 调试（cortex-debug + ST-Link GDB Server）

`launch.json` 用的三件套都来自你机器上已装的 STM32CubeIDE 1.19.0：

- GDB Server：`...stlink-gdb-server.win32_2.2.200.202505060755\tools\bin\ST-LINK_gdbserver.exe`（v7.11.0）
- GDB：`...gnu-tools-for-stm32.13.3.rel1.win32_1.0.0.202411081344\tools\bin\arm-none-eabi-gdb.exe`（13.3）
- SVD（外设寄存器视图）：`...mcu.productdb.debug_...\resources\cmsis\STMicroelectronics_CMSIS_SVD\STM32F407.svd`

**踩过的坑（重要）**：`ST-LINK_gdbserver.exe` 必须在 `-cp` 指到的目录里找到 `STM32_Programmer_CLI.exe`。
cortex-debug 会把 `"stm32cubeprogrammer"` 的值直接当作 `-cp` 的参数传下去，所以：

- 写 `D:/stm32/Tools/CubeProgrammer` → 报 `Missing application STM32CubeProgrammer in "...\STM32_Programmer_CLI.exe"`
- 写 **`D:/stm32/Tools/CubeProgrammer/bin`** → 正常

实际生成的命令行（来自 `.vscode\gdbserver.log`）：

```
ST-LINK_gdbserver.exe -p 50000 -cp "D:/stm32/Tools/CubeProgrammer/bin" --swd --serial-number 37FF71064E57343615C51143 --halt
```

另外 `settings.json` 里开了 `cortex-debug.dbgServerLogfile`，把 GDB Server 的原始输出留到
`.vscode\gdbserver.log`，以后调试/烧录出问题可以直接看这个文件。

## 5. 文件清单

| 文件 | 作用 |
| --- | --- |
| `mdk\.vscode\tasks.json` | 5 个任务：编译 / 重新编译 / 烧录(dependsOn 编译) / 烧录备用(dependsOn 编译) / 清理；含 4 个 problemMatcher |
| `mdk\.vscode\keil_build.ps1` | 真正干活的脚本：拼 `UV4 -b/-r/-f/-c` 参数、写日志、解析返回码。也可以直接在终端跑 |
| `mdk\.vscode\launch.json` | F5 调试配置（cortex-debug + ST-Link GDB Server + SVD） |
| `mdk\.vscode\settings.json` | Keil Assistant 的 UV4 路径、`.uvprojx` 按 XML 显示、IntelliSense 默认 C99、GDB Server 日志 |
| `mdk\.vscode\c_cpp_properties.json` | IntelliSense：19 条 includePath + 75 个 defines，从 `uvprojx` 的 `IncludePath`/`Define` 提取 |
| `STM32F4_weather_clock.code-workspace` | 可选：一个窗口同时打开源码目录和 mdk 目录 |
| `mdk\.vscode\keil_*.log` | 每次任务的原始日志（`keil_build.log`/`keil_rebuild.log`/`keil_flash.log`/`keil_flash_cube.log`/`keil_clean.log`） |
| `mdk\.vscode\gdbserver.log` | F5 调试时 GDB Server 的原始输出（含编程/校验过程） |

改 Keil 安装路径：改 `keil_build.ps1` 顶部的 `$Uv4Path`；换工程文件：加 `-Project <xxx.uvprojx>`。

## 6. 验证记录（本机实测，全部有原始日志）

| 验证项 | 命令 | 结果 |
| --- | --- | --- |
| 编译 | `UV4 -b stm32f407.uvprojx -j0 -o keil_build.log` | 返回码 **0**，`0 Error(s), 0 Warning(s)` |
| 重新编译 | `UV4 -r ... -j0 -o keil_rebuild.log` | 返回码 **1**（只有警告），`0 Error(s), 4 Warning(s)` |
| 清理 | `UV4 -c ... -j0 -o keil_clean.log` | 返回码 **0**，日志 `Clean started/Clean done`，`Objects\stm32f407.axf` 被删 |
| 错误定位（编译错误） | 往 `console.c` 末尾加一行 `undefined_symbol_abc123` | 返回码 **2**，日志 `..\driver\console\console.c(117): error:  #20 ...` 被 matcher 1 解析成 **117 行**；改回后 SHA256 与原文件一致（连修改时间都还原），重新编译回到 0 error |
| 错误定位（链接错误） | **在工程副本里**加一个重复的 `main()`，真跑一次 UV4（不碰你原工程） | 真实日志 `.\Objects\stm32f407.axf: Error: L6200E: Symbol main multiply defined (by console.o and main.o).`，被 matcher 3 认出；副本已删除 |
| 误报检查 | 用同一套 matcher 解析干净日志 | 干净日志 **0 条问题** |
| 烧录分支逻辑 | 用桩程序模拟 UV4 输出（**不是真烧录**） | 日志出现 `Programming Done / Verify OK` → 判成功、退出码 0；日志出现 `No ST-LINK detected` 且返回码为 0 → 仍判失败、退出码 2 |
| **真实烧录（Keil 路径）** | `Ctrl+Alt+F` → `keil_build.ps1 -Action flash` → `UV4 -f` | 日志实测：**`Erase Done.` / `Programming Done.` / `Verify OK.`**，返回码 **0** |
| **真实烧录（Cube 备用路径）** | `keil_build.ps1 -Action flash -FlashTool cube` | 日志实测：**`Erasing internal memory sectors [0 5]` / `File download complete` / `Download verified successfully` / `MCU Reset`**，返回码 **0** |
| **F5 调试（整条链路）** | 在 VS Code 里按 `F5` | ① `preLaunchTask` 自动跑编译：`返回码 = 0`、`0 error / 0 warning`；② GDB Server 起在 `-p 50000`，STM32CubeProgrammer 报 `Erasing internal memory sectors [0 5]` → `File download complete`；③ 断在 `..\app\main.c:15`（`board_lowlevel_init();`，`reason breakpoint`），变量/调用堆栈/XPeripherals 面板全部正常 |
| **VS Code 里 `Ctrl+Alt+F` 一键烧录** | 在 VS Code 里按 `Ctrl+Alt+F`（真按键，不是模拟） | 任务 `powershell … keil_build.ps1 -Action flash` 起来 → 先跑 `编译 (Build)`（返回码 0）→ 再 `UV4 -f`；第一次真按键时复现了 `Erase Failed!Internal command error`（返回码 2），**第二次重跑即 `Erase Done. / Programming Done. / Verify OK.`（返回码 0）** —— 由此确认了上面的自动重试是必要的 |
| **自动重试逻辑（两种分支）** | 用桩程序伪造 UV4 输出（**不是真烧录**） | 分支① 首次报 `Internal command error`、二次成功 → 自动重试，桩被调用 **2 次**，脚本 exit 0；分支② 报 `No ST-LINK detected` → **不重试**，桩只调用 **1 次**，脚本 exit 2 |

烧录时的目标信息（来自 `gdbserver.log` 与 `STM32_Programmer_CLI`）：

```
ST-LINK SN  : 37FF71064E57343615C51143
ST-LINK FW  : V2J46S7
Voltage     : 3.29V
SWD freq    : 4000 KHz
Device ID   : 0x413
Device name : STM32F405xx/F407xx/F415xx/F417xx
Flash size  : 512 KBytes
Device CPU  : Cortex-M4
```

`-j0` 是“批处理、不弹对话框”，实测加了它以后即使编译报错也不会卡在弹窗上。
`-h`（看帮助）实测会卡住并把参数转给正在运行的 uVision，所以参数都以实际跑通为准。

## 7. 注意事项 / 已知坑

- **烧录/调试前先关掉 Keil uVision**：ST-Link 是独占的，uVision 开着会抢。
- **`UV4 -f` 偶发首次连接失败**：日志 `Erase Failed!Internal command error` / `Error: Flash Download failed - "Cortex-M4"`（返回码 2）。
  本机复现过两次（一次在 F5 调试会话之后，一次是 VS Code 里第一次按 `Ctrl+Alt+F`），**紧接着重跑必成功**。
  原因没完全定位（`Internal command error` 是 ST-Link 侧的握手/状态问题，疑似上次调试会话把目标留在异常状态）。
  **脚本已内置自动重试一次**，正常使用不用管；若两次都失败，改用 `Ctrl+Alt+G` 的 STM32CubeProgrammer 路径（每次实测都稳），
  或给开发板断电重上电。
- STM32CubeProgrammer 的下载进度条用的是特殊方块字符，日志里会显示成一片空白/方块（不是乱码，纯显示问题），
  关键行（`File download complete` / `Download verified successfully`）都是纯 ASCII，不受影响。
- 2 个 warning 是工程里原本就有的（`st7789.c` 里两个未用变量），没有动它们。
- 备用烧录命令（Keil 的 ST-Link 驱动不灵时用）：
  ```
  D:\stm32\Tools\CubeProgrammer\bin\STM32_Programmer_CLI.exe -c port=SWD -w Objects\stm32f407.axf -v -rst
  ```