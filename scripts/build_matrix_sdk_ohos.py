"""Build the Matrix SDK pinned by Element X for OpenHarmony on Windows.

The official release's pinned source commit and any tag object are checked before making an isolated
platform-adaptation copy. The build report records lock changes and hashes of local adaptations.
"""
from __future__ import annotations
import argparse, hashlib, json, os, shutil, subprocess, sys, tomllib
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
RELEASES = {
    '26.05.6': ('v26.05.0', 'fb38c5f4a3cca50fd1b1e460381f9ad107dbe50a',
                 None, 'd0cb6648ecd92023afdc10f6213e2bbc8077a169'),
    '26.08.19': ('v26.08.2', 'efcb30ec886b1a1361e6ee2f8ed7def171297850',
                  None, '136d7cd7df1b08e9cf0dd1047a7ee6ec673b21f6'),
    '0.2.34': ('v0.5.0', '976f86f727b55c007b1319d5b5caed79991ddf72',
               '685419e4d8aac4fc77d8d4421fe6596c299b9176', 'd65e33ca6af52bbdb55e77f84bf650788486eb28'),
    '0.2.40': ('v0.5.1', '767c299ab2fdf1ed68b79cd8587aa23a9bb79b71',
               '6cddb0853dc7b1bfb1b7f79044d38b5546ac8d3a', 'c769e32b419b712cf1d42cf6a2aaea8f5ba73dd1'),
    '0.2.42': ('v0.5.3', '31290034c60c0b14b49f1437bcc5759713942067',
               None, '1dd8c908c590ac1dc78815869d18ea79c3cd14ba'),
    '0.2.46': ('v0.6.1', '368252974b17d94e11a187113cf605e76151208a',
               None, 'f576c72ef8cf4d735e3f91e9ec52aba0278c643f'),
    '0.2.47': ('v0.6.3', '576e681b3d67592dcb45287993b99e65cea8c3fe',
               None, '746d7e13abc89951a368c658b68029f5a9a0dfcd'),
}
parser = argparse.ArgumentParser(); parser.add_argument('--target', choices=['x86_64','aarch64'], default='x86_64'); parser.add_argument('--evidence', type=Path, required=True); parser.add_argument('--resolve-platform-lock', action='store_true'); parser.add_argument('--jobs', type=int, default=4)
parser.add_argument('--sdk-version', choices=RELEASES, default='0.2.34')
parser.add_argument('--compiler-context', type=Path, help='Reuse compiler wrapper paths from an earlier build to retain Cargo cache hits')
args = parser.parse_args()
android_ref, release_commit, source_tag, source_commit = RELEASES[args.sdk_version]
source = ROOT / '_sources' / ('matrix-rust-sdk-' + args.sdk_version)
adapted = ROOT / '_sources' / ('matrix-rust-sdk-ohos-' + args.sdk_version)
commit = subprocess.check_output(['git','-C',str(source),'rev-parse','HEAD'], text=True).strip()
assert commit == source_commit, commit
if source_tag:
    assert subprocess.check_output(['git','-C',str(source),'rev-parse',source_tag+'^{commit}'], text=True).strip() == commit
assert not subprocess.check_output(['git','-C',str(source),'status','--porcelain'], text=True).strip(), 'Keep reference source pristine'
out = args.evidence.resolve(); out.mkdir(parents=True, exist_ok=True)
compiler_context = args.compiler_context.resolve() if args.compiler_context else out
compiler_context.mkdir(parents=True, exist_ok=True)
if not adapted.exists(): shutil.copytree(source, adapted, ignore=shutil.ignore_patterns('.git','target'))
manifest = adapted / 'bindings/matrix-sdk-ffi/Cargo.toml'
original = (source / 'bindings/matrix-sdk-ffi/Cargo.toml').read_text()
# OHOS follows the pinned Android rustls configuration, not desktop OpenSSL.
updated = original.replace("[target.'cfg(target_os = \"android\")'.dependencies.matrix-sdk]", "[target.'cfg(any(target_os = \"android\", target_env = \"ohos\"))'.dependencies.matrix-sdk]")
updated = updated.replace("[target.'cfg(not(target_os = \"android\"))'.dependencies.matrix-sdk]", "[target.'cfg(not(any(target_os = \"android\", target_env = \"ohos\")))'.dependencies.matrix-sdk]")
if args.sdk_version.startswith('26.'):
    # New releases select rustls in matrix-sdk itself, without the old per-OS sections.
    assert '"rustls"' in (source / 'crates/matrix-sdk/Cargo.toml').read_text()
    updated = original
