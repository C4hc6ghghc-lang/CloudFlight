"""Rebuild from the public-domain OurAirports CSV. First 20 rows match the v1 defaults."""
import csv, sys, re
from collections import Counter
aliases="""PVG上海浦东 HND东京羽田 PEK北京首都 HKG香港 SIN新加坡 ICN首尔仁川 CTU成都双流 DLC大连 SZX深圳 TPE台北桃园 BKK曼谷 CDG巴黎 LHR伦敦 JFK纽约 SYD悉尼 KIX大阪 CAN广州 HGH杭州 LXA拉萨 DXB迪拜
SHA上海虹桥 NRT东京成田 PKX北京大兴 VVO海参崴 HRB哈尔滨 XIY西安咸阳 SHE沈阳 TAO青岛 NKG南京 TNA济南 XMN厦门 FOC福州 WUH武汉 CSX长沙 CKG重庆 TFU成都天府 KMG昆明 URC乌鲁木齐 SZX深圳 SZX深圳宝安 SFO旧金山 LAX洛杉矶 TYO东京 NGO名古屋 CTS札幌 OKA冲绳 FUK福冈 ITM大阪伊丹 GMP首尔金浦 CJU济州岛 PUS釜山 MFM澳门 YVR温哥华 YYZ多伦多 BOS波士顿 MIA迈阿密 SEA西雅图 LAS拉斯维加斯 ORD芝加哥 ATL亚特兰大 DFW达拉斯 IAD华盛顿 DCA华盛顿 EWR纽瓦克 HNL檀香山 MAD马德里 BCN巴塞罗那 FCO罗马 MXP米兰 FRA法兰克福 MUC慕尼黑 AMS阿姆斯特丹 VIE维也纳 ZRH苏黎世 DUB都柏林 HEL赫尔辛基 OSL奥斯陆 ARN斯德哥尔摩 CPH哥本哈根 IST伊斯坦布尔 SVO莫斯科 LED圣彼得堡 AUH阿布扎比 DOH多哈 DEL新德里 BOM孟买 MLE马累 KUL吉隆坡 MNL马尼拉 DPS巴厘岛 CGK雅加达 HKT普吉岛 HAN河内 SGN胡志明市 MEL墨尔本 AKL奥克兰 BNE布里斯班 PER珀斯 GRU圣保罗 GIG里约热内卢 JNB约翰内斯堡 CPT开普敦 CAI开罗 NBO内罗毕
NGB宁波 WNZ温州 HFE合肥 WUX无锡 NTG南通 KHN南昌 YNT烟台 CGO郑州 TSN天津 CGQ长春 SJW石家庄 TYN太原 KWE贵阳 HAK海口 SYX三亚 KWL桂林 NNG南宁 HET呼和浩特 LHW兰州 INC银川 XNN西宁 JHG西双版纳 DLU大理 LJG丽江 KHG喀什 ZUH珠海 SWA揭阳潮汕 YIW义乌 YNZ盐城 YTY扬州泰州 YIH宜昌 TYN太原 XUZ徐州 WEF潍坊 LYI临沂 WEH威海 JJN泉州 TNA济南 KHH高雄 TSA台北松山 TSA台北松山 BAV包头 YCU运城 DAT大同 LYG连云港 HIA淮安 KHN南昌 CZX常州 TXN黄山 HYN台州 JUZ衢州 DYG张家界 HUZ惠州 HLD海拉尔 BWN文莱 KHH高雄 UKB神户 SDJ仙台 HIJ广岛 KOJ鹿儿岛 KMJ熊本 NGS长崎 DAD岘港 CNX清迈 DMK曼谷廊曼 CEB宿务 UBN乌兰巴托"""
zh={p[:3]:p[3:] for p in aliases.split()}
items=[]
for row in csv.DictReader(open(sys.argv[1],encoding='utf8')):
    if row['type'] not in ['large_airport','medium_airport','small_airport','seaplane_base']:continue
    code=row['iata_code'] or row['icao_code'] or row['ident']
    lat,lon=float(row['latitude_deg']),float(row['longitude_deg'])
    if not(abs(lat)<=90 and abs(lon)<=180):continue
    city=zh.get(code) or row['municipality'] or row['name']
    rank=0 if row['type']=='large_airport' else 1 if row['scheduled_service']=='yes' else 2 if row['type']=='medium_airport' else 3
    keywords=' '.join(re.findall(r'[\u3400-\u9fff]+',row['keywords']))
    if code=='VVO':keywords+=' 符拉迪沃斯托克 Vladivostok'
    arr=[code,city,row['name'],row['iso_country'],f'{lat:.5f}',f'{lon:.5f}',str(rank),row['icao_code'],row['municipality'],keywords]
    items.append((list(zh).index(code) if code in zh else 10000,rank,code,arr,bool(row['iata_code'] or row['icao_code'])))
items.sort()
# Preserve row order because saved departure and destination IDs index this table.
# OurAirports identifiers sometimes match a different airfield's IATA/ICAO code.
frequency=Counter(item[2] for item in items)
for _,_,code,arr,official in items:
    if frequency[code] > 1 and not official:
        arr[0]=arr[3]+'-'+code
        arr[1]=arr[8] or arr[2]
assert len(set(row[3][0] for row in items))==len(items), 'Ambiguous airport codes'
assert [a[2] for a in items[:20]]==list(zh)[:20]
with open('Resources/Airports.tsv','w',encoding='utf8') as out:
    for _,_,_,arr,_ in items:out.write('\t'.join(' '.join(x.split()) for x in arr)+'\n')
print(len(items),len(set(row[3][3] for row in items)))
