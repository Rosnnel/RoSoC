from pathlib import Path
import random,json
out=Path('artifacts/zbb');out.mkdir(parents=True,exist_ok=True)
# Encodings from the ratified riscv-opcodes rv_zbb and rv32_zbb tables.
names='andn orn xnor clz ctz cpop min minu max maxu sext.b sext.h zext.h rol ror rori orc.b rev8'.split()
def signed(x): return x if x<0x80000000 else x-0x100000000
def reference(op,a,b):
 s=b&31
 return [lambda:a&~b,lambda:a|~b,lambda:~(a^b),lambda:32-a.bit_length(),
 lambda:32 if a==0 else (a&-a).bit_length()-1,lambda:a.bit_count(),
 lambda:min((a,b),key=signed),lambda:min(a,b),lambda:max((a,b),key=signed),lambda:max(a,b),
 lambda:(a&255)-(256 if a&128 else 0),lambda:(a&65535)-(65536 if a&32768 else 0),lambda:a&65535,
 lambda:(a<<s)|(a>>((32-s)&31)),lambda:(a>>s)|(a<<((32-s)&31)),lambda:(a>>s)|(a<<((32-s)&31)),
 lambda:sum((255 if (a>>(8*i))&255 else 0)<<(8*i) for i in range(4)),
 lambda:int.from_bytes(a.to_bytes(4,'little'),'big')][op]()&0xffffffff
r_specs={0:(32,7),1:(32,6),2:(32,4),6:(5,4),7:(5,5),8:(5,6),9:(5,7),12:(4,4),13:(48,1),14:(48,5)}
def encode(op,rs1=5,rs2=6,rd=7,shamt=0):
 if op in r_specs:
  f7,f3=r_specs[op];return (f7<<25)|((0 if op==12 else rs2)<<20)|(rs1<<15)|(f3<<12)|(rd<<7)|0x33
 immediate={3:0x600,4:0x601,5:0x602,10:0x604,11:0x605,16:0x287,17:0x698}.get(op,0x600|shamt)
 return (immediate<<20)|(rs1<<15)|((1 if op in (3,4,5,10,11) else 5)<<12)|(rd<<7)|0x13
rng=random.Random(20261111)
values=[0,1,0xffffffff,0x80000000,0x7fffffff,0x80,0x8000,0x12345678]+[1<<i for i in range(32)]+[rng.getrandbits(32) for _ in range(500)]
vectors=[]
for op in range(18):
 for i,a in enumerate(values):
  b=(i%64) if i<64 else rng.getrandbits(32)
  if op==15: b&=31
  vectors.append(f'{encode(op,shamt=b&31):08x}{a:08x}{b:08x}{reference(op,a,b):08x}')
(out/'vectors.mem').write_text('\n'.join(vectors)+'\n')
# Entire OP/OP-IMM funct7/funct3/rs2 space, independent of operand data.
from sys import path
path.insert(0,'tools')
from verify_riscv import zbb_instruction
legality=[]
for opcode in (0x13,0x33):
 for f7 in range(128):
  for f3 in range(8):
   for rs2 in range(32):
    word=(f7<<25)|(rs2<<20)|(5<<15)|(f3<<12)|(7<<7)|opcode
    legality.append(f'{int(zbb_instruction(word)):01x}{word:08x}')
(out/'legality.mem').write_text('\n'.join(legality)+'\n')
# Pairs of independent instructions, followed by immediate consumers/stores.
lines=['.text','.globl _start','_start:','li sp,0x7ff0','li s0,0x7c00','li s1,0x5000']
expected=[]
for op,name in enumerate(names):
 a=0x81ab0080 if op%2 else 0x80001234;b=7
 lines+=['li t0,0x%08x'%a,'li t1,%d'%b, 'addi s4,zero,19']
 # Repeat identical operation into independent destinations to cover both lanes.
 for rd in (7,28): lines.append('.word 0x%08x'%encode(op,rd=rd,shamt=b))
 lines+=['sw t2,0(s1)','sw t3,4(s1)','addi s1,s1,8']
 expected += [reference(op,a,b)]*2
# A load preceding Zbb, M-to-Zbb and x0/unary source-field corner coverage.
lines+=['li t0,0x80000000','sw t0,0(s1)','lw t0,0(s1)', 'clz t2,t0','sw t2,0(s1)','addi s1,s1,4',
        'li t0,9','li t1,7','mul t0,t0,t1','cpop t2,t0','sw t2,0(s1)','addi s1,s1,4',
        'li t0,0','ctz t0,t0','sw t0,0(s1)','addi s1,s1,4','clz zero,t0','sw zero,0(s1)',
        'li t0,17','beq t0,t0,.Lskip_zbb','clz t0,t0','.Lskip_zbb:','sw t0,8(s1)','li t4,0x10040','lw t0,0(t4)','cpop t3,t1','sw t3,4(s1)','sw zero,0(s0)','li t0,0x5bb6000d','sw t0,4(s0)','j .']
expected += [0,6,32,0,3,17]
(out/'directed.S').write_text('\n'.join(lines)+'\n')
(out/'expected.mem').write_text('\n'.join(f'{v:08x}' for v in expected)+'\n')
(out/'test_manifest.json').write_text(json.dumps({'vectors':len(vectors),'encodings':len(legality),'results':len(expected),'operations':names},indent=2)+'\n')
# Inline-asm C smoke validates all instruction spellings through GCC as well.
c=['#include <stdint.h>','static volatile uint32_t A=0x81ab0080u,B=7u;','int main(void) {','volatile uint32_t *p=(volatile uint32_t *)0x5000u;','volatile uint32_t *m=(volatile uint32_t *)0x7c00u;','uint32_t a=A,b=B,r;']
for op,name in enumerate(names):
 fmt=f'{name} %0,%1'+(',7' if op==15 else ',%2' if op in r_specs and op!=12 else '')
 c += [f'__asm__ volatile ("{fmt}" : "=r"(r) : "r"(a), "r"(b));',f'p[{op}]=r;']
c+=['m[0]=0; m[1]=0x5bb6000du; return 0;','}']
(out/'smoke.c').write_text('\n'.join(c)+'\n')
(out/'expected_c.mem').write_text('\n'.join(f'{reference(op,0x81ab0080,7):08x}' for op in range(18))+'\n')
print(json.loads((out/'test_manifest.json').read_text()))

(out/"expected_builtin.mem").write_text("\n".join(f"{reference(op,0x81ab0080,7):08x}" for op in (3,4,5,17,14,6))+"\n")

(out/"fault.S").write_text(".text\n.globl _start\n_start:\n lui t4,0x20\n addi t1,zero,7\n lw t0,0(t4)\n cpop t3,t1\n j .\n")
