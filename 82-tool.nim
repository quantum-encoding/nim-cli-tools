# OTP Generator
# TOTP/HOTP one-time password generator
#
# Usage:
#   nim c -d:release crypto-otp.nim
#   ./crypto-otp [options]

import parseopt, os, strutils, strformat, times, math, random, base64

const
  Base32Alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
  Sha1BlockSize = 64

proc base32Decode(input: string): string =
  ## Decode base32 string to bytes (as string)
  var
    bits = ""
    output = ""
  for c in input.toUpperAscii():
    if c == '=': break
    let idx = Base32Alphabet.find(c)
    if idx == -1: raise newException(ValueError, "Invalid base32 character")
    bits.add(intToBin(idx, 5))
  while bits.len mod 8 != 0:
    bits.add('0')
  for i in countup(0, bits.len-1, 8):
    let byteStr = bits[i..i+7]
    output.add(char(parseBinInt(byteStr)))
  return output

proc sha1(data: string): string =
  ## Compute SHA1 hash of data (as bytes in string)
  # This is a basic implementation since stdlib's sha1 is for strings, but we'll use it carefully
  # Actually, Nim's sha1.secureHash takes string, but to hash bytes, we can pass the string directly
  import sha1
  return secureHash(data)

proc hmacSha1(key: string, message: string): string =
  ## Compute HMAC-SHA1
  var keyPadded = key
  if keyPadded.len > Sha1BlockSize:
    keyPadded = sha1(keyPadded)
  while keyPadded.len < Sha1BlockSize:
    keyPadded.add('\0')
  var ipad = ""
  var opad = ""
  for b in keyPadded:
    ipad.add(char(b.int xor 0x36))
    opad.add(char(b.int xor 0x5c))
  ipad.add(message)
  opad.add(sha1(ipad))
  return sha1(opad)

proc hotp(secret: string, counter: int64): string =
  ## Generate HOTP
  let counterBytes = ""
  for i in 0..7:
    counterBytes.add(char((counter shr (56 - i*8)) and 0xFF))
  let hmac = hmacSha1(secret, counterBytes)
  let offset = hmac[hmac.len-1].int and 0x0F
  var code = 0.int64
  for i in 0..3:
    code = code shl 8
    code = code or hmac[offset + i].int
  code = code and 0x7FFFFFFF
  let otp = code mod 1000000
  return fmt"{otp:06}"

proc totp(secret: string): string =
  ## Generate TOTP
  let now = getTime().toUnix()
  let counter = now div 30
  return hotp(secret, counter)

proc validateOtp(secret: string, otp: string, otpType: string, counter: int64 = 0): bool =
  ## Validate OTP
  if otpType == "totp":
    let generated = totp(secret)
    return generated == otp
  elif otpType == "hotp":
    let generated = hotp(secret, counter)
    return generated == otp
  return false

proc generateBackupCodes(count: int): seq[string] =
  ## Generate backup codes (10-digit random numbers)
  randomize()
  var codes: seq[string]
  for i in 0..<count:
    var code = ""
    for j in 0..<10:
      code.add($rand(9))
    codes.add(code)
  return codes

proc generateQrUri(secret: string, issuer: string, account: string, otpType: string): string =
  ## Generate otpauth URI for QR code
  let encodedSecret = base64.encode(secret).replace("=", "").replace("+", "-").replace("/", "_")  # base64url
  return fmt"otpauth://{otpType}/{issuer}:{account}?secret={encodedSecret}&issuer={issuer}"

proc showHelp() =
  echo """
\e[32mOTP Generator - TOTP/HOTP one-time password generator\e[0m

Usage:
  crypto-otp <command> [options]

Commands:
  totp      Generate TOTP
  hotp      Generate HOTP
  validate  Validate OTP
  qr        Generate QR code URI
  backup    Generate backup codes

Options:
  -s, --secret <secret>    Base32 secret key
  -o, --otp <code>         OTP code to validate
  -c, --counter <num>      Counter for HOTP (default: 0)
  -t, --type <type>        OTP type: totp or hotp (default: totp)
  -i, --issuer <name>      Issuer for QR
  -a, --account <name>     Account for QR
  -n, --count <num>        Number of backup codes (default: 5)
  -h, --help               Show this help

Examples:
  crypto-otp totp --secret JBSWY3DPEHPK3PXP
  crypto-otp hotp --secret JBSWY3DPEHPK3PXP --counter 1
  crypto-otp validate --secret JBSWY3DPEHPK3PXP --otp 123456 --type totp
  crypto-otp qr --secret JBSWY3DPEHPK3PXP --issuer Example --account user@example.com --type totp
  crypto-otp backup --count 10
  crypto-otp --help
"""

proc main() =
  var
    secret = ""
    otp = ""
    counter = 0'i64
    otpType = "totp"
    issuer = ""
    account = ""
    count = 5
    command = ""

  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdArgument:
      if command == "":
        command = key
      else:
        echo "\e[31mError: Too many arguments\e[0m"
        quit(1)
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "s", "secret":
        secret = val
      of "o", "otp":
        otp = val
      of "c", "counter":
        try:
          counter = parseInt(val).int64
        except:
          echo "\e[31mError: Invalid counter\e[0m"
          quit(1)
      of "t", "type":
        if val notin ["totp", "hotp"]:
          echo "\e[31mError: Invalid type\e[0m"
          quit(1)
        otpType = val
      of "i", "issuer":
        issuer = val
      of "a", "account":
        account = val
      of "n", "count":
        try:
          count = parseInt(val)
        except:
          echo "\e[31mError: Invalid count\e[0m"
          quit(1)

  try:
    case command
    of "totp":
      if secret == "":
        echo "\e[31mError: Secret required for TOTP\e[0m"
        quit(1)
      let decodedSecret = base32Decode(secret)
      echo "\e[32mTOTP Code: " & totp(decodedSecret) & "\e[0m"
    of "hotp":
      if secret == "":
        echo "\e[31mError: Secret required for HOTP\e[0m"
        quit(1)
      let decodedSecret = base32Decode(secret)
      echo "\e[32mHOTP Code: " & hotp(decodedSecret, counter) & "\e[0m"
    of "validate":
      if secret == "" or otp == "":
        echo "\e[31mError: Secret and OTP required for validation\e[0m"
        quit(1)
      let decodedSecret = base32Decode(secret)
      if validateOtp(decodedSecret, otp, otpType, counter):
        echo "\e[32mOTP is valid\e[0m"
      else:
        echo "\e[31mOTP is invalid\e[0m"
    of "qr":
      if secret == "" or issuer == "" or account == "":
        echo "\e[31mError: Secret, issuer, and account required for QR\e[0m"
        quit(1)
      let decodedSecret = base32Decode(secret)
      echo "\e[32mQR URI: " & generateQrUri(decodedSecret, issuer, account, otpType) & "\e[0m"
    of "backup":
      let codes = generateBackupCodes(count)
      echo "\e[32mBackup Codes:\e[0m"
      for code in codes:
        echo code
    else:
      echo "\e[31mError: Unknown command. Use --help for usage\e[0m"
      quit(1)
  except ValueError:
    echo "\e[31mError: Invalid secret (base32 decode failed)\e[0m"
    quit(1)
  except:
    echo "\e[31mError: Unexpected error\e[0m"
    quit(1)

when isMainModule:
  main()