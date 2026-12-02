#!/usr/bin/env python3
"""Exercise real C/C++ builds after relocation and foreign compiler/library caches."""
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def build(project):
    result = subprocess.run(['bash', str(project / 'tools/build-desktop.sh')],
                            cwd='/', capture_output=True, text=True)
    if result.returncode:
        raise RuntimeError(result.stdout + result.stderr)
    assert (project / '.staging/desktop/usr/share/sequoia-fixture/fixture.txt').read_text() == 'portable\n'
    cache = (project / 'build/desktop/CMakeCache.txt').read_text()
    assert f'CMAKE_HOME_DIRECTORY:INTERNAL={project}/themes/application-style/SequoiaEleven\n' in cache
    assert f'CMAKE_CACHEFILE_DIR:INTERNAL={project}/build/desktop\n' in cache
    return result.stdout


with tempfile.TemporaryDirectory(prefix='sequoia-build-portability-') as temporary:
    root = Path(temporary)
    original = root / 'original account/checkout'
    source = original / 'themes/application-style/SequoiaEleven'
    source.mkdir(parents=True)
    (original / 'tools').mkdir()
    shutil.copy2(ROOT / 'tools/build-desktop.sh', original / 'tools')
    shutil.copy2(ROOT / 'tools/installer_platform.py', original / 'tools')
    (source / 'fixture.txt').write_text('portable\n')
    (source / 'dependency.c').write_text('int fixture_value(void) { return 0; }\n')
    (source / 'main.cpp').write_text('extern "C" int fixture_value(void); int main() { return fixture_value(); }\n')
    library = source / 'libfixture.so'
    subprocess.run(['cc', '-shared', '-fPIC', str(source / 'dependency.c'), '-o', str(library)], check=True)
    (source / 'CMakeLists.txt').write_text('''cmake_minimum_required(VERSION 3.24)
project(PortabilityFixture LANGUAGES C CXX)
find_library(FIXTURE_LIBRARY NAMES fixture PATHS "${CMAKE_SOURCE_DIR}" NO_DEFAULT_PATH REQUIRED)
add_executable(fixture main.cpp)
target_link_libraries(fixture PRIVATE "${FIXTURE_LIBRARY}")
install(FILES fixture.txt DESTINATION share/sequoia-fixture)
''')
    build(original)
    marker = original / 'build/desktop/preserve-me'
    marker.write_text('previous build\n')
    assert 'Checkout moved' not in build(original)
    assert marker.is_file()
    cache = original / 'build/desktop/CMakeCache.txt'
    for broken_compilers in (False, True):
        text = cache.read_text()
        text = re.sub(r'^FIXTURE_LIBRARY:FILEPATH=.*$', 'FIXTURE_LIBRARY:FILEPATH=/missing-foreign-lib64/libfixture.so', text, flags=re.M)
        if broken_compilers:
            for language in ('C', 'CXX'):
                text, count = re.subn(r'^CMAKE_' + language + r'_COMPILER:FILEPATH=.*$',
                              'CMAKE_' + language + '_COMPILER:FILEPATH=/missing-foreign-sbin/compiler', text, flags=re.M)
                assert count == 1, f'{language} compiler cache was not poisoned'
        cache.write_text(text)
        assert 'Checkout moved' not in build(original)
        assert '/missing-foreign-' not in cache.read_text()
        subprocess.run([str(original / 'build/desktop/fixture')], check=True)
    copied = root / 'guest account/checkout'
    shutil.copytree(original, copied)
    assert 'Checkout moved' in build(copied)
    saved = list((copied / 'build').glob('desktop-relocated-*/desktop/preserve-me'))
    assert len(saved) == 1 and saved[0].read_text() == marker.read_text()
    assert marker.is_file(), 'Copy must not alter the original checkout'
    moved = root / 'renamed checkout'
    copied.rename(moved)
    assert 'Checkout moved' in build(moved)
    assert 'Checkout moved' not in build(moved)
print('PASS: fresh/repeated C/C++ builds; stale compilers and libraries at unchanged paths; copied/moved checkouts; spaces; preserved old build')
