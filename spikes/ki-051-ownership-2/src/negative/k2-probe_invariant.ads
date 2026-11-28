--  T1 probe: can the object invariant of a binding (its environment is owned)
--  be a Type_Invariant on a tagged private type, the non-dispatching route?
package K2.Probe_Invariant
  with SPARK_Mode
is
   type Binding is tagged private;

   function Ok (B : Binding) return Boolean;

private

   type Binding is tagged record
      X, Y : Integer := 0;
   end record
   with Type_Invariant => X = Y;

   function Ok (B : Binding) return Boolean
   is (B.X = B.Y);

end K2.Probe_Invariant;
