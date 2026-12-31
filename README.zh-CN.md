# InstallerX Revived Magisk 模块

[English](README.md) | [Русский](README.ru.md) | **简体中文** | [Español](README.es.md) | [日本語](README.ja.md) | [Deutsch](README.de.md)

[![Release](https://img.shields.io/github/v/release/EpicMorg/InstallerX-Revived-Magisk?style=flat-square&logo=github&label=release)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/EpicMorg/InstallerX-Revived-Magisk/total?style=flat-square)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases)
[![Build](https://img.shields.io/github/actions/workflow/status/EpicMorg/InstallerX-Revived-Magisk/build.yml?style=flat-square&logo=githubactions&logoColor=white&label=build)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/actions/workflows/build.yml)
[![License](https://img.shields.io/github/license/EpicMorg/InstallerX-Revived-Magisk?style=flat-square)](LICENSE)

[![Android](https://img.shields.io/badge/Android-8.0%2B-3DDC84?style=flat-square&logo=android&logoColor=white)](https://developer.android.com/about/versions)
[![Magisk](https://img.shields.io/badge/Magisk-supported-00AF9C?style=flat-square&logo=magisk&logoColor=white)](https://github.com/topjohnwu/Magisk)
[![KernelSU](https://img.shields.io/badge/KernelSU-supported-1E88E5?style=flat-square)](https://github.com/tiann/KernelSU)
[![APatch](https://img.shields.io/badge/APatch-supported-F57C00?style=flat-square)](https://github.com/bmax121/APatch)

用 [InstallerX Revived](https://github.com/wxxsfxyzm/InstallerX-Revived) 替换系统自带的软件包安装程序。支持 AOSP、Google 和 MIUI/HyperOS 的安装程序，刷入时会自动选择合适的版本。

InstallerX 发布新版本后，本模块会自动从源码构建，Root 管理器会提示更新。

## 安装

1. 从 [Releases](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases) 下载 zip。
2. 在 Root 管理器中刷入。
3. 重启手机。

已经装了其他 InstallerX 模块？直接刷入本模块即可。如果需要先移除旧的内容，安装脚本会询问：按**音量加**继续，按**音量减**取消。InstallerX 的设置可能会被重置。

## 稳定版与预览版

普通版本跟随 InstallerX 的稳定版。文件名带 `-preview` 的 zip 跟随上游预览版：更新更快，但测试较少。想切换的话，刷入另一种 zip 就行。

`5.0.0-26.09` 表示模块版本为 5.0.0，内含 InstallerX 26.09。

## 对比

| | 本模块 | 4PDA 版本（>=4.3.27） | [ByteJuno 的模块](https://github.com/ByteJuno/InstallerX-Revived-AOSP-Module) ([4PDA](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=146536427)) |
|---|:---:|:---:|:---:|
| AOSP 安装程序 | ✅ | ✅ | ✅ |
| Google 和 MIUI 安装程序 | ✅ | ✅ | ❌ |
| 自动从源码构建 | ✅ | ❌ | ✅ |
| 在 Root 管理器中更新 | ✅ | ❌ | ✅ |
| 稳定版和预览版分开更新 | ✅ | ❌ | ❌ |
| 所有版本使用同一签名密钥 | ✅ | ❌ | ✅ |
| 可替换其他 InstallerX 模块 | ✅ | ❌ | ❌ |

以上信息核对于 2026 年 12 月。如果情况有变，欢迎提 issue，我们会更新表格。

## 小提示

- 想直接用 InstallerX 刷模块？请在它的“实验室”设置中开启模块刷写，并将授权器设为 Root。
- 手机无法开机？使用 Root 管理器的安全模式，或在 Recovery 中创建空文件 `/data/adb/modules/InstallerX_Revived/disable`。
- 我们在小米手机上测试。ColorOS 支持来自原模块，我们自己还没有条件验证，欢迎反馈。

## 作者

**BigBoss** 和 [**anonim52521**](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=142091911)（4PDA，4.1.8 及之前的原模块）· [**kilo3528**](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=146731722)（4PDA，本模块所基于的 4.3.x 版本）· [**EpicMorg**](https://github.com/EpicMorg)（自动构建与维护）

## 致谢

感谢 [wxxsfxyzm](https://github.com/wxxsfxyzm) 和各位贡献者开发 InstallerX Revived · 感谢 [ByteJuno](https://github.com/ByteJuno) 提供从源码构建的思路 · 感谢 4PDA 社区的测试

## 许可证

[GPL-3.0](LICENSE)，与 InstallerX Revived 相同。
