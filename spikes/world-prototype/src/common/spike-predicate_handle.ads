--  Spike.Predicate_Handle: mirrors Aclida.CLI.Predicate_Handle (ADR-0042).
--  Handle is private; its full view, an access-to-function, is SPARK_Mode Off.
limited with Spike.Context;

package Spike.Predicate_Handle
  with SPARK_Mode
is

   type Handle is private;

   No_Handle : constant Handle;

   --  Outcome of one predicate call. Declared here, in SPARK, not in the
   --  SPARK_Mode Off Callbacks package: a SPARK caller cannot name an entity
   --  declared in Off code (spike finding, see the study note).
   type Predicate_Status is (Holds, Not_Holds, Raised);

   function Is_Null (Item : Handle) return Boolean;

private

   pragma SPARK_Mode (Off);

   type Handle is access function (Context : Spike.Context.Execution_Context) return Boolean;

   No_Handle : constant Handle := null;

   function Is_Null (Item : Handle) return Boolean
   is (Item = null);

end Spike.Predicate_Handle;
