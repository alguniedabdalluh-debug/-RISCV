"""Synchronous serial client for the RV32IM PC-control protocol."""
from __future__ import annotations
import math
import time
from .protocol import Frame, FrameDecoder, encode_frame, RESPONSE_BIT, STATUS_OK

class ProtocolError(RuntimeError):
    pass

class SerialClient:
    def __init__(self, serial_port, timeout: float = 1.0):
        timeout = float(timeout)
        if not math.isfinite(timeout) or timeout <= 0:
            raise ValueError("timeout must be a finite positive number of seconds")
        self.serial = serial_port
        self.timeout = timeout
        self.decoder = FrameDecoder()
        self.sequence = 0

    @staticmethod
    def _bounded_port_timeout(original_timeout, remaining: float) -> float:
        """Return a per-I/O timeout that cannot exceed this request's deadline."""
        if original_timeout is None:
            return remaining
        try:
            configured = float(original_timeout)
        except (TypeError, ValueError):
            return remaining
        if configured <= 0:
            return configured  # Preserve pySerial's non-blocking setting.
        return min(configured, remaining)

    def request(self, command: int, payload: bytes = b"") -> bytes:
        seq = self.sequence
        self.sequence = (self.sequence + 1) & 255
        packet = encode_frame(Frame(command, seq, payload))
        deadline = time.monotonic() + self.timeout

        # pySerial defaults to a blocking read when timeout=None. Bound each
        # read/write by the remaining request budget, then restore the caller's
        # original port configuration even when a response is malformed.
        missing = object()
        original_read_timeout = getattr(self.serial, "timeout", missing)
        original_write_timeout = getattr(self.serial, "write_timeout", missing)
        try:
            if original_write_timeout is not missing:
                remaining = max(0.0, deadline - time.monotonic())
                self.serial.write_timeout = self._bounded_port_timeout(
                    original_write_timeout, remaining
                )
            self.serial.write(packet)

            while True:
                remaining = deadline - time.monotonic()
                if remaining <= 0:
                    break
                waiting = getattr(self.serial, "in_waiting", 0)
                if original_read_timeout is not missing:
                    self.serial.timeout = self._bounded_port_timeout(
                        original_read_timeout, remaining
                    )
                chunk = self.serial.read(max(1, min(64, waiting or 1)))
                for frame in self.decoder.feed(chunk):
                    if frame.sequence != seq or frame.message_type != (command | RESPONSE_BIT):
                        continue
                    if not frame.payload:
                        raise ProtocolError("response is missing status byte")
                    if frame.payload[0] != STATUS_OK:
                        raise ProtocolError(
                            f"device status {frame.payload[0]} (detail: {frame.payload[1:].hex(' ')})"
                        )
                    return frame.payload[1:]
                if not chunk:
                    # Avoid a tight loop when the caller configured a
                    # non-blocking port (timeout=0).
                    time.sleep(min(0.001, max(0.0, deadline - time.monotonic())))
            raise TimeoutError(
                f"no valid response for command 0x{command:02X}, sequence {seq}"
            )
        finally:
            if original_read_timeout is not missing:
                self.serial.timeout = original_read_timeout
            if original_write_timeout is not missing:
                self.serial.write_timeout = original_write_timeout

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
