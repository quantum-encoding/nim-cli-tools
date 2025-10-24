```nim
# Random Data Generator
# Generate random data in various formats
#
# Usage:
#   nim c -d:release gen-random.nim
#   ./gen-random [options]

import parseopt, os, strutils, strformat, random, times, terminal

proc showHelp() =
  echo """
Random Data Generator - Generate random data in various formats

Usage:
  gen-random [options]

Options:
  -h, --help                    Show this help
  -t, --type <type>             Data type: bytes, ints, floats (default: ints)
  -c, --count <num>             Number of items to generate (default: 10)
  -m, --min <val>               Minimum value (default: 0)
  -M, --max <val>               Maximum value (default: 100 for ints/floats, 255 for bytes)
  -d, --dist <dist>             Distribution: uniform (default: uniform)
  -o, --output <file>           Output file (default: stdout)
  -b, --benchmark               Benchmark generation time

Examples:
  gen-random --help
  gen-random --type ints --count 5
  gen-random --type floats --min 1.0 --max 10.0 --count 20 --output data.txt
  gen-random --type bytes --count 1024 --benchmark
  """

proc generateRandomData(dataType: string, count: int, minVal: float, maxVal: float, dist: string): seq[string] =
  result = @[]
  randomize()
  for i in 1..count:
    var val: string
    case dataType
    of "bytes":
      let byteVal = rand(maxVal.int).byte
      val = $byteVal
    of "ints":
      let intVal = rand(minVal.int..maxVal.int)
      val = $intVal
    of "floats":
      let floatVal = rand(maxVal - minVal) + minVal
      val = fmt"{floatVal:.2f}"
    else:
      discard
    result.add(val)

proc main() =
  # Default values
  var dataType = "ints"
  var count = 10
  var minVal = 0.0
  var maxVal = 100.0
  var dist = "uniform"
  var outputFile = ""
  var benchmark = false

  # Parse command line arguments
  var p = initOptParser()

  try:
    for kind, key, val in p.getopt():
      case kind
      of cmdEnd: break
      of cmdShortOption, cmdLongOption:
        case key
        of "h", "help":
          showHelp()
          quit(0)
        of "t", "type":
          if val notin ["bytes", "ints", "floats"]:
            styledEcho(fgRed, "Error: Invalid type. Use bytes, ints, or floats.")
            quit(1)
          dataType = val
        of "c", "count":
          try:
            count = parseInt(val)
            if count <= 0:
              raise newException(ValueError, "")
          except ValueError:
            styledEcho(fgRed, "Error: Count must be a positive integer.")
            quit(1)
        of "m", "min":
          try:
            minVal = parseFloat(val)
          except ValueError:
            styledEcho(fgRed, "Error: Min must be a number.")
            quit(1)
        of "M", "max":
          try:
            maxVal = parseFloat(val)
          except ValueError:
            styledEcho(fgRed, "Error: Max must be a number.")
            quit(1)
        of "d", "dist":
          if val != "uniform":
            styledEcho(fgRed, "Error: Only uniform distribution is supported.")
            quit(1)
          dist = val
        of "o", "output":
          outputFile = val
        of "b", "benchmark":
          benchmark = true
      of cmdArgument:
        styledEcho(fgRed, "Error: Unexpected argument: ", key)
        quit(1)
  except:
    styledEcho(fgRed, "Error: Invalid command line arguments.")
    quit(1)

  # Validate ranges
  if minVal >= maxVal:
    styledEcho(fgRed, "Error: Min must be less than Max.")
    quit(1)

  # Adjust max for bytes
  if dataType == "bytes" and maxVal > 255:
    maxVal = 255

  # Generate data
  var startTime: Time
  if benchmark:
    startTime = getTime()

  let data = generateRandomData(dataType, count, minVal, maxVal, dist)

  if benchmark:
    let endTime = getTime()
    let elapsed = (endTime - startTime).inMilliseconds
    styledEcho(fgGreen, fmt"Benchmark: Generated {count} items in {elapsed} ms")

  # Output
  let output = data.join("\n") & "\n"
  if outputFile == "":
    echo output
  else:
    try:
      writeFile(outputFile, output)
      styledEcho(fgGreen, fmt"Data written to {outputFile}")
    except:
      styledEcho(fgRed, "Error: Could not write to file.")
      quit(1)

when isMainModule:
  main()
```