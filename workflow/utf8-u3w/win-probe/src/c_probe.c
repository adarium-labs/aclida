#include <windows.h>
#include <shellapi.h>
#include <stdio.h>
#include <wchar.h>

static void put_hex(const wchar_t *s)
{
    int first = 1;
    for (; *s; s++) {
        if (!first) putchar(' ');
        first = 0;
        printf("%04X", (unsigned)(unsigned short)*s);
    }
}

int wmain(int argc, wchar_t **argv)
{
    int i, n = 0;
    LPWSTR *a;

    printf("COUNT %d\n", argc - 1);
    for (i = 0; i < argc; i++) {
        printf("CRT %d ", i);
        put_hex(argv[i]);
        putchar('\n');
    }
    a = CommandLineToArgvW(GetCommandLineW(), &n);
    if (!a) {
        printf("SHELL_FAIL %lu\n", GetLastError());
        return 0;
    }
    for (i = 0; i < n; i++) {
        printf("SHELL %d ", i);
        put_hex(a[i]);
        putchar('\n');
    }
    LocalFree(a);
    return 0;
}
