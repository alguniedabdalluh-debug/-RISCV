# RV32IM PC-control host utility

Install the optional serial dependency with `python -m pip install pyserial`.

From the repository root:

```sh
PYTHONPATH=host python -m rv32pc.cli --port COM4 ping
PYTHONPATH=host python -m rv32pc.cli --port COM4 info
PYTHONPATH=host python -m rv32pc.cli --port COM4 read --address 0x50 --register 0x02
PYTHONPATH=host python -m rv32pc.cli --port COM4 write --address 0x50 --register 0x02 --value 0x5A
```

On Linux, use the assigned device such as `/dev/ttyUSB0`. Firmware must be loaded into the target platform first. Host and target UART settings are 115200 baud, 8 data bits, no parity, one stop bit. Send one command and wait for its response before sending the next command; protocol v1 has no hardware/software flow control.

Protocol framing and safety boundary: `docs/PC_CONTROL_PROTOCOL_V1.md`.

Host tests: `PYTHONPATH=host python -m unittest discover -s tests/pc_control -v`.
