#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <arpa/inet.h>
#include <copyfile.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/clonefile.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <unistd.h>

#define DYLD_INTERPOSE(_replacement, _replacee) \
    __attribute__((used)) static struct { const void *replacement; const void *replacee; } _interpose_##_replacee \
    __attribute__((section("__DATA,__interpose"))) = { (const void *)(unsigned long)&_replacement, (const void *)(unsigned long)&_replacee };

static void clog(const char *fmt, ...) {
    char msg[1024];
    int n = snprintf(msg, sizeof(msg), "[%s] ", getprogname() ?: "?");
    va_list ap;
    va_start(ap, fmt);
    n += vsnprintf(msg + n, sizeof(msg) - (size_t)n, fmt, ap);
    va_end(ap);
    if (n >= (int)sizeof(msg)) n = (int)sizeof(msg) - 1;
    msg[n++] = '\n';
    int s = socket(AF_INET, SOCK_DGRAM, 0);
    if (s >= 0) {
        struct sockaddr_in sa = {0};
        sa.sin_family = AF_INET;
        sa.sin_port = htons(6970);
        sa.sin_addr.s_addr = htonl(0x7f000001);
        sendto(s, msg, (size_t)n, 0, (struct sockaddr *)&sa, sizeof(sa));
        close(s);
    }
}

static BOOL (*orig_stage_copy)(id, SEL, id, id, id, int, unsigned int, unsigned int, BOOL *, NSError **);
static BOOL hook_stage_copy(id self, SEL _cmd, id url, id name, id dir, int mode, unsigned int uid, unsigned int gid, BOOL *hasSym, NSError **err) {
    if (mode == 2) {
        clog("MIFileManager _stageURLByCopying mode 2 -> 1 for %s", [[url path] UTF8String] ?: "?");
        mode = 1;
    }
    return orig_stage_copy(self, _cmd, url, name, dir, mode, uid, gid, hasSym, err);
}

static BOOL (*orig_stage_url)(id, SEL, id, id, id, int, unsigned int, unsigned int, BOOL *, NSError **);
static BOOL hook_stage_url(id self, SEL _cmd, id url, id name, id dir, int mode, unsigned int uid, unsigned int gid, BOOL *hasSym, NSError **err) {
    if (mode == 2) {
        clog("MIFileManager stageURL mode 2 -> 1 for %s", [[url path] UTF8String] ?: "?");
        mode = 1;
    }
    return orig_stage_url(self, _cmd, url, name, dir, mode, uid, gid, hasSym, err);
}

static BOOL (*orig_copy_clone)(id, SEL, id, id, BOOL, NSError **);
static BOOL hook_copy_clone(id self, SEL _cmd, id src, id dst, BOOL alwaysClone, NSError **err) {
    if (alwaysClone) clog("MIFileManager copyItemAtURL alwaysClone 1 -> 0");
    return orig_copy_clone(self, _cmd, src, dst, NO, err);
}

static BOOL (*orig_copy_clone2)(id, SEL, id, id, BOOL, BOOL, BOOL, NSError **);
static BOOL hook_copy_clone2(id self, SEL _cmd, id src, id dst, BOOL failMissing, BOOL alwaysClone, BOOL ignoreErr, NSError **err) {
    if (alwaysClone) clog("MIFileManager _copyItemAtURL alwaysClone 1 -> 0");
    return orig_copy_clone2(self, _cmd, src, dst, failMissing, NO, ignoreErr, err);
}

__attribute__((constructor))
static void init_clone_shim(void) {
    dlopen("/System/Library/PrivateFrameworks/MobileInstallation.framework/MobileInstallation", RTLD_LAZY);
    Class mi = NSClassFromString(@"MIFileManager");
    if (mi) {
        Method m;
        if ((m = class_getInstanceMethod(mi, @selector(_stageURLByCopying:toItemName:inStagingDir:stagingMode:settingUID:gid:hasSymlink:error:))))
            orig_stage_copy = (BOOL (*)(id, SEL, id, id, id, int, unsigned int, unsigned int, BOOL *, NSError **))method_setImplementation(m, (IMP)hook_stage_copy);
        if ((m = class_getInstanceMethod(mi, @selector(stageURL:toItemName:inStagingDir:stagingMode:settingUID:gid:hasSymlink:error:))))
            orig_stage_url = (BOOL (*)(id, SEL, id, id, id, int, unsigned int, unsigned int, BOOL *, NSError **))method_setImplementation(m, (IMP)hook_stage_url);
        if ((m = class_getInstanceMethod(mi, @selector(copyItemAtURL:toURL:alwaysClone:error:))))
            orig_copy_clone = (BOOL (*)(id, SEL, id, id, BOOL, NSError **))method_setImplementation(m, (IMP)hook_copy_clone);
        if ((m = class_getInstanceMethod(mi, @selector(_copyItemAtURL:toURL:failIfSrcMissing:alwaysClone:ignoreErrors:error:))))
            orig_copy_clone2 = (BOOL (*)(id, SEL, id, id, BOOL, BOOL, BOOL, NSError **))method_setImplementation(m, (IMP)hook_copy_clone2);
    }
    clog("clone_shim loaded pid=%d mi=%p", getpid(), mi);
}

