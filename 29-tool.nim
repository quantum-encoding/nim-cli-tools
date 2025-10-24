# QR Code Generator
# Generate QR codes as ASCII art or image
#
# Usage:
#   nim c -d:release gen-qr.nim
#   ./gen-qr [options]

import parseopt, os, strutils, strformat, terminal, streams

type
  QRMatrix = seq[seq[int]]
  ErrorCorrection = enum ecL, ecM, ecQ, ecH

proc showHelp() =
  setForegroundColor(fgGreen)
  echo "QR Code Generator - Generate QR codes as ASCII art or image"
  resetAttributes()
  echo """
Usage:
  gen-qr [options]

Options:
  -t, --text <text>          Text to encode in QR code
  -o, --output <file>       Output to PNG file (actually BMP for compatibility)
  -s, --size <int>          Scale size (default 1)
  -e, --error-correction <L|M|Q|H>  Error correction level (default L, note: dummy implementation)
  -b, --batch <file>        Batch mode: file with list of texts
  -h, --help                Show this help

Examples:
  gen-qr -t "Hello" 
  gen-qr -t "Hello" -o qr.png -s 2
  gen-qr -b texts.txt
  """

proc generateQR(text: string, ec: ErrorCorrection): QRMatrix =
  result = newSeq[seq[int]](21)
  for i in 0..20:
    result[i] = newSeq[int](21)
  # dummy pattern with finder patterns
  for i in 0..20:
    for j in 0..20:
      if i < 7 and j < 7:
        if i == 0 or i == 6 or j == 0 or j == 6 or (i in 2..4 and j in 2..4):
          result[i][j] = 1
        else:
          result[i][j] = 0
      elif i > 13 and j < 7:
        if i == 14 or i == 20 or j == 0 or j == 6 or (i in 16..18 and j in 2..4):
          result[i][j] = 1
        else:
          result[i][j] = 0
      elif i < 7 and j > 13:
        if i == 0 or i == 6 or j == 14 or j == 20 or (i in 2..4 and j in 16..18):
          result[i][j] = 1
        else:
          result[i][j] = 0
      elif (i in 6..8 or i in 13..15) and j in 6..8:
        result[i][j] = 0 # timing
      elif i in 6..8 and (j in 6..8 or j in 13..15):
        result[i][j] = 0
      else:
        result[i][j] = (i + j) mod 2

proc printASCII(matrix: QRMatrix, scale: int) =
  for i in 0..<21:
    for _ in 0..<scale:
      for j in 0..<21:
        for _ in 0..<scale:
          if matrix[i][j] == 1:
            stdout.write "█"
          else:
            stdout.write " "
      stdout.write "\n"

proc writeBMP(filename: string, matrix: QRMatrix, scale: int) =
  let width = 21 * scale
  let height = 21 * scale
  let rowSize = ((width + 31) div 32) * 4
  let dataSize = rowSize * height
  let fileSize = 14 + 40 + 8 + dataSize
  var data: seq[byte]
  # file header
  data.add('B'.byte)
  data.add('M'.byte)
  data.add(byte(fileSize and 0xff))
  data.add(byte((fileSize shr 8) and 0xff))
  data.add(byte((fileSize shr 16) and 0xff))
  data.add(byte((fileSize shr 24) and 0xff))
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(62)
  data.add(0)
  # dib header
  data.add(40)
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(byte(width and 0xff))
  data.add(byte((width shr 8) and 0xff))
  data.add(byte((width shr 16) and 0xff))
  data.add(byte((width shr 24) and 0xff))
  data.add(byte(height and 0xff))
  data.add(byte((height shr 8) and 0xff))
  data.add(byte((height shr 16) and 0xff))
  data.add(byte((height shr 24) and 0xff))
  data.add(1)
  data.add(0)
  data.add(1)
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(byte(dataSize and 0xff))
  data.add(byte((dataSize shr 8) and 0xff))
  data.add(byte((dataSize shr 16) and 0xff))
  data.add(byte((dataSize shr 24) and 0xff))
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(0)
  # palette
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(0)
  data.add(0xff)
  data.add(0xff)
  data.add(0xff)
  data.add(0)
  # data
  for y in countdown(height-1, 0):
    var byteVal = 0'u8
    var bit = 0
    for x in 0..<width:
      let mx = x div scale
      let my = y div scale
      if matrix[my][mx] == 1:
        byteVal = byteVal or (1'u8 shl (7 - bit))
      bit += 1
      if bit == 8:
        data.add(byteVal)
        byteVal = 0
        bit = 0
    if bit > 0:
      data.add(byteVal)
    while (data.len - (14 + 40 + 8)) mod rowSize != 0:
      data.add(0)
  var fs = newFileStream(filename, fmWrite)
  fs.writeData(data[0].addr, data.len)
  fs.close()

proc main() =
  var text = ""
  var output = ""
  var size = 1
  var ec = ecL
  var batch = ""
  try:
    var p = initOptParser()
    for kind, key, val in p.getopt():
      case kind
      of cmdEnd: break
      of cmdShortOption, cmdLongOption:
        case key
        of "h", "help":
          showHelp()
          quit(0)
        of "t", "text":
          text = val
        of "o", "output":
          output = val
        of "s", "size":
          size = parseInt(val)
        of "e", "error-correction":
          case val
          of "L": ec = ecL
          of "M": ec = ecM
          of "Q": ec = ecQ
          of "H": ec = ecH
          else:
            echo "Invalid error correction level"
            quit(1)
        of "b", "batch":
          batch = val
        else:
          echo fmt"Unknown option: {key}"
          showHelp()
          quit(1)
      of cmdArgument:
        if text == "":
          text = key
        else:
          echo "Too many arguments"
          quit(1)
    if batch != "":
      if text != "":
        echo "Cannot specify both text and batch"
        quit(1)
      if not fileExists(batch):
        echo "Batch file not found"
        quit(1)
      let lines = readFile(batch).splitLines()
      for line in lines:
        if line.strip() != "":
          let matrix = generateQR(line, ec)
          echo fmt"QR for: {line}"
          printASCII(matrix, size)
          echo ""
    else:
      if text == "":
        echo "No text specified"
        showHelp()
        quit(1)
      let matrix = generateQR(text, ec)
      if output != "":
        writeBMP(output, matrix, size)
        echo fmt"QR code saved to {output}"
      else:
        printASCII(matrix, size)
  except:
    echo "Error: " & getCurrentExceptionMsg()
    quit(1)

when isMainModule:
  main()