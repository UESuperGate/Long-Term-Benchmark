"""Check the controlled network adapter against both pinned SDK releases."""
from pathlib import Path
import unittest
from prepare_signal_android_native_fixture import fixture_environment, RELEASES, ROOT


class NativeFixtureBoundary(unittest.TestCase):
    def test_only_production_chat_domain_block_changes(self):
        for version,(code,_) in RELEASES.items():
            with self.subTest(version=version):
                source=(ROOT/'_sources'/('libsignal-v'+code)/'rust/net/src/env.rs').read_text()
                start=source.index('const DOMAIN_CONFIG_CHAT:')
                end=source.index('\n};',start)+len('\n};')
                changed=fixture_environment(source,18783)
                self.assertTrue(changed.startswith(source[:start]))
                self.assertTrue(changed.endswith(source[end:]))
                block=changed[start:len(changed)-len(source[end:])]
                self.assertIn('hostname: "127.0.0.1"',block)
                self.assertIn('port: nonzero!(18783_u16)',block)
                self.assertIn('min_tls_version: Some(SslVersion::TLS1_3)',block)
                self.assertIn('http_version: Some(HttpVersion::Http2)',block)
                self.assertIn('confirmation_header_name: Some(TIMESTAMP_HEADER_NAME)',block)
                self.assertIn('RootCertificates::FromStaticDers',block)
                self.assertIn('proxy: None',block)
                self.assertNotIn('76.223.66.180',block)

    def test_invalid_ports_fail_before_transform(self):
        for port in (-1,0,443,65536):
            with self.subTest(port=port),self.assertRaises(ValueError):
                fixture_environment('',port)

    def test_unexpected_upstream_block_is_rejected(self):
        source=(ROOT/'_sources/libsignal-v01030/rust/net/src/env.rs').read_text()
        with self.assertRaises(AssertionError):
            fixture_environment(source.replace('hostname: "grpc.chat.signal.org"', 'hostname: "changed.invalid"'),18783)


if __name__=='__main__':unittest.main()
