# InstallerX Revived Magisk モジュール

[English](README.md) | [Русский](README.ru.md) | [简体中文](README.zh-CN.md) | [Español](README.es.md) | **日本語** | [Deutsch](README.de.md)

[![Release](https://img.shields.io/github/v/release/EpicMorg/InstallerX-Revived-Magisk?style=flat-square&logo=github&label=release)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/EpicMorg/InstallerX-Revived-Magisk/total?style=flat-square)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases)
[![Build](https://img.shields.io/github/actions/workflow/status/EpicMorg/InstallerX-Revived-Magisk/build.yml?style=flat-square&logo=githubactions&logoColor=white&label=build)](https://github.com/EpicMorg/InstallerX-Revived-Magisk/actions/workflows/build.yml)
[![License](https://img.shields.io/github/license/EpicMorg/InstallerX-Revived-Magisk?style=flat-square)](LICENSE)

[![Android](https://img.shields.io/badge/Android-8.0%2B-3DDC84?style=flat-square&logo=android&logoColor=white)](https://developer.android.com/about/versions)
[![Magisk](https://img.shields.io/badge/Magisk-supported-00AF9C?style=flat-square&logo=magisk&logoColor=white)](https://github.com/topjohnwu/Magisk)
[![KernelSU](https://img.shields.io/badge/KernelSU-supported-1E88E5?style=flat-square)](https://github.com/tiann/KernelSU)
[![APatch](https://img.shields.io/badge/APatch-supported-F57C00?style=flat-square)](https://github.com/bmax121/APatch)

標準のパッケージインストーラーを [InstallerX Revived](https://github.com/wxxsfxyzm/InstallerX-Revived) に置き換えます。AOSP、Google、MIUI/HyperOS のインストーラーに対応し、適切なものを自動で選択します。

InstallerX の新しいバージョンはソースから自動でビルドされ、root マネージャーに更新が表示されます。

## インストール

1. [Releases](https://github.com/EpicMorg/InstallerX-Revived-Magisk/releases) から zip をダウンロードします。
2. root マネージャーでインストールします。
3. 再起動します。

すでに別の InstallerX モジュールを使っている場合も、そのまま上からインストールできます。先に削除が必要なものがあれば確認が表示されます。**音量上**で続行、**音量下**でキャンセルです。InstallerX の設定はリセットされることがあります。

## 安定版とプレビュー版

通常のリリースは InstallerX の安定版に対応しています。名前に `-preview` が付いた zip はプレビュー版に対応し、新しい反面、テストは十分ではありません。切り替えるには、もう一方の zip をインストールしてください。

`5.0.0-26.09` は、モジュールのバージョンが 5.0.0、中に含まれる InstallerX が 26.09 という意味です。

## 比較

| | このモジュール | 4PDA 版（>=4.3.27） | [ByteJuno のモジュール](https://github.com/ByteJuno/InstallerX-Revived-AOSP-Module) ([4PDA](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=146536427)) |
|---|:---:|:---:|:---:|
| AOSP インストーラー | ✅ | ✅ | ✅ |
| Google / MIUI インストーラー | ✅ | ✅ | ❌ |
| ソースからの自動ビルド | ✅ | ❌ | ✅ |
| root マネージャーでの更新 | ✅ | ❌ | ✅ |
| 安定版とプレビュー版の更新を分離 | ✅ | ❌ | ❌ |
| 全ビルドで同じ署名鍵 | ✅ | ❌ | ✅ |
| 他の InstallerX モジュールの置き換えを提案 | ✅ | ❌ | ❌ |

2026年12月時点の情報です。変更があれば issue でお知らせください。表を修正します。

## 補足

- InstallerX からモジュールをインストールするには、ラボ設定でモジュールのインストールを有効にし、認証方法を Root に設定してください。
- 起動しなくなった場合は、root マネージャーのセーフモードを使うか、リカバリーから空のファイル `/data/adb/modules/InstallerX_Revived/disable` を作成してください。
- 動作確認は Xiaomi 端末で行っています。ColorOS 対応は元のモジュールから引き継いだもので、こちらでは確認できていません。動作報告をお待ちしています。

## 作者

**BigBoss**、[**anonim52521**](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=142091911)（4PDA、4.1.8 までの元のモジュール）· [**kilo3528**](https://4pda.to/forum/index.php?showtopic=915158&view=findpost&p=146731722)（4PDA、このモジュールのベースとなった 4.3.x）· [**EpicMorg**](https://github.com/EpicMorg)（自動ビルドとメンテナンス）

## 謝辞

InstallerX Revived を開発した [wxxsfxyzm](https://github.com/wxxsfxyzm) とコントリビューターの皆さん · ソースからビルドするアイデアをくれた [ByteJuno](https://github.com/ByteJuno) · テストに協力してくれた 4PDA コミュニティ

## ライセンス

InstallerX Revived と同じ [GPL-3.0](LICENSE) です。
