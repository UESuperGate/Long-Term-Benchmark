"""Run one real compiler task when enough host memory is available for the UI."""
import ctypes, os, subprocess, sys, time

def available_mib():
    if os.name!='nt': return None
    from ctypes import wintypes
    class MemoryStatus(ctypes.Structure):
        _fields_=[('length',wintypes.DWORD),('load',wintypes.DWORD)]+[
            (name,ctypes.c_ulonglong) for name in ('totalPhys','availPhys','totalPageFile',
            'availPageFile','totalVirtual','availVirtual','availExtendedVirtual')]
    status=MemoryStatus();status.length=ctypes.sizeof(status)
    kernel=ctypes.WinDLL('kernel32',use_last_error=True)
    if not kernel.GlobalMemoryStatusEx(ctypes.byref(status)):raise ctypes.WinError(ctypes.get_last_error())
    return status.availPhys//(1024*1024)

def main():
    minimum=int(sys.argv[1]);command=sys.argv[2:]
    assert minimum>0 and command
    last_notice=0
    while True:
        memory=available_mib()
        if memory is None or memory>=minimum:break
        if time.monotonic()-last_notice>=30:
            print(f'LTB compiler waiting: available={memory} MiB, required={minimum} MiB; device UI keeps priority',flush=True)
            last_notice=time.monotonic()
        time.sleep(1)
    raise SystemExit(subprocess.call(command))

if __name__=='__main__':main()
