"""Build one unfrozen HAP with verified SDK heap config, RAM gate and one CPU.

Uses the existing scripts/build_runtime_arkts.py and its SDK build lease. Does
not modify project inputs or a completed candidate. Evidence is written even
when the RAM gate defers the build or the caller interrupts it.
"""
import argparse
import ctypes
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[3]
WRAPPER_SOURCE_BYTES = Path(__file__).read_bytes()


class MemoryStatus(ctypes.Structure):
    _fields_ = [('length', ctypes.c_ulong), ('load', ctypes.c_ulong),
                ('totalPhysical', ctypes.c_ulonglong), ('availablePhysical', ctypes.c_ulonglong),
                ('totalPage', ctypes.c_ulonglong), ('availablePage', ctypes.c_ulonglong),
                ('totalVirtual', ctypes.c_ulonglong), ('availableVirtual', ctypes.c_ulonglong),
                ('availableExtended', ctypes.c_ulonglong)]


def available_mib():
    status = MemoryStatus()
    status.length = ctypes.sizeof(status)
    if not ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(status)):
        raise ctypes.WinError()
    return status.availablePhysical // 1048576


def limit_cpu():
    kernel = ctypes.windll.kernel32
    kernel.GetCurrentProcess.restype = ctypes.c_void_p
    handle = kernel.GetCurrentProcess()
    kernel.GetProcessAffinityMask.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_size_t), ctypes.POINTER(ctypes.c_size_t)]
    process_mask, system_mask = ctypes.c_size_t(), ctypes.c_size_t()
    if not kernel.GetProcessAffinityMask(handle, ctypes.byref(process_mask), ctypes.byref(system_mask)):
        raise ctypes.WinError()
    # Full Android builds use the first CPU. Keep this build on one different
    # allowed CPU so short HAP compilation can progress during that window.
    preferred = 1 << 2
    selected = preferred if process_mask.value & preferred else process_mask.value & -process_mask.value
    kernel.SetProcessAffinityMask.argtypes = [ctypes.c_void_p, ctypes.c_size_t]
    kernel.SetPriorityClass.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
    if not kernel.SetProcessAffinityMask(handle, selected) or not kernel.SetPriorityClass(handle, 0x4000):
        raise ctypes.WinError()
    return selected


def own_processes(process):
    try:
        import psutil
        root = psutil.Process(process.pid)
        result = []
        for item in [root] + root.children(recursive=True):
            try:
                result.append({'pid': item.pid, 'name': item.name(),
                               'oldSpaceArguments': [value for value in item.cmdline() if value.startswith('--max-old-space-size=')],
                               'rssMiB': item.memory_info().rss // 1048576,
                               'affinityCount': len(item.cpu_affinity())})
            except (psutil.NoSuchProcess, psutil.AccessDenied):
                pass
        return result
    except (ImportError, ProcessLookupError):
        return []
    except Exception:
        return []


