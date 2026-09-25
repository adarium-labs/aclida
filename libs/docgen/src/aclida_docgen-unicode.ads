-------------------------------------------------------------------------------
--  aclida_docgen - Unicode: UTF-8 codec and roff scalar image
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Unicode
--
--  Purpose:
--    The single home of the UTF-8 machinery the generic documentation tool
--    needs on both sides of the pipeline (tech spec §3.3): the strict JSON
--    reader decodes JSON \uXXXX escapes (including surrogate pairs) into
--    UTF-8 bytes with Encode/Decode_Next, and the man renderer re-encodes
--    decoded scalars into groff \[uXXXX] escapes with Roff_Image.  The
--    Markdown renderer emits the decoded UTF-8 bytes verbatim (FUNC-MKDN-017).
--
--  Crate Note (schema-only tool crate):
--    This is a child of the library package Aclida_Docgen (the
--    documentation-only crate root, aclida_docgen.ads); the thin glue main
--    procedure lives in aclida_docgen_main.adb (unit Aclida_Docgen_Main,
--    binary "aclida-doc").  The crate MUST NOT compile against any Aclida
--    CLI.* unit (REQ-MKDN-001 / REQ-MAN-002); only libs/common's
--    Aclida.Results is used.  Sibling modules: Errors, Options, Model,
--    Json_Reader, Writer, Filename, Renderer, Roff_Escape, Roff,
--    Man_Renderer, Markdown_Escape, Markdown, Markdown_Renderer.
--
--  Responsibilities:
--    * Code_Point: the Unicode scalar-value domain 0 .. 0x10_FFFF, with
--      Is_Scalar rejecting the UTF-16 surrogate block.
--    * Encode: a scalar -> its 1..4 UTF-8 bytes.
--    * Decode_Next: the scalar starting at an index of a UTF-8 byte string,
--      advancing the index past it (Ok = False on a malformed sequence).
--    * Is_Valid_UTF8: whole-string well-formedness (no overlongs, no
--      surrogates, no truncated sequences).
--    * Roff_Image: the man render side's scalar image — "\[u" + lowercase
--      hex + "]", zero-padded to 4 digits for BMP scalars and minimal-width
--      for astral scalars (golden-preserving, tech spec §3.3/§3.5).
--
--  Design Notes (golden neutrality, tech spec §3.3/§3.5):
--    Roff_Image is the exact inverse of the reader's decode for the pinned
--    dump corpus: \u0080 -> scalar 0x80 -> "\[u0080]", and the surrogate
--    pair \ud83d\ude00 -> scalar 0x1F600 -> "\[u1f600]".  The zero-pad-to-4
--    rule for BMP is the behaviour the committed man goldens prove (and is
--    what golden neutrality requires); it supersedes the man tech-spec's
--    earlier "no leading zeros" prose for Unicode_Escape.  Plain String is
--    used byte-for-byte (the tool's single-backend contract, §11); no
--    Character_Type appears at any boundary.
--
--  Requirements Coverage:
--    * FUNC-MKDN-017 — decode \uXXXX escapes (including surrogate pairs) so
--      the emitted Markdown carries the original characters losslessly.
--      @relation(FUNC-MKDN-017)
--    * FUNC-MAN-014 / REQ-MAN-004 — the lossless pure-ASCII \[uXXXX] man
--      output mechanism (Roff_Image).
--      @relation(FUNC-MAN-014)
--    * REQ-MKDN-001 — shared schema core module (one Unicode codec for the
--      reader and both renderers).
--      @relation(REQ-MKDN-001)
--
--  External Effects: None (pure functions).
--  Thread Safety: Pure; no shared state.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).  Domain ranges are enforced
--    by explicit subtypes and Pre contracts; no exceptions.

package Aclida_Docgen.Unicode
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Scalar domain (tech spec §3.3)
   ---------------------------------------------------------------------------

   --  The Unicode scalar-value domain: every code point except the UTF-16
   --  surrogate block 0xD800..0xDFFF (rejected by Is_Scalar).
   subtype Code_Point is Natural range 0 .. 16#10_FFFF#;

   --  True when C is a Unicode scalar value (not a UTF-16 surrogate).
   --
   --  @relation(FUNC-MKDN-017)
   function Is_Scalar (C : Code_Point) return Boolean is
     (C < 16#D800# or else C > 16#DFFF#);

   ---------------------------------------------------------------------------
   --  UTF-8 codec (tech spec §3.3/§3.4)
   ---------------------------------------------------------------------------

   --  Encodes scalar C as its 1..4 UTF-8 bytes (the shortest form; no
   --  overlong encoding).  C must be a scalar.
   --
   --  @relation(FUNC-MKDN-017)
   function Encode (C : Code_Point) return String
   with
     Pre  => Is_Scalar (C),
     Post => Encode'Result'Length in 1 .. 4;

   --  Decodes the scalar starting at S(Index) and advances Index past its
   --  bytes.  Ok is False (and Index is left at the malformed byte) when the
   --  sequence is truncated, overlong, a surrogate, or otherwise invalid.
   --  Code is meaningful only when Ok is True.
   --
   --  @relation(FUNC-MKDN-017)
   procedure Decode_Next
     (S     : String;
      Index : in out Positive;
      Code  : out Code_Point;
      Ok    : out Boolean)
   with
     Pre  => S'Length > 0 and then Index in S'Range,
     Post => (if Ok then Is_Scalar (Code) and then Index > Index'Old);

   --  True when S is a well-formed UTF-8 byte sequence: every scalar is
   --  encoded in its shortest form, no surrogate or truncated sequence
   --  appears, and no byte outside a sequence is orphaned.  The empty
   --  string is valid.
   --
   --  @relation(FUNC-MKDN-017)
   function Is_Valid_UTF8 (S : String) return Boolean;

   ---------------------------------------------------------------------------
   --  Roff scalar image (man render side, tech spec §3.4)
   ---------------------------------------------------------------------------

   --  Renders scalar C as the groff Unicode escape "\[u" + lowercase hex +
   --  "]", zero-padded to 4 digits for BMP scalars (C <= 0xFFFF) and
   --  minimal-width for astral scalars (e.g. 0x00E9 -> "\[u00e9]",
   --  0x1F600 -> "\[u1f600]").  This is the golden-preserving producer used
   --  by Aclida_Docgen.Roff_Escape.Protect_Output_Line.
   --
   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   --  @relation(FUNC-MKDN-017)
   function Roff_Image (C : Code_Point) return String
   with
     Pre  => Is_Scalar (C),
     Post => Roff_Image'Result'Length >= 8
             and then Roff_Image'Result (Roff_Image'Result'First) = '\'
             and then Roff_Image'Result (Roff_Image'Result'First + 1) = '['
             and then Roff_Image'Result (Roff_Image'Result'First + 2) = 'u'
             and then Roff_Image'Result (Roff_Image'Result'Last) = ']';

end Aclida_Docgen.Unicode;
