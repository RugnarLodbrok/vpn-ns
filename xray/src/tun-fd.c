#define _GNU_SOURCE
#include <fcntl.h>
#include <linux/if_tun.h>
#include <net/if.h>
#include <pwd.h>
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

static void fail(const char *operation)
{
    perror(operation);
    exit(EXIT_FAILURE);
}

int main(int argc, char **argv)
{
    if (argc != 4 || strlen(argv[2]) >= IFNAMSIZ) {
        fprintf(stderr, "Usage: %s <network-namespace-path> <tun-name> <xray>\n", argv[0]);
        return EXIT_FAILURE;
    }

    struct passwd *account = getpwnam("nobody");
    if (!account || !account->pw_uid || !account->pw_gid) {
        fputs("A non-root nobody account is required.\n", stderr);
        return EXIT_FAILURE;
    }

    char user[32], group[32];
    snprintf(user, sizeof(user), "--reuid=%lu", (unsigned long)account->pw_uid);
    snprintf(group, sizeof(group), "--regid=%lu", (unsigned long)account->pw_gid);

    int host = open("/proc/self/ns/net", O_RDONLY | O_CLOEXEC);
    if (host < 0)
        fail("open host network namespace");
    int target = open(argv[1], O_RDONLY | O_CLOEXEC);
    if (target < 0)
        fail("open application network namespace");
    if (setns(target, CLONE_NEWNET) < 0)
        fail("enter application network namespace");
    close(target);

    int tun = open("/dev/net/tun", O_RDWR);
    if (tun < 0)
        fail("open /dev/net/tun");
    struct ifreq interface = {.ifr_flags = IFF_TUN | IFF_NO_PI};
    strcpy(interface.ifr_name, argv[2]);
    if (ioctl(tun, TUNSETIFF, &interface) < 0)
        fail("attach to TUN");

    if (setns(host, CLONE_NEWNET) < 0)
        fail("return to host network namespace");
    close(host);

    char descriptor[32];
    snprintf(descriptor, sizeof(descriptor), "%d", tun);
    if (setenv("XRAY_TUN_FD", descriptor, 1) < 0 ||
        setenv("XRAY_TUN_FD_EXTERNAL_NETNS", "1", 1) < 0)
        fail("set Xray TUN environment");

    char *command[] = {
        "/usr/bin/setpriv", user, group, "--clear-groups", "--inh-caps=-all",
        "--ambient-caps=-all", "--bounding-set=-all", "--no-new-privs",
        "--", argv[3], "run", "-c", "stdin:", NULL
    };
    execv(command[0], command);
    fail("exec setpriv");
}
