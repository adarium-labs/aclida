#define UNICODE
#define _UNICODE
#include <windows.h>
#include <stdio.h>
#include <string.h>
#include <wchar.h>

#define MAXU   8192
#define LINEMAX 4096

static const wchar_t *APP[2] = {
    L"C:\\aclida-ci\\u3w-probe\\ada_probe.exe",
    L"C:\\aclida-ci\\u3w-probe\\c_probe.exe"
};
static const char *NAMES[2] = { "ada", "crt" };
static const wchar_t *CWD = L"C:\\aclida-ci\\u3w-probe\\globdir";

static int hexval(int c)
{
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

/* UTF-8 line -> UTF-16 units. Only \uXXXX (exactly 4 hex) is an escape; everything else is literal. */
static int decode_line(const unsigned char *s, wchar_t *out, int max)
{
    int n = 0;
    while (*s) {
        if (n + 2 >= max) break;
        if (s[0] == '\\' && s[1] == 'u' && hexval(s[2]) >= 0 && hexval(s[3]) >= 0
            && hexval(s[4]) >= 0 && hexval(s[5]) >= 0) {
            out[n++] = (wchar_t)((hexval(s[2]) << 12) | (hexval(s[3]) << 8)
                                 | (hexval(s[4]) << 4) | hexval(s[5]));
            s += 6;
            continue;
        } else {
            unsigned long cp;
            int len, k;
            unsigned char c = *s;
            if (c < 0x80)              { cp = c;        len = 1; }
            else if ((c & 0xE0) == 0xC0) { cp = c & 0x1F; len = 2; }
            else if ((c & 0xF0) == 0xE0) { cp = c & 0x0F; len = 3; }
            else                       { cp = c & 0x07; len = 4; }
            for (k = 1; k < len; k++) cp = (cp << 6) | (s[k] & 0x3F);
            s += len;
            if (cp >= 0x10000) {
                cp -= 0x10000;
                out[n++] = (wchar_t)(0xD800 | (cp >> 10));
                out[n++] = (wchar_t)(0xDC00 | (cp & 0x3FF));
            } else {
                out[n++] = (wchar_t)cp;
            }
        }
    }
    out[n] = 0;
    return n;
}

static void put_hex(FILE *f, const wchar_t *s)
{
    int first = 1;
    for (; *s; s++) {
        if (!first) fputc(' ', f);
        first = 0;
        fprintf(f, "%04X", (unsigned)(unsigned short)*s);
    }
}

static void run_probe(int idx, const wchar_t *cmdline, FILE *out)
{
    SECURITY_ATTRIBUTES sa = { sizeof(sa), NULL, TRUE };
    HANDLE rd, wr, nul;
    STARTUPINFOW si;
    PROCESS_INFORMATION pi;
    wchar_t cmd[MAXU];
    DWORD got, rc, err;
    char buf[4096];
    BOOL ok;

    wcsncpy(cmd, cmdline, MAXU - 1);
    cmd[MAXU - 1] = 0;

    if (!CreatePipe(&rd, &wr, &sa, 0)) {
        fprintf(out, "PIPE_FAILED %lu\n", GetLastError());
        return;
    }
    SetHandleInformation(rd, HANDLE_FLAG_INHERIT, 0);
    nul = CreateFileW(L"NUL", GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, &sa,
                      OPEN_EXISTING, 0, NULL);

    memset(&si, 0, sizeof si);
    si.cb = sizeof si;
    si.dwFlags = STARTF_USESTDHANDLES;
    si.hStdInput = nul;
    si.hStdOutput = wr;
    si.hStdError = wr;
    memset(&pi, 0, sizeof pi);

    ok = CreateProcessW(APP[idx], cmd, NULL, NULL, TRUE, 0, NULL, CWD, &si, &pi);
    err = GetLastError();
    CloseHandle(wr);
    CloseHandle(nul);
    if (!ok) {
        fprintf(out, "LAUNCH_FAILED GetLastError=%lu\n", err);
        CloseHandle(rd);
        return;
    }
    for (;;) {
        if (!ReadFile(rd, buf, sizeof buf, &got, NULL)) {
            err = GetLastError();
            if (err != ERROR_BROKEN_PIPE) fprintf(out, "READ_ERR %lu\n", err);
            break;
        }
        fwrite(buf, 1, got, out);
    }
    CloseHandle(rd);
    if (WaitForSingleObject(pi.hProcess, 10000) == WAIT_TIMEOUT) {
        TerminateProcess(pi.hProcess, 1);
        fprintf(out, "TIMEOUT\n");
    } else {
        GetExitCodeProcess(pi.hProcess, &rc);
        fprintf(out, "EXIT %lu\n", rc);
    }
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
}

int main(void)
{
    FILE *in = fopen("vectors.txt", "rb");
    FILE *out = fopen("results.txt", "wb");
    char line[LINEMAX];
    static wchar_t units[MAXU];
    int k = 0, i;
    size_t L;

    if (!in || !out) {
        fprintf(stderr, "open failed\n");
        return 1;
    }
    while (fgets(line, sizeof line, in)) {
        L = strlen(line);
        while (L && (line[L - 1] == '\n' || line[L - 1] == '\r')) line[--L] = 0;
        if (!L) continue;
        k++;
        decode_line((const unsigned char *)line, units, MAXU);
        fprintf(out, "VECTOR %d\nRAW ", k);
        put_hex(out, units);
        fprintf(out, "\n");
        for (i = 0; i < 2; i++) {
            fprintf(out, "PROBE %s\n", NAMES[i]);
            run_probe(i, units, out);
        }
    }
    fclose(in);
    fclose(out);
    return 0;
}
