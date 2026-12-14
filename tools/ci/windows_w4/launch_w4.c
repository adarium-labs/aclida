/*
 * launch_w4.c - UTF-16 launcher of the W4 Windows ingress check (lot U3w).
 *
 * Starts ingress_probe.exe (libs/common/tests/ingress_probe) with CreateProcessW: the command line is
 * given as UTF-16 units, the environment of the child is a block built here (the parent's block minus the
 * names this check manages, plus the extra variables of the mode, sorted by name as CreateProcessW requires).
 * The probe output is copied to the output file, after a line naming the mode (or one VECTOR and RAW line per vector).
 *
 * Usage: launch_w4 <mode> <ingress_probe.exe> <workdir> <vectors.txt | -> <out.txt>
 *   mode  vectors          the 20 command-line vectors, environment ACLIDA_PROBE_NONBMP, ACLIDA_PROBE_EMPTY
 *         no-color-set     no arguments, NO_COLOR=1
 *         no-color-empty   no arguments, NO_COLOR= (present and empty)
 *         fname-absent     no arguments, ACLIDA_PROBE_OPEN = <workdir>\fname\U+1F600.txt, GNAT_CODE_PAGE absent
 *         fname-utf8       as fname-absent, GNAT_CODE_PAGE=65001 (child environment only)
 *         env-block        ACLIDA_PROBE_NONBMP (U+1F600), ACLIDA_PROBE_EMPTY= (present and empty),
 *                          ACLIDA_PROBE_SURROGATE (a lone U+D800), ACLIDA_PROBE_WITNESS=1, and a nameless
 *                          entry "=ACLIDA_HIDDEN=1"; the iteration must visit the three named variables only
 *
 * Vector lines: a \uXXXX escape (exactly four hex digits) is one UTF-16 unit; any other byte is UTF-8 text
 * (a 4-octet sequence becomes a surrogate pair). A truncated escape or UTF-8 sequence, a line over 4095 bytes or
 * a path or command line over 8191 units is rejected: message on stderr, exit status 1.
 * The launcher's own environment is never changed.
 * Build: gcc -municode -O2 -Wall -o launch_w4.exe launch_w4.c -lkernel32
 * Exit status: 0 when every launch ran (its outcome is in the output file), 1 on a setup failure.
 */

#define UNICODE
#define _UNICODE
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>

#define MAXU 8192
#define LINEMAX 4096
#define ENVMAX 65536
#define ENVENTRIES 4096

/* U+1F600 as its UTF-16 surrogate pair. */
static const wchar_t SMILEY_UNITS[] = L"\xD83D\xDE00";
/* A lone high surrogate, U+D800: no scalar value, WTF-8 keeps it as ED A0 80. */
static const wchar_t LONE_SURROGATE_UNITS[] = L"\xD800";
static wchar_t VAR_SURROGATE[64];
static wchar_t VAR_WITNESS[] = L"ACLIDA_PROBE_WITNESS=1";
static wchar_t VAR_HIDDEN[] = L"=ACLIDA_HIDDEN=1";

static wchar_t ENV_BLOCK[ENVMAX];
static wchar_t VAR_NONBMP[64];
static wchar_t VAR_EMPTY[] = L"ACLIDA_PROBE_EMPTY=";
static wchar_t VAR_NO_COLOR_SET[] = L"NO_COLOR=1";
static wchar_t VAR_NO_COLOR_EMPTY[] = L"NO_COLOR=";
static wchar_t VAR_CODE_PAGE[] = L"GNAT_CODE_PAGE=65001";
static wchar_t VAR_OPEN[MAXU];
static wchar_t PATH_GLOBDIR[MAXU];
static wchar_t PATH_FNAME_DIR[MAXU];
static wchar_t PATH_FNAME[MAXU];
static wchar_t UNITS[MAXU];
static wchar_t CMD[MAXU];

