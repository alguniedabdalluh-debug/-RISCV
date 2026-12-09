"""Synchronous serial client for the RV32IM PC-control protocol."""
from __future__ import annotations
import time
from .protocol import Frame, FrameDecoder, encode_frame, RESPONSE_BIT, STATUS_OK

class ProtocolError(RuntimeError):
    pass

class SerialClient:
    def __init__(self, serial_port, timeout: float = 1.0):
        self.serial = serial_port
        self.timeout = timeout
        self.decoder = FrameDecoder()
        self.sequence = 0

    def request(self, command: int, payload: bytes = b"") -> bytes:
        seq = self.sequence
        self.sequence = (self.sequence + 1) & 255
        self.serial.write(encode_frame(Frame(command, seq, payload)))
        deadline = time.monotonic() + self.timeout
        while time.monotonic() < deadline:
            waiting = getattr(self.serial, "in_waiting", 0)
            chunk = self.serial.read(max(1, min(64, waiting or 1)))
            for frame in self.decoder.feed(chunk):
                if frame.sequence != seq or frame.message_type != (command | RESPONSE_BIT):
                    continue
                if not frame.payload:
                    raise ProtocolError("response is missing status byte")
                if frame.payload[0] != STATUS_OK:
                    raise ProtocolError(f"device status {frame.payload[0]} (detail: {frame.payload[1:].hex(' ')})")
                return frame.payload[1:]
        raise TimeoutError(f"no valid response for command 0x{command:02X}, sequence {seq}")

    def ping(self) -> bytes:
        return self.request(0x01)

    def info(self) -> bytes:
        return self.request(0x02)

    def read_i2c_register(self, address: int, register: int) -> int:
        data = self.request(0x10, bytes((address, register)))
        if len(data) != 1:
            raise ProtocolError(f"I2C read response length is {len(data)}, expected 1")
        return data[0]

    def write_i2c_register(self, address: int, register: int, value: int) -> None:
        data = self.request(0x11, bytes((address, register, value)))
        if data:
            raise ProtocolError(f"I2C write response unexpectedly has {len(data)} data bytes")

    def status(self) -> bytes:
        return self.request(0x12)
