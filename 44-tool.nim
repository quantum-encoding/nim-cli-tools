# Prime Number Tools
# Prime number generation and testing
#
# Usage:
#   nim c -d:release math-prime.nim
#   ./math-prime [options]

import parseopt, os, strutils, strformat, terminal, bignum, times, math

proc showHelp() =
  echo """
Prime Number Tools - Prime number generation and testing

Usage:
  math-prime [options] <args>

Options:
  -h, --help             Show this help
  --test <number>        Test if <number> is prime
  --generate <count>     Generate first <count> prime numbers
  --up-to <number>       Generate prime numbers up to <number>
  --factor <number>      Factorize <number> into prime factors
  --bench <number>       Benchmark primality test on <number>

Examples:
  math-prime --help
  math-prime --test 17
  math-prime --generate 10
  math-prime --up-to 100
  math-prime --factor 42
  math-prime --bench 1000000007
  """

proc isPrime(n: BigInt): bool =
  if n <= 1: return false
  if n <= 3: return true
  if n mod 2 == 0 or n mod 3 == 0: return false
  let k = n - 1
  var r = 0
  var d = k
  while d mod 2 == 0:
    d = d div 2
    r += 1
  # Deterministic witnesses for n < 2^64
  let witnesses = [2.BigInt, 3.BigInt, 5.BigInt, 7.BigInt, 11.BigInt, 13.BigInt, 23.BigInt]
  for a in witnesses:
    if a >= n: continue
    var x = a ^ d mod n
    if x == 1 or x == n - 1: continue
    var composite = true
    for i in 1..<r:
      x = x ^ 2 mod n
      if x == n - 1:
        composite = false
        break
    if composite: return false
  return true

proc generateFirstNPrimes(n: int): seq[BigInt] =
  result = @[]
  if n <= 0: return
  var num = 2.BigInt
  while result.len < n:
    if isPrime(num):
      result.add(num)
    num += 1

proc generatePrimesUpTo(limit: BigInt): seq[BigInt] =
  result = @[]
  if limit < 2: return
  var num = 2.BigInt
  while num <= limit:
    if isPrime(num):
      result.add(num)
    num += 1

proc factorize(n: BigInt): seq[BigInt] =
  result = @[]
  var num = n
  var i = 2.BigInt
  while i * i <= num:
    while num mod i == 0:
      result.add(i)
      num = num div i
    i += 1
  if num > 1:
    result.add(num)

proc benchmarkPrimality(n: BigInt, trials: int = 10): float =
  var total = 0.0
  for _ in 1..trials:
    let start = cpuTime()
    discard isPrime(n)
    let stop = cpuTime()
    total += (stop - start)
  result = total / float(trials)

proc main() =
  var mode = ""
  var arg = ""
  var parser = initOptParser()
  for kind, key, val in parser.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "test", "generate", "up-to", "factor", "bench":
        mode = key
        arg = val
      else:
        styledEcho(fgRed, "Unknown option: ", key)
        quit(1)
    of cmdArgument:
      if mode == "":
        styledEcho(fgRed, "No mode specified")
        quit(1)
      else:
        arg = val

  if mode == "":
    styledEcho(fgRed, "No mode specified")
    quit(1)

  try:
    case mode
    of "test":
      let num = parseBiggestInt(arg).BigInt
      let res = isPrime(num)
      if res:
        styledEcho(fgGreen, fmt"{num} is prime")
      else:
        styledEcho(fgRed, fmt"{num} is not prime")
    of "generate":
      let count = parseInt(arg)
      let primes = generateFirstNPrimes(count)
      styledEcho(fgBlue, "First ", $count, " primes: ", primes.mapIt($it).join(", "))
    of "up-to":
      let limit = parseBiggestInt(arg).BigInt
      let primes = generatePrimesUpTo(limit)
      styledEcho(fgBlue, "Primes up to ", $limit, ": ", primes.mapIt($it).join(", "))
    of "factor":
      let num = parseBiggestInt(arg).BigInt
      let factors = factorize(num)
      styledEcho(fgBlue, "Factors of ", $num, ": ", factors.mapIt($it).join(" * "))
    of "bench":
      let num = parseBiggestInt(arg).BigInt
      let avgTime = benchmarkPrimality(num)
      styledEcho(fgYellow, fmt"Average time for primality test on {num}: {avgTime:.6f} seconds")
    else:
      styledEcho(fgRed, "Invalid mode")
      quit(1)
  except:
    styledEcho(fgRed, "Invalid argument: ", arg)
    quit(1)

when isMainModule:
  main()