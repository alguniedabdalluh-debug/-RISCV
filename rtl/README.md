# RTL

The active implementation target is the platform-independent RV32IM + Zicsr single-cycle core. Do not copy the legacy multi-cycle student FSM into this directory as the target implementation. Keep experimental or legacy designs under a clearly named archive path.

Memory read ports are combinational by contract. Stores commit on the rising edge. See docs/ARCHITECTURE_AND_INTERFACE.md.
