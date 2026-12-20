#include <stdio.h>
#include <string.h>
#include <sys/sysctl.h>

int main(int argc, char **argv) {
    char buf[2048] = {0};
    if (argc >= 2 && strcmp(argv[1], "--file") == 0) {
        const char *path = (argc >= 3) ? argv[2] : "/var/local/sapd/inject.conf";
        FILE *f = fopen(path, "r");
        if (!f) { perror("fopen"); return 1; }
        size_t n = fread(buf, 1, sizeof(buf) - 1, f);
        fclose(f);
        while (n > 0 && (buf[n-1] == '\n' || buf[n-1] == '\r')) buf[--n] = '\0';
        if (sysctlbyname("kern.exec_inject", NULL, NULL, buf, n) != 0) {
            perror("sysctlbyname set");
            return 1;
        }
    }
    size_t len = sizeof(buf) - 1;
    memset(buf, 0, sizeof(buf));
    if (sysctlbyname("kern.exec_inject", buf, &len, NULL, 0) != 0) {
        perror("sysctlbyname get");
        return 1;
    }
    printf("%s\n", buf);
    return 0;
}
