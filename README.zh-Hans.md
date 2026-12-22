![Cedarflake Ame](docs/images/ame.png)

<p align="center"><a href="./README.md">English</a> | 简体中文 | <a href="./README.ja.md">日本語</a></p>

Ame 是一款面向日常使用的 Windows 本地图库，支持图片浏览、智能搜索、自动分类和重复图片整理。它直接管理电脑中已有的图片文件夹，提供时间轴浏览、收藏、相册和文件管理功能。软件免费、开源，采用 [Apache-2.0 许可证](LICENSE)。

![Ame 的图库、图片查看、搜索、相册、重复分组和文件整理界面](docs/images/ame-showcase.webp)

## 下载

Ame 支持 **Windows 11 x64 和 ARM64**，可选择以下版本：

| 版本 | 安装与更新 |
| --- | --- |
| <a href="https://apps.microsoft.com/detail/9NRXBZ70WGVX"><img src="https://get.microsoft.com/images/zh-cn%20dark.svg" alt="从 Microsoft Store 下载" width="200"></a> | 通过 Microsoft Store 安装和更新。 |
| **[MSI 安装版](https://github.com/Cedarflake/Cedarflake-Ame/releases)** | 包含图片分析模型、运行时和后台图库更新服务。安装需要管理员权限，支持应用内更新。 |
| **[便携版 ZIP](https://github.com/Cedarflake/Cedarflake-Ame/releases)** | 解压即可运行，在设置中开启相关功能时下载所需模型，支持应用内更新。 |

Intel、AMD 电脑选择 `x64`，Windows on Arm 电脑选择 `arm64`。从已安装的 x64 版 MSI 切换到 ARM64 版，需要先卸载 x64 版。

GitHub Releases 提供的包未签名。各版本的改动和已知限制见[发行说明](docs/releases/README.md)。

## 主要功能

### 浏览图库与回顾往年今日

把不同硬盘上的文件夹加入同一个图库，在照片墙和方格之间切换。按拍摄、创建、修改时间或文件名排序，沿时间轴跳转到某一天。添加、移动、修改或删除文件后，Ame 会自动同步变化，关闭期间的变动会在下次启动时同步。

**往年今日**按年份展示历年同一天的照片，可以用幻灯片回顾，也可以排除截图、指定文件夹或个别图片。

### 搜索图片与图片中的文字

用文件名、路径、一张参考图或一句描述找图，例如“海边的落日”。在文件夹或相册内搜索时，还可以按格式、日期、尺寸、文件大小和相机信息筛选。

想找一张截图时，直接搜索图中的文字。打开图片就能查看匹配位置，选取并复制所需的文字，精确到单个字。

### 相册与收藏

- **收藏夹和相册**适合手动挑选。为相册选择图标，把图片加入相册或移到另一个相册。
- **规则相册**保存搜索和筛选条件，例如某台相机拍摄的照片。打开相册时，Ame 会按条件重新查找，包括按文字描述搜索的结果。
- **智能相册**使用本地 SigLIP 2 模型自动分类。可以修改图标、分类名称和特征描述，或添加自己的词条。恢复全部内置词条时会保留自定义词条和启用状态。
- **人物相册**在本机将同一个人的照片归到一起。为人物命名，点头像就能查看照片。
- **拍摄地点**把带有 GPS 信息的照片标在离线地图上。点图钉或地点列表查看照片墙，返回时保留地图位置和缩放比例。

### 整理图片与检查画质

在**整理**中分别查看重复图片和相似图片，调整相似度判定的严格程度，比较组内图片和文件位置。图库也能合并完全相同的图片，或只显示重复组、相似组。

清理时可以处理单个组、选中的多个组或当前列表中的所有组。重复图片保留首选项，相似图片保留你选定的图片，未指定时保留自动选择的代表图。**画质检查**会标出可能模糊、过曝、欠曝或分辨率较低的图片，并为相似图片提供保留建议和理由。

在**整理模式**中逐张处理图片，或标记为“稍后整理”“无需整理”。支持撤销、重做，下次可以从上次的位置继续。

### 文件整理与元数据

- 批量复制、移动、重命名、移入回收站或永久删除文件。在操作记录中查看冲突、跳过和失败的项目，部分中断的操作可以继续。
- 按“目标文件夹／相册名／年份”归档，或用日期、来源文件夹、相册名、分类和自定义文字拼接目录。批量命名支持数字和字母序号，执行前可以预览结果并保存模板。
- 校正拍摄时间、编辑作者等信息，或清除拍摄时间、位置和相机等隐私信息。支持不超过 64 MiB 的 JPEG 和静态 PNG。默认保存副本，也可以选择直接修改原文件。

### 查看与对比

从资源管理器打开单张图片，即可浏览同一文件夹中的相邻图片。查看器支持缩放、适应窗口、实际大小、旋转、全屏、双图对比和缩略图切换。可以查看图片尺寸、格式、文件大小、路径、相机和日期，或将图片复制到剪贴板。返回图库时保留浏览位置。

### 功能与数据设置

Microsoft Store 和 MSI 版内置模型，默认开启全部 8 项分析功能。便携版默认检测重复图片和相似图片，按需下载模型。你可以在**设置 → 功能**中单独开关每一项，升级后保留你的选择。智能相册支持 GPU 加速，也可以指定显卡或使用 CPU。

在**设置 → 数据**中管理分析结果、缩略图和图库数据库。

Ame 采用 Material 3 设计，支持浅色、深色和跟随系统的主题，强调色跟随 Windows。界面提供简体中文、英语和日语，支持键盘快捷键和本地诊断信息导出。

## 从源码运行

在 Windows 11 x64 上构建需要 [`.fvmrc`](.fvmrc) 指定的 Flutter SDK、[rust-toolchain.toml](rust-toolchain.toml) 指定的 Rust 工具链，以及 Visual Studio 2022。安装 Visual Studio 时，请勾选「使用 C++ 的桌面开发」工作负载，并安装 Windows SDK 和 CMake 工具。在 Windows on Arm 设备上构建请参阅 [ARM64 构建指南](docs/acceptance/quality/commands.md#build-on-windows-arm64)。

安装 [FVM](https://fvm.app/documentation/getting-started/installation) 后，在仓库根目录依次运行以下命令。配置完成后，日常启动只需最后一条命令。

```powershell
fvm use
fvm flutter pub get --enforce-lockfile
fvm flutter run -d windows
```

界面使用 Flutter 和 Material 3 构建。Rust 负责图库索引、文件跟踪、预览、图片分析和文件操作，图库数据存储在 SQLite 中。

更多信息见[路线图](docs/roadmap.md)、[开发指南](docs/development/repository-layout.md)、[构建与测试命令](docs/acceptance/quality-gates.md)和[架构说明](docs/architecture/README.md)。

## 致谢

感谢 OpenAI 通过 [Codex for Open Source](https://developers.openai.com/community/codex-for-oss) 计划为 Ame 的开发与维护提供支持。

## 许可证

版权所有 © 2026 Cedarflake Ame 贡献者。

除另有说明外，Cedarflake Ame 使用 [Apache 许可证 2.0](LICENSE)（`Apache-2.0`）。第三方代码、依赖项、模型权重和资源各自适用其原有的许可证和声明。

Ame 的标志、应用图标和字标归各自的权利人所有。介绍或评测 Ame、编写教程时，可按[展示条款](EULA.md#third-party-display)（英文）使用这些标识、[清单中的截图](docs/images/README.md)以及自己的截图或录屏。批评性评论同样适用。为其他产品投放广告需另行授权。

使用条款见[最终用户许可协议](EULA.md)（英文）。
信息处理方式见[隐私声明](PRIVACY.md)（英文）。
