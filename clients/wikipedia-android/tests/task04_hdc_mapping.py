"""Create one new reverse mapping and remove only its recorded current task."""
import re

def _tasks(text, serial):
    result = []
    for line in text.splitlines():
        words = line.split()
        if not words or words[0] != serial: continue
        endpoints = [word for word in words if re.fullmatch(r'tcp:\d+', word)]
        if len(endpoints) == 2:
            result.append({'endpoints': endpoints, 'reverse': '[Reverse]' in words})
    return result

def create_reverse(command, serial, device_port, host_port):
    device, host = 'tcp:' + str(int(device_port)), 'tcp:' + str(int(host_port))
    assert not any(device in row['endpoints'] for row in _tasks(command('fport', 'ls'), serial)), 'Preserving an existing reverse mapping'
    result = {'serial': serial, 'devicePort': int(device_port), 'hostPort': int(host_port),
              'taskEndpoints': [device, host], 'creationVerified': False, 'baselineAbsenceVerified': True}
    try:
        command('rport', device, host)
        matches = [row for row in _tasks(command('fport', 'ls'), serial)
                   if row['reverse'] and sorted(row['endpoints']) == sorted([device, host])]
        assert len(matches) == 1, 'No unique new reverse task was verified'
        result.update(taskEndpoints=matches[0]['endpoints'], creationVerified=True)
    except (Exception, KeyboardInterrupt) as error:
        result['creationErrorType'] = type(error).__name__
    # Return the attempted identity even on failure, so the caller can always
    # clean a task that was created before a missing/failed acknowledgement.
    return result

def remove_reverse(command, mapping):
    result = {'absenceVerified': False, 'removed': False}
    device = 'tcp:' + str(mapping['devicePort'])
    try:
        tasks = _tasks(command('fport', 'ls'), mapping['serial'])
        matching = [row for row in tasks if row['reverse'] and sorted(row['endpoints']) == sorted(mapping['taskEndpoints'])]
        if matching:
            assert len(matching) == 1
            command('fport', 'rm', *matching[0]['endpoints'])
            result['removed'] = True
        elif any(device in row['endpoints'] for row in tasks):
            result['ownershipConflict'] = True
    except Exception as error:
        result['removalErrorType'] = type(error).__name__
    # A failed removal command is not evidence of absence. Always query again.
    try:
        result['absenceVerified'] = not any(device in row['endpoints'] for row in _tasks(command('fport', 'ls'), mapping['serial']))
    except Exception as error: result['absenceCheckErrorType'] = type(error).__name__
    return result
