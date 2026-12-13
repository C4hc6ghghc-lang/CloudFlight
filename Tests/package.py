import plistlib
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
    assert read("Airports.tsv").count(b"\n")>49000
    assert b"windowMain" in read("Outside.metal")
    for name in ["Takeoff", "Landing"]:
        for suffix in ["", "-HD"]:
            assert read(name+suffix+".mp4")[4:8] == b"ftyp"
    print("Package OK: arm64 iPhone, iOS 16+, icons, executable and metadata")
