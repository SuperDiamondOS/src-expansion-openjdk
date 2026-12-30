#!/bin/bash
# build.sh SYSROOT.tar OUTPUT.tar [VERSION]: OpenJDK 21 for SDOS (x86_64). Runs in the repository root.
# SDOS_OPENJDK_FEATURE=25 builds OpenJDK 25 instead, which Minecraft 26 needs, in a folder of its own.
#
# source.sh finds or downloads the source; VERSION (or OPENJDK_SOURCE_VERSION) selects one.
#
# The output has JAVA.BIN (the commands JAVA and JAVAC) and home/ for
# /SDOS/PROGRAMS/OPENJDK. Java runs on the HotSpot server VM with its
# compilers. The VM, the native libraries of the modules and the launcher
# are one static program, home/bin/java; glue.cpp replaces the dynamic linker.
#
# Other vendor folders can add native libraries: each vendor/*/build/java/build.sh is
# run as "build.sh JDK FOLDER" (compiler: $CC) and leaves *.a, names (the functions Java looks up),
# *.jar and perhaps libraries (file names that are to load as if they existed) in FOLDER. The jars go to home/jars.
# A file versions next to its build.sh names the versions of Java it is for.
#
# Needs Debian (or a system with apt-get and dpkg-deb), git, gcc, g++, make, about 3 GB
# and, the first time, the internet: the source and the packages the OpenJDK build
# wants are downloaded and unpacked in $SDOS_OPENJDK_WORK (default
# ~/.cache/sdos-openjdk). Nothing is installed on the build machine.
set -e
root=$PWD; sysroot=$(realpath "$1"); output=$(realpath -m "$2"); here=$root/vendor/openjdk/build/sdos; musl=$root/vendor/musl/build/sdos
feature=${SDOS_OPENJDK_FEATURE:-21}; case $feature in 21) own=;; *) own=$feature;; esac
W=${SDOS_OPENJDK_WORK:-$HOME/.cache/sdos-openjdk$own}; H=$W/host; T=$W/tools; O=$W/out; B=$W/build
chosen="java.compiler jdk.compiler jdk.zipfs java.desktop java.logging java.management java.naming java.prefs java.rmi java.scripting java.sql java.xml jdk.unsupported"
modules="java.base $chosen jdk.internal.opt java.datatransfer java.security.sasl java.transaction.xa" # with what these need
native="java.base/java java.base/jimage java.base/jli java.base/net java.base/nio java.base/verify java.base/zip java.management/management java.prefs/prefs
  java.desktop/awt java.desktop/awt_headless java.desktop/fontmanager java.desktop/freetype java.desktop/javajpeg java.desktop/lcms java.desktop/mlib_image"
case $feature in
  21) linker=;;
  25) linker=--enable-fallback-linker; native="$native java.base/fallbackLinker"; chosen="$chosen java.net.http"; modules="$modules java.net.http";;
  *) echo "OpenJDK: no version $feature" >&2; exit 1;;
esac
mkdir -p "$W/debs" "$H" "$T/bin" "$T/kernel" "$O" "$B"
fail() { echo "OpenJDK: $*" >&2; exit 1; }

