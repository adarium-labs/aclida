with Termicap.Capabilities;

package body Aclida.Defaults is

   function Title_Options_Default return String_Type is
   begin
      return To_String_Type ("Options:");
   end Title_Options_Default;

   function Title_Arguments_Default return String_Type is
   begin
      return To_String_Type ("Arguments:");
   end Title_Arguments_Default;

   function Title_Commands_Default return String_Type is
   begin
      return To_String_Type ("Commands:");
   end Title_Commands_Default;

   function Title_Environment_Default return String_Type is
   begin
      return To_String_Type ("Environment variables:");
   end Title_Environment_Default;

   function Title_Examples_Default return String_Type is
   begin
      return To_String_Type ("Examples:");
   end Title_Examples_Default;

   function Title_See_Also_Default return String_Type is
   begin
      return To_String_Type ("See Also:");
   end Title_See_Also_Default;

   function Title_Inherited_Options_Default return String_Type is
   begin
      return To_String_Type ("Inherited Options:");
   end Title_Inherited_Options_Default;

   function Tag_Options_Default return String_Type is
   begin
      return To_String_Type ("[OPTIONS]");
   end Tag_Options_Default;

   function Tag_Command_Default return String_Type is
   begin
      return To_String_Type ("[COMMAND]");
   end Tag_Command_Default;

   function Prefix_Usage_Default return String_Type is
   begin
      return To_String_Type ("Usage: ");
   end Prefix_Usage_Default;

   function Annotation_Default_Prefix_Default return String_Type is
   begin
      return To_String_Type ("[default: ");
   end Annotation_Default_Prefix_Default;

   function Annotation_Default_Suffix_Default return String_Type is
   begin
      return To_String_Type ("]");
   end Annotation_Default_Suffix_Default;

   function Annotation_Allowed_Prefix_Default return String_Type is
   begin
      return To_String_Type ("Allowed: ");
   end Annotation_Allowed_Prefix_Default;

   function Annotation_Env_Prefix_Default return String_Type is
   begin
      return To_String_Type ("[env: ");
   end Annotation_Env_Prefix_Default;

   function Annotation_Env_Suffix_Default return String_Type is
   begin
      return To_String_Type ("]");
   end Annotation_Env_Suffix_Default;

   function Annotation_Env_Sensitive_Default return String_Type is
   begin
      return To_String_Type (", sensitive");
   end Annotation_Env_Sensitive_Default;

   function Annotation_Env_Allow_Empty_Default return String_Type is
   begin
      return To_String_Type (", empty value accepted");
   end Annotation_Env_Allow_Empty_Default;

   function Annotation_Deprecated_Prefix_Default return String_Type is
   begin
      return To_String_Type ("(DEPRECATED: ");
   end Annotation_Deprecated_Prefix_Default;

   function Annotation_Deprecated_Suffix_Default return String_Type is
   begin
      return To_String_Type (")");
   end Annotation_Deprecated_Suffix_Default;

   function Annotation_Deprecated_Bare_Default return String_Type is
   begin
      return To_String_Type ("(DEPRECATED)");
   end Annotation_Deprecated_Bare_Default;

   function Msg_Unknown_Command_Default return String_Type is
   begin
      return To_String_Type ("Unknown command: ");
   end Msg_Unknown_Command_Default;

   function Msg_Unknown_Option_Default return String_Type is
   begin
      return To_String_Type ("Unknown option: ");
   end Msg_Unknown_Option_Default;

   function Msg_Missing_Required_Default return String_Type is
   begin
      return To_String_Type ("Missing required: ");
   end Msg_Missing_Required_Default;

   function Msg_Invalid_Value_Default return String_Type is
   begin
      return To_String_Type ("Invalid value: ");
   end Msg_Invalid_Value_Default;

   function Msg_Relationship_Violation_Default return String_Type is
   begin
      return To_String_Type ("Relationship violation: ");
   end Msg_Relationship_Violation_Default;

   function Builtin_Help_Long_Default return String_Type is
   begin
      return To_String_Type ("help");
   end Builtin_Help_Long_Default;

   function Builtin_Help_Description_Default return String_Type is
   begin
      return To_String_Type ("Display this help message and exit");
   end Builtin_Help_Description_Default;

   function Builtin_Version_Long_Default return String_Type is
   begin
      return To_String_Type ("version");
   end Builtin_Version_Long_Default;

   function Builtin_Version_Description_Default return String_Type is
   begin
      return To_String_Type ("Display version information and exit");
   end Builtin_Version_Description_Default;

