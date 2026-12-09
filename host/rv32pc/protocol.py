"""Framing and CRC helpers for the RV32IM PC-control protocol v1."""
from __future__ import annotations
from dataclasses import dataclass

SOF = bytes((0xA5, 0x5A))
VERSION = 1
MAX_PAYLOAD = 16
HEADER_SIZE = 6
CRC_SIZE = 2
CMD_PING = 0x01
CMD_GET_INFO = 0x02
CMD_I2C_READ_REG = 0x10
CMD_I2C_WRITE_REG = 0x11
CMD_GET_STATUS = 0x12
RESPONSE_BIT = 0x80
STATUS_OK = 0

@dataclass(frozen=True)
class Frame:
    message_type: int
    sequence: int
    payload: bytes = b""
    version: int = VERSION

def crc16_ccitt_false(data: bytes) -> int:
    """CRC-16/CCITT-FALSE: poly=0x1021, init=0xFFFF, xorout=0."""
    crc = 0xFFFF
    for octet in data:
        crc ^= octet << 8
        for _ in range(8):
            crc = ((crc << 1) ^ 0x1021) & 0xFFFF if crc & 0x8000 else (crc << 1) & 0xFFFF
    return crc

def encode_frame(frame: Frame) -> bytes:
    if not 0 <= frame.message_type <= 255 or not 0 <= frame.sequence <= 255 or not 0 <= frame.version <= 255:
        raise ValueError("type, sequence and version must fit in one byte")
    if len(frame.payload) > MAX_PAYLOAD:
        raise ValueError(f"payload exceeds {MAX_PAYLOAD} bytes")
    body = bytes((frame.version, frame.message_type, frame.sequence, len(frame.payload))) + frame.payload
    crc = crc16_ccitt_false(body)
    return SOF + body + bytes((crc & 255, crc >> 8))

class FrameDecoder:
    """Incremental decoder tolerant of fragmentation, noise and bad CRC frames."""
    def __init__(self, max_payload: int = MAX_PAYLOAD):
        if not 0 <= max_payload <= 255:
            raise ValueError("invalid maximum payload")
        self.max_payload = max_payload
        self._buffer = bytearray()
        self.crc_errors = 0
        self.header_errors = 0

    def feed(self, data: bytes) -> list[Frame]:
        self._buffer.extend(data)
        frames: list[Frame] = []
        while True:
            start = self._buffer.find(SOF)
            if start < 0:
                self._buffer[:] = self._buffer[-1:] if self._buffer.endswith(SOF[:1]) else b""
                break
            if start:
                del self._buffer[:start]
            if len(self._buffer) < HEADER_SIZE:
                break
            version, msg_type, seq, length = self._buffer[2:6]
            if version != VERSION or length > self.max_payload:
                self.header_errors += 1
                del self._buffer[0]
                continue
            total = HEADER_SIZE + length + CRC_SIZE
            if len(self._buffer) < total:
                break
            body = bytes(self._buffer[2:HEADER_SIZE + length])
            expected = self._buffer[HEADER_SIZE + length] | (self._buffer[HEADER_SIZE + length + 1] << 8)
            if crc16_ccitt_false(body) != expected:
                self.crc_errors += 1
                del self._buffer[0]
                continue
            payload = bytes(self._buffer[HEADER_SIZE:HEADER_SIZE + length])
            frames.append(Frame(msg_type, seq, payload, version))
            del self._buffer[:total]
        return frames
