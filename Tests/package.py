import plistlib
import sys
import struct
import zipfile

prefix = "Payload/CloudFlight.app/"
with zipfile.ZipFile("build/CloudFlight-unsigned.ipa") as package:
    assert package.testzip() is None
    read = lambda file: package.read(prefix + file)
    info = plistlib.loads(read("Info.plist"))
    assert not plistlib.loads(read("PrivacyInfo.xcprivacy"))["NSPrivacyTracking"]
    executable = prefix + info["CFBundleExecutable"]
    assert package.getinfo(executable).external_attr >> 16 & 0o111
    image = package.read(executable)
    magic, cpu, subtype, kind, count = struct.unpack_from("<5I", image)
    assert (magic, cpu, kind) == (0xfeedfacf, 0x100000c, 2)
    offset = 32
    device = False
    for _ in range(count):
        cmd, size = struct.unpack_from("<II", image, offset)
        if cmd == 0x32:
            platform, minimum, sdk = struct.unpack_from("<III", image, offset + 8)
            device = platform == 2 and minimum == 16 << 16
            print("iOS SDK", sdk >> 16, (sdk >> 8) & 255)
        offset += size
    assert device
    for scale in (2, 3):
        png = read(f"Icon60@{scale}x.png")
        assert struct.unpack_from(">II", png, 16) == (60*scale,)*2
    assert b"MU587" in read("Examples.json") and b"2026-12-15\tPVG\tJFK\tMU587" in read("Examples.tsv")
    assert read("Runways.tsv").count(b"\n")>8000
    fields=read("Airports.tsv").splitlines()
    assert len({line.split(b"\t",1)[0] for line in fields}) == len(fields) > 49000
    assert b"windowMain" in read("Outside.metal")
    assert len(read("Zones.txt").splitlines()) == len(read("Airports.tsv").splitlines())
    assert info["CFBundleShortVersionString"] == "4.0" and info["NSSupportsLiveActivities"]
    if sys.platform == "darwin" or any("/PlugIns/" in n for n in package.namelist()):
        for ext in ["CloudIsland", "CloudShield"]:
            root=f"PlugIns/{ext}.appex/"
            assert plistlib.loads(read(root+"Info.plist"))["CFBundleIdentifier"] == info["CFBundleIdentifier"] + "." + ext
            assert package.getinfo(prefix+root+ext).external_attr >> 16 & 0o111
    with zipfile.ZipFile("build/CloudFlight-Lite.ipa") as lite:
        assert lite.testzip() is None
        assert not any("/PlugIns/" in n for n in lite.namelist())
        assert set(lite.namelist()) == {n for n in package.namelist() if "/PlugIns/" not in n}
        for f in lite.infolist():
            assert package.getinfo(f.filename).CRC == f.CRC
    for name in ["Takeoff", "Landing", "DayTakeoff", "DayLanding"]:
        for suffix in ["", "-HD"]:
            assert read(name+suffix+".mp4")[4:8] == b"ftyp"
    print("Package OK: arm64 iPhone, iOS 16+, icons, executable and metadata")
