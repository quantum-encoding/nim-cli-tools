```nim
# Prime Factorization
# Factor numbers into primes
#
# Usage:
#   nim c -d:release math-factor.nim
#   ./math-factor [options]

import parseopt, os, strutils, strformat, bigints, times, terminal

proc showHelp() =
  echo """
Prime Factorization - Factor numbers into primes

Usage:
  math-factor [options]

Options:
  -n, --number <num>    Number to factorize (required, supports large numbers)
  -p, --prime-factors   Show prime factors
  -a, --all-factors     Show all factors
  -b, --benchmark       Benchmark the factorization time
  -s, --stats           Show statistics (e.g., number of factors, is prime)
  -h, --help            Show this help

Examples:
  math-factor --number 123456789 --prime-factors --stats
  math-factor -n 123456789 -a -b
  math-factor --help
"""

proc isPrime(n: BigInt): bool =
  if n < 2:
    return false
  if n == 2:
    return true
  if n mod 2 == 0:
    return false
  var i = 3
  while i * i <= n:
    if n mod i == 0:
      return false
    i += 2
  return true

proc primeFactors(n: BigInt): seq[BigInt] =
  var num = n
  var factors: seq[BigInt] = @[]
  # Handle factor 2
  while num mod 2 == 0:
    factors.add(2.toBigInt)
    num = num div 2
  # Odd factors
  var i = 3
  while i * i <= num:
    while num mod i == 0:
      factors.add(i.toBigInt)
      num = num div i
    i += 2
  if num > 1:
    factors.add(num)
  return factors

proc allFactors(n: BigInt): seq[BigInt] =
  var factors: seq[BigInt] = @[]
  for i in 1..n:
    if n mod i == 0:
      factors.add(i.toBigInt)
  return factors

proc main() =
  var number: BigInt
  var showPrimeFactors = false
  var showAllFactors = false
  var benchmark = false
  var stats = false
  var numberSet = false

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
      of "n", "number":
        try:
          number = val.toBigInt
          numberSet = true
        except ValueError:
          echo "Error: Invalid number format"
          quit(1)
      of "p", "prime-factors":
        showPrimeFactors = true
      of "a", "all-factors":
        showAllFactors = true
      of "b", "benchmark":
        benchmark = true
      of "s", "stats":
        stats = true
      else:
        echo fmt"Unknown option: {key}"
        showHelp()
        quit(1)
    of cmdArgument:
      echo fmt"Unexpected argument: {key}"
      showHelp()
      quit(1)

  if not numberSet:
    echo "Error: Number is required"
    showHelp()
    quit(1)

  if number < 1:
    echo "Error: Number must be positive"
    quit(1)

  var startTime: float
  if benchmark:
    startTime = cpuTime()

  var primeFactorsList: seq[BigInt] = @[]
  var allFactorsList: seq[BigInt] = @[]

  if showPrimeFactors or stats:
    try:
      primeFactorsList = primeFactors(number)
    except:
      echo "Error: Failed to compute prime factors"
      quit(1)

  if showAllFactors or stats:
    try:
      allFactorsList = allFactors(number)
    except:
      echo "Error: Failed to compute all factors"
      quit(1)

  if benchmark:
    let endTime = cpuTime()
    let elapsed = endTime - startTime
    setForegroundColor(fgGreen)
    echo fmt"Benchmark: {elapsed:.3f} seconds"
    resetAttributes()

  if showPrimeFactors:
    setForegroundColor(fgBlue)
    echo "Prime factors:"
    resetAttributes()
    echo primeFactorsList.mapIt($it).join(" * ")

  if showAllFactors:
    setForegroundColor(fgBlue)
    echo "All factors:"
    resetAttributes()
    echo allFactorsList.mapIt($it).join(", ")

  if stats:
    setForegroundColor(fgYellow)
    echo "Statistics:"
    resetAttributes()
    echo fmt"  Is prime: {isPrime(number)}"
    echo fmt"  Number of prime factors: {primeFactorsList.len}"
    echo fmt"  Number of factors: {allFactorsList.len}"

when isMainModule:
  main()
```