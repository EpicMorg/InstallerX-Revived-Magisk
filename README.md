# InstallerX Revived for Magisk

**English** | [Русский](README.ru.md) | [简体中文](README.zh-CN.md) | [Español](README.es.md) | [日本語](README.ja.md) | [Deutsch](README.de.md)

[![Release](https://img.shields.io/github/v/release/EpicMorg/InstallerX-Revived-Magisk?style=flat-square&logo=github&label=release)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/EpicMorg/InstallerX-Revived-Magisk/total?style=flat-square)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases)
[![Build](https://img.shields.io/github/actions/workflow/status/EpicMorg/InstallerX-Revived-Magisk/build.yml?style=flat-square&logo=githubactions&logoColor=white&label=build)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/actions/workflows/build.yml)
[![License](https://img.shields.io/github/license/EpicMorg/InstallerX-Revived-Magisk?style=flat-square)](LICENSE)

[![Android](https://img.shields.io/badge/Android-8.0%2B-3DDC84?style=flat-square&logo=android&logoColor=white)](https://developer.android.com/about/versions)
[![Magisk](https://img.shields.io/badge/Magisk-supported-00AF9C?style=flat-square&logo=magisk&logoColor=white)](https://github.com/topjohnwu/Magisk)
[![KernelSU](https://img.shields.io/badge/KernelSU-supported-1E88E5?style=flat-square)](https://github.com/tiann/KernelSU)
[![APatch](https://img.shields.io/badge/APatch-supported-F57C00?style=flat-square)](https://github.com/bmax121/APatch)

Replaces the stock package installer with [InstallerX Revived](https://github.com/wxxsfxyzm/InstallerX-Revived). Works with the AOSP, Google and MIUI/HyperOS installers and picks the right one for you.

New InstallerX releases are picked up and built from source automatically, and your root manager will offer the update.

## Install

1. Grab the zip from [Releases](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases).
2. Flash it in your root manager.
3. Reboot.

Already using another InstallerX module? Just flash this one on top. If something has to be removed first, the installer will ask: **Volume Up** to continue, **Volume Down** to cancel. InstallerX settings may be reset.

## Stable or preview

Regular releases follow stable InstallerX versions. Zips with `-preview` in the name follow the upstream previews: newer, but less tested. To switch, flash the other zip.

`5.0.0-26.09` means module version 5.0.0 with InstallerX 26.09 inside.

## How it compares

| | This module | 4PDA builds (>=4.3.27) | [ByteJuno's module](https://github.com/ByteJuno/InstallerX-Revived-AOSP-Module) ([4PDA](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=146536427)) |
|---|:---:|:---:|:---:|
| AOSP installer | ✅ | ✅ | ✅ |
| Google and MIUI installers | ✅ | ✅ | ❌ |
| Built from source automatically | ✅ | ❌ | ✅ |
| Updates in the root manager | ✅ | ❌ | ✅ |
| Separate stable and preview channels | ✅ | ❌ | ❌ |
| Same signing key for every build | ✅ | ❌ | ✅ |
| Offers to replace other InstallerX modules | ✅ | ❌ | ❌ |

Checked in December 2026. If something has changed since then, open an issue and we'll fix the table.

## Good to know

- Want to flash modules from InstallerX itself? Enable module flashing in its Laboratory settings and set the authorizer to Root.
- Phone doesn't boot? Use your root manager's safe mode, or create an empty file `/data/adb/modules/InstallerX_Revived/disable` from recovery.
- We test on Xiaomi phones. ColorOS support comes from the original module and we haven't been able to check it ourselves, so reports are welcome.

## Authors

**BigBoss** and [**anonim52521**](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=142091911) (4PDA, original module up to 4.1.8) · [**kilo3528**](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=146731722) (4PDA, 4.3.x versions this one is based on) · [**EpicMorg**](https://github.com/EpicMorg) (automated builds and maintenance)

## Thanks

[wxxsfxyzm](https://github.com/wxxsfxyzm) and contributors for InstallerX Revived · [ByteJuno](https://github.com/ByteJuno) for the idea of building from source · the 4PDA community for testing

## License

[GPL-3.0](LICENSE), same as InstallerX Revived.
