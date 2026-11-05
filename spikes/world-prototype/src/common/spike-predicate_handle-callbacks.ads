--  Spike.Predicate_Handle.Callbacks: mirrors the shipped Callbacks spec, with
--  the SPARK status fixed (study F1): the spec is SPARK On so SPARK callers can
--  name Evaluate; only the body is SPARK_Mode Off (boundary B-CB-1).
--  Evaluate is a procedure with Global => (In_Out => Spike.User_Code.World).
with Spike.Context;
with Spike.Text;
with Spike.User_Code;

package Spike.Predicate_Handle.Callbacks
  with SPARK_Mode
is

   type Predicate_Function is not null access function (Context : Spike.Context.Execution_Context) return Boolean;

   subtype Predicate_Status is Spike.Predicate_Handle.Predicate_Status;

   function To_Handle (Predicate : Predicate_Function) return Spike.Predicate_Handle.Handle;

   procedure Evaluate
     (Item              : Spike.Predicate_Handle.Handle;
      Context           : Spike.Context.Execution_Context;
      Status            : out Predicate_Status;
      Exception_Name    : out Spike.Text.Text_Type;
      Exception_Message : out Spike.Text.Text_Type)
   with Pre => not Spike.Predicate_Handle.Is_Null (Item), Global => (In_Out => Spike.User_Code.World);

end Spike.Predicate_Handle.Callbacks;
