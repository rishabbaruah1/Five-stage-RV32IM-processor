# Five-stage implementation

The SoC selects [rv32_pipe](../rtl/pipe/rv32_pipe.sv) at elaboration with `PIPE5`.
Both implementations use the same register file, decoder, ALU, LSU, CSR block,
synchronous instruction port and single-outstanding data interface. The default build
still selects [rv32_core](../rtl/core/rv32_core.sv). The register file and ALU were
already implemented in the imported repository.

## Dependency handling

| Producer | Where the consumer gets the value | Waiting rule |
| --- | --- | --- |
| Arithmetic, jump link, completed M | MEM result | Bypass to either EX operand |
| CSR read | Old CSR value in MEM | A retired write is visible to the following MEM instruction |
| RAM load hit | Lane-selected and extended cached word | Forward in the hit cycle |
| RAM miss or MMIO read | LSU return bus | Hold MEM, EX and the front end until ready |
| Any write in WB | WB data | Bypass to EX and to ID operands captured on the same edge |

MEM wins over WB if two writes target the same source. Never forward to x0. The register
array has asynchronous reads and synchronous writes. Its cells have no reset. The read mux
forces zero for x0 even if software wrote that storage location.

A load followed by an ADD illustrates a subtle failure mode. While the load waits, the
ADD may depend on another value in WB. After one cycle WB can be empty. The EX operand
registers capture forwarded values each stalled cycle to retain that second operand.
A waiting EX instruction holds ID. An older MEM instruction may still drain once.
The [dependent access test](../tb/pipe/dependencies.S) exercises this with variable waits.

`RELAX_BYPASS` is a synthesis experiment. It forwards the arithmetic result directly from
MEM and waits for WB when a preceding load or CSR read could feed EX. Both source fields
are compared conservatively, so immediate bits can cost a false stall. The multiplier
must also wait for the operands. The default keeps the full bypass.

## Completion and redirection

Conditional branches use the high bit of a 64-entry table of saturating 2-bit counters
indexed by PC bits 7 through 2. Reset initializes weakly not taken. ID forms the target
from the signed immediate. EX compares forwarded operands and selects the corrected
target or fall-through on a direction mismatch. JAL and JALR redirect from EX. A
correction discards the younger ID instruction. Only retiring conditional branches train
the counters. Unrelated branches 256 bytes apart can interfere.

MEM is the point of architectural commitment. Exceptions, enabled interrupts, MRET and
FENCE.I override EX redirection and cancel younger work, including a running multiply or
divide. WB physically writes the previous retirement's register result. Invalid stages
cannot initiate a store. Misaligned halfwords, words and taken instruction targets trap.
An interrupt cannot abandon an outstanding bus transaction because a peripheral may have
already acted. WFI waits for an enabled wake source. The idle interrupt test measures
entry into EX, excluding time in WFI or an outstanding transfer.

## RV32M

[The M unit](../rtl/pipe/muldiv.sv) uses signed 33-bit operands. Extending each operand
with its sign or zero selects MULH, MULHSU and MULHU. MUL keeps the common low half.
A registered product adds a waiting cycle. For division, take unsigned magnitudes, shift
one dividend bit into the partial remainder, subtract the divisor and keep the subtraction
only if it fits. After 32 steps the signs are restored. The remainder follows the
dividend. Dividing by zero returns all ones and the original dividend as remainder.
INT_MIN divided by −1 naturally yields INT_MIN with a zero remainder. The result stays
valid until accepted.

## Memory ordering and caches

Each [word cache](../rtl/pipe/word_cache.sv) has 64 direct-mapped 4-byte lines, a 24-bit
tag and one valid bit per line. Reset clears only valid state. An instruction hit suppresses
the backing read while preserving the RAM's one-cycle interface. A miss uses the normal
response and fills on a successful transfer. Computed fetch hits include speculative
instructions. A store to executable RAM requires FENCE.I before executing the new bytes.
The fence kills stale fills and forces a fresh read on the restart cycle. Clearing only
the valid vector at the edge would still let the old lookup feed the restart.

The D-cache covers only `0x80000000–0x8000ffff`. An aligned bus read returns the entire
word even for subword accesses. Successful loads fill the line. All stores go through
to memory and invalidate that index on successful completion, including a byte store
and even a tag conflict. This can evict an unrelated line but avoids merging bytes.
MMIO always uses the bus. There is no coherence protocol, DMA, prefetch or write buffer.

The APB bridge sequences setup then access and holds the selected slave, direction and
data until completion. The processor can have only one outstanding data access.
AXI4-Lite would add independent address, data and response channels without increasing
that limit. Full AXI4 becomes interesting with external DRAM, multiword refills or a
second master. It would require burst splitting, response tracking and new backpressure
tests. Neither AXI variant is implemented here.

## What the evidence covers

The [tests](../tb/pipe) include M corner cases, cache conflicts, dependencies,
wrong-path effects and modified code. SVA guards the pending request, held instructions,
trap writes, flush, cache bypass, FENCE.I and long EX operations. The inherited baseline
cycle table is deliberately excluded from `make pipe`. The original illegal MUL trap
case uses a reserved encoding in this configuration. The official suite adds eight M
tests. Both architectural suites use the core testbench's 2 MiB model, while full SoC
firmware runs with 64 KiB.

The Spike test initializes integer operands, writes a scratch region, executes generated
operations, then reads every scratch word before the sentinel. The check is confined to
the generated region. It does not compare boot code, device interrupts, privileged CSR
side effects or asynchronous trap timing.

`make formal` compares the base decoder and ALU against ten riscv-formal register
instruction models for arbitrary operands and checks the signed, unsigned and equality
flags. `make storage-proof` uses a two-step Yosys SAT problem with arbitrary initial
state to check one transition of both read ports, x0, cache hit/data preservation,
replacement, invalidation and clearing. These local properties leave end-to-end RVFI
retirement equivalence open.