else:
    assert updated != original
manifest.write_text(updated, encoding='utf8')
build_script = (source / 'bindings/matrix-sdk-ffi/build.rs').read_text()
# The isolated copy is nested under the benchmark repository: never let vergen
# discover that parent's unrelated HEAD. Track the verified source identity.
build_script = build_script.replace('EmitBuilder::builder().git_sha(true).emit()?;', '''if env::var("CARGO_CFG_TARGET_ENV").as_deref() == Ok("ohos") {
        println!("cargo:rerun-if-env-changed=LTB_MATRIX_SOURCE_COMMIT");
        println!("cargo:rustc-env=VERGEN_GIT_SHA={}", env::var("LTB_MATRIX_SOURCE_COMMIT")?);
    } else { EmitBuilder::builder().git_sha(true).emit()?; }''')
(adapted / 'bindings/matrix-sdk-ffi/build.rs').write_text(build_script, encoding='utf8')
if args.sdk_version.startswith('26.'):
    original_vergen = '''    let git_config = GitclBuilder::default().sha(true).build()?;
    Emitter::default().add_instructions(&git_config)?.emit()?;'''
    assert original_vergen in build_script, 'Review the pinned SDK build metadata before adapting'
    build_script = build_script.replace(original_vergen, '''    if env::var("CARGO_CFG_TARGET_ENV").as_deref() == Ok("ohos") {
        println!("cargo:rerun-if-env-changed=LTB_MATRIX_SOURCE_COMMIT");
        println!("cargo:rustc-env=VERGEN_GIT_SHA={}", env::var("LTB_MATRIX_SOURCE_COMMIT")?);
    } else {
        let git_config = GitclBuilder::default().sha(true).build()?;
        Emitter::default().add_instructions(&git_config)?.emit()?;
    }''')
    (adapted / 'bindings/matrix-sdk-ffi/build.rs').write_text(build_script, encoding='utf8')
error_source = (source / 'bindings/matrix-sdk-ffi/src/error.rs').read_text()
error_source = error_source.replace('''impl From<reqwest::Error> for ClientError {
    fn from(e: reqwest::Error) -> Self {
        Self::new(e)
    }
}''', '''impl From<reqwest::Error> for ClientError {
    fn from(e: reqwest::Error) -> Self {
        #[cfg(target_env = "ohos")]
        { Self::Generic { msg: format!("{e:?}") } }
        #[cfg(not(target_env = "ohos"))]
        { Self::new(e) }
    }
}''')
(adapted / 'bindings/matrix-sdk-ffi/src/error.rs').write_text(error_source, encoding='utf8')
if args.sdk_version.startswith('26.'):
    builder_path = 'bindings/matrix-sdk-ffi/src/client_builder.rs'
    builder_source = (source / builder_path).read_text()
    marker = '''    fn from(e: MatrixClientBuildError) -> Self {
        match e {'''
    assert marker in builder_source
    builder_source = builder_source.replace(marker, '''    fn from(e: MatrixClientBuildError) -> Self {
        #[cfg(target_env = "ohos")]
        { return ClientBuildError::Generic { message: format!("{e:?}") }; }
        #[cfg(not(target_env = "ohos"))]
        match e {''')
    (adapted / builder_path).write_text(builder_source, encoding='utf8')
if args.sdk_version == '26.05.6':
    # Reuse this release's Android verifier with its Mozilla roots and optional
    # application roots. OHOS does not populate conventional Unix CA paths.
    for relative in ['crates/matrix-sdk/src/http_client/native.rs',
                     'crates/matrix-sdk/src/error.rs',
                     'crates/matrix-sdk/src/client/builder/mod.rs',
                     'bindings/matrix-sdk-ffi/src/client_builder.rs']:
        path = adapted / relative
        text = path.read_text() if relative.startswith('bindings/') else (source / relative).read_text()
        assert '#[cfg(target_os = "android")]' in text
        text = text.replace('#[cfg(target_os = "android")]', '#[cfg(any(target_os = "android", target_env = "ohos"))]')
        text = text.replace('#[cfg(not(target_os = "android"))]', '#[cfg(not(any(target_os = "android", target_env = "ohos")))]')
        path.write_text(text,encoding='utf8')
    relative = 'crates/matrix-sdk/Cargo.toml'
    text = (source / relative).read_text()
    marker = '''[target.'cfg(target_os = "android")'.dependencies]'''
    assert marker in text
    (adapted / relative).write_text(text.replace(marker, '''[target.'cfg(any(target_os = "android", target_env = "ohos"))'.dependencies]'''),encoding='utf8')
