# OpenJDK for SDOS

An expansion for [SDOS](https://github.com/SuperDiamondOS/SDOS) that adds Java 21 with its compiler (x86_64).

It cannot be built alone: it uses the C library, the headers and the build scripts of SDOS.

## Build

Clone this repository into `src_expansions/openjdk` of an SDOS checkout. The folder must have this name.

```sh
git clone https://github.com/SuperDiamondOS/SDOS.git
cd SDOS
git clone https://github.com/SuperDiamondOS/src-expansion-openjdk.git src_expansions/openjdk
```

Build SDOS as its `BUILD.MD` describes, with the expansion selected:

```sh
EXPANSIONS='openjdk' ARCH=x86_64 ./build.sh        # EXPANSIONS='cpython;openjdk' for both
ARCH=x86_64 SDOS_FS_SIZE_MB=512 ./package.sh --mbr-img
```

It is built on Debian (also in WSL), not in SDOS, and needs `git`, `gcc`, `g++`, `make`, `apt-get` and
`dpkg-deb`. The first build downloads the source and the packages it wants into `~/.cache/sdos-openjdk`
(about 3 GB, nothing is installed) and takes 10 to 20 minutes or more; later builds use the result.
`./build.sh` in this folder builds only this expansion, into `dist/x86_64/expansions/openjdk/filesystem`
of SDOS; both ways share one cache.

In SDOS:

```
JAVAC /SDOS/EXAMPLES/JAVA/Sort.java -d .
JAVA -cp . Sort
```

`/SDOS/PROGRAMS/OPENJDK/README.TXT` lists what is there and what is not.

## The source of OpenJDK

It is not in this repository. The first build downloads the newest release of Java 21 from
[OpenJDK's own repository](https://github.com/openjdk/jdk21u) into
`~/.cache/sdos-openjdk/source/jdk-<version>`, without its tests. It is not put into this folder because it
has 25,000 files, which is very slow on a Windows disk. Later builds use what is there.

| What you want | How |
|---|---|
| A certain version | `OPENJDK_SOURCE_VERSION=21.0.12 EXPANSIONS='openjdk' ARCH=x86_64 ./build.sh` |
| A certain build of it | `OPENJDK_SOURCE_VERSION=21.0.13.1+2` |
| The newest version again | Delete `~/.cache/sdos-openjdk/source` and `build/vendor/openjdk`, then build |
| Another place for all of this | `SDOS_OPENJDK_WORK=/some/folder` |

Without `OPENJDK_SOURCE_VERSION`, the newest version in that folder is built. Only Java 21 works. Tested with
21.0.13.1+2. The build changes two lines of the source for SDOS and stops if it cannot find them.

## Other expansions

They can add native libraries to the program: `vendor/<name>/build/java/build.sh` is run by the build of
OpenJDK (see `vendor/openjdk/build/sdos/build.sh`). `lwjgl` does so.

## Security

Please report security problems privately: [security policy](.github/SECURITY.md).

## Licence

The SDOS parts are under the GNU GPL version 3, see `LICENSE`. OpenJDK (GPL version 2 with the Classpath
Exception), the libraries in it and the font DejaVu Sans have their own licences, in
`vendor/openjdk/licenses` and `vendor/openjdk/build/sdos/fonts`; the build puts them into the image.
