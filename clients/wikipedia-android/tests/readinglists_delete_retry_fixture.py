"""Shared controlled post-commit ReadingLists failure for native regressions."""
from serve_readinglists_mock import ReadingListsStore


class DeleteRetryStore(ReadingListsStore):
    def __init__(self, add_auth_failure=False):
        super().__init__()
        self.target = None
        self.responses = []
        self.release_retry = False
        self.add_auth_failure = add_auth_failure
        self.add_responses = []

    def _add_with_auth(self, operation, list_id, body):
        with self.lock:
            if self.add_auth_failure:
                self.add_auth_failure = False
                self.add_responses.append(401)
                return 401, {'type': 'https://mediawiki.org/wiki/HyperSwitch/errors/notloggedin',
                             'key': 'notloggedin', 'errorKey': 'notloggedin', 'title': 'notloggedin',
                             'detail': 'Controlled login bridge expired'}
            status, payload = operation(list_id, body)
            self.add_responses.append(status)
            return status, payload

    def add_entry(self, list_id, body):
        return self._add_with_auth(super().add_entry, list_id, body)

    def add_batch(self, list_id, body):
        return self._add_with_auth(super().add_batch, list_id, body)

    def delete_entry(self, list_id, entry_id):
        with self.lock:
            status, body = super().delete_entry(list_id, entry_id)
            if (list_id, entry_id) != self.target:
                return status, body
            if not self.release_retry and (status == 200 or self.entries.get(entry_id, {}).get('deleted')):
                self.responses.append(503)
                return 503, {'type': 'temporary-unavailable', 'title': 'Injected failure after commit'}
            if status == 404 and self.entries.get(entry_id, {}).get('deleted'):
                self.responses.append(404)
                return 404, {'type': 'https://mediawiki.org/wiki/HyperSwitch/errors/list-entry-deleted'}
            self.responses.append(status)
            return status, body
