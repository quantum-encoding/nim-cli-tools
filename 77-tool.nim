# Barcode Generator
# Generate barcodes in various formats
#
# Usage:
#   nim c -d:release gen-barcode.nim
#   ./gen-barcode [options]

import parseopt, os, strutils, strformat

proc showHelp() =
  echo """
Barcode Generator - Generate barcodes in various formats

Usage:
  gen-barcode [options] <data>

Options:
  -f, --format FORMAT  Barcode format (default: code39)
  -s, --size SIZE      Size multiplier (default: 1)
  -h, --height HEIGHT  Height of barcode (default: 1)
  -o, --output FILE    Output to file
  -b, --batch FILE     Batch process from file
  -v, --validate       Validate input only
  --help               Show this help

Examples:
  gen-barcode -f code39 "HELLO"
  gen-barcode -b data.txt
  gen-barcode -v "123"
  """

proc getCode39Pattern(c: char): string =
  case c
  of '*': "010010100"
  of '0': "000110100"
  of '1': "100100001"
  of '2': "001100001"
  of '3': "101100000"
  of '4': "000110001"
  of '5': "100110000"
  of '6': "001110000"
  of '7': "000100101"
  of '8': "100100100"
  of '9': "001100100"
  of 'A': "100001001"
  of 'B': "001001001"
  of 'C': "101001000"
  of 'D': "000011001"
  of 'E': "100011000"
  of 'F': "001011000"
  of 'G': "000001101"
  of 'H': "100001100"
  of 'I': "001001100"
  of 'J': "000011100"
  of 'K': "100000011"
  of 'L': "001000011"
  of 'M': "101000010"
  of 'N': "000010011"
  of 'O': "100010010"
  of 'P': "001010010"
  of 'Q': "000000111"
  of 'R': "100000110"
  of 'S': "001000110"
  of 'T': "000010110"
  of 'U': "110000001"
  of 'V': "011000001"
  of 'W': "111000000"
  of 'X': "010010001"
  of 'Y': "110010000"
  of 'Z': "011010000"
  of '-': "010000101"
  of '.': "110000100"
  of ' ': "011000100"
  of '$': "010101000"
  of '/': "010100010"
  of '+': "010001010"
  of '%': "000101010"
  else: ""

proc isValidCode39(data: string): bool =
  for c in data:
    if getCode39Pattern(c) == "": return false
  return true

proc generateCode39(data: string, size: int = 1, height: int = 1): string =
  if not isValidCode39(data):
    raise newException(ValueError, "Invalid characters in data")
  var result = ""
  var fullData = "*" & data & "*"
  for c in fullData:
    let pattern = getCode39Pattern(c)
    for i in 0..8:
      let isBar = i mod 2 == 0
      let isWide = pattern[i] == '1'
      let width = if isWide: 3 * size else 1 * size
      let ch = if isBar: '#' else ' '
      for j in 1..width:
        result.add ch
  # Add quiet zones
  let quiet = ' '.repeat(10 * size)
  result = quiet & result & quiet
  # Repeat for height
  var lines = ""
  for i in 1..height:
    lines.add result & "\n"
  return lines

proc main() =
  var format = "code39"
  var size = 1
  var height = 1
  var output = ""
  var batch = ""
  var validate = false
  var data = ""
  var p = initOptParser()
  try:
    for kind, key, val in p.getopt():
      case kind
      of cmdEnd: break
      of cmdShortOption, cmdLongOption:
        case key
        of "f", "format":
          format = val
        of "s", "size":
          size = parseInt(val)
        of "h", "height":
          height = parseInt(val)
        of "o", "output":
          output = val
        of "b", "batch":
          batch = val
        of "v", "validate":
          validate = true
        of "help":
          showHelp()
          quit(0)
      of cmdArgument:
        if data == "":
          data = val
        else:
          data &= " " & val
  except:
    echo "Error parsing arguments"
    quit(1)
  if format != "code39":
    echo "Unsupported format: " & format
    quit(1)
  if batch != "" and output != "":
    echo "Output file not supported with batch"
    quit(1)
  if batch != "":
    if not fileExists(batch):
      echo "Batch file not found"
      quit(1)
    try:
      var f = open(batch)
      for line in f.lines:
        let d = line.strip()
        if validate:
          if isValidCode39(d):
            echo fmt"Valid: {d}"
          else:
            echo fmt"Invalid: {d}"
        else:
          echo fmt"Barcode for: {d}"
          echo generateCode39(d, size, height)
      f.close()
    except:
      echo "Error processing batch file"
      quit(1)
  elif data != "":
    if validate:
      if isValidCode39(data):
        echo "Valid"
      else:
        echo "Invalid"
    else:
      try:
        let barcode = generateCode39(data, size, height)
        if output == "":
          echo barcode
        else:
          writeFile(output, barcode)
      except ValueError:
        echo "Invalid data for barcode"
        quit(1)
  else:
    echo "No data provided. Use -b for batch or provide data."
    quit(1)

when isMainModule:
  main()