-------------------------------------------------------------------------------
--  Aclida.CLI.Translator_Failure - Run State of a Failing Translator (Framework Only)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The state a run keeps when the host translator raises: the guard that turns
--  the translator off after its first failure, the failure policy, and the
--  observer that is told of the failure.
--
--  @description
--  This is a PRIVATE child of Aclida.CLI, on the pattern of Aclida.CLI.Recording:
--  only the units under Aclida.CLI can name it. An application or a translator
--  cannot clear the guard, switch the policy to Fallback, or replace the
--  observer (tests/scripts/check_framework_only.sh checks the Recording child;
--  the compiler rejects a with clause on this one from outside Aclida.CLI).
--
--  The state is run-scoped. Activate does not touch it (ADR-0042, section 3.3),
--  so an in-run help request cannot re-enable a broken translator.
--
--  External Effects: None (process-wide state, with the same single-threaded
--                    assumption as Run).
--  SPARK Status:     SPARK_Mode Off.
--
--  Architecture:
--    - ADR-0042: Translator failure containment (record-and-contain)
--    - ADR-0027: Framework-agnostic translation seam

with Aclida.CLI.I18n;
with Aclida.UTF_8;

private package Aclida.CLI.Translator_Failure
  with SPARK_Mode => Off
is

   --  True once the translator raised during the current run: no further
   --  translator call is made until the guard is cleared.
   function Translator_Disabled return Boolean;

   procedure Set_Translator_Disabled (Disabled : Boolean);

   --  The policy a helper applies to a raising translator (Propagate outside a
   --  run).
   function Current_Policy return Aclida.CLI.I18n.Failure_Policy;

   procedure Set_Policy (Policy : Aclida.CLI.I18n.Failure_Policy);

   --  The observer told of each contained failure, or null (silent).
   function Current_Observer return Aclida.CLI.I18n.Failure_Observer;

   procedure Set_Observer (Observer : Aclida.CLI.I18n.Failure_Observer);

   --  The marker a translator sees in place of a sensitive value, and that the
   --  failure report shows in place of the exception message of a consultation
   --  that carried one (llr_16_i18n.11, llr_17_env.23).
   Redaction_Marker : constant String := "<redacted>";

   --  Register Value as the value of an effectively sensitive argument of the
   --  current run.  An empty value is ignored.  The registry is run-scoped: the
   --  run clears it when it starts and when it ends, and it holds a copy that
   --  only Redact and Redact_Text read.
   procedure Add_Sensitive_Value (Value : Aclida.UTF_8.UTF_8_String);

   procedure Clear_Sensitive_Values;

   --  Redaction of the parameters of a request, for the parameters that the
   --  framework builds from a value it knows (a converted value, a token).  A
   --  parameter is replaced, whole, by Redaction_Marker when it EQUALS a
   --  registered value or holds one as a whole delimited occurrence: the
   --  characters around it are not letters or digits of ASCII (a quote, a
   --  space, a comma, an '=', the start or the end of the parameter), or the
   --  edge of the value itself is not a letter or a digit.  The comparison
   --  ignores case, so a case-folded value is recognised.  A parameter that only
   --  contains the value inside a word (a short secret "a" inside "alpha") is
   --  untouched.  Redacted is True when a parameter was replaced, or was already
   --  the marker (a site that redacts before it translates).  The default text
   --  of the caller is not touched: the framework masks it where it masked it
   --  before.
   procedure Redact (Request : in out Aclida.CLI.I18n.Translation_Request; Redacted : out Boolean);

   --  Redaction of an OPAQUE text, one the framework does not format: the
   --  message of a user callback that may echo a value anywhere (an exception
   --  message, a hook error), or a join of tokens.  Every occurrence of every
   --  registered value is replaced by Redaction_Marker, inside words too and
   --  whatever the case: never leaking has priority over keeping the text.  A text
   --  that was cut at its bound (it ends with the truncation marker of
   --  Aclida.CLI.Context) also loses the end of the cut part when it is the
   --  beginning of a value.  The parameters that are built from such a text call
   --  this at the place where the text is taken, before it is bounded, quoted or
   --  joined by anything else.
   function Redact_Text (Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   --  Redact_Text over the octets of a text that need not be UTF-8 (the message of an exception),
   --  the masking applying to those octets themselves: the caller repairs the result afterwards,
   --  so that a value cannot hide behind an ill-formed subpart that the repair would replace.
   function Redact_Octets (Octets : String) return String;

   --  Longest message the observer receives, in octets (UTF-8, ADR-0045).
   Max_Failure_Text : constant := 200;

   --  The text handed to the observer: Message itself when it is at most
   --  Max_Failure_Text octets, else its longest complete UTF-8 prefix within that
   --  bound (A-U5c-5: a character cut in two is dropped whole, and no marker is
   --  added).  A message that fits comes back unchanged (its bounds too); a cut
   --  one is a 1-based prefix.  Total: no precondition, no exception.
   function Bounded_Message (Message : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with Post => Bounded_Message'Result'Length <= Max_Failure_Text or else Bounded_Message'Result = Message;

end Aclida.CLI.Translator_Failure;
