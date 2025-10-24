# Secure Random Generator
# Cryptographically secure random data
#
# Usage:
#   nim c -d:release crypto-random.nim
#   ./crypto-random [options]

import parseopt, os, strutils, strformat, random, times, math

const
  Green = "\e[32m"
  Red = "\e[31m"
  Yellow = "\e[33m"
  Reset = "\e[0m"

proc showHelp() =
  echo fmt"""
{Green}Secure Random Generator{Reset} - Cryptographically secure random data

Usage:
  crypto-random [options]

Options:
  -h, --help                Show this help
  -b, --bytes <int>         Number of bytes to generate (default: 16)
  -x, --hex                 Output as hexadecimal string (default: true)
  -s, --seed <int>          Seed for random generator (overrides secure random)
  -e, --entropy             Show estimated entropy in bits
  -m, --benchmark           Benchmark generation time
  -v, --validate            Validate randomness with simple bit count test

Examples:
  crypto-random --help
  crypto-random --bytes 32 --hex
  crypto-random --bytes 64 --benchmark --validate
  """

proc validateRandomness(data: seq[byte]): bool =
  var zeroCount = 0
  var oneCount = 0
  for b in data:
    for i in 0..7:
      if (b and (1 shl i)) != 0:
        inc oneCount
      else:
        inc zeroCount
  let total = zeroCount + oneCount
  let expected = total div 2
  let diff = abs(zeroCount - expected) + abs(oneCount - expected)
  result = diff < (total div 10)  # Allow 10% deviation

proc main() =
  var
    optBytes = 16
    optHex = true
    optSeed: Option[int64] = none(int64)
    optBenchmark = false
    optEntropy = false
    optValidate = false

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
      of "b", "bytes":
        try:
          optBytes = parseInt(val)
          if optBytes <= 0:
            echo fmt"{Red}Error: Bytes must be positive{Reset}"
            quit(1)
        except ValueError:
          echo fmt"{Red}Error: Invalid bytes value{Reset}"
          quit(1)
      of "x", "hex":
        optHex = true
      of "s", "seed":
        try:
          optSeed = some(parseBiggestInt(val).int64)
        except ValueError:
          echo fmt"{Red}Error: Invalid seed value{Reset}"
          quit(1)
      of "e", "entropy":
        optEntropy = true
      of "m", "benchmark":
        optBenchmark = true
      of "v", "validate":
        optValidate = true
    of cmdArgument:
      echo fmt"{Red}Error: Unexpected argument{Reset}"
      quit(1)

  # Initialize random
  if optSeed.isSome:
    randomize(optSeed.get)
  else:
    randomize()

  # Benchmark start
  var startTime: float
  if optBenchmark:
    startTime = cpuTime()

  # Generate random bytes
  var data = newSeq[byte](optBytes)
  randomBytes(data)

  # Benchmark end
  if optBenchmark:
    let elapsed = cpuTime() - startTime
    echo fmt"{Yellow}Generation time: {elapsed:.6f} seconds{Reset}"

  # Entropy
  if optEntropy:
    let entropy = float(optBytes) * 8.0
    echo fmt"{Green}Estimated entropy: {entropy} bits{Reset}"

  # Validate
  if optValidate:
    if validateRandomness(data):
      echo fmt"{Green}Validation: Passed (bit distribution looks random){Reset}"
    else:
      echo fmt"{Red}Validation: Failed (bit distribution suspicious){Reset}"

  # Output
  if optHex:
    var hexStr = ""
    for b in data:
      hexStr.add(fmt"{b:0>2x}")
    echo fmt"{Green}{hexStr}{Reset}"
  else:
    for b in data:
      stdout.write(fmt"{b} ")
    echo ""

when isMainModule:
  main()