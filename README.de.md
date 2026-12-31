# InstallerX Revived für Magisk

[English](README.md) | [Русский](README.ru.md) | [简体中文](README.zh-CN.md) | [Español](README.es.md) | [日本語](README.ja.md) | **Deutsch**

[![Release](https://img.shields.io/github/v/release/EpicMorg/InstallerX-Revived-Magisk?style=flat-square&logo=github&label=release)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/EpicMorg/InstallerX-Revived-Magisk/total?style=flat-square)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases)
[![Build](https://img.shields.io/github/actions/workflow/status/EpicMorg/InstallerX-Revived-Magisk/build.yml?style=flat-square&logo=githubactions&logoColor=white&label=build)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/actions/workflows/build.yml)
[![License](https://img.shields.io/github/license/EpicMorg/InstallerX-Revived-Magisk?style=flat-square)](LICENSE)

[![Android](https://img.shields.io/badge/Android-8.0%2B-3DDC84?style=flat-square&logo=android&logoColor=white)](https://developer.android.com/about/versions)
[![Magisk](https://img.shields.io/badge/Magisk-supported-00AF9C?style=flat-square&logo=magisk&logoColor=white)](https://github.com/topjohnwu/Magisk)
[![KernelSU](https://img.shields.io/badge/KernelSU-supported-1E88E5?style=flat-square)](https://github.com/tiann/KernelSU)
[![APatch](https://img.shields.io/badge/APatch-supported-F57C00?style=flat-square)](https://github.com/bmax121/APatch)

Ersetzt den Paketinstaller des Systems durch [InstallerX Revived](https://github.com/wxxsfxyzm/InstallerX-Revived). Funktioniert mit den Installern von AOSP, Google und MIUI/HyperOS und wählt automatisch den passenden aus.

Neue InstallerX-Versionen werden automatisch aus dem Quellcode gebaut, und dein Root-Manager bietet dir das Update an.

## Installation

1. Lade die Zip-Datei von [Releases](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases) herunter.
2. Installiere sie in deinem Root-Manager.
3. Starte das Gerät neu.

Du nutzt schon ein anderes InstallerX-Modul? Installiere dieses einfach darüber. Falls vorher etwas entfernt werden muss, fragt der Installer nach: **Lauter** zum Fortfahren, **Leiser** zum Abbrechen. Die Einstellungen von InstallerX können dabei zurückgesetzt werden.

## Stabil oder Preview

Normale Releases folgen den stabilen InstallerX-Versionen. Zip-Dateien mit `-preview` im Namen folgen den Vorabversionen: neuer, aber weniger getestet. Zum Wechseln installierst du einfach die andere Zip-Datei.

`5.0.0-26.09` bedeutet: Modulversion 5.0.0 mit InstallerX 26.09.

## Vergleich

| | Dieses Modul | 4PDA-Versionen (>=4.3.27) | [Modul von ByteJuno](https://github.com/ByteJuno/InstallerX-Revived-AOSP-Module) ([4PDA](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=146536427)) |
|---|:---:|:---:|:---:|
| AOSP-Installer | ✅ | ✅ | ✅ |
| Installer von Google und MIUI | ✅ | ✅ | ❌ |
| Automatisch aus dem Quellcode gebaut | ✅ | ❌ | ✅ |
| Updates im Root-Manager | ✅ | ❌ | ✅ |
| Getrennte Kanäle für Stable und Preview | ✅ | ❌ | ❌ |
| Derselbe Signaturschlüssel für alle Versionen | ✅ | ❌ | ✅ |
| Bietet an, andere InstallerX-Module zu ersetzen | ✅ | ❌ | ❌ |

Stand: Dezember 2026. Falls sich etwas geändert hat, erstelle ein Issue, und wir korrigieren die Tabelle.

## Gut zu wissen

- Du möchtest Module direkt mit InstallerX installieren? Aktiviere die Modulinstallation in den Labor-Einstellungen und wähle Root als Autorisierer.
- Das Gerät startet nicht mehr? Nutze den abgesicherten Modus deines Root-Managers oder erstelle im Recovery die leere Datei `/data/adb/modules/InstallerX_Revived/disable`.
- Wir testen auf Xiaomi-Geräten. Die ColorOS-Unterstützung stammt aus dem ursprünglichen Modul. Wir konnten sie selbst nicht prüfen und freuen uns über Rückmeldungen.

## Autoren

**BigBoss** und [**anonim52521**](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=142091911) (4PDA, ursprüngliches Modul bis 4.1.8) · [**kilo3528**](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=146731722) (4PDA, die 4.3.x-Versionen, auf denen dieses Modul basiert) · [**EpicMorg**](https://github.com/EpicMorg) (automatische Builds und Pflege)

## Dank

An [wxxsfxyzm](https://github.com/wxxsfxyzm) und alle Mitwirkenden für InstallerX Revived · an [ByteJuno](https://github.com/ByteJuno) für die Idee, aus dem Quellcode zu bauen · an die 4PDA-Community fürs Testen

## Lizenz

[GPL-3.0](LICENSE), wie bei InstallerX Revived.
