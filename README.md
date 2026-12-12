# 云航专注 · CloudFlight

一款中文 iPhone 专注计时器。选好目的地，设定一段专注时间，完成后把航程保存在本机。界面、飞机模型及声音独立制作，与截图所示产品无隶属关系。

[下载最新 IPA](https://github.com/C4hc6ghghc-lang/CloudFlight/releases/latest) · [查看 GitHub 构建](https://github.com/C4hc6ghghc-lang/CloudFlight/actions/workflows/ios.yml)

## iPhone 模拟器截图

| 准备登机 | 飞行中 | 玻璃与偏好 |
| --- | --- | --- |
| ![起飞前](Screenshots/Boarding.png) | ![专注倒计时](Screenshots/Flying.png) | ![调节玻璃](Screenshots/Glass.png) |

[构建与模拟器验证记录](https://github.com/C4hc6ghghc-lang/CloudFlight/actions/runs/48991355402) · [直接下载 1.0 IPA](https://github.com/C4hc6ghghc-lang/CloudFlight/releases/download/v1.0.0/CloudFlight-unsigned.ipa)

## 安装

1. 在 Release 的 Assets 中下载 `CloudFlight-unsigned.ipa`。也可以在已成功的 Actions 运行页下载 `CloudFlight-unsigned`，解压外层 ZIP 即可获得 IPA。
2. 适用于 iOS 16.0 及以上的 iPhone。IPA 未使用个人证书签名，无法在 Safari 中点击直接安装。可从 [AltStore Classic 官方指南](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows) 了解如何在电脑上安装 AltServer 并在 iPhone 上安装 AltStore Classic。
3. 将 IPA 保存至 iPhone「文件」，在 AltStore Classic 的 My Apps 页点左上角加号选择 IPA，由自己的 Apple ID 完成签名。按系统提示开启开发者模式。免费开发签名一般需每 7 天刷新。请勿在 GitHub 或聊天中上传账号密码、证书或描述文件。

## 一次飞行

- 点倒计时下方的任务名称写下目标。点机场航线选出发与到达城市，航线仅作专注主题，时长由你决定。左右拖动飞机改变视角，轻点恢复。
- 可选 15、25、45、60 分钟，或自定 1 至 180 分钟。起飞后可暂停和继续。提前结束需要二次确认，只有完整航程计入记录。
- 右上方三个按钮依次为环境音、飞行记录、玻璃与偏好。支持客舱低鸣、雨声、白噪音。到达提醒默认关闭，可在偏好中授权开启。锁屏期间倒计时按结束时间恢复，强制退出后音频会停止。
- iOS 26 及以上使用 UIKit 的交互式 Liquid Glass。可调高光、着色、按压回弹和清透模式。iOS 16 至 18 使用系统模糊材质。降低透明度和减弱动态效果会影响外观。
- 本版本没有系统级应用锁。可以配合 iPhone 控制中心里的「专注模式」减少通知打扰。应用不会请求屏幕使用时间权限。

## 数据与构建

无账号、无服务器、无广告 SDK。任务、设置和飞行记录写入本机 UserDefaults。卸载应用会删除本地数据。背景和图标由生成式图像工具制作。3D 飞机以 SceneKit 几何体生成，音频在内存中合成。

在安装 Xcode 26 的 Mac 上执行 `bash build.sh`，输出位于 `build/CloudFlight-unsigned.ipa`。使用原生 Clang、Apple SDK 与系统框架，无需额外包管理器。运行 `bash Tests/smoke.sh` 可在带 iOS 26 模拟器的 Mac 上检查启动与界面，建议使用干净、未启动的模拟器。普通 C 编译器也可以运行 `cc Tests/clock.c -lm -o /tmp/flight-clock && /tmp/flight-clock`。

工作流限定此公开仓库及标准 macOS 运行器，改为私有后跳过。无需证书或其他 Secrets。Actions 产物保留 7 天，Release 单独保存。
