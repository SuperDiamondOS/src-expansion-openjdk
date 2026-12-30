"""OpenJDK 21 for SDOS (x86_64), built on vendor/musl; used by src_expansions/openjdk.

The unit gets JAVA.BIN. The rest goes to /SDOS/PROGRAMS/OPENJDK, and the same
command under the name JAVAC.BIN is the compiler.
"""
import importlib.util
import os
import re
import shutil
import tarfile
from pathlib import Path

ROOT = Path('vendor/openjdk')
SDOS = ROOT / 'build/sdos'


def musl():
    spec = importlib.util.spec_from_file_location('sdos_musl', 'vendor/musl/build/recipe.py')
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def prepare(b):
    wanted = os.environ.get('OPENJDK_SOURCE_VERSION', '').strip()
    if wanted and not re.fullmatch(r'21\.[0-9.]+(\+\d+)?', wanted):
        raise ValueError('OPENJDK_SOURCE_VERSION=%s: SDOS needs a version of Java 21, for example 21.0.13.1+2' % wanted)
    library = musl()
    sysroot = library.sysroot(b)
    work = Path('build/vendor/openjdk/x86_64')
    built, tree = work / 'openjdk.tar', work / 'files'
    extra = [f for hook in sorted(Path('vendor').glob('*/build/java/build.sh')) for f in library.files(hook.parent)]
    if extra:   # such a library may use the headers of SDOS
        extra += [f for d in ('GUI/CORE/GUI.BIN', 'LIBS') for f in library.files(Path('src/files/SDOS') / d) if f.suffix == '.h']
    b.cached_command(built, [*library.files(SDOS), *library.tools(), sysroot, *extra],
                     ['bash', str(SDOS / 'build.sh'), str(sysroot), str(built), wanted], 'Building vendor openjdk (the first time takes long)')
    stamp = work / 'files.stamp'
    now = '%d %d' % (built.stat().st_size, built.stat().st_mtime_ns)
    if not stamp.is_file() or stamp.read_text() != now:
        shutil.rmtree(tree, ignore_errors=True)
        with tarfile.open(built) as archive:
            for member in archive:
                if member.isfile():
                    target = tree / member.name
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.write_bytes(archive.extractfile(member).read())
        stamp.write_text(now)
    program = tree / 'JAVA.BIN'
    for path in library.files(tree / 'home'):
        b.installed['SDOS/PROGRAMS/OPENJDK/' + path.relative_to(tree / 'home').as_posix()] = path
    b.installed['SDOS/TERM/TOOLS/JAVAC.BIN'] = program
    return [], [str(program)]
