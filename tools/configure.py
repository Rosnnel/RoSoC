#!/usr/bin/env python3
"""Generate selected core/SoC tops and compiler flags from one JSON configuration."""
from __future__ import annotations

import argparse
import datetime
import json
from pathlib import Path
import re

from roscore_config import ROOT, digest, identity, load, verify


def wrapper(path, module, selected, parameters):
    text = path.read_text()
    # Both public interfaces use non-ANSI ports with explicit declarations.
    header = re.search(r"\)\s*\((.*?)\);", text, re.S)
    if not header:
        raise ValueError(f"cannot find non-ANSI port list in {path}")
    ports = [port.strip() for port in header[1].replace("\n", "").split(",")]
    declarations = re.findall(r"^    (?:input|output|inout)\s[^;]+;", text, re.M)
    # Wrapper outputs are driven by the instance, even when the child uses reg.
    declarations = [re.sub(r"\breg\s+", "", line) for line in declarations]
    lines = ['`timescale 1ns / 1ps', '`include "RoSCore_Profile.vh"', '',
        '// Diseno y desarrollo docente: Eng. Rosnnel Moncada.',
        '// Uso academico con atribucion: conservar este reconocimiento.',
        '// Si se modifica, identificar los cambios y su responsable.',
        '// Generado por tools/configure.py desde la seleccion del experimento.',
        f'module {selected}']
    if module == "RoSoC_V7":
        image_parameters = ("InstructionFileEven", "InstructionFileOdd", "DataFile0", "DataFile1", "DataFile2", "DataFile3")
        lines[-1] += ' #('
        lines += [f'    parameter {name} = ""' + (',' if index < len(image_parameters)-1 else '')
                  for index, name in enumerate(image_parameters)]
        lines += [')']
    else:
        image_parameters = ()
    lines += ['(' + header[1].strip() + ');', '', *declarations, '', f'    {module} #(']
    selected_parameters = dict(parameters)
    if module == "RoSoC_V7":
        selected_parameters.update(SysClk=50000000, InstructionDepth=4096, DataDepth=8192)
    items = [(key, str(value)) for key, value in selected_parameters.items()]
    items += [(name, name) for name in image_parameters]
    lines += [f'    .{key}({value})' + (',' if index < len(items)-1 else ') DUT')
              for index, (key, value) in enumerate(items)]
    lines += ['    (' + ',\n     '.join(f'.{port}({port})' for port in ports) + ');', '', 'endmodule', '']
    return '\n'.join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('config', nargs='?', type=Path)
    parser.add_argument('--output', type=Path)
    parser.add_argument('--verify', type=Path)
    args = parser.parse_args()
    if args.verify:
        if args.config or args.output:
            parser.error('--verify takes only an experiment directory')
        lock = verify(args.verify)
        print(f"PASS: {lock['configuration']['name']} RTL, selection and generated files")
        return
    if not args.config:
        parser.error('select a config JSON')
    config = load(args.config)
    lock = identity(config)
    out = (args.output or ROOT / 'builds' / config['name']).resolve()
    if out.exists():
        parser.error(f'output exists, choose a new experiment directory: {out}')
    core = wrapper(ROOT/'rtl/Core/ROSCoreRV32IDualIssue.v', 'ROSCoreRV32IDualIssue',
                   'RoSCoreConfigured', lock['parameters'])
    soc = wrapper(ROOT/'rtl/RoSoC_V7.v', 'RoSoC_V7', 'RoSoCConfigured', lock['parameters'])
    out.mkdir(parents=True)
    for name, content in {'RoSCoreConfigured.v': core, 'RoSoCConfigured.v': soc,
        'compiler_flags.txt': f"-march={lock['isa']} -mabi=ilp32\n"}.items():
        (out/name).write_text(content, encoding='utf-8')
    (out/'selection.json').write_text(json.dumps(config, indent=2)+'\n')
    files = ['+incdir+' + str(ROOT/'rtl/Bus')]
    files += [str(ROOT/name) for name in lock['rtl_sha256'] if name.endswith('.v')]
    files += [str(out/'RoSCoreConfigured.v'), str(out/'RoSoCConfigured.v')]
    (out/'sources.f').write_text('\n'.join(files)+'\n')
    lock.update(format='ROSCORE_CONFIG_1', created_utc=datetime.datetime.now(datetime.timezone.utc).isoformat(),
                generator_sha256=digest(Path(__file__)),
                generated_files={p.name: digest(p) for p in sorted(out.iterdir()) if p.is_file()})
    (out/'config.lock.json').write_text(json.dumps(lock,indent=2)+'\n')
    verify(out)
    print(f"CONFIGURED: {config['name']} {lock['isa']} PhysicalLanes={config['physical_lanes']}")
    print(out)


if __name__ == '__main__':
    main()
