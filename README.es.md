# InstallerX Revived para Magisk

[English](README.md) | [Русский](README.ru.md) | [简体中文](README.zh-CN.md) | **Español** | [日本語](README.ja.md) | [Deutsch](README.de.md)

[![Release](https://img.shields.io/github/v/release/EpicMorg/InstallerX-Revived-Magisk?style=flat-square&logo=github&label=release)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/EpicMorg/InstallerX-Revived-Magisk/total?style=flat-square)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases)
[![Build](https://img.shields.io/github/actions/workflow/status/EpicMorg/InstallerX-Revived-Magisk/build.yml?style=flat-square&logo=githubactions&logoColor=white&label=build)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/actions/workflows/build.yml)
[![License](https://img.shields.io/github/license/EpicMorg/InstallerX-Revived-Magisk?style=flat-square)](LICENSE)

[![Android](https://img.shields.io/badge/Android-8.0%2B-3DDC84?style=flat-square&logo=android&logoColor=white)](https://developer.android.com/about/versions)
[![Magisk](https://img.shields.io/badge/Magisk-supported-00AF9C?style=flat-square&logo=magisk&logoColor=white)](https://github.com/topjohnwu/Magisk)
[![KernelSU](https://img.shields.io/badge/KernelSU-supported-1E88E5?style=flat-square)](https://github.com/tiann/KernelSU)
[![APatch](https://img.shields.io/badge/APatch-supported-F57C00?style=flat-square)](https://github.com/bmax121/APatch)

Sustituye el instalador de paquetes del sistema por [InstallerX Revived](https://github.com/wxxsfxyzm/InstallerX-Revived). Funciona con los instaladores de AOSP, Google y MIUI/HyperOS, y elige el adecuado por ti.

Las nuevas versiones de InstallerX se compilan automáticamente desde el código fuente y tu gestor de root te ofrecerá la actualización.

## Instalación

1. Descarga el zip desde [Releases](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases).
2. Instálalo desde tu gestor de root.
3. Reinicia.

¿Ya usas otro módulo de InstallerX? Instala este encima. Si antes hay que eliminar algo, el instalador te preguntará: **subir volumen** para continuar, **bajar volumen** para cancelar. Es posible que se restablezcan los ajustes de InstallerX.

## Estable o preview

Las versiones normales siguen las versiones estables de InstallerX. Los zip con `-preview` en el nombre siguen las versiones preliminares: más recientes, pero menos probadas. Para cambiar, instala el otro zip.

`5.0.0-26.09` significa módulo versión 5.0.0 con InstallerX 26.09 dentro.

## Comparación

| | Este módulo | Versiones de 4PDA (>=4.3.27) | [Módulo de ByteJuno](https://github.com/ByteJuno/InstallerX-Revived-AOSP-Module) ([4PDA](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=146536427)) |
|---|:---:|:---:|:---:|
| Instalador de AOSP | ✅ | ✅ | ✅ |
| Instaladores de Google y MIUI | ✅ | ✅ | ❌ |
| Compilación automática desde el código fuente | ✅ | ❌ | ✅ |
| Actualizaciones en el gestor de root | ✅ | ❌ | ✅ |
| Canales estable y preview separados | ✅ | ❌ | ❌ |
| La misma clave de firma en todas las versiones | ✅ | ❌ | ✅ |
| Ofrece sustituir otros módulos de InstallerX | ✅ | ❌ | ❌ |

Comprobado en diciembre de 2026. Si algo ha cambiado, abre un issue y corregiremos la tabla.

## Conviene saber

- ¿Quieres instalar módulos desde el propio InstallerX? Activa la instalación de módulos en los ajustes de laboratorio y elige Root como autorizador.
- ¿El teléfono no arranca? Usa el modo seguro de tu gestor de root o crea un archivo vacío `/data/adb/modules/InstallerX_Revived/disable` desde el recovery.
- Probamos en teléfonos Xiaomi. La compatibilidad con ColorOS viene del módulo original y no hemos podido comprobarla, así que agradecemos cualquier comentario.

## Autores

**BigBoss** y [**anonim52521**](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=142091911) (4PDA, módulo original hasta la 4.1.8) · [**kilo3528**](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=146731722) (4PDA, versiones 4.3.x en las que se basa este módulo) · [**EpicMorg**](https://github.com/EpicMorg) (compilación automática y mantenimiento)

## Agradecimientos

A [wxxsfxyzm](https://github.com/wxxsfxyzm) y colaboradores por InstallerX Revived · a [ByteJuno](https://github.com/ByteJuno) por la idea de compilar desde el código fuente · a la comunidad de 4PDA por las pruebas

## Licencia

[GPL-3.0](LICENSE), igual que InstallerX Revived.
