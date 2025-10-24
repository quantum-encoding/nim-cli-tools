# Password Generator
# Generate secure random passwords
#
# Usage:
#   nim c -d:release gen-password.nim
#   ./gen-password [options]

import parseopt, os, strutils, strformat, random, terminal, math

proc showHelp() =
  echo """
Password Generator - Generate secure random passwords

Usage:
  gen-password [options]

Options:
  -l, --length <num>    Password length (default: 12)
  -u, --uppercase       Include uppercase letters
  -L, --lowercase       Include lowercase letters (default)
  -d, --digits          Include digits
  -s, --symbols         Include symbols
  -p, --pronounceable   Generate pronounceable password (ignores character sets)
  -b, --bulk <num>      Generate multiple passwords (default: 1)
  -h, --help            Show this help

Examples:
  gen-password
  gen-password -l 16 -u -d -s
  gen-password -p -l 8
  gen-password -b 5
  """

proc generateRandom(length: int, chars: string): string =
  var result = ""
  for _ in 1..length:
    result &= chars[rand(chars.len - 1)]
  result

proc generatePronounceable(length: int): string =
  let vowels = "aeiou"
  let consonants = "bcdfghjklmnpqrstvwxyz"
  var result = ""
  var i = 0
  while result.len < length:
    if i mod 2 == 0:
      result &= consonants[rand(consonants.len - 1)]
    else:
      result &= vowels[rand(vowels.len - 1)]
    i += 1
  result = result.substr(0, length - 1)

proc calculateStrength(length: int, charCount: int): string =
  if charCount == 0:
    return "Unknown"
  let entropy = float(length) * log2(float(charCount))
  if entropy < 28: "Weak"
  elif entropy < 36: "Fair"
  elif entropy < 60: "Good"
  elif entropy < 128: "Strong"
  else: "Very Strong"

proc main() =
  randomize()
  var length = 12
  var useUpper = false
  var useLower = true
  var useDigits = false
  var useSymbols = false
  var pronounceable = false
  var bulk = 1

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
      of "l", "length":
        try:
          length = parseInt(val)
          if length <= 0:
            raise newException(ValueError, "Length must be positive")
        except ValueError:
          echo "Invalid length: ", val
          quit(1)
      of "u", "uppercase":
        useUpper = true
      of "L", "lowercase":
        useLower = true
      of "d", "digits":
        useDigits = true
      of "s", "symbols":
        useSymbols = true
      of "p", "pronounceable":
        pronounceable = true
      of "b", "bulk":
        try:
          bulk = parseInt(val)
          if bulk <= 0:
            raise newException(ValueError, "Bulk must be positive")
        except ValueError:
          echo "Invalid bulk: ", val
          quit(1)
    of cmdArgument:
      echo "Unexpected argument: ", key
      showHelp()
      quit(1)

  # Prepare character set
  let lowerChars = "abcdefghijklmnopqrstuvwxyz"
  let upperChars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
  let digitChars = "0123456789"
  let symbolChars = "!@#$%^&*()-_=+[]{}|;:',.<>?/`~"
  var allChars = ""
  if useLower: allChars &= lowerChars
  if useUpper: allChars &= upperChars
  if useDigits: allChars &= digitChars
  if useSymbols: allChars &= symbolChars

  if not pronounceable and allChars.len == 0:
    echo "No character sets selected. Use -u, -L, -d, -s"
    quit(1)

  # Generate passwords
  for i in 1..bulk:
    var pwd: string
    if pronounceable:
      pwd = generatePronounceable(length)
    else:
      pwd = generateRandom(length, allChars)
    
    let strength = if pronounceable: calculateStrength(length, 20) else: calculateStrength(length, allChars.len)
    
    if bulk == 1:
      setForegroundColor(fgGreen)
      echo pwd
      resetAttributes()
      echo fmt"Strength: {strength}"
    else:
      setForegroundColor(fgGreen)
      echo fmt"Password {i}: {pwd}"
      resetAttributes()
      echo fmt"  Strength: {strength}"

when isMainModule:
  main()