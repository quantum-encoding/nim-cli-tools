# Password Hasher
# Hash passwords with PBKDF2/bcrypt
#
# Usage:
#   nim c -d:release crypto-pbkdf2.nim
#   ./crypto-pbkdf2 [options]

import parseopt, os, strutils, strformat, terminal, pbkdf2, bcrypt, random, base64

proc showHelp() =
  echo """
Password Hasher - Hash passwords with PBKDF2/bcrypt

Usage:
  crypto-pbkdf2 [options]

Options:
  -h, --help                 Show this help
  -m, --method METHOD        Hashing method: pbkdf2 (default) or bcrypt
  -p, --password PASSWORD    Password to hash or verify
  -H, --hash HASH            Hash to verify against (for verify mode)
  -s, --salt SALT            Salt as hex string (auto-generated if not provided)
  -i, --iterations INT       Iterations for PBKDF2 (default: 10000)
  -v, --verify               Verify mode: check if password matches hash
  -c, --cost INT             Cost for bcrypt (default: 10)

Examples:
  crypto-pbkdf2 --help
  crypto-pbkdf2 --password mypass
  crypto-pbkdf2 --method bcrypt --password mypass
  crypto-pbkdf2 --verify --password mypass --hash "$2b$10$..."
  """

proc generateSalt(len: int = 16): string =
  randomize()
  var salt = newString(len)
  for i in 0..<len:
    salt[i] = char(rand(0..255))
  salt

proc hashPBKDF2(password: string, salt: string, iterations: int): string =
  let key = pbkdf2(password, salt, iterations, 32)
  result = fmt"pbkdf2:{iterations}:{salt.toHex}:{key.toHex}"

proc verifyPBKDF2(password: string, hashStr: string): bool =
  let parts = hashStr.split(':')
  if parts.len != 4 or parts[0] != "pbkdf2":
    return false
  let iterations = parseInt(parts[1])
  let salt = fromHex(parts[2])
  let expectedKey = fromHex(parts[3])
  let computedKey = pbkdf2(password, salt, iterations, 32)
  result = computedKey == expectedKey

proc main() =
  var method = "pbkdf2"
  var password = ""
  var hashStr = ""
  var salt = ""
  var iterations = 10000
  var cost = 10
  var verify = false

  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "m", "method":
        if val in ["pbkdf2", "bcrypt"]:
          method = val
        else:
          styledWrite(stderr, fgRed, "Error: Invalid method. Use pbkdf2 or bcrypt.\n")
          quit(1)
      of "p", "password":
        password = val
      of "H", "hash":
        hashStr = val
      of "s", "salt":
        salt = val
      of "i", "iterations":
        try:
          iterations = parseInt(val)
        except ValueError:
          styledWrite(stderr, fgRed, "Error: Invalid iterations value.\n")
          quit(1)
      of "c", "cost":
        try:
          cost = parseInt(val)
        except ValueError:
          styledWrite(stderr, fgRed, "Error: Invalid cost value.\n")
          quit(1)
      of "v", "verify":
        verify = true
      else:
        styledWrite(stderr, fgRed, fmt"Error: Unknown option '{key}'.\n")
        showHelp()
        quit(1)
    of cmdArgument:
      discard

  if password == "":
    styledWrite(stderr, fgRed, "Error: Password is required.\n")
    showHelp()
    quit(1)

  try:
    if verify:
      if hashStr == "":
        styledWrite(stderr, fgRed, "Error: Hash is required for verify mode.\n")
        quit(1)
      var valid = false
      if hashStr.startsWith("pbkdf2:"):
        valid = verifyPBKDF2(password, hashStr)
      elif hashStr.startsWith("$2"):
        valid = verifyPassword(password, hashStr)
      else:
        styledWrite(stderr, fgRed, "Error: Unsupported hash format.\n")
        quit(1)
      if valid:
        styledWrite(stdout, fgGreen, "Verification successful: Password matches.\n")
      else:
        styledWrite(stdout, fgRed, "Verification failed: Password does not match.\n")
    else:
      var resultHash = ""
      if method == "pbkdf2":
        if salt == "":
          salt = generateSalt()
        else:
          salt = fromHex(salt)
        resultHash = hashPBKDF2(password, salt, iterations)
      else:  # bcrypt
        resultHash = hashPassword(password, cost)
      styledWrite(stdout, fgGreen, fmt"Hashed password: {resultHash}\n")
  except Exception as e:
    styledWrite(stderr, fgRed, fmt"Error: {e.msg}\n")
    quit(1)

when isMainModule:
  main()