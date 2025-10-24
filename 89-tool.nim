```nim
# Fibonacci Generator
# Generate Fibonacci sequences
#
# Usage:
#   nim c -d:release math-fibonacci.nim
#   ./math-fibonacci [options]

import parseopt, os, strutils, strformat, times, math, bigints, terminal

proc showHelp() =
  echo """
Fibonacci Generator - Generate Fibonacci sequences

Usage:
  math-fibonacci [options]

Options:
  -h, --help                    Show this help
  -n, --nth <num>               Compute the nth Fibonacci number
  -s, --sequence <num>          Generate Fibonacci sequence up to n terms
  -b, --benchmark               Benchmark the computation time
  -r, --ratios                  Show Fibonacci ratios (requires --sequence)

Examples:
  math-fibonacci --nth 10
  math-fibonacci --sequence 10
  math-fibonacci --sequence 20 --benchmark --ratios
  math-fibonacci --help
  """

proc fib(n: int): BigInt =
  if n <= 0:
    return 0.initBigInt
  if n == 1:
    return 1.initBigInt
  if n == 2:
    return 1.initBigInt
  var a = 1.initBigInt
  var b = 1.initBigInt
  for i in 3..n:
    var c = a + b
    a = b
    b = c
  return b

proc fibSequence(n: int): seq[BigInt] =
  result = @[]
  for i in 1..n:
    result.add(fib(i))

proc main() =
  var nth = 0
  var sequence = 0
  var benchmark = false
  var ratios = false
  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "n", "nth":
        try:
          nth = parseInt(val)
          if nth < 1:
            styledWriteLine(stderr, fgRed, "Error: nth must be a positive integer")
            quit(1)
        except ValueError:
          styledWriteLine(stderr, fgRed, "Error: invalid number for --nth")
          quit(1)
      of "s", "sequence":
        try:
          sequence = parseInt(val)
          if sequence < 1:
            styledWriteLine(stderr, fgRed, "Error: sequence must be a positive integer")
            quit(1)
        except ValueError:
          styledWriteLine(stderr, fgRed, "Error: invalid number for --sequence")
          quit(1)
      of "b", "benchmark":
        benchmark = true
      of "r", "ratios":
        ratios = true
    of cmdArgument:
      styledWriteLine(stderr, fgRed, "Error: unexpected argument")
      quit(1)

  if nth == 0 and sequence == 0:
    styledWriteLine(stderr, fgRed, "Error: specify --nth or --sequence")
    quit(1)

  if ratios and sequence == 0:
    styledWriteLine(stderr, fgRed, "Error: --ratios requires --sequence")
    quit(1)

  var startTime = 0.0
  if benchmark:
    startTime = cpuTime()

  if nth > 0:
    var fibNum = fib(nth)
    styledWrite(stdout, fgGreen, fmt"F({nth}) = ")
    styledWriteLine(stdout, fgYellow, $fibNum)
    resetAttributes()

  if sequence > 0:
    var seq = fibSequence(sequence)
    styledWriteLine(stdout, fgGreen, "Fibonacci Sequence:")
    for i, num in seq:
      styledWrite(stdout, fgCyan, fmt"F({i+1}) = ")
      styledWriteLine(stdout, fgYellow, $num)
    resetAttributes()
    if ratios:
      styledWriteLine(stdout, fgGreen, "\nFibonacci Ratios:")
      for i in 0..<sequence-1:
        var ratio = seq[i+1].toFloat / seq[i].toFloat
        styledWrite(stdout, fgCyan, fmt"F({i+2})/F({i+1}) = ")
        styledWriteLine(stdout, fgMagenta, fmt"{ratio:.10f}")
      resetAttributes()

  if benchmark:
    var endTime = cpuTime()
    styledWrite(stdout, fgGreen, "Computation Time: ")
    styledWriteLine(stdout, fgYellow, fmt"{endTime - startTime:.3f}s")
    resetAttributes()

when isMainModule:
  main()
```