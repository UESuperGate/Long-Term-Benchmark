"""Prepare pinned JNI sources with ONLY loopback chat endpoint/trust configuration.

Does not build, install, change crypto, disable TLS, or claim native compatibility.
The original SDK checkout remains pristine. All other endpoints stay upstream.
"""
from pathlib import Path
import argparse
import difflib
import hashlib
import json
import shutil
import ssl
import subprocess

ROOT = Path(__file__).resolve().parents[1]
RELEASES = {
    '0.99.2': ('0992', '88595dd6079572bbed404ea36a6f26237c808cbb'),
    '0.100.0': ('01000', '857c4dca03537dc5e395a5e1eda6bf18f59c3601'),
    '0.101.1': ('01011', '0bb5324920d238638d4c8b8511e1d248cf5e6b8c'),
    '0.102.2': ('01022', '8fc2113bda042fc972a166a24b974b0d34155c6c'),
    '0.103.0': ('01030', 'ba133bd3457f556fbf56db0a5ab985de0af79da6'),
    '0.105.0': ('01050', '4beb029d8a941f81e7d9c6d8af1ed25a677569a8'),
    '0.105.4': ('01054', 'b2a5c30f3245c1bcad04b27b1e752a38321c793d'),
}


def fixture_environment(original: str, port: int) -> str:
    if not 1024 <= port <= 65535:
        raise ValueError('Use a nonprivileged loopback service port')
    start = original.index('const DOMAIN_CONFIG_CHAT: DomainConfig = DomainConfig {')
    end = original.index('\n};', start) + len('\n};')
    block = original[start:end]
    assert 'hostname: "grpc.chat.signal.org"' in block
    assert 'min_tls_version: Some(SslVersion::TLS1_3)' in block
    assert 'http_version: Some(HttpVersion::Http2)' in block
    # Keep real TLS1.3/HTTP2 negotiation and the original chat transport code.
    # The loopback fixture has no production fallback routes or domain fronting.
    replacement = '''const DOMAIN_CONFIG_CHAT: DomainConfig = DomainConfig {
    ip_v4: &[ip_addr!(v4, "127.0.0.1")],
    ip_v6: &[],
    connect: ConnectionConfig {
        service: ServiceName("chat"),
        hostname: "127.0.0.1",
        port: nonzero!(__PORT___u16),
        cert: RootCertificates::FromStaticDers(&[include_bytes!("../res/ltb-fixture-root.der")]),
        min_tls_version: Some(SslVersion::TLS1_3),
        http_version: Some(HttpVersion::Http2),
        confirmation_header_name: Some(TIMESTAMP_HEADER_NAME),
        proxy: None,
    },
};'''.replace('__PORT__', str(port))
    return original[:start] + replacement + original[end:]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--sdk-version', choices=RELEASES, required=True)
    parser.add_argument('--certificate', type=Path, required=True)
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--port', type=int, default=18784)
    args = parser.parse_args()
    code, commit = RELEASES[args.sdk_version]
    source = ROOT/'_sources'/('libsignal-v'+code)
    target = args.project.resolve(); evidence = args.evidence.resolve()
    assert target.is_relative_to(ROOT/'work') and not target.exists()
    assert evidence.is_relative_to(ROOT/'audits') and not evidence.exists()
    assert subprocess.check_output(['git','-C',str(source),'rev-parse','HEAD'],text=True).strip() == commit
    assert not subprocess.check_output(['git','-C',str(source),'status','--porcelain'],text=True).strip()
    cert = args.certificate.read_text(encoding='ascii')
    assert cert.count('-----BEGIN CERTIFICATE-----') == 1
    assert 'PRIVATE KEY' not in cert
    der = ssl.PEM_cert_to_DER_cert(cert)
    # Parsing/trust-store loading is a preparation check; actual TLS handshake
    # and hostname verification remain mandatory in later native regression.
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    context.load_verify_locations(cadata=cert)
    relative = Path('rust/net/src/env.rs')
    original = (source/relative).read_text(encoding='utf8')
    changed = fixture_environment(original, args.port)
    evidence.mkdir(parents=True)
    (evidence/'executed-script.py').write_bytes(Path(__file__).read_bytes())
    shutil.copytree(source,target,ignore=shutil.ignore_patterns('.git','target'))
    (target/relative).write_text(changed,encoding='utf8')
    (target/'rust/net/res/ltb-fixture-root.der').write_bytes(der)
    (evidence/'env.rs').write_text(changed,encoding='utf8')
    (evidence/'network-config.patch').write_text(''.join(difflib.unified_diff(
        original.splitlines(True),changed.splitlines(True),fromfile=relative.as_posix(),
        tofile=relative.as_posix())),encoding='utf8')
    report = dict(prepared=True,passed=False,buildStarted=False,nativeTlsPass=False,
        sdkVersion=args.sdk_version,sourceCommit=commit,project=str(target),
        origin=f'https://127.0.0.1:{args.port}',requiresAdbReverse=True,
        certificateDerSha256=hashlib.sha256(der).hexdigest(),
        originalEnvSha256=hashlib.sha256((source/relative).read_bytes()).hexdigest(),
        adaptedEnvSha256=hashlib.sha256((target/relative).read_bytes()).hexdigest(),
        scope='ONLY chat endpoint/static fallback/fixture trust; remaining services unchanged',
        tlsMinimum='1.3',httpVersion='original HTTP2 negotiation',
        cryptoChanged=False,tlsVerificationDisabled=False,fullClientParity=False,
        fullApplicationVersionBound=False,agentResult=False)
    (evidence/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    (target/'ltb-controlled-network-binding.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps(report))


if __name__ == '__main__':
    main()
