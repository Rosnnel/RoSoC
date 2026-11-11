#!/usr/bin/env python3
"""Validate ELF32 code words against the implemented RV32I, RV32IM or RV32IM_Zba ISA.

Inspect every executable section, including .word encodings that an objdump
mnemonic blacklist could miss. This is an ISA gate, not a conformance proof.
"""
from __future__ import annotations

import argparse
import re
import struct
import subprocess
from collections import Counter
from pathlib import Path
from roscore_config import ISAS

ZBA_NAMES = {2: 'sh1add', 4: 'sh2add', 6: 'sh3add'}
M_NAMES = ('mul', 'mulh', 'mulhsu', 'mulhu', 'div', 'divu', 'rem', 'remu')


def zbb_instruction(word):
    op, f3, f7, rs2 = word & 127, (word >> 12) & 7, word >> 25, (word >> 20) & 31
    if op == 0x33:
        return ((f7 == 32 and f3 in (4,6,7)) or (f7 == 5 and f3 in (4,5,6,7)) or
                (f7 == 48 and f3 in (1,5)) or (f7 == 4 and f3 == 4 and rs2 == 0))
    return op == 0x13 and ((f3 == 1 and word >> 20 in (0x600,0x601,0x602,0x604,0x605)) or
        (f3 == 5 and (f7 == 48 or word >> 20 in (0x287,0x698))))


def instruction_supported(word: int, isa: str) -> bool:
    if "zbb" in isa.split("_")[1:] and zbb_instruction(word):
        return True
    op, f3, f7 = word & 0x7f, (word >> 12) & 7, word >> 25
    if word & 3 != 3:
        return False
    if op in (0x37, 0x17, 0x6f):
        return True
    if op == 0x67:
        return f3 == 0
    if op == 0x63:
        return f3 in (0, 1, 4, 5, 6, 7)
    if op == 0x03:
        return f3 in (0, 1, 2, 4, 5)
    if op == 0x23:
        return f3 in (0, 1, 2)
    if op == 0x13:
        return (f7 == 0 if f3 == 1 else f7 in (0, 32) if f3 == 5 else True)
    if op == 0x33:
        return f7 == 0 or (f7 == 32 and f3 in (0, 5)) or (isa.split('_')[0] == 'rv32im' and f7 == 1) or ('zba' in isa.split('_')[1:] and f7 == 16 and f3 in ZBA_NAMES)
    if op == 0x0f:
        return f3 == 0  # FENCE, never FENCE.I
    if op == 0x73:
        return word in (0x00000073, 0x00100073)  # ECALL / EBREAK only
    return False


def executable_words(data: bytes):
    if len(data) < 52 or data[:6] != b'\x7fELF\x01\x01':
        raise ValueError('expected little-endian ELF32')
    header = struct.unpack_from('<16sHHIIIIIHHHHHH', data)
    if header[1] != 2 or header[2] != 243 or header[7] & 0xf:
        raise ValueError('expected executable RISC-V ELF32, soft-float ILP32 without RVC/RVE')
    shoff, shsize, shcount = header[6], header[11], header[12]
    if shsize != 40 or not shcount or shoff + shsize * shcount > len(data):
        raise ValueError('invalid or missing section table')
    for i in range(shcount):
        section = struct.unpack_from('<10I', data, shoff + i * shsize)
        _, kind, flags, address, offset, size, *_ = section
        if kind != 1 or not flags & 4:
            continue
        if address % 4 or size % 4 or offset + size > len(data):
            raise ValueError('invalid or non-word-aligned executable section')
        for j in range(0, size, 4):
            yield address + j, struct.unpack_from('<I', data, offset + j)[0]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('elf', type=Path)
    parser.add_argument('--isa', choices=ISAS, required=True)
    parser.add_argument('--readelf', default='riscv64-elf-readelf')
    parser.add_argument('--require-m', action='store_true')
    parser.add_argument('--require-zba', action='store_true', help='require all three RV32 Zba instructions')
    args = parser.parse_args()
    attrs = subprocess.check_output([args.readelf, '-A', str(args.elf)], text=True)
    match = re.search(r'Tag_RISCV_arch:\s*"([^"]+)"', attrs)
    requested = args.isa.split('_')
    allowed = {'i'} | set(requested[1:])
    if requested[0] == 'rv32im':
        allowed |= {'m', 'zmmul'}
    attribute = match.group(1) if match else ''
    tokens = attribute.removeprefix('rv32').split('_')
    names = []
    for token in tokens:
        component = re.fullmatch(r'([a-z]+)\d+p\d+', token)
        if not component or component[1] not in allowed:
            raise SystemExit('unsupported ELF ISA attributes: ' + attribute)
        names.append(component[1])
    if not attribute.startswith('rv32i') or not set(requested[1:]).issubset(names):
        raise SystemExit('missing ELF ISA attributes: ' + attribute)
    counts, zba_counts, total = Counter(), Counter(), 0
    try:
        for pc, word in executable_words(args.elf.read_bytes()):
            if not instruction_supported(word, args.isa):
                raise SystemExit(f'unsupported instruction at 0x{pc:08x}: 0x{word:08x} for {args.isa}')
            if word & 0xfe00007f == 0x02000033:
                counts[M_NAMES[(word >> 12) & 7]] += 1
            if word & 0xfe00007f == 0x20000033:
                zba_counts[ZBA_NAMES[(word >> 12) & 7]] += 1
            total += 1
    except (ValueError, struct.error) as error:
        raise SystemExit(str(error)) from error
    if not total or (args.require_m and not sum(counts.values())):
        raise SystemExit('no executable instructions or required M opcodes absent')
    if args.require_zba and set(zba_counts) != set(ZBA_NAMES.values()):
        raise SystemExit('required RV32 Zba opcodes absent: ' + str(dict(zba_counts)))
    print(f'PASS: ELF32 {args.isa}, {total} code words; M encodings {dict(counts)}; Zba encodings {dict(zba_counts)}')


if __name__ == '__main__':
    main()