# ---- source -------------------------------------------------------------------
S=$(bash "$here/source.sh" "$W/source" "$feature" "${3:-${OPENJDK_SOURCE_VERSION:-}}") || exit 1
version=${S##*/jdk-}
# A mapping is a copy in SDOS: read only the needed classes of lib/modules.
f=$S/src/java.base/share/native/libjimage/imageFile.cpp
sed -i 's/^bool ImageFileReader::memory_map_image = .*/bool ImageFileReader::memory_map_image = false;/' "$f"; grep -q 'memory_map_image = false' "$f" || fail "imageFile.cpp has changed"
# Reserved memory is real memory in one piece in SDOS: pieces of 16 MiB for classes, not 64 (a long game no longer finds that much).
f=$S/src/hotspot/share/memory/metaspace/metaspaceSettings.hpp
grep -q 'MAX_CHUNK_WORD_SIZE; // SDOS' "$f" || sed -i 's/MAX_CHUNK_WORD_SIZE \* NOT_LP64(1) LP64_ONLY(4);.*/MAX_CHUNK_WORD_SIZE; \/\/ SDOS/' "$f"; grep -q 'MAX_CHUNK_WORD_SIZE; // SDOS' "$f" || fail "metaspaceSettings.hpp has changed"

# ---- tools of the build machine -------------------------------------------------
if [ ! -e "$H/ready" ]; then
  command -v apt-get > /dev/null && command -v dpkg-deb > /dev/null || fail "needs apt-get and dpkg-deb"
  cd "$W/debs"
  for p in openjdk-$feature-jdk-headless openjdk-$feature-jre-headless ca-certificates-java java-common autoconf automake autotools-dev m4 zip libffi-dev libcups2-dev libcupsimage2-dev \
      libfontconfig-dev libfreetype-dev libasound2-dev libasound2t64 libnss3 libnspr4 liblcms2-2 libjpeg62-turbo libpcsclite1 libcups2t64 libharfbuzz0b libfreetype6 libfontconfig1 \
      libgraphite2-3 libglib2.0-0t64 libpng16-16t64 libavahi-client3 libavahi-common3 libbrotli1 libx11-dev libxext-dev libxrender-dev libxrandr-dev libxtst-dev libxt-dev libxi-dev \
      libxfixes-dev x11proto-dev libsm-dev libice-dev libxau-dev; do
    ls ${p}_*.deb > /dev/null 2>&1 || apt-get -qq download $p || fail "cannot download the package $p"
    dpkg-deb -x ${p}_*.deb "$H"
  done
  # Their links to /etc and /usr lead into the unpacked tree instead.
  find "$H/usr/lib/jvm" "$H/etc" -type l | while read -r l; do t=$(readlink "$l"); case $t in /*) if [ -e "$H$t" ]; then ln -sfn "$H$t" "$l"; fi;; esac; done
  cp -r "$H/usr/share/autoconf" "$T/autoconf"; sed -i "s#/usr/share/autoconf#$T/autoconf#g" "$T/autoconf/autom4te.cfg"
  touch "$H/ready"
fi
J=$H/usr/lib/jvm/java-$feature-openjdk-amd64; "$J/bin/javac" -version > /dev/null || fail "the downloaded JDK does not run"
for d in linux asm-generic; do ln -sfn /usr/include/$d "$T/kernel/$d"; done; ln -sfn "/usr/include/$(gcc -print-multiarch)/asm" "$T/kernel/asm"

# ---- compiler for SDOS ----------------------------------------------------------
cp "$musl/sdos-gcc" "$musl/posix64.ld" "$T/"
export SDOS_SYSROOT=$W/sys; new=$(sha256sum < "$sysroot"); mkdir -p "$W/sys"
[ "$(cat "$W/sys.sha" 2>/dev/null)" = "$new" ] || { tar -xf "$sysroot" -C "$W/sys"; echo "$new" > "$W/sys.sha"; }
for t in gcc g++; do
  printf '#!/bin/sh\nexport SDOS_SYSROOT=%s SDOS_DRIVER=sdos-%s\nexec sh %s/sdos-gcc "$@" -idirafter%s/kernel\n' "$W/sys" $t "$T" "$T" > "$T/bin/x86_64-linux-musl-$t"; chmod +x "$T/bin/x86_64-linux-musl-$t"
done
for t in ar nm strip objcopy objdump ranlib ld as readelf; do ln -sf "$(command -v $t)" "$T/bin/x86_64-linux-musl-$t"; done
CC=$T/bin/x86_64-linux-musl-gcc CXX=$T/bin/x86_64-linux-musl-g++

# ---- OpenJDK's own build ----------------------------------------------------------
cd "$B"
[ "$(cat version 2>/dev/null)" = "$version" ] || { rm -rf "${B:?}"/*; echo "$version" > version; }
( export PATH=$T/bin:$H/usr/bin:$PATH; unset CC CXX CFLAGS CXXFLAGS LDFLAGS
  variant=server features=-shenandoahgc,-zgc,-g1gc,-parallelgc,-jfr,-jvmti,-dtrace,-cds,-services,-epsilongc,-vm-structs,-jni-check,-jvmci
  if [ ! -s spec.gmk ] || [ "$(cat features 2>/dev/null)" != "$variant $features" ]; then
    rm -rf spec.gmk hotspot support/modules_libs/java.base/{zero,server} # another VM may have been there
    export M4=$H/usr/bin/m4 AC_MACRODIR=$T/autoconf autom4te_perllibdir=$T/autoconf AUTOM4TE_CFG=$T/autoconf/autom4te.cfg AUTOM4TE=$H/usr/bin/autom4te AUTOCONF=$H/usr/bin/autoconf \
      AUTOHEADER=$H/usr/bin/autoheader trailer_m4=$T/autoconf/autoconf/trailer.m4; l=$H/usr/lib/$(gcc -print-multiarch) i=$H/usr/include
    bash "$S/configure" --with-boot-jdk="$J" --with-build-jdk="$J" --build=x86_64-unknown-linux-gnu --openjdk-target=x86_64-linux-musl --with-jvm-variants=$variant \
      --with-jvm-features=$features $linker \
      --with-debug-level=release --with-native-debug-symbols=none --enable-headless-only --disable-warnings-as-errors --disable-precompiled-headers \
      --with-libffi-include="$i/$(gcc -print-multiarch)" --with-libffi-lib="$l" --with-cups-include="$i" --with-fontconfig-include="$i" --with-alsa="$H/usr" --x-includes="$i" --x-libraries="$l" \
      --with-freetype=bundled --with-zlib=bundled --with-libjpeg=bundled --with-giflib=bundled --with-libpng=bundled --with-lcms=bundled --with-harfbuzz=bundled --with-stdc++lib=static \
      --with-version-string=$version --with-vendor-name=SDOS > configure.out 2>&1 || { rm -f spec.gmk; grep -A3 'rror' configure.out >&2; fail "configure failed: $B/configure.out"; }
    echo "$variant $features" > features
  fi
  targets="hotspot java.base-gendata java.desktop-gendata"
  for m in $modules; do targets="$targets $m-java"; done
  for m in java.base java.desktop java.logging java.xml; do targets="$targets $m-copy"; done
  for m in java.base java.desktop java.management java.prefs; do targets="$targets $m-static-libs"; done
  make LOG=warn JOBS="${SDOS_OPENJDK_JOBS:-$(nproc)}" $targets > make.out 2>&1 ||
    { grep -E 'error:|\*\*\*' make.out >&2; fail "make failed: $B/make.out"; } )

# ---- one program ------------------------------------------------------------------
cd "$O"; rm -rf ./*; mkdir home
jvm=$B/support/modules_libs/java.base/server/libjvm.so; libs=
for l in $native; do a=$(find "$B/support/native/${l%/*}/lib${l#*/}/static" -name "lib${l#*/}.a"); [ -n "$a" ] || fail "no static library $l"; libs="$libs $a"; done
extra= native_libs=$libs # what other vendor folders add
for e in "$root"/vendor/*/build/java/build.sh; do
  [ -e "$e" ] || continue; v=${e%build.sh}versions; [ ! -e "$v" ] || grep -qw "$feature" "$v" || continue
  n=$(basename "${e%/build/java/build.sh}"); echo "  with $n"; CC="$CC -I$J/include -I$J/include/linux" SDOS_FILES=$root/src/files SDOS_LIBS="$native_libs" bash "$e" "$J" "$O/extra/$n"; extra="$extra $O/extra/$n"; libs="$libs $(ls "$O/extra/$n"/*.a)"
done
wanted='^(Java_|JNI_|JVM_|JDK_Canonicalize$|ZIP_|JIMAGE_|JNU_NewStringPlatform$|GetStringPlatformChars$|VerifyClassForMajorVersion$|VerifyFixClassname$|jio_)'
# Of the VM only the names that others look for stay visible.
nm -g --defined-only "$jvm" | awk '{print $3}' | grep -E "$wanted" > vm.names; objcopy --keep-global-symbols=vm.names "$jvm" vm.o
{ cat vm.names; for e in $extra; do cat "$e/names"; done; nm -g --defined-only $libs 2>/dev/null | awk 'NF==3 && $2=="T"{print $3}' | grep -E "$wanted"; } | LC_ALL=C sort -u > names
{ echo 'extern "C" {'; sed 's/.*/extern char &[];/' names; echo '}'; echo 'static const Name names[] = {'; sed 's/.*/{"&", (void*)\&&},/' names; echo '};'; echo 'static const char* const extra_libraries[] = {'; for e in $extra; do [ ! -e "$e/libraries" ] || sed 's/.*/"&",/' "$e/libraries"; done; echo 'nullptr};'; } > names.h
"$CXX" -O2 -w -fno-exceptions -fno-rtti -fno-builtin "-DHOME=\"/SDOS/PROGRAMS/OPENJDK$own\"" -I. -c "$here/glue.cpp" -o glue.o
n=$S/src/java.base; "$CC" -O2 -w "-DVERSION_STRING=\"${version%+*}\"" "-DDOT_VERSION=\"$feature.0\"" '-DPROGNAME="java"' '-DLAUNCHER_NAME="openjdk"' -DENABLE_ARG_FILES -DEXPAND_CLASSPATH_WILDCARDS -I$n/share/native/launcher -I$n/share/native/libjli \
  -I$n/unix/native/libjli -I$n/share/native/include -I$n/unix/native/include -I"$B/support/modules_include/java.base" -I"$B/support/modules_include/java.base/linux" -I$S/src/hotspot/share/include \
  -I$S/src/hotspot/os/posix/include -c $n/share/native/launcher/main.c -o main.o
