```nim
# RSA Key Generator
# Generate RSA key pairs
#
# Usage:
#   nim c -d:release crypto-rsa.nim
#   ./crypto-rsa [options]

import parseopt, os, strutils, strformat, math, random, base64

proc showHelp() =
  echo fmt"""
RSA Key Generator - Generate RSA key pairs

Usage:
  crypto-rsa --generate-keys [--key-size <size>] [--private-key <file>] [--public-key <file>]
  crypto-rsa --encrypt --public-key <file> [--input <file>] [--output <file>]
  crypto-rsa --decrypt --private-key <file> [--input <file>] [--output <file>]

Options:
  -h, --help          Show this help
  --generate-keys     Generate key pair
  --key-size          Key size in bits (default 64, max 64)
  --private-key       Private key file
  --public-key        Public key file
  --encrypt           Encrypt message
  --decrypt           Decrypt message
  --input             Input file (default stdin)
  --output            Output file (default stdout)

Examples:
  crypto-rsa --generate-keys --private-key priv.pem --public-key pub.pem
  echo "hello" | crypto-rsa --encrypt --public-key pub.pem --output encrypted.txt
  crypto-rsa --decrypt --private-key priv.pem --input encrypted.txt
"""

proc modpow(base, exp, mod: int64): int64 =
  var result = 1'i64
  var b = base mod mod
  var e = exp
  while e > 0:
    if (e and 1) == 1:
      result = (result * b) mod mod
    b = (b * b) mod mod
    e = e shr 1
  result

proc is_prime(n: int64): bool =
  if n <= 1: return false
  if n <= 3: return true
  if n mod 2 == 0 or n mod 3 == 0: return false
  var i = 5'i64
  while i * i <= n:
    if n mod i == 0 or n mod (i + 2) == 0: return false
    i += 6
  true

proc generate_prime(bits: int): int64 =
  randomize()
  let min_val = 1'i64 shl (bits - 1)
  let max_val = (1'i64 shl bits) - 1
  while true:
    let p = random(max_val - min_val + 1) + min_val
    if is_prime(p): return p

proc extended_gcd(a, b: int64): (int64, int64, int64) =
  if a == 0:
    return (b, 0'i64, 1'i64)
  let (g, y, x) = extended_gcd(b mod a, a)
  (g, x - (b div a) * y, y)

proc mod_inverse(a, m: int64): int64 =
  let (g, x, _) = extended_gcd(a, m)
  if g != 1:
    raise newException(ValueError, "Inverse doesn't exist")
  (x mod m + m) mod m

proc generate_keys(bits: int): (int64, int64, int64, int64, int64) =
  let p = generate_prime(bits div 2)
  let q = generate_prime(bits div 2)
  let n = p * q
  let phi = (p - 1) * (q - 1)
  let e = 65537'i64
  if gcd(e, phi) != 1:
    raise newException(ValueError, "e not coprime")
  let d = mod_inverse(e, phi)
  (n, e, d, p, q)

proc to_pem(data: string, kind: string): string =
  let b64 = encode(data)
  fmt"""
-----BEGIN {kind}-----
{b64}
-----END {kind}-----
"""

proc from_pem(pem: string, kind: string): string =
  let lines = pem.splitLines()
  var b64 = ""
  var in_block = false
  for line in lines:
    if line == fmt"-----BEGIN {kind}-----":
      in_block = true
    elif line == fmt"-----END {kind}-----":
      break
    elif in_block:
      b64 &= line.strip()
  decode(b64)

proc save_keys(n, e, d, p, q: int64, priv_file, pub_file: string) =
  let priv_data = fmt"{n}:{e}:{d}:{p}:{q}"
  let pub_data = fmt"{n}:{e}"
  writeFile(priv_file, to_pem(priv_data, "RSA PRIVATE KEY"))
  writeFile(pub_file, to_pem(pub_data, "RSA PUBLIC KEY"))

proc load_priv_key(file: string): (int64, int64, int64, int64, int64) =
  let pem = readFile(file)
  let data = from_pem(pem, "RSA PRIVATE KEY")
  let parts = data.split(':')
  if parts.len != 5: raise newException(ValueError, "Invalid private key")
  (parseInt(parts[0]).int64, parseInt(parts[1]).int64, parseInt(parts[2]).int64, parseInt(parts[3]).int64, parseInt(parts[4]).int64)

proc load_pub_key(file: string): (int64, int64) =
  let pem = readFile(file)
  let data = from_pem(pem, "RSA PUBLIC KEY")
  let parts = data.split(':')
  if parts.len != 2: raise newException(ValueError, "Invalid public key")
  (parseInt(parts[0]).int64, parseInt(parts[1]).int64)

proc encrypt_message(pub_key: (int64, int64), message: string): seq[int64] =
  let (n, e) = pub_key
  var result: seq[int64]
  for c in message:
    let m = ord(c).int64
    if m >= n: raise newException(ValueError, "Message too large")
    result.add modpow(m, e, n)
  result

proc decrypt_message(priv_key: (int64, int64, int64, int64, int64), encrypted: seq[int64]): string =
  let (n, _, d, _, _) = priv_key
  var result = ""
  for c in encrypted:
    let m = modpow(c, d, n)
    result.add chr(m.int)
  result

proc main() =
  var generate = false
  var encrypt = false
  var decrypt = false
  var key_size = 64
  var priv_key_file = ""
  var pub_key_file = ""
  var input_file = ""
  var output_file = ""
  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "generate-keys":
        generate = true
      of "encrypt":
        encrypt = true
      of "decrypt":
        decrypt = true
      of "key-size":
        key_size = parseInt(val)
      of "private-key":
        priv_key_file = val
      of "public-key":
        pub_key_file = val
      of "input":
        input_file = val
      of "output":
        output_file = val
    of cmdArgument:
      discard
  try:
    if generate:
      if priv_key_file == "" or pub_key_file == "":
        echo "Error: specify --private-key and --public-key"
        quit(1)
      echo "\e[32mGenerating keys...\e[0m"
      let (n, e, d, p_val, q) = generate_keys(key_size)
      save_keys(n, e, d, p_val, q, priv_key_file, pub_key_file)
      echo fmt"\e[32mKeys saved to {priv_key_file} and {pub_key_file}\e[0m"
    elif encrypt:
      if pub_key_file == "":
        echo "Error: specify --public-key"
        quit(1)
      let pub_key = load_pub_key(pub_key_file)
      let message = if input_file != "": readFile(input_file) else stdin.readAll()
      let encrypted = encrypt_message(pub_key, message)
      let output = encrypted.mapIt($it).join(" ")
      if output_file != "":
        writeFile(output_file, output)
      else:
        echo output
    elif decrypt:
      if priv_key_file == "":
        echo "Error: specify --private-key"
        quit(1)
      let priv_key = load_priv_key(priv_key_file)
      let input = if input_file != "": readFile(input_file) else stdin.readAll()
      let encrypted = input.splitWhitespace().mapIt(parseInt(it).int64)
      let decrypted = decrypt_message(priv_key, encrypted)
      if output_file != "":
        writeFile(output_file, decrypted)
      else:
        echo decrypted
    else:
      showHelp()
  except Exception as e:
    echo fmt"\e[31mError: {e.msg}\e[0m"
    quit(1)

when isMainModule:
  main()
```