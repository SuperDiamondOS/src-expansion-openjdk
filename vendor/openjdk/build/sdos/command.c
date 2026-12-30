/* The commands JAVA and JAVAC: start the VM with settings that suit SDOS.
   JAVA_OPTS in the environment is put after them. */
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <unistd.h>

#ifndef HOME
#define HOME "/SDOS/PROGRAMS/OPENJDK"
#endif

int main(int argc, char** argv) {
    const char* base = strrchr(argv[0], '/'); base = base ? base + 1 : argv[0]; int compiler = !strncasecmp(base, "javac", 5);
    char** v = calloc((size_t)argc + 81, sizeof(*v)); int n = 0; if (!v) return 1;
    v[n++] = HOME "/bin/java";
    /* Memory is given out when it is reserved, so reserve little. */
    v[n++] = "-XX:+UseSerialGC"; v[n++] = "-Xshare:off"; v[n++] = "-XX:-UsePerfData"; v[n++] = "-XX:-UseCompressedClassPointers"; v[n++] = "-XX:ReservedCodeCacheSize=64m";
    v[n++] = "-Xms32m"; v[n++] = compiler ? "-Xmx192m" : "-Xmx256m";
    /* A mapping is a copy: read only the needed classes (libjimage is built the same way). */
    v[n++] = "-Djdk.image.map.all=false";
    static char temporary[256]; const char* folder = getenv("TMPDIR");
    if (folder && snprintf(temporary, sizeof(temporary), "-Djava.io.tmpdir=%s", folder) < (int)sizeof(temporary)) v[n++] = temporary;
    char* more = getenv("JAVA_OPTS"); if (more) more = strdup(more);
    for (char* w = more ? strtok(more, " \t") : 0; w && n < 65; w = strtok(0, " \t")) v[n++] = w;
    if (compiler) { v[n++] = "-m"; v[n++] = "jdk.compiler/com.sun.tools.javac.Main"; }
    for (int i = 1; i < argc; i++) v[n++] = argv[i];
    execv(v[0], v); fprintf(stderr, "%s: cannot start %s: %s\n", base, v[0], strerror(errno)); return 127;
}