begin

   declare
      Terminal_Width : Positive := Termicap.Capabilities.Get.Size.Columns;
   begin
      Config :=
        (Terminal_Width               =>
           (if Terminal_Width > Default_Terminal_Width then Terminal_Width else Default_Terminal_Width),
         Indent                       => Default_Indent,
         Option_Width                 => Default_Option_Width,
         Definition_List_Gap          => Default_Definition_List_Gap,
         Width_Cap_Percent            => Default_Width_Cap_Percent,
         Title_Options                => Title_Options_Default'Access,
         Title_Arguments              => Title_Arguments_Default'Access,
         Title_Commands               => Title_Commands_Default'Access,
         Title_Environment            => Title_Environment_Default'Access,
         Title_Examples               => Title_Examples_Default'Access,
         Title_See_Also               => Title_See_Also_Default'Access,
         Title_Inherited_Options      => Title_Inherited_Options_Default'Access,
         Tag_Options                  => Tag_Options_Default'Access,
         Tag_Command                  => Tag_Command_Default'Access,
         Prefix_Usage                 => Prefix_Usage_Default'Access,
         Annotation_Default_Prefix    => Annotation_Default_Prefix_Default'Access,
         Annotation_Default_Suffix    => Annotation_Default_Suffix_Default'Access,
         Annotation_Allowed_Prefix    => Annotation_Allowed_Prefix_Default'Access,
         Annotation_Env_Prefix        => Annotation_Env_Prefix_Default'Access,
         Annotation_Env_Suffix        => Annotation_Env_Suffix_Default'Access,
         Annotation_Env_Sensitive     => Annotation_Env_Sensitive_Default'Access,
         Annotation_Env_Allow_Empty   => Annotation_Env_Allow_Empty_Default'Access,
         Annotation_Deprecated_Prefix => Annotation_Deprecated_Prefix_Default'Access,
         Annotation_Deprecated_Suffix => Annotation_Deprecated_Suffix_Default'Access,
         Annotation_Deprecated_Bare   => Annotation_Deprecated_Bare_Default'Access,
         Max_Levenshtein_Distance     => Default_Max_Levenshtein_Distance,
         Max_Suggestions              => Default_Max_Suggestions,
         Max_Error_Length             => Default_Max_Error_Length,
         Max_Substitutions            => Default_Max_Substitutions,
         Max_String_Length            => Default_Max_String_Length,
         Msg_Unknown_Command          => Msg_Unknown_Command_Default'Access,
         Msg_Unknown_Option           => Msg_Unknown_Option_Default'Access,
         Msg_Missing_Required         => Msg_Missing_Required_Default'Access,
         Msg_Invalid_Value            => Msg_Invalid_Value_Default'Access,
         Msg_Relationship_Violation   => Msg_Relationship_Violation_Default'Access,
         Max_Completion_Items         => Default_Max_Completion_Items,
         Builtin_Help_Long            => Builtin_Help_Long_Default'Access,
         Builtin_Help_Description     => Builtin_Help_Description_Default'Access,
         Builtin_Version_Long         => Builtin_Version_Long_Default'Access,
         Builtin_Version_Description  => Builtin_Version_Description_Default'Access);
   end;
end Aclida.Defaults;
