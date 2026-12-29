# Write a Translator and Handle Its Failures

Use this guide to install a translation callback that renders framework
messages in another language, to leave some messages in English without
losing the rest of the output, and to know what the framework does when your
callback raises an exception.

The callback contract is in the [i18n reference](../reference/api-i18n.md).
The decisions behind the failure contract are in
[ADR-0042](../../adr/0042-callback-carriers-documented-off-boundary.md)
(amendment of 2026-11-17) and in the [i18n tech spec](../../tech-specs/i18n.md),
section 7.

> **Status.** The failure contract below is the target of T3-11. The call-site
> containment and the guard are in place. The run-level part (the numbered
> `callback-error` report and exit code 3 for a run) lands with lot 4 of the
> study. Until then, a raising translator still propagates out of `Run`.

## 1. Write the Callback

A callback receives one `Translation_Request` and returns the text to render.
It is a library-level function, and you install it on the root command:

```ada
function Translate (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
begin
   if Aclida.CLI.I18n.Msgid (Request) = "Options:" then
      return "Options :";
   end if;

   --  Every other message keeps its English text, with its placeholders filled.
   return Aclida.CLI.I18n.Compose_Identity (Request);
end Translate;

Root.Set_Translation_Function (App, Translate'Access);
```

## 2. Handle Missing Entries

A catalogue that does not know a message should return the English text. Two
framework helpers do that without you writing the rules:

- **The msgid fallback.** Return `Msgid (Request)` for a message you do not
  translate. For a plural message, `Msgid (Request)` is the singular form, so a
  missing plural entry shows the singular text. Choose the form with
  `Request.N` yourself if you need a different text.
- **`Compose_Identity`.** It returns the English text with the parameters
  filled in: the plural form is picked by `N = 1`, and each `{k}` placeholder
  is replaced by `Param (Request, k + 1)`. Use it as the fallback in your callback
  whenever you do not translate a message. A plain `Msgid (Request)` would show
  `{0}` unexpanded for a parameterized message.

Do not build the text from the msgid yourself: the framework passes the
parameters unformatted, and the placeholder order is the published one for
each message (see the [i18n tech spec](../../tech-specs/i18n.md), section 4.6).

## 3. Know What Happens When the Callback Raises

Your callback is user code, and the framework contains its failures at the
call site. Within a run:

1. **The call returns its default text.** The default is the English text the
   framework would have rendered: the msgid for a plain message, the filled
   text for a parameterized one, and the count-driven text for a plural one.
   The message is never shown with `{0}` or the raw msgid of a template.
2. **The translator is off for the rest of the run.** After the first failure,
   the framework does not call your callback again in that run. Every later
   message is English. A later `--help` in the same run does not re-enable it.
3. **The failure is reported.** The run records one `callback-error` error
   with the exception name and its message (bounded to 200 characters), and
   the run exits with code 3, decided by the lowest-numbered error. A failure
   that happens after an earlier error does not change the exit code.

Outside a run, for example in a program that calls `Generate_Help` directly,
there is no report and no exit code. The exception propagates to your code,
as with any other callback you install.

To keep the output useful while you develop a translator:

- Run the program once with the callback installed and check the `callback-error`
  line on standard error. It names the exception and its message.
- Keep the callback free of work that can raise: look up the catalogue first,
  and return `Compose_Identity (Request)` for every message you do not handle.

## 4. Protect Sensitive Values

A translator receives parameters as-is. If a parameter comes from an
environment variable or another source you mark as sensitive, the framework
passes it to the callback redacted (`<redacted>`), and it masks the message of
a `callback-error` report that names a sensitive argument. Do not rely on the
callback to hide a value it has already received: treat the parameters as text
you may print. The matching rules (simple case folding; on the `standard` back
end, 25 code points such as U+0130 are compared as they are) are described in
the [API validation reference](../reference/api-validation.md#sensitive-values).

## See Also

- [Internationalization reference](../reference/api-i18n.md)
- [ADR-0042](../../adr/0042-callback-carriers-documented-off-boundary.md): the failure contract
- [ADR-0027](../../adr/0027-i18n-framework-agnostic-translation-seam.md): the seam
- [Declare Exit Codes](declare-exit-codes.md)
