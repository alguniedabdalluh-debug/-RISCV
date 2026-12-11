import unittest
from rv32pc.protocol import Frame, FrameDecoder, encode_frame, crc16_ccitt_false

class ProtocolTests(unittest.TestCase):
    def test_crc_check_vector(self):
        self.assertEqual(crc16_ccitt_false(b"123456789"), 0x29B1)

    def test_round_trip(self):
        for frame in (Frame(1, 0), Frame(0x10, 0xFE, bytes((0x50, 0x02))), Frame(0x91, 3, bytes(range(16)))):
            self.assertEqual(FrameDecoder().feed(encode_frame(frame)), [frame])

    def test_fragmented_stream_and_noise(self):
        packet = encode_frame(Frame(0x10, 9, bytes((0x50, 0x02))))
        decoder = FrameDecoder()
        self.assertEqual(decoder.feed(b"noise" + bytes((0xA5,))), [])
        self.assertEqual(decoder.feed(packet[1:4]), [])
        self.assertEqual(decoder.feed(packet[4:]), [Frame(0x10, 9, bytes((0x50, 0x02)))])

    def test_bad_crc_recovers(self):
        bad = bytearray(encode_frame(Frame(1, 1)))
        bad[-1] ^= 0x80
        decoder = FrameDecoder()
        self.assertEqual(decoder.feed(bytes(bad) + encode_frame(Frame(2, 2))), [Frame(2, 2)])
        self.assertEqual(decoder.crc_errors, 1)

    def test_payload_limit(self):
        with self.assertRaises(ValueError):
            encode_frame(Frame(1, 1, bytes(17)))

if __name__ == "__main__":
    unittest.main()
