# Security Policy

## Reporting a vulnerability

**Do not open a public issue or pull request for a security problem.**

Report it privately with GitHub Private Vulnerability Reporting: open the
repository's **Security** tab and choose **Report a vulnerability**
(<https://github.com/adarium-labs/aclida/security/advisories/new>).

Include, as far as you can:

- the commit SHA you tested;
- the GNAT and Alire versions, the operating system and the string backend
  (`standard`, `uxstring`, `vss`, `wide_string`, `wide_wide_string`);
- a minimal reproduction and the observed and expected behaviour;
- the impact you see (crash, memory safety, wrong output, denial of service).

## Supported versions

Aclida has no release yet. Only the `main` branch is maintained: fixes land on
`main`, and no earlier commit is supported.

## Response

We respond on a best-effort basis and aim to acknowledge a report as soon as
practical. No response time is guaranteed while the project is a work in
progress. We coordinate the fix and the disclosure date with the reporter.
