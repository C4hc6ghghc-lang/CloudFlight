"""Check for rendered content below the simulator status bar, without PIL."""
import struct
import sys
import zlib
from pathlib import Path


def has_content(path):
    data = Path(path).read_bytes()
    width, height, bits, color, _, _, interlace = struct.unpack(">IIBBBBB", data[16:29])
    assert bits == 8 and color in (2, 6) and not interlace
    pos = 8
    encoded = bytearray()
    while pos < len(data):
        size = int.from_bytes(data[pos:pos+4], "big")
        if data[pos+4:pos+8] == b"IDAT":
            encoded.extend(data[pos+8:pos+8+size])
        pos += size+12
    rows = zlib.decompress(encoded)
    channels = 4 if color == 6 else 3
    stride = 1+width*channels
    assert len(rows) == stride*height
    # A flat black screen has zero RGB residuals under all five PNG filters.
    # Exclude the status bar, home indicator, alpha and filter bytes.
    count = 0
    for y in range(height//8, height*9//10, 4):
        values = rows[y*stride+1:(y+1)*stride:channels]
        count += len(values)-values.count(0)
    print(f"{path}: {count} nonzero red samples/residuals")
    return count > 500


if __name__ == "__main__":
    sys.exit(0 if has_content(sys.argv[1]) else 1)
