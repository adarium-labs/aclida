--  Model B+Init: non-volatile World with an Initializes aspect and no body.
--  Added to test whether Initializes removes the flow warning of model B.
package Spike.User_Code
  with SPARK_Mode, Abstract_State => World, Initializes => World
is

end Spike.User_Code;