def stop_owned_process_tree(process):
    if process.poll() is not None:
        return
    try:
        import psutil
        parent = psutil.Process(process.pid)
        owned = parent.children(recursive=True) + [parent]
        for item in reversed(owned):
            try:
                item.terminate()
            except psutil.NoSuchProcess:
                pass
        _, alive = psutil.wait_procs(owned, timeout=10)
        for item in alive:
            try:
                item.kill()
            except psutil.NoSuchProcess:
                pass
        psutil.wait_procs(alive, timeout=10)
    except ImportError:
        process.terminate()
    process.wait(timeout=20)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project', required=True, type=Path)
    parser.add_argument('--evidence', required=True, type=Path)
    parser.add_argument('--min-available-mib', type=int, default=2560)
    parser.add_argument('--node-old-space-mib', type=int, default=768)
    parser.add_argument('--java-heap-mib', type=int, default=512)
    parser.add_argument('--preflight-only', action='store_true')
    args = parser.parse_args()
    project, out = args.project.resolve(), args.evidence.resolve()
    assert project.is_relative_to(ROOT) and project != ROOT
    assert out.is_relative_to(ROOT) and out != ROOT
    assert min(args.min_available_mib, args.node_old_space_mib, args.java_heap_mib) > 0
    out.mkdir(parents=True, exist_ok=False)
    report = {'passed': False, 'agentResult': False, 'deviceOperationsStarted': False,
              'buildStarted': False, 'nativeBuildPassed': False, 'project': str(project),
              'requiredAvailableMiB': args.min_available_mib, 'nodeOldSpaceMiB': args.node_old_space_mib,
              'javaHeapMiB': args.java_heap_mib, 'cpuCount': 1,
              'buildLease': 'long-term-benchmark-full-build.lock', 'preflightOnly': args.preflight_only,
              'wrapperSha256': hashlib.sha256(WRAPPER_SOURCE_BYTES).hexdigest()}
    (out / 'build-wrapper.py').write_bytes(WRAPPER_SOURCE_BYTES)
    started = time.monotonic()
    process = None
    exit_code = 1
    try:
        assert os.name == 'nt', 'This constrained host wrapper currently targets Windows'
        assert not (project / '.benchmark-build-receipt.json').exists(), 'Completed candidates remain frozen; use a new candidate'
        config = project / 'hvigor/hvigor-config.json5'
        raw = config.read_bytes()
        try:
            values = json.loads(raw)
        except json.JSONDecodeError:
            import json5
            values = json5.loads(raw.decode('utf-8'))
        assert values['nodeOptions']['maxOldSpaceSize'] == args.node_old_space_mib, 'SDK child heap config does not match the requested bound'
        assert values['execution']['parallel'] is False and values['execution']['daemon'] is False, 'Explicit serial/no-daemon SDK settings required'
        report['sdkConfigSha256'] = hashlib.sha256(raw).hexdigest()
        report['availableMiBBeforeLaunch'] = available_mib()
        if report['availableMiBBeforeLaunch'] < args.min_available_mib:
            report['resourceDeferred'] = True
            exit_code = 75
        elif args.preflight_only:
            report['passed'] = True
            exit_code = 0
        else:
            report['affinityMask'] = limit_cpu()
            environment = dict(os.environ)
            environment['NODE_OPTIONS'] = '--max-old-space-size=' + str(args.node_old_space_mib)
            environment['NODE_OPTS'] = environment['NODE_OPTIONS']
            environment['JAVA_TOOL_OPTIONS'] = '-Xmx' + str(args.java_heap_mib) + 'm -Dfile.encoding=UTF-8'
            report['buildStarted'] = True
            observations = []
            with (out / 'build.log').open('w', encoding='utf-8') as log:
                process = subprocess.Popen([sys.executable, str(ROOT / 'scripts/build_runtime_arkts.py'),
                                            '--project', str(project), '--record-sources'], cwd=ROOT,
                                           env=environment, stdout=log, stderr=subprocess.STDOUT)
                while process.poll() is None:
                    observations.append({'seconds': round(time.monotonic() - started, 1), 'processes': own_processes(process)})
                    try:
                        process.wait(timeout=3)
                    except subprocess.TimeoutExpired:
                        pass
            (out / 'resource-observations.json').write_text(json.dumps(observations, indent=2), encoding='utf-8')
            report['nativeBuildPassed'] = process.returncode == 0
            observed_rows = [row for sample in observations for row in sample['processes']]
            observed_node_rows = [row for row in observed_rows if row['name'].lower() in ('node', 'node.exe') and row['oldSpaceArguments']]
            report['actualNodeHeapObservationCount'] = len(observed_node_rows)
            report['resourceLimitsObservedMatch'] = all(
                row['affinityCount'] == 1 and all(value == '--max-old-space-size=' + str(args.node_old_space_mib)
                    for value in row['oldSpaceArguments'])
                for row in observed_rows) if observed_node_rows else None
            report['passed'] = report['nativeBuildPassed'] and report['resourceLimitsObservedMatch'] is True
            report['sdkExitCode'] = process.returncode
            exit_code = 0 if report['passed'] else 1
    except BaseException as error:
        report['error'] = str(error)
        if process is not None:
            try:
                stop_owned_process_tree(process)
            except BaseException as cleanup_error:
                report['ownedProcessCleanupError'] = str(cleanup_error)
    finally:
        report['seconds'] = round(time.monotonic() - started, 3)
        report['ownedBuildProcessAbsent'] = process is None or process.poll() is not None
        report['wrapperSourceUnchangedAtCompletion'] = Path(__file__).read_bytes() == WRAPPER_SOURCE_BYTES
        if not report['ownedBuildProcessAbsent']:
            report['passed'] = False
        if not report['wrapperSourceUnchangedAtCompletion']:
            report['passed'] = False
        (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({key: report.get(key) for key in ('passed', 'buildStarted', 'resourceDeferred', 'nativeBuildPassed', 'error')}))
    return exit_code


if __name__ == '__main__':
    sys.exit(main())
