import base64
import json
import unittest

from security_checks import findings
from run_sql_checks import validate_pg_tap


class SecurityToolTests(unittest.TestCase):
    def test_encryption_key_ring_and_json_private_key_are_sensitive_not_generic_metadata(self):
        keyring = {'current':'fixture','keys':{'fixture':base64.b64encode(bytes(32)).decode()}}
        self.assertEqual(findings(json.dumps(keyring).encode()), [(1,'Play-encryption-key-ring')])
        self.assertEqual(findings(json.dumps({'current':'setting','keys':{}}).encode()), [])
    def test_secret_types_are_redacted_and_public_anon_is_not_a_service_secret(self):
        def token(role):
            part = lambda value: base64.urlsafe_b64encode(json.dumps(value).encode()).rstrip(b'=')
            return part({'alg': 'HS256'}) + b'.' + part({'role': role}) + b'.' + b'fixture-signature-not-real'
        self.assertEqual(findings(token('anon')), [])
        hit = findings(b'first line\n' + token('service_role'))
        self.assertEqual(hit, [(2, 'service-role-JWT')])
        self.assertNotIn('fixture-signature', str(hit))

    def test_utf16_and_key_material_detected_without_flagging_generic_sdk_parser_markers(self):
        private = '-----BEGIN PRIVATE KEY-----\n' + 'A' * 64 + '\n-----END PRIVATE KEY-----'
        self.assertEqual(findings(private.encode('utf-16'))[0][1], 'private-key-material')
        self.assertEqual(findings(b'-----BEGIN PRIVATE KEY-----'), [])
        self.assertEqual(findings(b'sb_secret_' + b'x' * 24)[0][1], 'Supabase-secret-key')

    def test_sql_exit_zero_does_not_hide_assertion_plan_or_skip_failure(self):
        self.assertEqual(validate_pg_tap('1..2\nok 1 - first\nok 2 - second', 0), 2)
        for text, code in [('1..1\nnot ok 1 - rejected', 0), ('1..2\nok 1', 0),
                           ('ok 1', 0), ('1..1\nok 1 # SKIP', 0), ('1..1\nok 1', 1)]:
            with self.assertRaises(ValueError):
                validate_pg_tap(text, code)


if __name__ == '__main__':
    unittest.main()
