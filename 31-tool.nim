# Hash Calculator
# Calculate cryptographic hashes
#
# Usage:
#   nim c -d:release crypto-hash.nim
#   ./crypto-hash [options]

import parseopt, os, strutils, strformat, times, hashes

const
  blockSize = 64
  green = "\e[32m"
  red = "\e[31m"
  reset = "\e[0m"

proc xorStrings(a, b: string): string =
  result = newString(a.len)
  for i in 0..<a.len:
    result[i] = chr(ord(a[i]) xor ord(b[i]))

proc hmac(hashProc: proc(s: string): string, key: string, msg: string): string =
  var k = key
  if k.len > blockSize:
    k = hashProc(k)
  k = k & repeat('\0', blockSize - k.len)
  let ipad = repeat('\x36', blockSize)
  let opad = repeat('\x5c', blockSize)
  let kxoripad = xorStrings(k, ipad)
  let kxoropad = xorStrings(k, opad)
  let inner = hashProc(kxoripad & msg)
  return hashProc(kxoropad & inner)

proc hmacMd5(key, msg: string): string = hmac(getMD5, key, msg)
proc hmacSha1(key, msg: string): string = hmac(getSHA1, key, msg)
proc hmacSha256(key, msg: string): string = hmac(getSHA256, key, msg)

proc computeHash(data: string, hashType: string, key: string = ""): string =
  var h: string
  case hashType
  of "md5":
    if key != "":
      h = hmacMd5(key, data)
    else:
      h = getMD5(data)
  of "sha1":
    if key != "":
      h = hmacSha1(key, data)
    else:
      h = getSHA1(data)
  of "sha256", "blake2":  # blake2 not in stdlib, using sha256
    if key != "":
      h = hmacSha256(key, data)
    else:
      h = getSHA256(data)
  else:
    echo "Unknown hash type: " & hashType
    quit(1)
  return h

proc showHelp() =
  echo """
Hash Calculator - Calculate cryptographic hashes

Usage:
  crypto-hash [options] [input]

Options:
  -h, --help           Show this help
  -t, --type TYPE      Hash type: md5, sha1, sha256, blake2 (blake2 uses sha256)
  -f, --file FILE      Input from file
  -s, --string STR     Input string
  -k, --key KEY        Key for HMAC mode
  -v, --verify HASH    Verify mode: check against this hash
  -b, --benchmark      Benchmark mode: time 10000 hashes

If no -f or -s, the argument is treated as input string.
If -k is provided, computes HMAC.
If -v is provided, verifies the hash instead of printing it.
If -b is provided, runs benchmark.
Default hash type is sha256.

Examples:
  crypto-hash -s "hello"
  crypto-hash -f file.txt -t md5 -k secret
  crypto-hash -s "hello" -v a665a45920422f9d417e4867efdc4fb8a04a1f3fff1fa07e998e86f7f7a27ae3
  crypto-hash -b -s "hello"
"""

proc main() =
  var hashType = "sha256"
  var inputType = "string"
  var input = ""
  var key = ""
  var verifyHash = ""
  var benchmark = false

  var p = initOptParser()
  while true:
    p.next()
    case p.kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case p.key
      of "h", "help":
        showHelp()
        quit(0)
      of "t", "type":
        hashType = p.val
      of "f", "file":
        inputType = "file"
        input = p.val
      of "s", "string":
        inputType = "string"
        input = p.val
      of "k", "key":
        key = p.val
      of "v", "verify":
        verifyHash = p.val
      of "b", "benchmark":
        benchmark = true
    of cmdArgument:
      if input == "":
        input = p.key

  if input == "":
    echo red & "Error: no input provided" & reset
    quit(1)

  var data: string
  try:
    if inputType == "file":
      data = readFile(input)
    else:
      data = input
  except:
    echo red & "Error reading input" & reset
    quit(1)

  if benchmark:
    let start = cpuTime()
    for i in 0..<10000:
      discard computeHash(data, hashType, key)
    let duration = cpuTime() - start
    echo fmt"Time for 10000 hashes: {duration:.3f} seconds"
  else:
    let h = computeHash(data, hashType, key)
    if verifyHash != "":
      if h == verifyHash:
        echo green & "Hash verified" & reset
      else:
        echo red & "Hash not verified" & reset
    else:
      let modeStr = if key != "": "HMAC " else ""
      echo fmt"{modeStr}{hashType.toUpper()} hash: {h}"

when isMainModule:
  main()