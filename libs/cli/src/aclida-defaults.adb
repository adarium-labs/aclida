with Termicap.Capabilities;
with Termicap.Downsampling;

package body Aclida.Defaults is

   function Resolved_Terminal_Width return Positive is
   begin
      case Config.Terminal_Width.Mode is
         when Forced =>
            return Config.Terminal_Width.Value;

         when Auto   =>
            declare
               Caps : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
            begin
               if Caps.TTY_Stdout then
                  return Caps.Size.Columns;
               else
                  return Config.Terminal_Width.Fallback;
               end if;
            end;
      end case;
   end Resolved_Terminal_Width;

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

   function Title_Topics_Default return String_Type is
   begin
      return To_String_Type ("Topics:");
   end Title_Topics_Default;

   function Title_Environment_Default return String_Type is
   begin
      return To_String_Type ("Environment variables:");
   end Title_Environment_Default;

   function Title_Exit_Status_Default return String_Type is
   begin
      return To_String_Type ("Exit status:");
   end Title_Exit_Status_Default;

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

   function Deprecated_Label_Default return String_Type is
   begin
      return To_String_Type ("DEPRECATED");
   end Deprecated_Label_Default;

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

   function Default_Help_Styles return Help_Styles_Configuration is
      use Aclida.Style;

      function Adaptive (Light_Index, Dark_Index : Termicap.Downsampling.Color_Index_256) return Adaptive_Color is
         Light_Prof : constant Color_Profile := With_Color_256 (Empty_Color_Profile, Light_Index);
         Dark_Prof  : constant Color_Profile := With_Color_256 (Empty_Color_Profile, Dark_Index);
      begin
         return Adaptive_Color_For (Light => Light_Prof, Dark => Dark_Prof);
      end Adaptive;

      Result : Help_Styles_Configuration;
   begin
      Result.Section_Header := New_Style.With_Bold;
      Result.Usage_Prefix := New_Style.With_Bold;
      Result.Literal := New_Style.With_Foreground (Bright_Blue).With_Bold;
      Result.Placeholder := New_Style.With_Foreground (Bright_Magenta);
      Result.Placeholder_Delimiter := New_Style.With_Foreground (Bright_Yellow);
      Result.Command_Name := New_Style.With_Foreground (Bright_Blue).With_Bold;
      Result.Argument_Name := New_Style.With_Foreground (Bright_Magenta);
      Result.Required_Marker := New_Style.With_Foreground (Yellow).With_Bold;
      Result.Default_Annotation := New_Style.With_Attribute (Dim);
      Result.Allowed_Annotation := New_Style.With_Attribute (Dim);
      Result.Env_Annotation := New_Style.With_Attribute (Dim);
      Result.Deprecated_Annotation := New_Style.With_Foreground (Yellow).With_Bold;
      Result.Number_Value := New_Style.With_Foreground (Yellow);
      Result.String_Value := New_Style.With_Foreground (Green);
      Result.Error_Message := New_Style.With_Foreground (Red).With_Bold;
      Result.Error_Hint := Default_Style;
      Result.Suggestion_Valid := New_Style.With_Foreground (Green);
      Result.Suggestion_Invalid :=
        New_Style.With_Foreground (Adaptive (Light_Index => 130, Dark_Index => Bright_Yellow));
      Result.Example_Code := New_Style.With_Attribute (Dim);
      Result.Hyperlink := New_Style.With_Attribute (Underline);
      return Result;
   end Default_Help_Styles;

begin
   Config :=
     (Terminal_Width              => Default_Terminal_Width,
      Indent                      => Default_Indent,
      Option_Width                => Default_Option_Width,
      Definition_List_Gap         => Default_Definition_List_Gap,
      Width_Cap_Percent           => Default_Width_Cap_Percent,
      Title_Options               => Title_Options_Default'Access,
      Title_Arguments             => Title_Arguments_Default'Access,
      Title_Commands              => Title_Commands_Default'Access,
      Title_Topics                => Title_Topics_Default'Access,
      Title_Environment           => Title_Environment_Default'Access,
      Title_Exit_Status           => Title_Exit_Status_Default'Access,
      Title_Examples              => Title_Examples_Default'Access,
      Title_See_Also              => Title_See_Also_Default'Access,
      Title_Inherited_Options     => Title_Inherited_Options_Default'Access,
      Tag_Options                 => Tag_Options_Default'Access,
      Tag_Command                 => Tag_Command_Default'Access,
      Prefix_Usage                => Prefix_Usage_Default'Access,
      Annotation_Default_Prefix   => Annotation_Default_Prefix_Default'Access,
      Annotation_Default_Suffix   => Annotation_Default_Suffix_Default'Access,
      Annotation_Allowed_Prefix   => Annotation_Allowed_Prefix_Default'Access,
      Annotation_Env_Prefix       => Annotation_Env_Prefix_Default'Access,
      Annotation_Env_Suffix       => Annotation_Env_Suffix_Default'Access,
      Annotation_Env_Sensitive    => Annotation_Env_Sensitive_Default'Access,
      Annotation_Env_Allow_Empty  => Annotation_Env_Allow_Empty_Default'Access,
      Deprecated_Label            => Deprecated_Label_Default'Access,
      Max_Levenshtein_Distance    => Default_Max_Levenshtein_Distance,
      Max_Suggestions             => Default_Max_Suggestions,
      Max_Error_Length            => Default_Max_Error_Length,
      Max_Substitutions           => Default_Max_Substitutions,
      Max_String_Length           => Default_Max_String_Length,
      Msg_Unknown_Command         => Msg_Unknown_Command_Default'Access,
      Msg_Unknown_Option          => Msg_Unknown_Option_Default'Access,
      Msg_Missing_Required        => Msg_Missing_Required_Default'Access,
      Msg_Invalid_Value           => Msg_Invalid_Value_Default'Access,
      Msg_Relationship_Violation  => Msg_Relationship_Violation_Default'Access,
      Max_Completion_Items        => Default_Max_Completion_Items,
      Builtin_Help_Long           => Builtin_Help_Long_Default'Access,
      Builtin_Help_Description    => Builtin_Help_Description_Default'Access,
      Builtin_Version_Long        => Builtin_Version_Long_Default'Access,
      Builtin_Version_Description => Builtin_Version_Description_Default'Access);

   Help_Styles := Default_Help_Styles;
end Aclida.Defaults;
