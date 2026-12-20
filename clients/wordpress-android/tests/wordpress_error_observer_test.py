"""Check that the temporary PHP observer cannot record request credentials."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

from wordpress_error_observer import WordPressErrorObserver


class ObserverTest(unittest.TestCase):
    def test_fatal_location_has_no_message_body_headers_or_query(self):
        workspace = Path(__file__).resolve().parents[3] / 'work'
        with tempfile.TemporaryDirectory(prefix='wordpress-error-observer-', dir=workspace) as folder:
            root = Path(folder).resolve()
            self.assertTrue(root.is_relative_to(workspace.resolve()))
            site, evidence = root / 'site', root / 'evidence'
            (site / 'wp-content').mkdir(parents=True)
            evidence.mkdir()
            observer = WordPressErrorObserver(site, evidence)
            try:
                wrapper = root / 'fatal-fixture.php'
                literal = "'" + observer.path.as_posix().replace("'", "\\'") + "'"
                wrapper.write_text('<?php include ' + literal +
                                   "; http_response_code(500); trigger_error('do-not-log-message', E_USER_ERROR);\n")
                body = b'<request>do-not-log-body</request>'
                env = dict(os.environ, REDIRECT_STATUS='200', SCRIPT_FILENAME=str(wrapper),
                           REQUEST_METHOD='POST', REQUEST_URI='/blog/xmlrpc.php?password=do-not-log-query',
                           QUERY_STRING='password=do-not-log-query', CONTENT_LENGTH=str(len(body)),
                           CONTENT_TYPE='text/xml', HTTP_AUTHORIZATION='do-not-log-header')
                php = workspace.parents[1] / '.tools/php-8.3.37/php-cgi.exe'
                result = subprocess.run([str(php), '-n'], env=env, input=body, capture_output=True, timeout=20)
                self.assertNotEqual(result.returncode, 0)
                raw = observer.log.read_text()
                self.assertNotIn('do-not-log', raw)
                record = json.loads(raw)
                self.assertEqual(record['status'], 500)
                self.assertEqual(record['path'], '/blog/xmlrpc.php')
                self.assertEqual(record['errorType'], 256)
                self.assertEqual(record['errorCategory'], 'other_fatal')
                self.assertEqual(set(record), {'status', 'method', 'path', 'errorType', 'errorFile', 'errorLine', 'errorCategory'})
                for prefix, category in [
                    ('Allowed memory size of ', 'memory_limit'),
                    ('Maximum execution time of ', 'execution_timeout'),
                    ('Call to undefined function ', 'undefined_function'),
                    ('Uncaught ', 'uncaught_exception'),
                ]:
                    wrapper.write_text('<?php include ' + literal +
                                       "; http_response_code(500); trigger_error('" + prefix +
                                       "do-not-log-message', E_USER_ERROR);\n")
                    subprocess.run([str(php), '-n'], env=env, input=body,
                                   capture_output=True, timeout=20)
                    records = observer.log.read_text()
                    self.assertNotIn('do-not-log', records)
                    self.assertEqual(json.loads(records.splitlines()[-1])['errorCategory'], category)

            finally:
                self.assertTrue(observer.close())
                self.assertFalse(observer.path.exists())


if __name__ == '__main__':
    unittest.main()
