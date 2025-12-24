# Tutorial: Getting Started

In this tutorial, you'll build your first CLI application using Aclida.

## What You'll Learn

- Install Aclida via Alire
- Create a basic CLI app
- Handle positional arguments
- Run your application

## Prerequisites

- Ada compiler (GNAT)
- Alire package manager

## Step 1: Create a New Project

```bash
alr init hello_cli --bin
cd hello_cli
```

## Step 2: Add Aclida Dependency

```bash
alr with aclida_cli
```

## Step 3: Write Your First CLI

Edit `src/hello_cli.adb`:

```ada
with Ada.Text_IO; use Ada.Text_IO;
with Aclida.CLI;  use Aclida.CLI;

procedure Hello_CLI is

   -- Define the handler
   procedure Greet (Ctx : Context) is
      Name : constant String := Ctx.Get_Argument ("name");
   begin
      Put_Line ("Hello, " & Name & "!");
   end Greet;

   -- Build the command
   App : constant Command := Create ("hello")
      .Description ("A friendly greeting application")
      .Add_Argument (
         Named ("name")
            .Description ("Name to greet")
            .Default_Value ("World"))
      .Handler (Greet'Access);

begin
   App.Execute;
end Hello_CLI;
```

## Step 4: Build and Run

```bash
alr build
./bin/hello_cli
```

Output:
```
Hello, World!
```

Try with an argument:
```bash
./bin/hello_cli Alice
```

Output:
```
Hello, Alice!
```

## Step 5: See the Help

```bash
./bin/hello_cli --help
```

Output:
```
hello - A friendly greeting application

Usage:
  hello [OPTIONS] [name]

Arguments:
  name    Name to greet (default: World)

Options:
  -h, --help    Show this help message
```

## What's Next?

In the next tutorial, you'll learn how to add options and flags:
- [Adding Options](02-adding-options.md)

## Complete Code

```ada
with Ada.Text_IO; use Ada.Text_IO;
with Aclida.CLI;  use Aclida.CLI;

procedure Hello_CLI is

   procedure Greet (Ctx : Context) is
      Name : constant String := Ctx.Get_Argument ("name");
   begin
      Put_Line ("Hello, " & Name & "!");
   end Greet;

   App : constant Command := Create ("hello")
      .Description ("A friendly greeting application")
      .Add_Argument (
         Named ("name")
            .Description ("Name to greet")
            .Default_Value ("World"))
      .Handler (Greet'Access);

begin
   App.Execute;
end Hello_CLI;
```
