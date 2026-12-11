"""Unit tests for SerialClient using a deterministic in-memory serial port."""
from __future__ import annotations

import time
import unittest

from rv32pc.client import ProtocolError, SerialClient
from rv32pc.protocol import Frame, FrameDecoder, encode_frame


class FakeSerial:
    """Small pySerial-compatible fake supporting fragmented reads."""

    def __init__(self, responder=None, *, max_read=64, empty_read_delay=0.0001):
        self.responder = responder
        self.max_read = max_read
        self.empty_read_delay = empty_read_delay
        self.rx = bytearray()
        self.writes = []
        self.request_decoder = FrameDecoder()

    @property
    def in_waiting(self):
        return len(self.rx)

    def write(self, data):
        packet = bytes(data)
        self.writes.append(packet)
        for request in self.request_decoder.feed(packet):
            if self.responder is not None:
                reply = self.responder(request)
                if reply:
                    self.rx.extend(reply)
        return len(packet)

    def read(self, size=1):
        if not self.rx:
            time.sleep(self.empty_read_delay)
            return b""
        count = min(size, self.max_read, len(self.rx))
        result = bytes(self.rx[:count])
        del self.rx[:count]
        return result


class BlockingTimeoutFakeSerial(FakeSerial):
    """Fake pySerial with blocking defaults unless SerialClient bounds them."""

    def __init__(self):
        super().__init__()
        self.timeout = None
        self.write_timeout = None

    def read(self, size=1):
        if not self.rx:
            delay = 1.0 if self.timeout is None else max(0.0, float(self.timeout))
            time.sleep(delay)
            return b""
        return super().read(size)


class BlockingWriteFakeSerial(FakeSerial):
    """Fake a serial write that blocks when write_timeout is left as None."""

    def __init__(self):
        super().__init__()
        self.timeout = None
        self.write_timeout = None

    def write(self, data):
        delay = 1.0 if self.write_timeout is None else max(0.0, float(self.write_timeout))
        time.sleep(delay)
        return len(data)


def response(request, payload=b"\x00", *, command=None, sequence=None, version=1):
    """Encode a matching response, with fields overridable for negative tests."""
    return encode_frame(
        Frame(
            request.message_type | 0x80 if command is None else command,
            request.sequence if sequence is None else sequence,
            payload,
            version,
        )
    )


class SerialClientTests(unittest.TestCase):
    def test_all_public_commands_with_fragmented_serial_reads(self):
        def responder(request):
            replies = {
                0x01: b"\x00",
                0x02: b"\x00\x01\x36\x07\x10\x01",
                0x12: b"\x00\x02\x04\x08",
                0x10: b"\x00\x5A",
                0x11: b"\x00",
            }
            return response(request, replies[request.message_type])

        port = FakeSerial(responder, max_read=2)
        client = SerialClient(port, timeout=0.2)

        self.assertEqual(client.ping(), b"")
        self.assertEqual(client.info(), b"\x01\x36\x07\x10\x01")
        self.assertEqual(client.status(), b"\x02\x04\x08")
        self.assertEqual(client.read_i2c_register(0x50, 0x03), 0x5A)
        self.assertIsNone(client.write_i2c_register(0x50, 0x03, 0xC3))

        decoded = []
        decoder = FrameDecoder()
        for packet in port.writes:
            decoded.extend(decoder.feed(packet))

        self.assertEqual(
            [(frame.message_type, frame.sequence, frame.payload) for frame in decoded],
            [
                (0x01, 0, b""),
                (0x02, 1, b""),
                (0x12, 2, b""),
                (0x10, 3, b"\x50\x03"),
                (0x11, 4, b"\x50\x03\xC3"),
            ],
        )

    def test_ignores_stale_sequence_then_accepts_matching_reply(self):
        def responder(request):
            stale = response(
                request,
                b"\x00",
                sequence=(request.sequence + 1) & 0xFF,
            )
            matching = response(request, b"\x00")
            return stale + matching

        client = SerialClient(FakeSerial(responder), timeout=0.1)
        self.assertEqual(client.ping(), b"")

    def test_wrong_response_type_is_ignored_until_timeout(self):
        port = FakeSerial(
            lambda request: response(request, b"\x00", command=0xFE)
        )
        client = SerialClient(port, timeout=0.01)

        with self.assertRaises(TimeoutError):
            client.ping()

    def test_timeout_when_no_response_arrives(self):
        client = SerialClient(FakeSerial(), timeout=0.01)

        with self.assertRaises(TimeoutError):
            client.status()

    def test_request_deadline_bounds_blocking_read_and_restores_settings(self):
        port = BlockingTimeoutFakeSerial()
        client = SerialClient(port, timeout=0.02)
        started = time.monotonic()
        with self.assertRaises(TimeoutError):
            client.ping()
        self.assertLess(time.monotonic() - started, 0.2)
        self.assertIsNone(port.timeout)
        self.assertIsNone(port.write_timeout)

    def test_request_deadline_bounds_blocking_write_and_restores_settings(self):
        port = BlockingWriteFakeSerial()
        client = SerialClient(port, timeout=0.02)
        started = time.monotonic()
        with self.assertRaises(TimeoutError):
            client.ping()
        self.assertLess(time.monotonic() - started, 0.2)
        self.assertIsNone(port.timeout)
        self.assertIsNone(port.write_timeout)

    def test_non_positive_or_non_finite_timeout_is_rejected(self):
        for invalid in (0, -0.1, float("inf"), float("nan")):
            with self.subTest(timeout=invalid):
                with self.assertRaises(ValueError):
                    SerialClient(FakeSerial(), timeout=invalid)

    def test_crc_corrupt_reply_is_rejected(self):
        def responder(request):
            corrupt = bytearray(response(request, b"\x00"))
            corrupt[-1] ^= 0x01
            return bytes(corrupt)

        client = SerialClient(FakeSerial(responder), timeout=0.01)

        with self.assertRaises(TimeoutError):
            client.ping()

        self.assertEqual(client.decoder.crc_errors, 1)

    def test_missing_status_is_malformed_response(self):
        client = SerialClient(
            FakeSerial(lambda request: response(request, b"")),
            timeout=0.1,
        )

        with self.assertRaisesRegex(ProtocolError, "missing status"):
            client.ping()

    def test_device_error_status_raises_protocol_error(self):
        client = SerialClient(
            FakeSerial(lambda request: response(request, b"\x03")),
            timeout=0.1,
        )

        with self.assertRaisesRegex(ProtocolError, "device status 3"):
            client.read_i2c_register(0x50, 0x02)

    def test_read_response_length_must_be_exactly_one_byte(self):
        client = SerialClient(
            FakeSerial(lambda request: response(request, b"\x00\x5A\x99")),
            timeout=0.1,
        )

        with self.assertRaisesRegex(ProtocolError, "expected 1"):
            client.read_i2c_register(0x50, 0x02)

    def test_write_response_must_not_contain_data(self):
        client = SerialClient(
            FakeSerial(lambda request: response(request, b"\x00\x77")),
            timeout=0.1,
        )

        with self.assertRaisesRegex(ProtocolError, "unexpectedly has 1"):
            client.write_i2c_register(0x50, 0x03, 0xC3)


if __name__ == "__main__":
    unittest.main()