if args.sdk_version == '26.08.19':
    # The Unix native-certs loader cannot read the OHOS certificate service.
    # Use the exact Mozilla DER roots already pinned in this release's lock.
    # Application-provided roots and explicit roots-only mode stay authoritative.
    relative = 'crates/matrix-sdk/Cargo.toml'
    text = (source / relative).read_text()
    text += '\n[target.\'cfg(target_env = "ohos")\'.dependencies]\nwebpki-root-certs = "=1.0.2"\n'
    (adapted / relative).write_text(text, encoding='utf8')
    relative = 'crates/matrix-sdk/src/http_client/native.rs'
    text = (source / relative).read_text()
    marker = '        http_client = if self.disable_built_in_root_certificates {'
    assert text.count(marker) == 1
    text = text.replace(marker, '''        #[cfg(target_env = "ohos")]
        if !self.disable_built_in_root_certificates {
            let roots = webpki_root_certs::TLS_SERVER_ROOT_CERTS.iter()
                .map(|cert| Certificate::from_der(cert.as_ref()))
                .collect::<Result<Vec<_>, _>>()?;
            http_client = http_client.tls_certs_merge(roots);
        }

''' + marker)
    (adapted / relative).write_text(text, encoding='utf8')
verification_source = 'bindings/matrix-sdk-ffi/src/session_verification.rs'
verification_patch = ROOT / 'clients/element-x-android/native/verification-responder.patch'
shutil.copyfile(source / verification_source, adapted / verification_source)
if not args.sdk_version.startswith('26.'):
    subprocess.run(['git', 'apply', '--no-index', str(verification_patch)], cwd=adapted, check=True)
deactivation_source = 'bindings/matrix-sdk-ffi/src/client.rs'
deactivation_patch = ROOT / 'clients/element-x-android/native/deactivation-response.patch'
if args.sdk_version == '0.2.47':
    shutil.copyfile(source / deactivation_source, adapted / deactivation_source)
    subprocess.run(['git', 'apply', '--no-index', str(deactivation_patch)], cwd=adapted, check=True)
toolroot = ROOT.parent / '.tools/rust-ohos'; sdk = Path('C:/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/native')
env = os.environ.copy()
for name in ('HTTP_PROXY','HTTPS_PROXY','ALL_PROXY','http_proxy','https_proxy','all_proxy'): env.pop(name, None)
env['CARGO_HOME'] = str(toolroot / 'cargo'); env['RUSTUP_HOME'] = str(toolroot / 'rustup')
env['PATH'] = str(toolroot / 'cargo/bin') + os.pathsep + str(sdk / 'llvm/bin') + os.pathsep + env['PATH']
env['CARGO_NET_GIT_FETCH_WITH_CLI'] = 'true'
env['GIT_CONFIG_COUNT'] = '1'; env['GIT_CONFIG_KEY_0'] = 'http.proxy'; env['GIT_CONFIG_VALUE_0'] = ''
env['CARGO_TARGET_DIR'] = str(ROOT.parent / '.tools' / ('matrix-ohos-build-' + args.sdk_version))
env['VERGEN_GIT_SHA'] = commit
env['LTB_MATRIX_SOURCE_COMMIT'] = commit
triple = args.target + '-unknown-linux-ohos'; target_env = triple.upper().replace('-','_')
env['CARGO_TARGET_' + target_env + '_LINKER'] = str(sdk / 'llvm/bin/clang.exe')
sysroot = Path(subprocess.check_output([str(toolroot / 'cargo/bin/rustc.exe'), '--print', 'sysroot'], env=env, text=True).strip())
host_libraries = sysroot / 'lib/rustlib/x86_64-pc-windows-gnu/lib/self-contained'
host_linker = compiler_context / 'host-clang.cmd'
host_linker.write_text('@"' + str(sdk / 'llvm/bin/clang.exe') + '" -fuse-ld=lld -B"' + str(host_libraries) + '" -L"' + str(host_libraries) + '" %*\n', encoding='utf8')
env['CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER'] = str(host_linker)
env['CARGO_BUILD_JOBS'] = str(args.jobs)
wrappers = compiler_context / 'compiler-wrappers'; wrappers.mkdir(exist_ok=True)
wrapper_source = wrappers / 'compiler_proxy.rs'
wrapper_source.write_text('''use std::{env,process::Command};
fn main() {
 let mut values=env::args_os(); let program=values.next().unwrap(); let mut args:Vec<_>=values.collect();
 let mut command;
 if program.to_string_lossy().contains("rustc-host") {
  let compiler=args.remove(0); command=Command::new(compiler);
  let host=!args.iter().any(|v| {
   let text=v.to_string_lossy();
   if text=="--target" || text.starts_with("--target=") { return true; }
   if let Some(path)=text.strip_prefix('@') {
    let response=std::fs::read_to_string(path).expect("read rustc response file");
    return response.lines().any(|line|line=="--target" || line.starts_with("--target="));
   }
   false
  }); command.args(args);
  if host { command.args(["-C","link-self-contained=yes","-C","link-arg=-fuse-ld=lld"]); }
 } else {
  command=Command::new(env::var_os("LTB_HOST_CLANG").unwrap());
  let crt=env::var("LTB_HOST_CRT").unwrap();
  command.arg("-fuse-ld=lld").arg(format!("-B{}",crt)).arg(format!("-L{}",crt)).args(args);
 }
 let status=command.status().expect("compiler proxy launch"); std::process::exit(status.code().unwrap_or(1));
}''', encoding='utf8')
rustc_command = wrappers / 'rustc-host.exe'; host_command = wrappers / 'host-clang.exe'
subprocess.run([str(toolroot / 'cargo/bin/rustc.exe'), str(wrapper_source), '--edition=2021', '-C', 'link-self-contained=yes', '-C', 'linker=' + str(host_linker), '-o', str(rustc_command)], env=env, check=True)
shutil.copyfile(rustc_command, host_command)
env['RUSTC_WRAPPER'] = str(rustc_command)
env['CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER'] = str(host_command)
env['LTB_HOST_CLANG'] = str(sdk / 'llvm/bin/clang.exe'); env['LTB_HOST_CRT'] = str(host_libraries)
for suffix, compiler in [('','clang.exe'),('++','clang++.exe')]:
    wrapper = compiler_context / ('ohos-clang' + suffix + '.cmd')
    wrapper.write_text('@"' + str(sdk / ('llvm/bin/' + compiler)) + '" --target=' + args.target + '-linux-ohos --sysroot="' + str(sdk / 'sysroot') + '" -D__MUSL__ %*\n', encoding='utf8')
    env[('CC_' if not suffix else 'CXX_') + triple.replace('-','_')] = str(wrapper)
