"""Apply the OHOS backend to the release-locked cubeb without editing Cargo's cache."""
from pathlib import Path
import hashlib, shutil, tarfile, tomllib

ROOT = Path(__file__).resolve().parents[1]

def prepare(ringrtc: Path, cargo: Path, upstream: Path | None = None) -> dict:
    upstream = upstream or ROOT / '_sources/ringrtc-v2503'
    lock = tomllib.loads((upstream / 'Cargo.lock').read_text(encoding='utf8'))
    packages = [p for p in lock['package'] if p['name'] == 'cubeb-sys']
    assert len(packages) == 1
    pinned = packages[0]
    version = pinned['version']
    assert version in ('0.22.0', '0.38.0'), 'Audit the backend API before adding another release'
    package = 'cubeb-sys-' + version
    sources = list((cargo / 'registry/src').glob('*/' + package))
    assert len(sources) == 1
    source = sources[0]
    archives = list((cargo / 'registry/cache').glob('*/' + package + '.crate'))
    assert len(archives) == 1
    checksum = hashlib.sha256(archives[0].read_bytes()).hexdigest()
    assert pinned['checksum'] == checksum
    # Modern Cargo caches need not contain .cargo-checksum.json. Verify the
    # registry archive against Cargo.lock, then every unpacked upstream file.
    with tarfile.open(archives[0], 'r:gz') as archive:
        for member in archive.getmembers():
            if not member.isfile(): continue
            parts = Path(member.name).parts
            assert parts[0] == package and '..' not in parts
            original = archive.extractfile(member)
            assert original is not None
            assert (source.joinpath(*parts[1:])).read_bytes() == original.read(), member.name
    target = ROOT / ('_sources/cubeb-sys-ohos-' + version.replace('.', ''))
    if not target.exists(): shutil.copytree(source, target)
    backend = ROOT / 'ports/cubeb-ohos/cubeb_ohos.cpp'
    backend_text = backend.read_text(encoding='utf8')
    if version == '0.38.0':
        marker = '  auto p = input ? input : output;'
        assert backend_text.count(marker) == 1
        # This release adds per-stream processing requests. The existing backend
        # reports NONE; reject unsupported requests instead of silently ignoring.
        backend_text = backend_text.replace(marker,
            '  if (input && input->input_params != CUBEB_INPUT_PROCESSING_PARAM_NONE) return CUBEB_ERROR_NOT_SUPPORTED;\n' + marker)
    (target / 'libcubeb/src/cubeb_ohos.cpp').write_text(backend_text, encoding='utf8')
    cmake = (source / 'libcubeb/CMakeLists.txt').read_text(encoding='utf8')
    cmake = cmake.replace('option(BUILD_SHARED_LIBS', '''if(CMAKE_SYSTEM_NAME STREQUAL "OHOS")
  # The SDK also has OpenSL headers, but not Android's OpenSL extensions.
  set(USE_OPENSL OFF CACHE BOOL "Android OpenSL backend" FORCE)
  set(USE_AAUDIO OFF CACHE BOOL "Android AAudio backend" FORCE)
  set(USE_AUDIOTRACK OFF CACHE BOOL "Android AudioTrack backend" FORCE)
endif()
option(BUILD_SHARED_LIBS''', 1)
    cmake += '''
if(CMAKE_SYSTEM_NAME STREQUAL "OHOS")
  target_sources(cubeb PRIVATE src/cubeb_ohos.cpp)
  target_compile_definitions(cubeb PRIVATE USE_OHAUDIO)
  target_link_libraries(cubeb PRIVATE ohaudio)
endif()
'''
    assert 'USE_OHAUDIO' in cmake and 'set(USE_OPENSL OFF' in cmake
    (target / 'libcubeb/CMakeLists.txt').write_text(cmake, encoding='utf8')
    entry = (source / 'libcubeb/src/cubeb.c').read_text(encoding='utf8')
    entry = entry.replace('#define NELEMS', '#if defined(USE_OHAUDIO)\nint ohaudio_init(cubeb **context, char const *name);\n#endif\n\n#define NELEMS', 1)
    entry = entry.replace('if (!strcmp(backend_name, "pulse")) {', 'if (!strcmp(backend_name, "ohaudio")) {\n#if defined(USE_OHAUDIO)\n      init_oneshot = ohaudio_init;\n#endif\n    } else if (!strcmp(backend_name, "pulse")) {', 1)
    entry = entry.replace('    init_oneshot,', '    init_oneshot,\n#if defined(USE_OHAUDIO)\n    ohaudio_init,\n#endif', 1)
    entry = entry.replace('static const char * const backend_names[] = {', 'static const char * const backend_names[] = {\n#if defined(USE_OHAUDIO)\n    "ohaudio",\n#endif', 1)
    assert 'init_oneshot = ohaudio_init;' in entry
    assert '    ohaudio_init,' in entry and '    "ohaudio",' in entry
    (target / 'libcubeb/src/cubeb.c').write_text(entry, encoding='utf8')
    build = (source / 'build.rs').read_text(encoding='utf8')
    build = build.replace('if freebsd || android {', 'if target.contains("ohos") {\n            println!("cargo:rustc-link-lib=static=c++_static");\n            println!("cargo:rustc-link-lib=dylib=ohaudio");\n        } else if freebsd || android {')
    if version == '0.38.0':
        marker = 'else if env::var("LIBCUBEB_SYS_REQUIRE_PULSE").is_ok() {'
        assert build.count(marker) == 1
        # RingRTC's workspace requires PulseAudio for desktop Linux. OHOS uses
        # the separately compiled real OHAudio backend, not a silent fallback.
        build = build.replace(marker, 'else if !target.contains("ohos") && env::var("LIBCUBEB_SYS_REQUIRE_PULSE").is_ok() {')
    assert 'cargo:rustc-link-lib=dylib=ohaudio' in build
    (target / 'build.rs').write_text(build, encoding='utf8')
    manifest = ringrtc / 'Cargo.toml'
    text = manifest.read_text(encoding='utf8')
    if '\ncubeb-sys = { path =' not in text:
        if '[patch.crates-io]' not in text:
            text += '\n[patch.crates-io]\n'
        text += '\ncubeb-sys = { path = "' + target.as_posix() + '" }\n'
        manifest.write_text(text, encoding='utf8')
    return {'crate':'cubeb-sys','version':pinned['version'],'upstreamChecksum':checksum,
            'backendSha256':hashlib.sha256((target / 'libcubeb/src/cubeb_ohos.cpp').read_bytes()).hexdigest(),
            'backendPortSourceSha256':hashlib.sha256(backend.read_bytes()).hexdigest(),'path':str(target)}
