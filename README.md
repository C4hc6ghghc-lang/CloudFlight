# 云航专注 · CloudFlight 3.0

把一段专注时间变成一趟飞行。选一条航线，看着舷窗外的天色变化，抵达后收下自己的登机牌。

[下载完整版 IPA](https://github.com/C4hc6ghghc-lang/CloudFlight/releases/download/v3.0.0/CloudFlight-unsigned.ipa) · [下载兼容版 IPA](https://github.com/C4hc6ghghc-lang/CloudFlight/releases/download/v3.0.0/CloudFlight-Lite.ipa) · [版本与校验值](https://github.com/C4hc6ghghc-lang/CloudFlight/releases/tag/v3.0.0)

## 安装和更新

两份都是未签名的 iPhone 安装包，支持 iOS 16 及以上。下载后请用自己的 Apple ID 或有效证书签名安装。可参考 [AltStore Classic 官方安装指南](https://faq.altstore.io/altstore-classic/installation-guide)。个人免费签名通常每 7 天需要刷新。

- **完整版**带有实时活动和应用锁扩展。签名时要保留并分别签署两个扩展。锁屏实时活动需要 iOS 16.2 或以上，灵动岛还需要机型支持。系统可能限制更新和结束时间。
- **兼容版**去掉这两个扩展。使用个人签名或遇到扩展签名失败时，推荐先装这一版。专注、登机牌、选座、地图、音效、日夜短片与飞行护照都保留。
- **从旧版升级**请沿用原来的签名身份和包标识，优先覆盖安装。记录保存在本机，卸载会丢失数据。旧版未保存的票面字段可能显示占位值。
- **应用锁**默认关闭。需要 Apple 为主应用和 CloudShield 扩展签发带 Family Controls 权限的描述文件，签名时配置 [对应权限](Native/Family.entitlements)。在设置中授权并逐个选择 App。仅在计时期间请求屏蔽，暂停或结束时解除。系统定时授权失败时不启动屏蔽。个人普通侧载无法保证启用此功能。

## 第一次起飞

1. **设置时长**。首页点 15、25、45、60 分钟或「自定」。点倒计时旁的任务名填写目标。只想快速开始，可在「玻璃与偏好」里开启简洁模式，一键起飞。
2. **选择航线**。点航线卡，选出发地和目的地。可以搜机场代码、英文机场名或城市名，部分城市支持中文。默认的 1 小时圈半径为 850 公里，按直线距离筛选。点地图上的小圆点可直接选择部分圈内机场，完整结果见下方列表。点「圈内」可改看全球列表，设置中还可选择每小时 2,100 公里的扩展范围。地图不提供真实航班或票务信息。
3. **办理登机**。可输入乘机名，选 11 至 16 排的座位，左右两侧对应不同机翼视角。票面按两座机场各自的时区显示时间和日期。点「确认登机」开始计时。乘机名可以留空。航班号、登机口、座位和组别是虚拟信息，条码只编码本地纪念信息，不能用于乘机。
4. **享受航程**。切换观景、地图、卫星或 3D 追踪。双箭头可放大画面。地图可以拖动、缩放，定位箭头可切换跟随模式。沿途简报根据虚拟位置显示附近机场和城市。默认 1×，可改到 5×，按实际专注时间统计，暂停不计时。点波形按钮可以调整中文机长广播、提示音、引擎声和背景音。
5. **收藏登机牌**。抵达后沿虚线下拉票根。点首页顶部的票券图标，进入「飞行纪念」，轻点或向右拉出票根。起降详情以手机时间精确到秒。没撕的票也会保留在全部记录里。「飞行护照」汇总里程、机场和国家或地区，显示足迹地图与机场印章。

## 日夜与观景

首页的外观按钮在自动、日间和夜间之间切换，也可以在偏好中直接选。自动模式下，界面跟随 iOS 外观，舷窗按虚拟航段和当前时间计算太阳高度，起降短片跟随机场天色。日间和夜间可手动固定。

iOS 26 默认使用 UIKit 的 `UIButtonConfiguration.clearGlassButtonConfiguration`，关闭「原生清透玻璃」可改用系统常规玻璃。两种样式的材质、高光和按压交互由系统绘制，按钮上没有额外的着色、模糊或描边。系统决定透明度，应用没有连续透明度滑杆。较早的 iOS 使用无色半透明按钮。

舷窗通过 Metal 动态渲染云层、机翼、雨水和光照。在线天气使用 [Open-Meteo](https://open-meteo.com/) 的云量、地面风速和降水模型，通常每 5 分钟更新，跨越大范围时最短间隔 1 分钟。断网时仍可看动态天空。远处雷雨光效默认关闭。画面为模拟景观，不提供航拍直播或航空气象服务。

四段原创 3D 起降短片每段 4 秒，竖屏 2160 × 3840，120 fps。实际播放帧率取决于机型、解码、刷新率及电量设置。可改用 1080p 60 fps 或关闭短片。「减弱动态效果」会跳过短片。

[日间起飞](Resources/DayTakeoff.mp4) · [日间降落](Resources/DayLanding.mp4) · [夜间起飞](Resources/Takeoff.mp4) · [夜间降落](Resources/Landing.mp4)

## 隐私和数据来源

- 任务、乘机名和纪念记录保存在本机，无需注册账号。应用不请求手机定位。可在偏好关闭在线天气。开启时仅用四舍五入到小数点后一位的虚拟航段坐标请求天气。地图与卫星底图由 Apple MapKit 提供，在线服务受网络及地区限制。机场搜索和专注计时可离线使用。
- [OurAirports 公共领域数据](https://ourairports.com/data/) 收录 49,373 个起降点，覆盖 239 个国家和地区，含小型机场和水上起降点。部分中文城市名由项目补充。如本地机场标识与其他机场的 IATA 或 ICAO 代码重复，本地标识会加上地区前缀。数据可能不完整或过时。下载 airports.csv 后可用 `python3 Tools/airports.py airports.csv` 生成 TSV。
- [机场时区表](Resources/Zones.txt) 每行对应机场表的同一行。使用 [timezonefinder](https://github.com/jannikmi/timezonefinder) 6.5.9 和 `python3 Tools/zones.py` 生成，基于 [Timezone Boundary Builder](https://github.com/evansiroky/timezone-boundary-builder) 与 [© OpenStreetMap 贡献者](https://www.openstreetmap.org/copyright) 的数据。衍生时区数据库按 [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) 提供。
- [Open-Meteo](https://open-meteo.com/) 天气数据按 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) 使用，免费端点适用于非商业用途。

## 构建与检查

使用安装有 Xcode 26 的 Mac，在项目目录执行 `bash build.sh`。两份 IPA 位于 build 目录。使用全新 iOS 26 模拟器运行 `bash Tests/smoke.sh`。视频文件已经包含在 Resources 中，重新渲染可执行 `bash Tools/render.sh`，需 C++17 编译器和 FFmpeg。自动构建仅在此公开仓库使用 GitHub 标准运行器。请勿提交证书、密码或描述文件。

[本次构建及测试](https://github.com/C4hc6ghghc-lang/CloudFlight/actions/runs/49231778171)

## iPhone 模拟器截图

| 日间 | 夜间 | 简洁模式 |
| --- | --- | --- |
| ![日间](Screenshots/Day.png) | ![夜间](Screenshots/Boarding.png) | ![简洁](Screenshots/Simple.png) |

| 办理登机 | 选座 | 抵达 |
| --- | --- | --- |
| ![登机](Screenshots/CheckIn.png) | ![选座](Screenshots/Seats.png) | ![登机牌](Screenshots/Ticket.png) |

| 航程圈 | 地图 | 卫星 |
| --- | --- | --- |
| ![选航线](Screenshots/Route.png) | ![地图](Screenshots/Map.png) | ![卫星](Screenshots/Satellite.png) |

| 观景 | 专注飞行 | 玻璃与偏好 |
| --- | --- | --- |
| ![舷窗](Screenshots/Window.png) | ![飞行](Screenshots/Flying.png) | ![设置](Screenshots/Glass.png) |

| 飞行纪念 | 飞行护照 |
| --- | --- |
| ![收藏](Screenshots/Collection.png) | ![护照](Screenshots/Passport.png) |