env['AR_' + triple.replace('-','_')] = str(sdk / 'llvm/bin/llvm-ar.exe')
flags = ['-C', 'link-arg=--target=' + args.target + '-linux-ohos', '-C', 'link-arg=--sysroot=' + str(sdk / 'sysroot'), '-C', 'link-arg=-fuse-ld=lld']
config = out / 'cargo-platform.toml'
config.write_text('[target.' + triple + ']\nrustflags = ' + json.dumps(flags) + '\n', encoding='utf8')
command = [str(toolroot / 'cargo/bin/cargo.exe'), '--config', str(config), 'build', '--locked', '-p', 'matrix-sdk-ffi', '--target', triple]
if args.sdk_version.startswith('26.'):
    # Official bindings include enable_sentry_logging. Keep the ABI available,
    # while the client continues to leave production telemetry disabled.
    command += ['--features', 'sentry']
    if args.sdk_version == '26.08.19':
        command[-1] += ',experimental-x509-identity-verification'
if args.resolve_platform_lock:
    # Let the new Cargo normalize its lock metadata without downloading or
    # executing build scripts, then forbid changing any resolved package identity.
    with (out / 'lock-normalization.log').open('w', encoding='utf8') as log:
        subprocess.run([str(toolroot / 'cargo/bin/cargo.exe'), 'metadata', '--offline', '--format-version=1'], cwd=adapted, env=env, stdout=log, stderr=subprocess.STDOUT)
    def identities(path):
        return {(p['name'],p['version'],p.get('source','')) for p in tomllib.loads(path.read_text())['package']}
    old = identities(source / 'Cargo.lock'); new = identities(adapted / 'Cargo.lock')
    delta = {'added':sorted(new-old),'removed':sorted(old-new)}
    (out / 'lock-package-delta.json').write_text(json.dumps(delta,indent=2),encoding='utf8')
    workspace_versions = {}
    for path in source.rglob('Cargo.toml'):
        package = tomllib.loads(path.read_text()).get('package', {})
        if isinstance(package.get('version'), str): workspace_versions[package.get('name')] = package['version']
    # The published source's lock has 0.7.0 for two local crates whose actual
    # manifests declare 0.7.1. Accept that correction only; external packages
    # and all source revisions must retain their exact identities.
    for name, version, origin in delta['added']:
        assert not origin and workspace_versions.get(name) == version and any(p[0] == name and not p[2] for p in delta['removed']), delta
    for name, version, origin in delta['removed']:
        assert not origin and any(p[0] == name and not p[2] and workspace_versions.get(name) == p[1] for p in delta['added']), delta
