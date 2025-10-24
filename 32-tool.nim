# AES Encryption Tool
# Encrypt/decrypt files with AES-256 using PBKDF2 for key derivation and CTR mode for stream cipher.
#
# Usage:
#   nim c -d:release crypto-aes.nim
#   ./crypto-aes -e -p <password> -i <input_file> -o <output_file>  # Encrypt
#   ./crypto-aes -d -p <password> -i <input_file> -o <output_file>  # Decrypt

import parseopt, os, strutils, strformat, terminal, std/aes, std/pbkdf2, std/random

type
  Mode = enum
    mEncrypt, mDecrypt

proc showHelp() =
  echo """
AES Encryption Tool - Encrypt/decrypt files with AES-256

Usage:
  crypto-aes [options]

Options:
  -e, --encrypt     Encrypt mode
  -d, --decrypt     Decrypt mode
  -p, --password    Password for encryption/decryption
  -i, --input       Input file
  -o, --output      Output file
  -h, --help        Show this help

Examples:
  crypto-aes -e -p mypassword -i plaintext.txt -o encrypted.bin
  crypto-aes -d -p mypassword -i encrypted.bin -o decrypted.txt
  crypto-aes --help
  """

proc deriveKey(password: string, salt: string): array[32, byte] =
  var key: array[32, byte]
  pbkdf2(hmacSha256, password, salt, 100000, key)
  return key

proc encryptFile(inputPath: string, outputPath: string, password: string) =
  try:
    let data = readFile(inputPath)
    var salt: array[32, byte]
    randomize()
    for i in 0..<salt.len:
      salt[i] = byte(rand(255))
    let key = deriveKey(password, salt.toString())
    var iv: array[16, byte]
    for i in 0..<iv.len:
      iv[i] = byte(rand(255))
    var aes = initAES(key, iv, ctr)
    var encrypted = aes.encrypt(data.toOpenArrayByte(0, data.len - 1))
    var output = salt & iv & encrypted
    writeFile(outputPath, output.toString())
    styledWriteLine(stdout, fgGreen, "Encryption successful.")
  except:
    styledWriteLine(stderr, fgRed, "Encryption failed: ", getCurrentExceptionMsg())
    quit(1)

proc decryptFile(inputPath: string, outputPath: string, password: string) =
  try:
    let data = readFile(inputPath)
    if data.len < 48:
      raise newException(ValueError, "Invalid encrypted file.")
    let salt = data[0..<32]
    let iv = data[32..<48]
    let encrypted = data[48..^1]
    let key = deriveKey(password, salt.toString())
    var aes = initAES(key, iv.toOpenArrayByte(0, 15), ctr)
    let decrypted = aes.decrypt(encrypted.toOpenArrayByte(0, encrypted.len - 1))
    writeFile(outputPath, decrypted.toString())
    styledWriteLine(stdout, fgGreen, "Decryption successful.")
  except:
    styledWriteLine(stderr, fgRed, "Decryption failed: ", getCurrentExceptionMsg())
    quit(1)

proc main() =
  var mode: Mode
  var password = ""
  var inputFile = ""
  var outputFile = ""
  var showHelpFlag = false

  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelpFlag = true
      of "e", "encrypt":
        mode = mEncrypt
      of "d", "decrypt":
        mode = mDecrypt
      of "p", "password":
        password = val
      of "i", "input":
        inputFile = val
      of "o", "output":
        outputFile = val
    of cmdArgument:
      discard

  if showHelpFlag:
    showHelp()
    quit(0)

  if password == "" or inputFile == "" or outputFile == "":
    styledWriteLine(stderr, fgRed, "Error: Missing required options. Use --help for usage.")
    quit(1)

  if not fileExists(inputFile):
    styledWriteLine(stderr, fgRed, "Error: Input file does not exist.")
    quit(1)

  case mode
  of mEncrypt:
    encryptFile(inputFile, outputFile, password)
  of mDecrypt:
    decryptFile(inputFile, outputFile, password)

when isMainModule:
  main()