static int hexval(int c)
{
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

/* UTF-8 line -> UTF-16 units, NUL-terminated. Returns the number of units, or -1 when the line is rejected:
 * a \u escape cut short by the end of the line (fewer than four characters after \u, all hexadecimal), a stray or
 * truncated UTF-8 sequence (a continuation byte missing or not 10xxxxxx), a code point above U+10FFFF, or
 * more units than fit in max. Nothing is read past the terminating NUL. A \u followed by a non-hexadecimal
 * character within its first four is literal text (the path "C:\aclida-ci\u3w-probe"). */
static int decode_line(const unsigned char *s, wchar_t *out, int max)
{
    int n = 0;
    while (*s) {
        if (n + 3 > max) return -1;
        if (s[0] == '\\' && s[1] == 'u') {
            int k, v = 0;
            for (k = 0; k < 4 && hexval(s[2 + k]) >= 0; k++) v = (v << 4) | hexval(s[2 + k]);
            if (k == 4) {
                out[n++] = (wchar_t)v;
                s += 6;
                continue;
            }
            if (s[2 + k] == 0) return -1;
        }
        {
            unsigned long cp;
            int len, k;
            unsigned char c = *s;
            if (c < 0x80)                { cp = c;        len = 1; }
            else if ((c & 0xE0) == 0xC0) { cp = c & 0x1F; len = 2; }
            else if ((c & 0xF0) == 0xE0) { cp = c & 0x0F; len = 3; }
            else if ((c & 0xF8) == 0xF0) { cp = c & 0x07; len = 4; }
            else return -1;
            for (k = 1; k < len; k++) {
                if ((s[k] & 0xC0) != 0x80) return -1;
                cp = (cp << 6) | (s[k] & 0x3F);
            }
            if (cp > 0x10FFFF) return -1;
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

/* dst = a + b, or dst = a + b + c; 0 (dst untouched past its start) when the result does not fit in cap units. */
static int join3(wchar_t *dst, size_t cap, const wchar_t *a, const wchar_t *b, const wchar_t *c)
{
    size_t la = wcslen(a), lb = wcslen(b), lc = c ? wcslen(c) : 0;
    if (la + lb + lc >= cap) { dst[0] = 0; return 0; }
    memcpy(dst, a, la * sizeof(wchar_t));
    memcpy(dst + la, b, lb * sizeof(wchar_t));
    if (c) memcpy(dst + la + lb, c, lc * sizeof(wchar_t));
    dst[la + lb + lc] = 0;
    return 1;
}

static void put_units(FILE *f, const wchar_t *s)
{
    int first = 1;
    for (; *s; s++) {
        if (!first) fputc(' ', f);
        first = 0;
        fprintf(f, "%04X", (unsigned)(unsigned short)*s);
    }
}

/* True for the entries of the parent's block that the child must not inherit (NAME=VALUE). */
static int is_managed(const wchar_t *entry)
{
    const wchar_t *eq = wcschr(entry + 1, L'=');
    size_t n = eq ? (size_t)(eq - entry) : wcslen(entry);
    if (n == 8 && _wcsnicmp(entry, L"NO_COLOR", 8) == 0) return 1;
    if (n == 14 && _wcsnicmp(entry, L"GNAT_CODE_PAGE", 14) == 0) return 1;
    if (n >= 13 && _wcsnicmp(entry, L"ACLIDA_PROBE_", 13) == 0) return 1;
    return 0;
}

/* Length of the name of an entry: up to the first '=' after the first character (hidden "=C:=..." keep theirs). */
static size_t name_length(const wchar_t *entry)
{
    const wchar_t *eq = wcschr(entry + 1, L'=');
    return eq ? (size_t)(eq - entry) : wcslen(entry);
}

static int same_name(const wchar_t *a, const wchar_t *b)
{
    size_t la = name_length(a);
    return la == name_length(b) && CompareStringOrdinal(a, (int)la, b, (int)la, TRUE) == CSTR_EQUAL;
}

/* Win32 order of an environment block: by name, ordinal, case-insensitive (qsort comparator). */
static int compare_entries(const void *x, const void *y)
{
    const wchar_t *a = *(const wchar_t *const *)x;
    const wchar_t *b = *(const wchar_t *const *)y;
    int r = CompareStringOrdinal(a, (int)name_length(a), b, (int)name_length(b), TRUE);
    return r - CSTR_EQUAL;
}

/* The child's environment block, sorted by name as CreateProcessW requires: the parent's entries minus the
 * managed names and the names the mode defines, plus the extras (a mode removes a variable by not listing it). */
static wchar_t *build_env(wchar_t **extras, int count)
{
    LPWCH src = GetEnvironmentStringsW();
    const wchar_t *p = src;
    const wchar_t *entries[ENVENTRIES];
    wchar_t *dst = ENV_BLOCK;
    size_t room = ENVMAX;
    int n = 0, i, j;

    if (!src) return NULL;
    while (*p) {
        int skip = is_managed(p);
        for (j = 0; j < count && !skip; j++) skip = same_name(p, extras[j]);
        if (!skip) {
            if (n >= ENVENTRIES - count) { FreeEnvironmentStringsW(src); return NULL; }
            entries[n++] = p;
        }
        p += wcslen(p) + 1;
    }
    for (i = 0; i < count; i++) entries[n++] = extras[i];
    qsort(entries, (size_t)n, sizeof entries[0], compare_entries);
    for (i = 0; i < n; i++) {
        size_t len = wcslen(entries[i]) + 1;
        if (len >= room) { FreeEnvironmentStringsW(src); return NULL; }
        memcpy(dst, entries[i], len * sizeof(wchar_t));
        dst += len;
        room -= len;
    }
    FreeEnvironmentStringsW(src);
    if (room < 1) return NULL;
    *dst = 0;
    return ENV_BLOCK;
}

static int ensure_dir(const wchar_t *path)
{
    if (CreateDirectoryW(path, NULL)) return 1;
    return GetLastError() == ERROR_ALREADY_EXISTS;
}

static int touch(const wchar_t *path)
{
    HANDLE h = CreateFileW(path, GENERIC_WRITE, 0, NULL, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    if (h == INVALID_HANDLE_VALUE) return 0;
    CloseHandle(h);
    return 1;
}

/* Starts the probe on one command line and copies its output, then an EXIT or TIMEOUT line.
 * Returns 0 when the command line does not fit (nothing is launched), 1 otherwise. */
static int run_probe(const wchar_t *probe, const wchar_t *cwd, const wchar_t *cmdline,
                      wchar_t *env, FILE *out)
{
    SECURITY_ATTRIBUTES sa = { sizeof(sa), NULL, TRUE };
    HANDLE rd, wr, nul;
    STARTUPINFOW si;
    PROCESS_INFORMATION pi;
    DWORD got, rc, err;
    char buf[4096];
    BOOL ok;

    if (!join3(CMD, MAXU, cmdline, L"", NULL)) {
        fprintf(stderr, "a command line does not fit in %d units\n", MAXU);
        return 0;
    }

    if (!CreatePipe(&rd, &wr, &sa, 0)) {
        fprintf(out, "PIPE_FAILED %lu\n", GetLastError());
        return 1;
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

    ok = CreateProcessW(probe, CMD, NULL, NULL, TRUE, CREATE_UNICODE_ENVIRONMENT, env, cwd, &si, &pi);
    err = GetLastError();
    CloseHandle(wr);
    CloseHandle(nul);
    if (!ok) {
        fprintf(out, "LAUNCH_FAILED GetLastError=%lu\n", err);
        CloseHandle(rd);
        return 1;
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
    return 1;
}

int wmain(int argc, wchar_t **argv)
{
    const wchar_t *mode, *probe, *work, *vectors_path, *out_path;
    wchar_t *extras[5];
    int count = 0, k = 0;
    FILE *in = NULL, *out;
    char line[LINEMAX];
    wchar_t *env;

    if (argc != 6) {
        fprintf(stderr, "usage: launch_w4 <mode> <ingress_probe.exe> <workdir> <vectors.txt|-> <out.txt>\n");
        return 1;
    }
    mode = argv[1];
    probe = argv[2];
    work = argv[3];
    vectors_path = argv[4];
    out_path = argv[5];

    /* The directories and the files the launches need, under the work directory only. A path that does
     * not fit its buffer is refused, never truncated. */
    if (!join3(PATH_GLOBDIR, MAXU, work, L"\\globdir", NULL) || !join3(PATH_FNAME_DIR, MAXU, work, L"\\fname", NULL)) {
        fprintf(stderr, "the work directory path is too long\n");
        return 1;
    }
    if (!ensure_dir(PATH_GLOBDIR) || !ensure_dir(PATH_FNAME_DIR)) {
        fprintf(stderr, "cannot create the work directories\n");
        return 1;
    }
    {
        wchar_t p[MAXU];
        int i;
        for (i = 1; i <= 2; i++) {
            wchar_t name[] = L"\\0.txt";
            name[1] = (wchar_t)(L'0' + i);
            if (!join3(p, MAXU, PATH_GLOBDIR, name, NULL) || !touch(p)) {
                fprintf(stderr, "cannot create a file of the glob directory\n");
                return 1;
            }
        }
    }
    {
        wchar_t name[16];
        if (!join3(name, 16, L"\\", SMILEY_UNITS, L".txt") || !join3(PATH_FNAME, MAXU, PATH_FNAME_DIR, name, NULL)) {
            fprintf(stderr, "the work directory path is too long\n");
            return 1;
        }
    }
    if (!touch(PATH_FNAME)) {
        fprintf(stderr, "cannot create the file whose name is U+1F600\n");
        return 1;
    }

    /* The extra variables of the mode. */
    if (!join3(VAR_NONBMP, 64, L"ACLIDA_PROBE_NONBMP=", SMILEY_UNITS, NULL)
        || !join3(VAR_OPEN, MAXU, L"ACLIDA_PROBE_OPEN=", PATH_FNAME, NULL)
        || !join3(VAR_SURROGATE, 64, L"ACLIDA_PROBE_SURROGATE=", LONE_SURROGATE_UNITS, NULL)) {
        fprintf(stderr, "the work directory path is too long\n");
        return 1;
    }

    if (wcscmp(mode, L"vectors") == 0) {
        extras[count++] = VAR_NONBMP;
        extras[count++] = VAR_EMPTY;
    } else if (wcscmp(mode, L"no-color-set") == 0) {
        extras[count++] = VAR_NO_COLOR_SET;
    } else if (wcscmp(mode, L"no-color-empty") == 0) {
        extras[count++] = VAR_NO_COLOR_EMPTY;
    } else if (wcscmp(mode, L"fname-absent") == 0) {
        extras[count++] = VAR_OPEN;
    } else if (wcscmp(mode, L"fname-utf8") == 0) {
        extras[count++] = VAR_OPEN;
        extras[count++] = VAR_CODE_PAGE;
    } else if (wcscmp(mode, L"env-block") == 0) {
        extras[count++] = VAR_NONBMP;
        extras[count++] = VAR_EMPTY;
        extras[count++] = VAR_SURROGATE;
        extras[count++] = VAR_WITNESS;
        extras[count++] = VAR_HIDDEN;
    } else {
        fprintf(stderr, "unknown mode\n");
        return 1;
    }

    env = build_env(extras, count);
    if (!env) {
        fprintf(stderr, "the environment block does not fit\n");
        return 1;
    }
    out = _wfopen(out_path, L"wb");
    if (!out) {
        fprintf(stderr, "cannot open the output file\n");
        return 1;
    }

    if (wcscmp(mode, L"vectors") == 0) {
        in = _wfopen(vectors_path, L"rb");
        if (!in) {
            fprintf(stderr, "cannot open the vectors file\n");
            fclose(out);
            return 1;
        }
        while (fgets(line, sizeof line, in)) {
            size_t len = strlen(line);
            int units;
            if (len && line[len - 1] != '\n' && !feof(in)) {
                fprintf(stderr, "vector %d: line longer than %d bytes\n", k + 1, LINEMAX - 1);
                fclose(in);
                fclose(out);
                return 1;
            }
            while (len && (line[len - 1] == '\n' || line[len - 1] == '\r')) line[--len] = 0;
            if (!len) continue;
            k++;
            units = decode_line((const unsigned char *)line, UNITS, MAXU);
            if (units < 0) {
                fprintf(stderr, "vector %d: truncated or malformed line rejected\n", k);
                fclose(in);
                fclose(out);
                return 1;
            }
            fprintf(out, "VECTOR %d\nRAW ", k);
            put_units(out, UNITS);
            fprintf(out, "\n");
            if (!run_probe(probe, PATH_GLOBDIR, UNITS, env, out)) {
                fclose(in);
                fclose(out);
                return 1;
            }
        }
        fclose(in);
    } else {
        fprintf(out, "MODE %ls\n", mode);
        if (!run_probe(probe, PATH_GLOBDIR, L"probe", env, out)) {
            fclose(out);
            return 1;
        }
    }
    fclose(out);
    return 0;
}
