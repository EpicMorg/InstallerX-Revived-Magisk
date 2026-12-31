# InstallerX Revived для Magisk

[English](README.md) | **Русский** | [简体中文](README.zh-CN.md) | [Español](README.es.md) | [日本語](README.ja.md) | [Deutsch](README.de.md)

[![Release](https://img.shields.io/github/v/release/EpicMorg/InstallerX-Revived-Magisk?style=flat-square&logo=github&label=release)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/EpicMorg/InstallerX-Revived-Magisk/total?style=flat-square)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases)
[![Build](https://img.shields.io/github/actions/workflow/status/EpicMorg/InstallerX-Revived-Magisk/build.yml?style=flat-square&logo=githubactions&logoColor=white&label=build)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/actions/workflows/build.yml)
[![License](https://img.shields.io/github/license/EpicMorg/InstallerX-Revived-Magisk?style=flat-square)](LICENSE)

[![Android](https://img.shields.io/badge/Android-8.0%2B-3DDC84?style=flat-square&logo=android&logoColor=white)](https://developer.android.com/about/versions)
[![Magisk](https://img.shields.io/badge/Magisk-supported-00AF9C?style=flat-square&logo=magisk&logoColor=white)](https://github.com/topjohnwu/Magisk)
[![KernelSU](https://img.shields.io/badge/KernelSU-supported-1E88E5?style=flat-square)](https://github.com/tiann/KernelSU)
[![APatch](https://img.shields.io/badge/APatch-supported-F57C00?style=flat-square)](https://github.com/bmax121/APatch)

Заменяет стандартный установщик приложений на [InstallerX Revived](https://github.com/wxxsfxyzm/InstallerX-Revived). Работает с установщиками AOSP, Google и MIUI/HyperOS и сам выбирает нужный вариант.

Новые версии InstallerX собираются из исходников автоматически, а обновление предложит ваш root-менеджер.

## Установка

1. Скачайте zip из [Releases](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases).
2. Прошейте его в root-менеджере.
3. Перезагрузитесь.

Уже стоит другой модуль InstallerX? Просто прошейте этот поверх. Если что-то нужно сначала удалить, установщик спросит: **громкость +** продолжает, **громкость −** отменяет. Настройки InstallerX могут сброситься.

## Стабильная версия или preview

Обычные релизы следуют за стабильными версиями InstallerX. Файлы с `-preview` в имени следуют за тестовыми: они новее, но хуже проверены. Чтобы перейти с одних на другие, прошейте другой zip.

`5.0.0-26.09` — это модуль версии 5.0.0 с InstallerX 26.09 внутри.

## Сравнение

| | Этот модуль | Сборки с 4PDA (>=4.3.27) | [Модуль ByteJuno](https://github.com/ByteJuno/InstallerX-Revived-AOSP-Module) ([4PDA](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=146536427)) |
|---|:---:|:---:|:---:|
| Установщик AOSP | ✅ | ✅ | ✅ |
| Установщики Google и MIUI | ✅ | ✅ | ❌ |
| Автосборка из исходников | ✅ | ❌ | ✅ |
| Обновления в root-менеджере | ✅ | ❌ | ✅ |
| Отдельные каналы stable и preview | ✅ | ❌ | ❌ |
| Один ключ подписи для всех сборок | ✅ | ❌ | ✅ |
| Предлагает заменить другие модули InstallerX | ✅ | ❌ | ❌ |

Проверено в декабре 2026 года. Если что-то изменилось, создайте issue, и мы поправим таблицу.

## Полезно знать

- Хотите прошивать модули из самого InstallerX? Включите установку модулей в разделе «Лаборатория» и выберите авторизатор Root.
- Телефон не загружается? Используйте безопасный режим root-менеджера или создайте в recovery пустой файл `/data/adb/modules/InstallerX_Revived/disable`.
- Мы тестируем на телефонах Xiaomi. Поддержка ColorOS досталась от исходного модуля, сами мы её проверить не смогли, поэтому будем рады отзывам.

## Авторы

**BigBoss** и [**anonim52521**](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=142091911) (4PDA, исходный модуль до версии 4.1.8) · [**kilo3528**](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=146731722) (4PDA, версии 4.3.x, на которых основан этот модуль) · [**EpicMorg**](https://github.com/EpicMorg) (автосборка и поддержка)

## Благодарности

[wxxsfxyzm](https://github.com/wxxsfxyzm) и участникам проекта за InstallerX Revived · [ByteJuno](https://github.com/ByteJuno) за идею сборки из исходников · сообществу 4PDA за тестирование

## Лицензия

[GPL-3.0](LICENSE), как у InstallerX Revived.
