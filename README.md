# 云航专注 · CloudFlight 4.0

选择真实航班的计划时刻，提前领取专注纪念登机牌。出发时开始专注，到达后撕下票根。全程以正常速度计时。

[下载完整版 IPA](https://github.com/C4hc6ghghc-lang/CloudFlight/releases/download/v4.0.0/CloudFlight-unsigned.ipa) · [下载兼容版 IPA](https://github.com/C4hc6ghghc-lang/CloudFlight/releases/download/v4.0.0/CloudFlight-Lite.ipa) · [版本与校验值](https://github.com/C4hc6ghghc-lang/CloudFlight/releases/tag/v4.0.0)

## 安装和更新

两份都是未签名的 iPhone 安装包，支持 iOS 16 及以上。下载后请用自己的 Apple ID 或有效证书签名安装。可参考 [AltStore Classic 官方安装指南](https://faq.altstore.io/altstore-classic/installation-guide)。个人免费签名通常每 7 天需要刷新。

- **完整版**带有实时活动和应用锁扩展。签名时要保留并分别签署两个扩展。锁屏实时活动需要 iOS 16.2 或以上，灵动岛还需要机型支持。系统可能限制更新和结束时间。
- **兼容版**去掉这两个扩展。使用个人签名或遇到扩展签名失败时，推荐先装这一版。航班查询、提前值机、单倍速专注、日夜地图、音效和飞行护照都保留。
- **从旧版升级**请沿用原来的签名身份和包标识，优先覆盖安装。记录保存在本机，卸载会丢失数据。旧版未保存的票面字段可能显示占位值。
- **应用锁**默认关闭。需要 Apple 为主应用和 CloudShield 扩展签发带 Family Controls 权限的描述文件，签名时配置 [对应权限](Native/Family.entitlements)。在设置中授权并逐个选择 App。在应用实际运行并进入飞行阶段时请求屏蔽，暂停或结束时解除。若出发时应用处于挂起状态，系统功能可能需要重新打开后才能启动。系统定时授权失败时不启动屏蔽。个人普通侧载无法保证启用此功能。

## 第一次起飞

1. **选机场**。点首页航线卡，先选出发机场，再选到达机场。可以搜机场代码、英文机场名和城市名，部分城市支持中文。航程圈按 850 公里每小时筛选距离，点击小时数可更改范围。要找纽约等远程目的地，可直接搜索 JFK 或切换到全球列表。
2. **选航班**。点「查看 PVG 出发航班」查看浦东出发的航班，或点「飞往 JFK 的班次」只查选定航线。页面默认显示出发机场当地当前小时尚未出发的航班。若现在是 17:20，就只列出此后到 17:59 的班次。可改日期和时段，也可按航司、航班号、城市筛选。日期范围为今天至未来七天，实际可查范围取决于来源。
3. **提前值机**。轻点一条航班即保存行程、出示登机牌并进入候机。乘机名可以留空。票面按两地当地时间分别印出出发和到达日期。没有随机登机口、座位、分组或登机条码。这是专注纪念票，不能买票、办理航空公司值机或乘机。
4. **准时开始**。候机时间不计入专注。计划航班使用固定的出发和到达时间，不能暂停或加速，可提前取消。应用挂起后，重新打开会按保存的计划时间恢复进度。已值机并经过整段计划时间的航程会计为完成，应用不能判断人在离线期间是否保持专注。可以在偏好里启用出发和到达提醒。
5. **抵达收藏**。在飞行中点「查看登机牌」可以重新取出同一张票。到达后沿虚线下拉票根收藏。顶部票券图标可以打开记录、飞行纪念和飞行护照。

**想直接开始专注**，可在首页点「自主」并确认开始。这个模式可离线使用，按两地大圆距离、4.5% 航路余量、850 公里时速和 24 分钟起降余量估算时长，取整到 5 分钟，可以暂停。自主航程没有航空公司和航班编号。两种模式都取消了 180 分钟上限和所有加速选项。

## 时刻表和航迹的来源

- **计划时刻**优先来自 [FlightsFrom 公开离港表](https://www.flightsfrom.com/PVG/departures)。如主来源不可用且没有当天缓存，应用会尝试读取 [FlightStats 按时段公布的班次](https://www.flightstats.com/v2/flight-tracker/departures/PVG)，只展示可以核对日期和出发机场的记录。备用来源的覆盖范围可能更小。例如 [2026 年 12 月 15 日的浦东时刻表](https://www.flightsfrom.com/PVG/departures?departureDate=2026-12-15) 曾列出东航 MU587，浦东 11:30 出发，纽约肯尼迪 13:25 抵达。两地相差 13 小时，全程 14 小时 55 分。临时延误、取消和改航不会自动同步，时刻表也不表示有票。
- **离线节选**包含 2026 年 12 月 14 日至 21 日期间按日期核对过的 576 条公开航班事实，覆盖部分上海浦东、上海虹桥、东京羽田和纽约肯尼迪出发班次。节选只在所选日期与机场匹配时使用，最多显示其中尚未出发的部分。日期过后需要在线时刻表，仍可使用自主航程。
- **历史航迹**来自 [FlightRoutes 公开航线页](https://www.flightroutes.com/PVG-JFK)。只匹配相同起降机场、相同航班号和更早日期的记录，优先选择最大缺口较小的记录，显示参考日期。实线显示历史采样点间的航段，虚线显示缺少历史数据、相邻采样点超过 180 公里或近场推算的航段。沿轨迹按本次专注进度回放，估算起降加减速。另附两条经稀疏采样的历史参考路径，东航 MU587（[浦东至肯尼迪](https://www.flightroutes.com/PVG-JFK)，2026 年 11 月 24 日）和 MU575（[浦东至羽田](https://www.flightroutes.com/PVG-HND)，2026 年 3 月 8 日）。飞机图标显示模拟位置，不提供当日航班实时定位或航空导航。
- **起飞和进近**使用 [OurAirports 跑道数据](https://ourairports.com/data/)。13,551 个起降点有可用的跑道端点，共 17,323 条跑道。根据可用的跑道轴线和航迹方向选择参考跑道，估算离场转弯和最后进近，无法知道当天的跑道分配和空管指令。若缺少轨迹，按机场位置、跑道资料和大圆航线推算，并标为估算。
- **地图**有日间地图、独立夜图、卫星图，可以放大、拖动或切换跟随。初次飞行默认跟随飞机，起降时拉近。日夜地图的底图由 Apple MapKit 提供。已移除可旋转的 3D 飞机模型。
- **可用性**取决于网络、机场、数据覆盖及网站格式。应用仅请求选定机场和日期的公开列表以及选定航线的历史页。日程查询失败时可读同一机场同一天的本机缓存，并标明缓存。若无可验证的班次，不会用另一日的班次填充。可尝试刷新、选择其他日期或使用自主航程。

## 日夜与观景

首页的外观按钮在自动、日间和夜间之间切换，也可以在偏好中直接选。自动模式下，界面跟随 iOS 外观，舷窗按虚拟航段和当前时间计算太阳高度，起降短片跟随机场天色。日间和夜间可手动固定。

iOS 26 默认使用 UIKit 的 `UIButtonConfiguration.clearGlassButtonConfiguration`，关闭「原生清透玻璃」可改用系统常规玻璃。两种样式的材质、高光和按压交互由系统绘制，按钮上没有额外的着色、模糊或描边。系统决定透明度，应用没有连续透明度滑杆。较早的 iOS 使用无色半透明按钮。

舷窗通过 Metal 动态渲染云层、机翼、雨水和光照。在线天气使用 [Open-Meteo](https://open-meteo.com/) 的云量、地面风速和降水模型，通常每 5 分钟更新，跨越大范围时最短间隔 1 分钟。断网时仍可看动态天空。远处雷雨光效默认关闭。画面为模拟景观，不提供航拍直播或航空气象服务。

通用起降短片默认关闭，可在偏好里开启。旧版四段原创 3D 起降短片每段 4 秒，竖屏 2160 × 3840，120 fps。实际播放帧率取决于机型、解码、刷新率及电量设置。可改用 1080p 60 fps 或关闭短片。「减弱动态效果」会跳过短片。

[日间起飞](Resources/DayTakeoff.mp4) · [日间降落](Resources/DayLanding.mp4) · [夜间起飞](Resources/Takeoff.mp4) · [夜间降落](Resources/Landing.mp4)

## 隐私和数据来源

- 任务、乘机名和纪念记录保存在本机，无需注册账号。查询班次、历史航迹时不发送乘机名或任务。应用不请求手机定位。可在偏好关闭在线天气。开启时仅用四舍五入到小数点后一位的虚拟航段坐标请求天气。地图与卫星底图由 Apple MapKit 提供，在线服务受网络及地区限制。机场搜索和专注计时可离线使用。
- [OurAirports 公共领域数据](https://ourairports.com/data/) 收录 49,373 个起降点，覆盖 239 个国家和地区，含小型机场和水上起降点。部分中文城市名由项目补充。如本地机场标识与其他机场的 IATA 或 ICAO 代码重复，本地标识会加上地区前缀。数据可能不完整或过时。下载 airports.csv 后可用 `python3 Tools/airports.py airports.csv` 生成 TSV。用同一版 airports.csv 与 runways.csv 执行 `python3 Tools/runways.py airports.csv runways.csv` 生成跑道表。
- [机场时区表](Resources/Zones.txt) 每行对应机场表的同一行。中国内地民航时刻统一用北京时间。其他地区使用 [timezonefinder](https://github.com/jannikmi/timezonefinder) 6.5.9 和 `python3 Tools/zones.py` 生成，基于 [Timezone Boundary Builder](https://github.com/evansiroky/timezone-boundary-builder) 与 [© OpenStreetMap 贡献者](https://www.openstreetmap.org/copyright) 的数据。衍生时区数据库按 [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) 提供。
- [Open-Meteo](https://open-meteo.com/) 天气数据按 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) 使用，免费端点适用于非商业用途。

## 构建与检查

使用安装有 Xcode 26 的 Mac，在项目目录执行 `bash build.sh`。两份 IPA 位于 build 目录。使用全新 iOS 26 模拟器运行 `bash Tests/smoke.sh`。视频文件已经包含在 Resources 中，重新渲染可执行 `bash Tools/render.sh`，需 C++17 编译器和 FFmpeg。自动构建仅在此公开仓库使用 GitHub 标准运行器。请勿提交证书、密码或描述文件。

[本次构建及测试](https://github.com/C4hc6ghghc-lang/CloudFlight/actions/runs/49253337043)

## iPhone 模拟器截图

使用 iPhone 17 模拟器。班次列表和登机牌使用固定日期的公开样例，地图演示使用历史航迹采样点，测试时钟用于复现不同阶段。模拟器测试时钟和过滤测试用的固定页面均不进入真机安装包。上文列出的离线节选和两条参考路径随应用提供。

| 出发航班 | 提前值机 | 候机 |
| --- | --- | --- |
| ![出发航班](Screenshots/Schedule.png) | ![值机](Screenshots/CheckIn.png) | ![候机](Screenshots/Waiting.png) |

| 日间地图 | 夜间地图 | 起降跟随 |
| --- | --- | --- |
| ![地图](Screenshots/Map.png) | ![夜图](Screenshots/NightMap.png) | ![卫星](Screenshots/Satellite.png) |

| 选机场 | 专注飞行 | 抵达 |
| --- | --- | --- |
| ![航线](Screenshots/Route.png) | ![计时](Screenshots/Flying.png) | ![抵达](Screenshots/Ticket.png) |

| 日间 | 夜间 | 舷窗 |
| --- | --- | --- |
| ![日间](Screenshots/Day.png) | ![夜间](Screenshots/Boarding.png) | ![舷窗](Screenshots/Window.png) |

| 飞行纪念 | 护照 | 偏好 |
| --- | --- | --- |
| ![收藏](Screenshots/Collection.png) | ![护照](Screenshots/Passport.png) | ![设置](Screenshots/Glass.png) |
