import unittest
from task04_hdc_mapping import create_reverse, remove_reverse

class MappingBoundaryTests(unittest.TestCase):
    def test_silent_failed_creation_is_not_accepted(self):
        def command(*args): return '[Empty]' if args[0] == 'fport' else '[Fail] TCP listen failed'
        mapping = create_reverse(command, 'serial', 52216, 1666)
        self.assertFalse(mapping['creationVerified'])
        self.assertTrue(mapping['baselineAbsenceVerified'])

    def test_existing_mapping_is_preserved(self):
        calls = []
        def command(*args):
            calls.append(args)
            return 'serial tcp:52216 tcp:18765 [Reverse]'
        with self.assertRaisesRegex(AssertionError, 'Preserving'):
            create_reverse(command, 'serial', 52216, 1666)
        self.assertEqual(calls, [('fport', 'ls')])

    def test_lost_creation_acknowledgement_still_returns_cleanup_identity(self):
        state = []
        def command(*args):
            if args[0] == 'rport':
                state.append('serial tcp:52216 tcp:1666 [Reverse]')
                raise RuntimeError('acknowledgement interrupted')
            if args[:2] == ('fport', 'rm'):
                state.clear()
            return '\n'.join(state)
        mapping = create_reverse(command, 'serial', 52216, 1666)
        self.assertFalse(mapping['creationVerified'])
        self.assertTrue(remove_reverse(command, mapping)['absenceVerified'])
        self.assertEqual(state, [])

    def test_removal_uses_actual_record_and_fresh_absence_even_after_error(self):
        calls = []
        current = ['serial tcp:1666 tcp:52216 [Reverse]']
        def command(*args):
            calls.append(args)
            if args[:2] == ('fport', 'rm'):
                current.clear()
                raise RuntimeError('connection closed after confirmed removal')
            return '\n'.join(current)
        mapping = {'serial': 'serial', 'devicePort': 52216, 'hostPort': 1666, 'taskEndpoints': ['tcp:1666', 'tcp:52216']}
        result = remove_reverse(command, mapping)
        self.assertTrue(result['absenceVerified'])
        self.assertEqual(calls[1], ('fport', 'rm', 'tcp:1666', 'tcp:52216'))
        self.assertEqual(calls[-1], ('fport', 'ls'))

    def test_keyboard_interrupt_after_creation_preserves_exact_cleanup_identity(self):
        current = []
        def command(*args):
            if args[0] == 'rport':
                current.append('serial tcp:52216 tcp:1666 [Reverse]')
                raise KeyboardInterrupt()
            if args[:2] == ('fport', 'rm'): current.clear()
            return '\n'.join(current)
        mapping = create_reverse(command, 'serial', 52216, 1666)
        self.assertFalse(mapping['creationVerified'])
        self.assertEqual(mapping['creationErrorType'], 'KeyboardInterrupt')
        self.assertTrue(remove_reverse(command, mapping)['absenceVerified'])
        self.assertEqual(current, [])

    def test_changed_task_is_not_deleted_and_other_device_is_not_touched(self):
        calls = []
        def command(*args):
            calls.append(args)
            return 'serial tcp:52216 tcp:9000 [Reverse]\nother tcp:52216 tcp:1666 [Reverse]'
        mapping = {'serial': 'serial', 'devicePort': 52216, 'hostPort': 1666, 'taskEndpoints': ['tcp:52216', 'tcp:1666']}
        result = remove_reverse(command, mapping)
        self.assertTrue(result['ownershipConflict'])
        self.assertFalse(result['absenceVerified'])
        self.assertTrue(all(args == ('fport', 'ls') for args in calls))

if __name__ == '__main__': unittest.main()
