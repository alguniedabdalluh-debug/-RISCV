"""Command-line utility for the RV32IM PC-control serial link."""
from __future__ import annotations
import argparse
from .client import SerialClient

def main() -> int:
    parser = argparse.ArgumentParser(description="Control RV32IM I2C sensors over UART/USB-serial")
    parser.add_argument("--port", required=True, help="serial port, e.g. COM4 or /dev/ttyUSB0")
    parser.add_argument("--baud", type=int, default=115200)
    parser.add_argument("--timeout", type=float, default=2.0)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("ping"); sub.add_parser("info"); sub.add_parser("status")
    read = sub.add_parser("read"); read.add_argument("--address", type=lambda x: int(x, 0), required=True); read.add_argument("--register", type=lambda x: int(x, 0), required=True)
    write = sub.add_parser("write"); write.add_argument("--address", type=lambda x: int(x, 0), required=True); write.add_argument("--register", type=lambda x: int(x, 0), required=True); write.add_argument("--value", type=lambda x: int(x, 0), required=True)
    args = parser.parse_args()
    try:
        import serial
    except ImportError:
        parser.error("pyserial is required: python -m pip install pyserial")
    with serial.Serial(args.port, args.baud, timeout=0.05, write_timeout=args.timeout) as port:
        client = SerialClient(port, args.timeout)
        if args.command == "ping": print("PING OK", client.ping().hex(" "))
        elif args.command == "info": print("INFO", client.info().hex(" "))
        elif args.command == "status": print("STATUS", client.status().hex(" "))
        elif args.command == "read": print(f"I2C[0x{args.address:02X}][0x{args.register:02X}] = 0x{client.read_i2c_register(args.address, args.register):02X}")
        elif args.command == "write": client.write_i2c_register(args.address, args.register, args.value); print("I2C write OK")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
