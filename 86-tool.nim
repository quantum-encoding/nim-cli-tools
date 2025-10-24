```nim
# Big Number Calculator
# Arbitrary precision arithmetic
#
# Usage:
#   nim c -d:release math-big.nim
#   ./math-big [options]

import parseopt, os, strutils, strformat, bigints, terminal

proc showHelp() =
  echo """
Big Number Calculator - Arbitrary precision arithmetic

Usage:
  math-big <command> <args>

Commands:
  add <num1> <num2>        Add two numbers
  sub <num1> <num2>        Subtract num2 from num1
  mul <num1> <num2>        Multiply two numbers
  div <num1> <num2>        Divide num1 by num2
  mod <num1> <num2>        Modulo of num1 by num2
  pow <base> <exp>         Power: base^exp
  factorial <num>          Factorial of num
  gcd <num1> <num2>        Greatest Common Divisor
  lcm <num1> <num2>        Least Common Multiple

Options:
  -h, --help               Show this help

Examples:
  math-big add 123 456
  math-big factorial 100
  math-big pow 2 100
  math-big gcd 48 18
  math-big --help
  """

proc error(msg: string) =
  setForegroundColor(fgRed)
  echo "Error: ", msg
  resetAttributes()
  quit(1)

proc success(msg: string) =
  setForegroundColor(fgGreen)
  echo msg
  resetAttributes()

proc main() =
  var args: seq[string]
  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
    of cmdArgument:
      args.add(key)

  if args.len == 0:
    showHelp()
    quit(0)

  let command = args[0]
  case command
  of "add":
    if args.len != 3:
      error("add requires exactly 2 arguments")
    try:
      let a = newBigInt(args[1])
      let b = newBigInt(args[2])
      let res = a + b
      success($res)
    except ValueError:
      error("Invalid number format")

  of "sub":
    if args.len != 3:
      error("sub requires exactly 2 arguments")
    try:
      let a = newBigInt(args[1])
      let b = newBigInt(args[2])
      let res = a - b
      success($res)
    except ValueError:
      error("Invalid number format")

  of "mul":
    if args.len != 3:
      error("mul requires exactly 2 arguments")
    try:
      let a = newBigInt(args[1])
      let b = newBigInt(args[2])
      let res = a * b
      success($res)
    except ValueError:
      error("Invalid number format")

  of "div":
    if args.len != 3:
      error("div requires exactly 2 arguments")
    try:
      let a = newBigInt(args[1])
      let b = newBigInt(args[2])
      if b == 0:
        error("Division by zero")
      let res = a div b
      success($res)
    except ValueError:
      error("Invalid number format")

  of "mod":
    if args.len != 3:
      error("mod requires exactly 2 arguments")
    try:
      let a = newBigInt(args[1])
      let b = newBigInt(args[2])
      if b == 0:
        error("Modulo by zero")
      let res = a mod b
      success($res)
    except ValueError:
      error("Invalid number format")

  of "pow":
    if args.len != 3:
      error("pow requires exactly 2 arguments")
    try:
      let base = newBigInt(args[1])
      let expStr = args[2]
      if not expStr.isDigit:
        error("Exponent must be a non-negative integer")
      let exp = parseInt(expStr)
      let res = pow(base, exp)
      success($res)
    except ValueError:
      error("Invalid number format")
    except OverflowError:
      error("Exponent too large")

  of "factorial":
    if args.len != 2:
      error("factorial requires exactly 1 argument")
    try:
      let nStr = args[1]
      if not nStr.isDigit:
        error("Argument must be a non-negative integer")
      let n = parseInt(nStr)
      let res = fact(n)
      success($res)
    except ValueError:
      error("Invalid number format")
    except OverflowError:
      error("Number too large for factorial")

  of "gcd":
    if args.len != 3:
      error("gcd requires exactly 2 arguments")
    try:
      let a = newBigInt(args[1])
      let b = newBigInt(args[2])
      let res = gcd(a, b)
      success($res)
    except ValueError:
      error("Invalid number format")

  of "lcm":
    if args.len != 3:
      error("lcm requires exactly 2 arguments")
    try:
      let a = newBigInt(args[1])
      let b = newBigInt(args[2])
      let res = lcm(a, b)
      success($res)
    except ValueError:
      error("Invalid number format")

  else:
    error(fmt"Unknown command: {command}")

when isMainModule:
  main()
```