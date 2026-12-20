"""Enumerate the emulator's real host input devices without capturing audio."""
import ctypes as C
import hashlib
import json
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'audits/native_dependency_migration_20261210/host-audio-diagnosis-v1'
DLL = Path('C:/Program Files/Huawei/DevEco Studio/tools/emulator')
OUT.mkdir(parents=True, exist_ok=True)
directory = os.add_dll_directory(str(DLL))
device = C.CDLL(str(DLL / 'avdevice-61.dll'))
format = C.CDLL(str(DLL / 'avformat-61.dll'))

class Device(C.Structure):
    _fields_ = [('name', C.c_char_p), ('description', C.c_char_p),
                ('media_types', C.POINTER(C.c_int)), ('nb_media_types', C.c_int)]

class DeviceList(C.Structure):
    _fields_ = [('devices', C.POINTER(C.POINTER(Device))),
                ('nb_devices', C.c_int), ('default_device', C.c_int)]

device.avdevice_register_all()
format.av_find_input_format.argtypes = [C.c_char_p]
format.av_find_input_format.restype = C.c_void_p
device.avdevice_list_input_sources.argtypes = [C.c_void_p, C.c_char_p, C.c_void_p, C.POINTER(C.POINTER(DeviceList))]
device.avdevice_list_input_sources.restype = C.c_int
device.avdevice_free_list_devices.argtypes = [C.POINTER(C.POINTER(DeviceList))]
report = {'capturedAudio': False, 'agentResult': False, 'devices': []}
for name in ['dshow', 'wasapi']:
    input_format = format.av_find_input_format(name.encode())
    entry = {'format': name, 'available': bool(input_format)}
    if input_format:
        result = C.POINTER(DeviceList)()
        entry['returnCode'] = device.avdevice_list_input_sources(input_format, None, None, C.byref(result))
        if result:
            entry['defaultIndex'] = result.contents.default_device
            entry['sources'] = []
            for i in range(result.contents.nb_devices):
                value = result.contents.devices[i].contents
                entry['sources'].append({'name': value.name.decode('utf8', 'replace'),
                                         'description': value.description.decode('utf8', 'replace'),
                                         'mediaTypes': [value.media_types[j] for j in range(value.nb_media_types)]})
            device.avdevice_free_list_devices(C.byref(result))
    report['devices'].append(entry)
log = Path('D:/longterm_benchmark/harmony_devices/LTB_API23/Log/qemu.log')
report['emulatorErrors'] = [line for line in log.read_text(encoding='utf8', errors='replace').splitlines()
                          if 'cannot get audio device name' in line or 'cannot get format_context' in line][-12:]
report['dllSha256'] = hashlib.sha256((DLL / 'avdevice-61.dll').read_bytes()).hexdigest()
(OUT / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
print(json.dumps(report, ensure_ascii=True, indent=2))
