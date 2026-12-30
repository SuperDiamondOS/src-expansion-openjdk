/* What OpenJDK expects from shared libraries and from a C++ library, for a VM that
   is one static program.

   The VM and the class library look up their native functions by name. All of them
   are linked in; build.sh writes their names and addresses into names.h, sorted. */
#include <dlfcn.h>
#include <errno.h>
#include <link.h>
#include <new>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

struct Name { const char* name; void* at; };
#include "names.h" /* extern "C" declarations and: static const Name names[] = {...}; and extra_libraries, a list that ends with nullptr */

/* Files that exist only to be found: every one of them is this program. */
static const char* const libraries[] = {"libjvm.so", "libjava.so", "libjimage.so", "libzip.so", "libnet.so", "libnio.so", "libverify.so", "libjli.so",
    "libmanagement.so", "libprefs.so", "libawt.so", "libawt_headless.so", "libfontmanager.so", "libfreetype.so", "libjavajpeg.so", "liblcms.so", "libmlib_image.so"};
static char self_handle, error_text[200]; static bool error;

extern "C" {
void* dlopen(const char* path, int) {
    if (!path) return &self_handle;
    const char* base = strrchr(path, '/'); base = base ? base + 1 : path;
    for (const char* l : libraries) if (!strcmp(l, base)) return &self_handle;
    for (const char* const* l = extra_libraries; *l; l++) if (!strcmp(*l, base)) return &self_handle;
    snprintf(error_text, sizeof(error_text), "%s: SDOS has no loadable libraries", path); error = true; return nullptr;
}
int dlclose(void*) { return 0; }
char* dlerror(void) { if (!error) return nullptr; error = false; return error_text; }
/* Without this the VM calls a fixed address in the Linux kernel. */
static int first_cpu(void) { return 0; }
static void* find(const char* name) {
    size_t low = 0, high = sizeof(names) / sizeof(names[0]);
    while (low < high) { size_t mid = (low + high) / 2; int c = strcmp(name, names[mid].name); if (!c) return names[mid].at; if (c < 0) high = mid; else low = mid + 1; }
    return nullptr;
}
/* A linked-in library whose functions have the names of another one's sets this, and they are known with it in front. */
const char* sdos_name_prefix;
void* dlsym(void*, const char* name) {
    if (!strcmp(name, "sched_getcpu")) return (void*)first_cpu;
    if (sdos_name_prefix && !strncmp(name, "Java_", 5)) { char full[512]; snprintf(full, sizeof(full), "%s%s", sdos_name_prefix, name); if (void* at = find(full)) return at;
        /* Not the other library's: Java asks for the short name first, and it may have one where this library has a long one. */
        if (!strncmp(name, "Java_org_lwjgl_", 15)) { snprintf(error_text, sizeof(error_text), "%s: not found", name); error = true; return nullptr; } }
    if (void* at = find(name)) return at;
    snprintf(error_text, sizeof(error_text), "%s: not found", name); error = true; return nullptr;
}
/* All code is in the VM as far as it can tell. */
extern char __data_start[], __bss_end[];
int dladdr(const void* at, Dl_info* info) {
    static const char home[] = HOME "/lib/server/libjvm.so"; extern void _start(void);
    if ((const char*)at < (const char*)_start || (const char*)at >= __bss_end) return 0;
    *info = Dl_info{home, (void*)_start, nullptr, nullptr}; return 1;
}
int dlinfo(void*, int, void*) { return -1; }
int dl_iterate_phdr(int (*)(struct dl_phdr_info*, size_t, void*), void*) { return 0; }

/* The C++ library functions that this code uses. It never throws. */
void __cxa_pure_virtual(void) { fputs("pure virtual function called\n", stderr); abort(); }
int __cxa_guard_acquire(long long* guard) {
    char* g = (char*)guard; if (__atomic_load_n(g, __ATOMIC_ACQUIRE)) return 0;
    while (__atomic_exchange_n(g + 1, 1, __ATOMIC_ACQUIRE)) usleep(0);
    if (!*g) return 1;
    __atomic_store_n(g + 1, 0, __ATOMIC_RELEASE); return 0;
}
void __cxa_guard_release(long long* guard) { char* g = (char*)guard; __atomic_store_n(g, 1, __ATOMIC_RELEASE); __atomic_store_n(g + 1, 0, __ATOMIC_RELEASE); }
void __cxa_guard_abort(long long* guard) { __atomic_store_n((char*)guard + 1, 0, __ATOMIC_RELEASE); }
void __gxx_personality_v0(void) { abort(); }
void _Unwind_Resume(void*) { abort(); }
void __cxa_begin_catch(void*) { abort(); }
void __cxa_end_catch(void) { abort(); }
void __cxa_rethrow(void) { abort(); }
char* __cxa_demangle(const char*, char*, size_t*, int* status) { if (status) *status = -2; return nullptr; }
/* Type information is never looked at, only pointed to. */
void* _ZTVN10__cxxabiv117__class_type_infoE[11]; void* _ZTVN10__cxxabiv120__si_class_type_infoE[11];
__attribute__((visibility("hidden"))) void* __dso_handle = nullptr;
/* Destructors of thread_local objects: last made, first destroyed. */
struct AtExit { void (*run)(void*); void* with; AtExit* next; };
static pthread_key_t at_exit; static pthread_once_t at_exit_made = PTHREAD_ONCE_INIT;
static void thread_done(void* list) { for (AtExit* e = (AtExit*)list; e;) { AtExit* next = e->next; e->run(e->with); free(e); e = next; } }
static void make_at_exit(void) { pthread_key_create(&at_exit, thread_done); }
int __cxa_thread_atexit(void (*run)(void*), void* with, void*) {
    pthread_once(&at_exit_made, make_at_exit);
    AtExit* e = (AtExit*)malloc(sizeof(*e)); if (!e) return -1;
    *e = AtExit{run, with, (AtExit*)pthread_getspecific(at_exit)}; return pthread_setspecific(at_exit, e);
}
}
const std::nothrow_t std::nothrow = std::nothrow_t{};
void* operator new(size_t n, const std::nothrow_t&) noexcept { return malloc(n ? n : 1); }
void* operator new[](size_t n, const std::nothrow_t&) noexcept { return malloc(n ? n : 1); }
void* operator new(size_t n) { void* p = malloc(n ? n : 1); if (!p) { fputs("out of memory\n", stderr); abort(); } return p; }
void* operator new[](size_t n) { return operator new(n); }
void operator delete(void* p) noexcept { free(p); }
void operator delete[](void* p) noexcept { free(p); }
void operator delete(void* p, size_t) noexcept { free(p); }
void operator delete[](void* p, size_t) noexcept { free(p); }
