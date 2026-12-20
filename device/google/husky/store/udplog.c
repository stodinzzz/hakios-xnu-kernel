#include <arpa/inet.h>
#include <stdio.h>
#include <unistd.h>

int main(void) {
    int s = socket(AF_INET, SOCK_DGRAM, 0);
    struct sockaddr_in a = {0};
    a.sin_family = AF_INET;
    a.sin_port = htons(6970);
    a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    bind(s, (struct sockaddr *)&a, sizeof(a));
    FILE *f = fopen("/tmp/ams_net.log", "a");
    if (f) { fprintf(f, "udplog ready\n"); fflush(f); }
    char buf[4096];
    for (;;) {
        ssize_t n = recv(s, buf, sizeof(buf) - 1, 0);
        if (n > 0 && f) {
            buf[n] = 0;
            fprintf(f, "%s\n", buf);
            fflush(f);
        }
    }
}
