"""Build a compact table of surveyed runway ends. No positions inferred."""
import csv, sys, math
from collections import defaultdict
from pathlib import Path

def coords(x,y):
    return round(float(x),6),round(float(y),6)

ports = {}
for line in Path('Resources/Airports.tsv').read_text().splitlines():
    code,_,_,_,lat,lon,*_ = line.split('\t')
    ports[code] = (lat,lon)
airports = {}
for row in csv.DictReader(open(sys.argv[1])):
    k = coords(row['latitude_deg'],row['longitude_deg'])
    code = row['iata_code'] or row['icao_code'] or row['ident']
    for key in (code,row['iso_country']+'-'+code):
        if ports.get(key) == tuple(f'{float(row[axis]):.5f}' for axis in ('latitude_deg','longitude_deg')):
            airports[row['ident']] = key
            break
table=defaultdict(list)
for row in csv.DictReader(open(sys.argv[2])):
    if row['airport_ident'] not in airports or row['closed'] != '0':
        continue
    try:
        a,b=[coords(row[e+'_latitude_deg'],row[e+'_longitude_deg']) for e in ['le','he']]
        length=int(float(row['length_ft']))
        dist=111000*math.hypot(a[0]-b[0],math.remainder(a[1]-b[1],360)*math.cos(math.radians(a[0])))
        if dist<75 or not .60<dist/(length*.3048)<1.5:continue
        code=airports[row['airport_ident']]
        table[code].append((length,*a,*b,row['le_ident'],row['he_ident']))
    except (ValueError,ZeroDivisionError):continue
with open('Resources/Runways.tsv','w') as f:
    for k in sorted(table):
        for r in sorted(table[k],reverse=True):
            print(k,*r,sep='\t',file=f)
print(len(table),sum(map(len,table.values())))
