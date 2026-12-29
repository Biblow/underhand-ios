"""Keep immutable constants at their linked distance from signed instructions."""
import os
import struct
import subprocess
import sys
from pathlib import Path

tool, source, destination = sys.argv[1:4]
blob = Path(source).read_bytes()
offset = struct.unpack_from("<Q", blob, 40)[0]
stride, count, names = struct.unpack_from("<HHH", blob, 58)
sections = [struct.unpack_from("<IIQQQQIIQQ", blob, offset + i * stride) for i in range(count)]
strings = sections[names][4]
env = dict(os.environ)
for name, kind, flags, addr, _, size, *_ in sections:
    start = strings + name
    if blob[start:blob.index(0, start)] != b".rodata":
        continue
    assert kind == 1 and flags == 2
    # Include a partial page only if its neighbouring sections are read-only too.
    lo, hi = addr & ~4095, (addr + size + 4095) & ~4095
    for _, typ, section_flags, va, off, length, _, _, _, entry in sections:
        if section_flags & 1 and va < hi and lo < va + length:
            raise ValueError("Constant page overlaps writable data")
        if typ in (4, 9):
            for pos in range(off, off+length, entry):
                target = struct.unpack_from("<Q",blob,pos)[0]
                if lo <= target < hi:
                    raise ValueError("Constant page needs dynamic relocation")
    env["UNDERHAND_AOT_RODATA"] = f"{lo:x}-{hi:x}"
    break
subprocess.run([tool, source, destination, *sys.argv[4:]], env=env, check=True)