static int copy_fd_to_at(int src_fd, int dst_dirfd, const char *dst, const struct stat *st) {
    int dfd = openat(dst_dirfd, dst, O_WRONLY | O_CREAT | O_EXCL, st->st_mode & 07777);
    if (dfd < 0) return -1;
    char buf[65536];
    ssize_t r;
    int err = 0;
    while ((r = read(src_fd, buf, sizeof(buf))) > 0) {
        ssize_t off = 0;
        while (off < r) {
            ssize_t w = write(dfd, buf + off, (size_t)(r - off));
            if (w < 0) { err = errno; break; }
            off += w;
        }
        if (err) break;
    }
    if (r < 0 && !err) err = errno;
    if (!err) {
        (void)fchmod(dfd, st->st_mode & 07777);
        (void)fchown(dfd, st->st_uid, st->st_gid);
        struct timespec ts[2] = { st->st_atimespec, st->st_mtimespec };
        (void)futimens(dfd, ts);
    }
    close(dfd);
    if (err) {
        unlinkat(dst_dirfd, dst, 0);
        errno = err;
        return -1;
    }
    return 0;
}

static int fallback_clone_at(int src_dirfd, const char *src, int dst_dirfd, const char *dst, uint32_t flags) {
    struct stat st;
    int lflags = (flags & CLONE_NOFOLLOW) ? AT_SYMLINK_NOFOLLOW : 0;
    if (fstatat(src_dirfd, src, &st, lflags) != 0) return -1;
    if (S_ISLNK(st.st_mode)) {
        char target[4096];
        ssize_t len = readlinkat(src_dirfd, src, target, sizeof(target) - 1);
        if (len < 0) return -1;
        target[len] = '\0';
        return symlinkat(target, dst_dirfd, dst);
    }
    if (S_ISDIR(st.st_mode)) {
        return mkdirat(dst_dirfd, dst, st.st_mode & 07777);
    }
    int sfd = openat(src_dirfd, src, O_RDONLY);
    if (sfd < 0) return -1;
    int rc = copy_fd_to_at(sfd, dst_dirfd, dst, &st);
    int saved = errno;
    close(sfd);
    errno = saved;
    return rc;
}

int my_clonefileat(int src_dirfd, const char *src, int dst_dirfd, const char *dst, uint32_t flags) {
    int rc = clonefileat(src_dirfd, src, dst_dirfd, dst, flags);
    if (rc != 0 && (errno == ENOTSUP || errno == EXDEV)) {
        return fallback_clone_at(src_dirfd, src, dst_dirfd, dst, flags);
    }
    return rc;
}
DYLD_INTERPOSE(my_clonefileat, clonefileat)

int my_clonefile(const char *src, const char *dst, uint32_t flags) {
    int rc = clonefile(src, dst, flags);
    if (rc != 0 && (errno == ENOTSUP || errno == EXDEV)) {
        return fallback_clone_at(AT_FDCWD, src, AT_FDCWD, dst, flags);
    }
    return rc;
}
DYLD_INTERPOSE(my_clonefile, clonefile)

int my_copyfile(const char *from, const char *to, copyfile_state_t state, copyfile_flags_t flags) {
    int rc = copyfile(from, to, state, flags);
    if (rc != 0 && (flags & (COPYFILE_CLONE | COPYFILE_CLONE_FORCE)) && (errno == ENOTSUP || errno == EXDEV)) {
        copyfile_flags_t nf = (flags & ~(COPYFILE_CLONE | COPYFILE_CLONE_FORCE)) | COPYFILE_ALL;
        return copyfile(from, to, state, nf);
    }
    return rc;
}
DYLD_INTERPOSE(my_copyfile, copyfile)
