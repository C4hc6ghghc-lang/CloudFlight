# 云航专注 · CloudFlight 2.0

在 iPhone 上选一条航线，把一段专注时间变成一次飞行。

[下载 2.0 未签名 IPA](https://github.com/C4hc6ghghc-lang/CloudFlight/releases/download/v2.0.0/CloudFlight-unsigned.ipa) · [版本与校验值](https://github.com/C4hc6ghghc-lang/CloudFlight/releases/latest) · [GitHub 构建](https://github.com/C4hc6ghghc-lang/CloudFlight/actions/workflows/ios.yml)

## 第一次起飞

1. 选择专注时长，点航线卡。先点「出发」选出发机场，再选目的地。可以搜机场代码、英文机场名或城市名。部分常用城市支持中文搜索。
2. 「圈内」按直线距离筛选，默认每小时 850 公里，60 分钟就是 850 公里。点「圈内」切换到全球列表，也可以直接搜索圈外机场。想飞得更远，可在偏好中开启每小时 2,100 公里的扩展模式。机场数据包含小型机场和水上起降点，航程不代表实际班次、飞行许可或真实飞行时间。
3. 选「观景」「地图」「卫星」或「追踪」。点右上角的双箭头放大画面。地图支持拖动、缩放与查看航迹。追踪视角可左右拖动 3D 客机，轻点复位。
4. 点倒计时旁的任务名填写目标。默认 1×。选择 2× 到 5× 会加快倒计时和航迹，飞行纪念按实际专注时间统计，暂停不计时。
5. 完成飞行后，下拉登机牌虚线下方的票根，将它收入「飞行纪念」。在首页顶部点票券图标，打开「飞行纪念」，右拉或点票根即可查看完整登机牌。未撕的票保留在全部记录里。票面时间按手机当前时区显示。航班编号、登机口与座位为虚拟纪念信息，实际专注时长和完整起降日期列在票下。条码编码本地纪念编号与抵达时间，不能用于乘机。
6. 右上方的波形按钮提供客舱低鸣、雨声和白噪音。支持锁屏播放、暂停继续及到达提醒。提前结束需要确认，不计入记录。

## 画面与天气

- iOS 26 使用 UIKit 原生按钮，默认为 `UIButtonConfiguration.clearGlassButtonConfiguration`。关闭「原生清透玻璃」即可改用系统常规玻璃。两种样式都没有额外着色、模糊、描边、渐变或阴影。系统辅助功能设置优先。旧系统使用简洁的无色半透明按钮。
- 观景画面由 Metal 实时计算云层、机翼、舷窗和光照。太阳高度由虚拟航段经纬度和当前 UTC 时间近似计算。默认开启在线天气，使用 [Open-Meteo](https://open-meteo.com/) 的云量、地面风速及降水模型数据驱动画面，常规间隔 5 分钟，跨越较大区域时最短 1 分钟。断网时保留动态天空并标示离线。画面是艺术化模拟，不是实时摄影或航空气象数据。
- 在线天气仅发送取到小数点后一位的虚拟航段坐标，不请求手机定位。可在偏好关闭。地图和卫星图由 Apple MapKit 提供，地图底图、卫星影像及天气需要网络，部分地区可能受服务可用性限制。机场搜索和专注计时可离线使用。
- 两段起降短片由自制 3D 渲染器逐帧生成。每段 4 秒，竖屏 2160 × 3840，120 fps。实际播放帧率取决于设备、解码能力、低电量模式与系统刷新率。可在偏好中启用 1080p 60 fps 兼容版或关闭短片。开启「减弱动态效果」会跳过起降短片。

## 安装和更新

支持 iOS 16 及以上 iPhone。下载 Release 中的 `CloudFlight-unsigned.ipa`，用自己的 Apple ID 签名后安装。可以参考 [AltStore Classic 官方安装指南](https://faq.altstore.io/altstore-classic/installation-guide)，在 iPhone 的「文件」保存 IPA，然后通过 AltStore Classic 的 My Apps 添加。免费开发签名通常每 7 天需要刷新。不要将证书、Apple ID 密码或描述文件提交到仓库。

沿用 1.0 的包标识与本地存储。更新请使用原签名身份和包标识覆盖安装，避免先卸载导致历史记录丢失。旧记录只有原版保存的时间、时长、任务和航线，缺失字段显示横线。应用不含系统级应用锁，可配合系统专注模式减少打扰。

## 来源与复现

- 机场坐标及资料来自 [OurAirports 公共领域数据](https://ourairports.com/data/)。本次收录 49,373 条，覆盖 239 个国家和地区。部分中文城市名由项目补充。数据可能不完整或过时。下载 airports.csv 后可用 `python3 Tools/airports.py airports.csv` 生成 TSV。
- [Open-Meteo](https://open-meteo.com/) 天气数据按 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) 使用。免费端点适用于非商业用途。
- 用 Xcode 26 的 Mac 在工程目录运行 `bash build.sh`，产物为 `build/CloudFlight-unsigned.ipa`。模拟器测试使用 `bash Tests/smoke.sh`，建议采用干净的 iOS 26 模拟器。起降短片已打包在 Resources，重新渲染可运行 `bash Tools/render.sh`，需要 C++17 编译器和 FFmpeg。
- 任务和纪念记录保存在本机，无需注册账号。工作流限定在此公开仓库使用 GitHub 标准运行器，改为私有会跳过。

## iPhone 模拟器截图

| 准备登机 | 观景 | 飞行中 |
| --- | --- | --- |
| ![首页](Screenshots/Boarding.png) | ![舷窗](Screenshots/Window.png) | ![倒计时](Screenshots/Flying.png) |

| 航程圈 | 地图 | 卫星 |
| --- | --- | --- |
| ![选航线](Screenshots/Route.png) | ![地图](Screenshots/Map.png) | ![卫星](Screenshots/Satellite.png) |

| 登机牌 | 飞行纪念 | 玻璃设置 |
| --- | --- | --- |
| ![登机牌](Screenshots/Ticket.png) | ![收藏](Screenshots/Collection.png) | ![清透玻璃](Screenshots/Glass.png) |

[起飞短片](Resources/Takeoff.mp4) · [降落短片](Resources/Landing.mp4) · [构建验证](https://github.com/C4hc6ghghc-lang/CloudFlight/actions/runs/49097284696)
