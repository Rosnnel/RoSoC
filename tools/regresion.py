"""Simulación de la revisión 03 con Icarus Verilog. Se ejecuta desde la raíz."""
from pathlib import Path
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parents[1]
soc = (root/'rtl/RoSoC_V7.v').exists()
top = 'RoSoCConfigured' if soc else 'RoSCoreConfigured'
build = root/'builds'
build.mkdir(exist_ok=True)


def run(*args, cwd=root):
    result = subprocess.run(args, cwd=cwd, text=True, capture_output=True, timeout=120)
    log = result.stdout + result.stderr
    if result.returncode or 'ERROR:' in log or 'FAIL:' in log or 'FATAL:' in log:
        raise SystemExit(' '.join(map(str,args)) + '\n' + log)
    return log


def matrix():
    profiles = sorted((root/'configs').glob('*.json'))
    if len(profiles) != 16:
        raise SystemExit('Se requieren los 16 perfiles de referencia.')
    with tempfile.TemporaryDirectory(dir=build) as tmp:
        for cfg in profiles:
            target = Path(tmp)/cfg.stem
            run(sys.executable, 'tools/configure.py', cfg, '--output', target)
            run(sys.executable, 'tools/configure.py', '--verify', target)
            sources = sorted((root/'rtl').rglob('*.v'))
            run('iverilog', '-g2012', '-tnull', '-Irtl/Bus', '-s', top,
                *sources, target/(top+'.v'))
            print('PASS', cfg.stem)


def test():
    run(sys.executable,'tools/generate_zbb_tests.py')
    sources = sorted((root/'rtl').rglob('*.v'))
    cases = sorted((root/'tb').rglob('*TB.v'))
    if not soc:
        sources.append(root/'tb/Memory/DualIssueInstructionMemory.v')
    with tempfile.TemporaryDirectory(dir=build) as tmp:
        path = Path(tmp)
        for case in cases:
            exe = path/case.stem
            run('iverilog','-g2012','-Irtl/Bus','-s',case.stem,'-o',exe,*sources,case)
            cwd = root
            if case.stem == 'I2C_Pads_TB':
                # El envoltorio de placa inicializa las memorias incluso con reset.
                # Para probar exclusivamente las salidas 0/Z se usan bancos vacíos.
                image = path/'program'
                image.mkdir()
                for bank in ('even','odd'):
                    (image/f'instructions_{bank}.mem').write_text('00000013\n'*2048)
                for bank in range(4):
                    (image/f'data{bank}.mem').write_text('00\n'*8192)
                cwd = path
            log = run('vvp',exe,cwd=cwd)
            lines = [s for s in log.splitlines() if 'PASS' in s]
            if not lines:
                raise SystemExit(case.stem+' sin confirmación\n'+log)
            print(lines[-1])
    print(f'PASS {len(cases)} bancos de prueba')


if __name__ == '__main__':
    if sys.argv[1:] == ['--matrix']:
        matrix()
    elif not sys.argv[1:]:
        test()
    else:
        raise SystemExit('Uso: python3 tools/regresion.py [--matrix]')
