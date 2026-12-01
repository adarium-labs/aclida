--  Client-literal proof probe for lot utf8-string-type U0 (ADR-0045 section 2).
--  Each procedure passes one kind of literal to a parameter of subtype
--  Aclida.UTF_8.UTF_8_String; GNATprove must prove the predicate check at the
--  call. Measurement only: workflow/utf8-string-type/u0-measurements.md.

package body Literal_Probe
  with SPARK_Mode
is

   procedure Consume (Text : Aclida.UTF_8.UTF_8_String) is null;

   --  (a) A short ASCII literal (15 octets).
   procedure Short_ASCII is
   begin
      Consume ("Prints the tree");
   end Short_ASCII;

   --  (b) A non-ASCII literal: e9 (2 octets), U+2192 and two CJK ideographs
   --  (3 octets each), 11 octets. The source is compiled without -gnatW8.
   procedure Non_ASCII is
   begin
      Consume ("é→日本");
   end Non_ASCII;

   --  (c) A 200-octet ASCII literal on one source line.
   procedure ASCII_200_One_Line is
   begin
      Consume
        ("Prints the dependency tree of the current project, one crate per line, indented by depth. Pinned crates are marked with an asterisk; use --depth to limit output and --json for a machine-readable form.");
   end ASCII_200_One_Line;

   --  (c) The same 200 octets as static pieces joined by "&", as a client
   --  that keeps a 120-column limit writes it.
   procedure ASCII_200_Pieces is
   begin
      Consume
        ("Prints the dependency tree of the current project, one crate"
        & " per line, indented by depth. Pinned crates are marked with "
        & "an asterisk; use --depth to limit output and --json for a ma"
        & "chine-readable form.");
   end ASCII_200_Pieces;

   --  (c, non-ASCII) A 200-octet literal mixing ASCII with 2-, 3- and 4-octet
   --  sequences, as static pieces.
   procedure Mixed_200_Pieces is
   begin
      Consume
        ("Affiche l'arbre des dépendances → 日本語の"
        & "ヘルプ; café, naïve, Ærø, Ελληνικά,"
        & " 🙂. Prints the tree of crates, one per line; --"
        & "depth limits it, --json gives JSON. See --help too"
        & ".");
   end Mixed_200_Pieces;

   --  Concatenation of two UTF_8_String values, the prover unaided.
   procedure Concatenation_Unaided (Left, Right : Aclida.UTF_8.UTF_8_String) is
   begin
      Consume (Left & Right);
   end Concatenation_Unaided;

   --  Concatenation of two UTF_8_String values with the ghost lemma.
   procedure Concatenation_With_Lemma (Left, Right : Aclida.UTF_8.UTF_8_String) is
   begin
      Aclida.UTF_8.Lemma_Concatenation (Left, Right);
      Consume (Left & Right);
   end Concatenation_With_Lemma;

end Literal_Probe;
