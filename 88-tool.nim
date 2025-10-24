# Base Converter
# Convert numbers between bases
#
# Usage:
#   nim c -d:release math-base.nim
#   ./math-base [options]

import parseopt, os, strutils, strformat, terminal, bigints

proc showHelp() =
  echo """
Base Converter - Convert numbers between bases

Usage:
  math-base [options] [inputs...]

Options:
  -h, --help               Show this help
  -f, --from <base>        Input base (2-36, default: 10)
  -t, --to <base>          Output base (2-36, default: 16)
  -b, --batch <file>       Batch mode: read inputs from file (one per line)

Examples:
  math-base --help
  math-base 255
  math-base -f 2 -t 10 11111111
  math-base -f 10 -t 16 255 100
  math-base -b inputs.txt
"""

proc validateBase(base: int): bool =
  return base >= 2 and base <= 36

proc parseBiggestIntBase(s: string, base: int): BigInt =
  try:
    result = parseBiggestInt(s, base)
  except ValueError:
    raise newException(ValueError, fmt"Invalid number '{s}' for base {base}")

proc toBiggestIntBase(num: BigInt, base: int): string =
  if num == 0:
    return "0"
  var n = num
  var digits: seq[char] = @[]
  let digitsStr = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
  while n > 0:
    let rem = n mod base.BigInt
    digits.add(digitsStr[rem.toInt])
    n = n div base.BigInt
  reverse(digits)
  result = digits.join("")

proc convertNumber(input: string, fromBase, toBase: int): string =
  try:
    let num = parseBiggestIntBase(input, fromBase)
    result = toBiggestIntBase(num, toBase)
  except ValueError as e:
    raise e

proc main() =
  var fromBase = 10
  var toBase = 16
  var batchFile = ""
  var inputs: seq[string] = @[]

  # Parse command line arguments
  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "f", "from":
        try:
          fromBase = parseInt(val)
        except ValueError:
          echo "Error: Invalid from-base"
          quit(1)
      of "t", "to":
        try:
          toBase = parseInt(val)
        except ValueError:
          echo "Error: Invalid to-base"
          quit(1)
      of "b", "batch":
        batchFile = val
    of cmdArgument:
      inputs.add(key)

  # Validate bases
  if not validateBase(fromBase):
    echo fmt"Error: From-base must be between 2 and 36, got {fromBase}"
    quit(1)
  if not validateBase(toBase):
    echo fmt"Error: To-base must be between 2 and 36, got {toBase}"
    quit(1)

  # Get inputs
  var lines: seq[string]
  if batchFile != "":
    if inputs.len > 0:
      echo "Error: Cannot specify inputs and batch file"
      quit(1)
    try:
      let content = readFile(batchFile)
      lines = content.splitLines()
    except IOError:
      echo fmt"Error: Cannot read batch file '{batchFile}'"
      quit(1)
  else:
    lines = inputs

  if lines.len == 0:
    echo "Error: No inputs provided"
    showHelp()
    quit(1)

  # Process each input
  for input in lines:
    let trimmed = input.strip()
    if trimmed == "":
      continue
    try:
      let output = convertNumber(trimmed, fromBase, toBase)
      setStyle({styleBright})
      stdout.write(trimmed)
      resetStyle()
      stdout.write(fmt" (base {fromBase}) = ")
      setForegroundColor(fgGreen)
      stdout.write(output)
      resetStyle()
      stdout.write(fmt" (base {toBase})")
      stdout.write("\n")
    except ValueError as e:
      setForegroundColor(fgRed)
      echo fmt"Error: {e.msg}"
      resetStyle()

when isMainModule:
  main()