"$CC" -Wl,--no-gc-sections main.o glue.o vm.o -Wl,--start-group $libs "$(find "$H/usr/lib" -name libffi.a)" -Wl,--end-group -o java.elf
objcopy --strip-debug java.elf java.stripped; python3 "$musl/postlink.py" java.stripped java
"$CC" -O2 -Wall "-DHOME=\"/SDOS/PROGRAMS/OPENJDK$own\"" "$here/command.c" -o command.elf; python3 "$musl/postlink.py" command.elf JAVA.BIN

# ---- classes and settings -----------------------------------------------------------
# jlink accepts only modules of its own version.
mv=$("$J/bin/java" -XshowSettings:properties -version 2>&1 | awk '/ java.version = /{print $3}'); mkdir jmods
for m in $modules; do
  conf=; [ -d "$B/support/modules_conf/$m" ] && conf="--config $B/support/modules_conf/$m"
  "$J/bin/jmod" create --class-path "$B/jdk/modules/$m" $conf --module-version "$mv" --target-platform linux-amd64 "jmods/$m.jmod"
done
rmdir home; "$J/bin/jlink" --module-path jmods --add-modules "$(echo $chosen | tr ' ' ,)" --strip-debug --compress zip-0 --output home
rm -rf home/bin home/include home/man home/legal; for m in $modules; do [ ! -d "$B/support/modules_libs/$m" ] || cp -r "$B/support/modules_libs/$m/." home/lib/; done; rm -rf home/lib/*.so home/lib/jspawnhelper home/lib/jexec
printf -- '-server KNOWN\n' > home/lib/jvm.cfg; mkdir -p home/lib/server home/bin; cp java home/bin/java
for f in server/libjvm $(for l in $native; do echo "lib${l#*/}"; done); do echo "This library is part of bin/java." > home/lib/$f.so; done
for e in $extra; do mkdir -p home/jars; for f in "$e"/*.jar; do [ ! -e "$f" ] || cp "$f" home/jars/; done; done
# Java looks for the second name when a program says that the system is Linux (McStart).
mkdir -p home/lib/fonts; cp "$here/fonts/DejaVuSans.ttf" "$here/fonts/LICENSE.TXT" home/lib/fonts/; for f in fontconfig fontconfig.Linux; do cp "$here/fonts/fontconfig.properties" home/lib/$f.properties; done
cp "$here/README.TXT" home/; chmod -R u+w home
tar --sort=name --mtime=@0 --owner=0 --group=0 --mode=u+rw,go+r -cf "$output" JAVA.BIN home
