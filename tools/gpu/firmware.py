"""Turn the public firmware files into the inputs of Adreno710-KMD gen.py:  firmware.py <download directory> <KMD checkout>
The results hold Qualcomm firmware: keep them local."""
import hashlib, struct, sys
from pathlib import Path


def gmu_blocks(data):
    """Payloads of the GMU image: {u32 address, size, type, value}, then size bytes. Blocks without payload are dropped."""
    blocks, at = [], 0
    while at < len(data):
        address, size = struct.unpack_from('<2I', data, at)
        at += 16
        assert at + size <= len(data) and size % 4 == 0, 'damaged GMU image'
        if size:
            blocks.append((address, data[at:at + size]))
        at += size
    return blocks


def array(name, data):
    return f'static const ULONG {name}[{len(data) // 4}] = {{{",".join(f"0x{w:08x}" for w, in struct.iter_unpack("<I", data))}}};\n'


def zap_image(mdt, segment):
    """The one loadable segment at the start of the two pages reserved for it."""
    assert mdt[:7] == b'\x7fELF\x01\x01\x01' and struct.unpack_from('<I', mdt, 0x1c)[0] == 0x34 and struct.unpack_from('<H', mdt, 0x2c)[0] == 3
    headers = [struct.unpack_from('<8I', mdt, 0x34 + 32 * i) for i in range(3)]
    load = [i for i, h in enumerate(headers) if h[0] == 1 and h[5] and h[6] & 0x07000000 != 0x02000000]
    assert load == [1] and headers[1][4] == len(segment) <= 0x2000, 'unexpected zap layout'
    return segment.ljust(0x2000, b'\0')


assert gmu_blocks(struct.pack('<8I', 4, 0, 1, 9, 8, 4, 0, 0) + b'abcd') == [(8, b'abcd')]
assert array('x', b'\1\0\0\0\2\0\0\0') == 'static const ULONG x[2] = {0x00000001,0x00000002};\n'

if __name__ == '__main__':
    src, kmd = map(Path, sys.argv[1:])
    blocks = gmu_blocks((src / 'gmu_gen70000.bin').read_bytes())
    names = {0x0: 'fw_itcm', 0x4000: 'fw_cache', 0x10007f98: 'fw_dtcm0', 0x10007fdc: 'fw_dtcm1'}
    assert [a for a, _ in blocks] == list(names), 'unexpected GMU blocks'
    gmuboot, zap = kmd / 'drivers/garnet-gmuboot', kmd / '.deps/zap'
    zap.mkdir(parents=True)
    (gmuboot / 'gmufw.h').write_text(''.join(array(names[a], b) for a, b in blocks))
    # The miniport loads the SQE image without its first word, as KGSL does.
    (gmuboot / 'sqefw.h').write_text(array('fw_sqe', (src / 'a710_sqe.fw').read_bytes()[4:]))
    mdt = (src / 'a710_zap.mdt').read_bytes()
    (zap / 'metadata.bin').write_bytes(mdt)
    (zap / 'carveout.bin').write_bytes(zap_image(mdt, (src / 'a710_zap.b01').read_bytes()))
