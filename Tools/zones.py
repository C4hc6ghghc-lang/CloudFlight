"""Build a compact airport-to-IANA mapping using timezonefinder 6.5.9."""
from timezonefinder import TimezoneFinder
import csv
lookup = TimezoneFinder(in_memory=True)
with open("Resources/Zones.txt","w") as out:
    for row in csv.reader(open("Resources/Airports.tsv"),delimiter="\t"):
        zone=lookup.timezone_at(lat=float(row[4]),lng=float(row[5]))
        # Civil flight schedules in mainland China use Beijing time, including Xinjiang.
        if row[3] == 'CN':
            zone = 'Asia/Shanghai'
        print(zone or "UTC",file=out)
