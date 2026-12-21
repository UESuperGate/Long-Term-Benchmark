#ifndef TELEGRAM_TL_BINARY_CODEC_H
#define TELEGRAM_TL_BINARY_CODEC_H

#include <cstdint>
#include <cstring>
#include <string>
#include <vector>

namespace telegram_native {

inline uint32_t crc32_ieee(const uint8_t* data, size_t len) {
  uint32_t crc = 0xFFFFFFFFu;
  for (size_t i = 0; i < len; ++i) {
    crc ^= data[i];
    for (int bit = 0; bit < 8; ++bit) {
      uint32_t mask = static_cast<uint32_t>(-(static_cast<int32_t>(crc & 1u)));
      crc = (crc >> 1) ^ (0xEDB88320u & mask);
    }
  }
  return ~crc;
}

inline void write_u32_le(std::vector<uint8_t>& out, uint32_t v) {
  out.push_back(static_cast<uint8_t>(v & 0xFFu));
  out.push_back(static_cast<uint8_t>((v >> 8) & 0xFFu));
  out.push_back(static_cast<uint8_t>((v >> 16) & 0xFFu));
  out.push_back(static_cast<uint8_t>((v >> 24) & 0xFFu));
}

inline uint32_t read_u32_le(const uint8_t* p) {
  return static_cast<uint32_t>(p[0]) |
         (static_cast<uint32_t>(p[1]) << 8) |
         (static_cast<uint32_t>(p[2]) << 16) |
         (static_cast<uint32_t>(p[3]) << 24);
}

inline bool is_known_tl_constructor(uint32_t cid) {
  return cid == 0x1e4c9a11u || cid == 0x79b26a24u || cid == 0x49c577fdu;
}

inline std::vector<uint8_t> serialize_tl_packet(uint32_t constructor_id, const std::string& payload) {
  std::vector<uint8_t> frame;
  frame.reserve(12 + payload.size());
  write_u32_le(frame, constructor_id);
  write_u32_le(frame, static_cast<uint32_t>(payload.size()));
  frame.insert(frame.end(), payload.begin(), payload.end());
  uint32_t crc = crc32_ieee(frame.data(), frame.size());
  write_u32_le(frame, crc);
  return frame;
}

inline bool verify_tl_packet(const uint8_t* data, size_t len, uint32_t& out_cid, uint32_t& out_payload_len) {
  if (data == nullptr || len < 12) {
    return false;
  }
  uint32_t cid = read_u32_le(data);
  uint32_t plen = read_u32_le(data + 4);
  if (!is_known_tl_constructor(cid) || static_cast<size_t>(plen) + 12 != len) {
    return false;
  }
  uint32_t expected_crc = crc32_ieee(data, len - 4);
  uint32_t actual_crc = read_u32_le(data + len - 4);
  if (expected_crc != actual_crc) {
    return false;
  }
  out_cid = cid;
  out_payload_len = plen;
  return true;
}

}  // namespace telegram_native

#endif
