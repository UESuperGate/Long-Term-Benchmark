"""Exercise the receive bridge's actual pre-key callbacks with stub record decoding."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess


ROOT = Path(__file__).resolve().parents[3]
BRIDGE = ROOT / "clients/signal-android/harmony/entry/src/main/cpp/signal_probe_bridge.cpp"
STUBS = r"""
#include <cassert>
#include <cstdint>
#include <cstring>
#include <unordered_set>
#include <vector>
#include <string>

struct SignalFfiError {};
struct SignalBorrowedBuffer { const uint8_t *base; size_t length; };
struct MutableRecord { uint32_t *raw; };
struct ConstRecord { const uint32_t *raw; };
using SignalMutPointerPreKeyRecord = MutableRecord;
using SignalMutPointerSignedPreKeyRecord = MutableRecord;
using SignalMutPointerKyberPreKeyRecord = MutableRecord;
using SignalConstPointerPreKeyRecord = ConstRecord;
using SignalConstPointerSignedPreKeyRecord = ConstRecord;
using SignalConstPointerKyberPreKeyRecord = ConstRecord;
using FnErrorFree = void (*)(SignalFfiError *);

static SignalFfiError *decode(MutableRecord *out, SignalBorrowedBuffer bytes) {
  if (bytes.length != 1) return new SignalFfiError{};
  out->raw = new uint32_t(bytes.base[0]);
  return nullptr;
}
static SignalFfiError *get_id(uint32_t *id, ConstRecord record) {
  *id = *record.raw;
  return nullptr;
}
static SignalFfiError *release(MutableRecord record) {
  delete record.raw;
  return nullptr;
}
static void free_error(SignalFfiError *error) { delete error; }
static void *load_symbol(const char *name) {
  if (std::strstr(name, "_deserialize")) return reinterpret_cast<void *>(decode);
  if (std::strstr(name, "_get_id")) return reinterpret_cast<void *>(get_id);
  if (std::strstr(name, "_destroy")) return reinterpret_cast<void *>(release);
  assert(std::strcmp(name, "signal_error_free") == 0);
  return reinterpret_cast<void *>(free_error);
}
"""

CASES = r"""
int main() {
  const uint8_t signed_key[] = {7};
  const uint8_t fallback[] = {9};
  const uint8_t batch[] = {0, 1, 7, 0, 1, 8};
  InboundPreKeys keys{{batch, sizeof(batch)}, {signed_key, sizeof(signed_key)},
                      {batch, sizeof(batch)}, {fallback, sizeof(fallback)}, {7}, {7}};
  MutableRecord record{};
  assert(InboundPreKeys::load_ec(&keys, &record, 7) == -1 && record.raw == nullptr);
  assert(InboundPreKeys::load_signed(&keys, &record, 7) == 0 && *record.raw == 7);
  release(record);
  record = {};
  assert(InboundPreKeys::load_kyber(&keys, &record, 7) == -1 && record.raw == nullptr);
  assert(InboundPreKeys::load_kyber(&keys, &record, 8) == 0 && *record.raw == 8);
  assert(InboundPreKeys::mark_kyber_used(&keys, 8) == 0 && keys.consumed_kyber == 8);
  release(record);
  record = {};
  keys.used_kyber.insert(8);
  assert(InboundPreKeys::load_kyber(&keys, &record, 8) == -1 && record.raw == nullptr);
  keys.consumed_kyber = UINT32_MAX;
  for (int attempt = 0; attempt < 2; ++attempt) {
    assert(InboundPreKeys::load_kyber(&keys, &record, 9) == 0 && *record.raw == 9);
    assert(InboundPreKeys::mark_kyber_used(&keys, 9) == 0 && keys.consumed_kyber == UINT32_MAX);
    release(record);
    record = {};
  }
  uint8_t base[33] = {5};
  assert(keys.record_kyber_use(9, 7, {base, sizeof(base)}) == 0);
  assert(!keys.consumed_last_resort.empty());
  keys.used_last_resort.insert(keys.consumed_last_resort);
  assert(keys.record_kyber_use(9, 7, {base, sizeof(base)}) == -1);
  base[1] = 1;
  assert(keys.record_kyber_use(9, 7, {base, sizeof(base)}) == 0);
  assert(keys.record_kyber_use(9, 8, {base, sizeof(base)}) == 0);
  assert(keys.record_kyber_use(8, 7, {base, sizeof(base)}) == -1);
  assert(keys.record_kyber_use(9, 7, {base, 32}) == -1);
}
"""


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--evidence", type=Path, required=True)
    args = parser.parse_args()
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    source = BRIDGE.read_text(encoding="utf8")
    start = source.index("template<typename Mutable, typename Const>\nstruct PrivatePreKeyReader")
    stop = source.index('#include "signal_modern_prekey_stores.h"', start)
    harness = out / "prekey_callbacks.cpp"
    harness.write_text(STUBS + source[start:stop] + CASES, encoding="utf8")
    executable = out / "prekey_callbacks.exe"
    run = subprocess.run([str(args.compiler), "-std=c++17", "-static", str(harness), "-o", str(executable)],
                         capture_output=True, text=True, encoding="utf8", errors="replace", timeout=120)
    (out / "compile.log").write_text(run.stdout + run.stderr, encoding="utf8")
    run.check_returncode()
    run = subprocess.run([str(executable)], capture_output=True, text=True, encoding="utf8", errors="replace", timeout=30)
    (out / "run.log").write_text(run.stdout + run.stderr, encoding="utf8")
    report = {
        "passed": run.returncode == 0, "agentResult": False,
        "bridgeSha256": hashlib.sha256(BRIDGE.read_bytes()).hexdigest(),
        "checks": ["consumed EC rejected", "EC signed key usable with the same numeric ID as a consumed Kyber key",
                   "consumed Kyber rejected before and after a receive", "fresh Kyber marked consumed",
                   "last-resort Kyber remains reusable", "modern last-resort tuple replay rejected",
                   "different base or signed key permits last-resort reuse", "wrong key or malformed base rejected"],
        "scope": "Production receive callbacks with stub record decoding",
    }
    (out / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf8")
    print(json.dumps(report))
    run.check_returncode()


if __name__ == "__main__":
    main()
