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
| **[便携版 ZIP](https://github.com/Cedarflake/Cedarflake-Ame/releases)** | 解压即可运行，图片分析模型在首次使用时下载，支持应用内更新。 |

Intel、AMD 电脑选择 `x64`，Windows on Arm 电脑选择 `arm64`。从已安装的 x64 版 MSI 切换到 ARM64 版，需要先卸载 x64 版。

GitHub Releases 提供的包未签名。各版本的改动和已知限制见[发行说明](docs/releases/README.md)。

## 主要功能

### 图库浏览与自动同步

支持照片墙和方形网格布局，将不同文件夹、不同硬盘中的图片集中到同一个图库，也能按文件夹查看。支持拍摄时间、创建时间、修改时间和文件名排序，时间轴用于浏览不同日期的图片。

后台监测文件的新增、修改、移动和删除，自动更新图库；应用关闭期间发生的变化，也会在下次启动后同步。

### 图片搜索与筛选

支持文件名、路径、自然语言搜索和以图找图。搜索范围可限定到文件夹或相册，并组合文件格式、拍摄／创建／修改日期、图片尺寸、文件大小和相机信息等条件。

图库还提供仅显示重复组或相似组的筛选，保留图片墙和时间轴，便于在当前浏览范围内查找和比较。

### 智能相册

使用本地 SigLIP 2 模型自动分类图片，支持 GPU 加速。分类结果以智能相册呈现，并随图库变化更新。

支持编辑内置分类词条的名称和特征描述、添加自定义词条，以及恢复单项或全部内置词条。恢复全部内置词条时保留自定义词条和启用状态。

### 收藏、相册与整理模式

支持收藏、虚拟相册、自选相册图标，以及图片在相册之间的整理。收藏与相册独立，方便按不同用途组织图片。

整理模式区分待整理、稍后整理、已整理和已忽略，保存整理进度与浏览位置，支持下次继续整理，以及整理操作的撤销和重做。

### 重复与相似图片整理

分别识别文件内容完全相同和画面相似的图片，支持相似度严格程度调整。图库中的重复图片可合并显示或展开，组内可查看成员及文件位置、比较图片、设置首选和忽略分组。

支持组内清理、清理选中的组，以及当前列表的批量清理。重复图片清理保留首选图片，相似图片清理保留选定图片；未指定时保留自动选出的代表图片。

### 文件管理与按年整理

支持复制、移动、重命名、移入回收站和永久删除，提供批量操作、进度反馈和操作记录，部分中断操作可继续处理。

支持将相册中的实际文件按年份移动到文件夹，默认结构为“目标文件夹／相册名／年份”，年份沿用图库日期。文件冲突、跳过项目和失败结果会记录在操作结果中。

### 图片查看与对比

支持缩放、适应窗口、原始尺寸、画面旋转、全屏浏览和双图对比。缩略图条用于快速切换图片，退出预览后保留图库浏览位置。

图片信息包含格式、尺寸、文件大小、路径、相机信息和时间信息。预览中的图片可复制到系统剪贴板，供其他应用粘贴使用。

### 界面与桌面功能

采用 Material 3 界面，支持浅色、深色和跟随系统的主题，强调色跟随 Windows。提供简体中文、英语和日语界面，并支持键盘快捷操作和本地诊断信息导出。

## 从源码运行

在 Windows 11 x64 上构建需要[固定版本的 Flutter SDK](docs/architecture/0001-flutter-rust-desktop-stack.md#windows-sdk-and-renderer)（`06f1c243`，Flutter `3.51.0-1.0.pre-357`）、[rust-toolchain.toml](rust-toolchain.toml) 指定的 Rust 工具链，以及 Visual Studio 2022。安装 Visual Studio 时，请勾选「使用 C++ 的桌面开发」工作负载，并安装 Windows SDK 和 CMake 工具。在 Windows on Arm 设备上构建请参阅 [ARM64 构建指南](docs/acceptance/quality/commands.md#build-on-windows-arm64)。

```powershell
flutter pub get
flutter run -d windows
```

界面使用 Flutter 和 Material 3 构建。Rust 负责图库索引、文件跟踪、预览、图片分析和文件操作，图库数据存储在 SQLite 中。

更多信息见[路线图](docs/roadmap.md)、[开发指南](docs/development/repository-layout.md)、[构建与测试命令](docs/acceptance/quality-gates.md)和[架构说明](docs/architecture/README.md)。

## 致谢

[![Codex for Open Source](https://img.shields.io/badge/OpenAI-Codex%20for%20Open%20Source-000000)](https://developers.openai.com/community/codex-for-oss)

感谢 OpenAI 通过 [Codex for Open Source](https://developers.openai.com/community/codex-for-oss) 计划为 Ame 的开发与维护提供支持。

## 许可证

版权所有 © 2026 Cedarflake Ame 贡献者。

除另有说明外，Cedarflake Ame 使用 [Apache 许可证 2.0](LICENSE)（`Apache-2.0`）。第三方代码、依赖项、模型权重和资源各自适用其原有的许可证和声明。

使用条款见[最终用户许可协议](EULA.md)（英文）。
信息处理方式见[隐私声明](PRIVACY.md)（英文）。