record = {'androidProject':'element-x-android','androidRef':android_ref,'mavenSdk':'org.matrix.rustcomponents:sdk-android:'+args.sdk_version,
          'releaseCommit':release_commit,'sourceTagObject':source_tag,'sourceCommit':commit,
          'source':'https://github.com/matrix-org/matrix-rust-sdk','target':triple,'adaptations':['Use pinned Android rustls feature set on target_env=ohos'],
          'cargoLockSha256':hashlib.sha256((source/'Cargo.lock').read_bytes()).hexdigest(), 'productParityClaim':False}
record['platformLockSha256'] = hashlib.sha256((adapted/'Cargo.lock').read_bytes()).hexdigest()
if args.sdk_version.startswith('26.'):
    record['cargoFeatures'] = command[command.index('--features')+1].split(',')
    record['adaptations'].append('Preserve client-construction failure causes at the OHOS FFI boundary')
record['compilerContext'] = str(compiler_context)
if args.sdk_version == '26.05.6':
    record['adaptations'].append('Reuse upstream Android WebPKI verifier and root selection on OHOS; certificate checks retained')
if args.sdk_version == '26.08.19':
    record['adaptations'].append('Load lock-pinned Mozilla DER roots on OHOS; retain certificate validation, application roots and explicit roots-only mode; OHOS managed-root integration pending')
record['adaptations'].append('Bind OHOS sdk_git_sha to verified upstream source commit instead of discovering parent repository HEAD')
if error_source != (source / 'bindings/matrix-sdk-ffi/src/error.rs').read_text():
    record['adaptations'].append('Preserve reqwest error causes at the OHOS FFI boundary to diagnose native network integration')
if not args.sdk_version.startswith('26.'):
    record['adaptations'].append('Expose consent-based incoming self-verification from the pinned Matrix Rust SDK')
    record['verificationPatchSha256'] = hashlib.sha256(verification_patch.read_bytes()).hexdigest()
if args.sdk_version == '0.2.47':
    record['adaptations'].append('Verify token revocation before accepting a deactivation response missing the identity-server unbind result')
    record['deactivationResponsePatchSha256'] = hashlib.sha256(deactivation_patch.read_bytes()).hexdigest()
with (out / 'build.log').open('w', encoding='utf8') as log:
    result = subprocess.run(command, cwd=adapted, env=env, stdout=log, stderr=subprocess.STDOUT)
record['exitCode'] = result.returncode
artifact = Path(env['CARGO_TARGET_DIR']) / triple / 'debug/libmatrix_sdk_ffi.so'
if result.returncode == 0:
    archived = out / artifact.name; shutil.copy2(artifact, archived)
    record['artifact'] = {'path':str(archived),'sha256':hashlib.sha256(archived.read_bytes()).hexdigest(),'bytes':archived.stat().st_size}
    record['adaptedSources'] = []
    sources = ['bindings/matrix-sdk-ffi/Cargo.toml','bindings/matrix-sdk-ffi/build.rs','bindings/matrix-sdk-ffi/src/error.rs',verification_source,'Cargo.lock']
    if args.sdk_version.startswith('26.'):
        sources.append('bindings/matrix-sdk-ffi/src/client_builder.rs')
    if args.sdk_version == '26.05.6':
        sources += ['crates/matrix-sdk/Cargo.toml','crates/matrix-sdk/src/http_client/native.rs','crates/matrix-sdk/src/client/builder/mod.rs','crates/matrix-sdk/src/error.rs']
    if args.sdk_version == '26.08.19':
        sources += ['crates/matrix-sdk/Cargo.toml','crates/matrix-sdk/src/http_client/native.rs']
    if args.sdk_version == '0.2.47':
        sources.append(deactivation_source)
    for relative in sources:
        target = out / 'adapted-sources' / relative; target.parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(adapted / relative,target)
        record['adaptedSources'].append({'path':relative,'sha256':hashlib.sha256(target.read_bytes()).hexdigest()})
(out / 'report.json').write_text(json.dumps(record, indent=2), encoding='utf8')
print(json.dumps(record)); raise SystemExit(result.returncode)
