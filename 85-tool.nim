# Steganography Tool
# Hide data in images
#
# Usage:
#   nim c -d:release crypto-steganography.nim
#   ./crypto-steganography [options]

import parseopt, os, strutils, strformat, streams, endians, zlib, crc32

proc showHelp() =
  echo """
\e[36mSteganography Tool - Hide data in images\e[0m

Usage:
  crypto-steganography [options]

Options:
  -e, --embed       Embed data into image
  -x, --extract     Extract data from image
  -c, --capacity    Check embedding capacity of image
  -f, --file FILE   Input PNG file
  -d, --data FILE   Data file to embed (for embed)
  -o, --output FILE Output file (PNG for embed, data for extract)
  -k, --key KEY     Encryption key
  -h, --help        Show this help

Examples:
  crypto-steganography --embed -f input.png -d secret.txt -o output.png -k mykey
  crypto-steganography --extract -f output.png -o extracted.txt -k mykey
  crypto-steganography --capacity -f input.png
  """

proc encrypt(data: seq[byte], key: string): seq[byte] =
  result = newSeq[byte](data.len)
  for i in 0..<data.len:
    result[i] = data[i] xor key[i mod key.len].byte

proc decrypt(data: seq[byte], key: string): seq[byte] =
  encrypt(data, key)  # XOR is symmetric

proc readUint32BE(data: seq[byte], pos: int): uint32 =
  (data[pos].uint32 shl 24) or (data[pos+1].uint32 shl 16) or (data[pos+2].uint32 shl 8) or data[pos+3].uint32

proc writeUint32BE(val: uint32): seq[byte] =
  @[((val shr 24) and 0xFF).byte, ((val shr 16) and 0xFF).byte, ((val shr 8) and 0xFF).byte, (val and 0xFF).byte]

proc getImageData(path: string): tuple[width, height, colorType, bitDepth: int, pixelData: seq[byte]] =
  if not fileExists(path):
    raise newException(IOError, "File not found")
  var data = readFile(path)
  if data.len < 8 or data[0..7] != @[137'u8, 80, 78, 71, 13, 10, 26, 10]:
    raise newException(ValueError, "Not a valid PNG file")
  var pos = 8
  var idatData = newSeq[byte]()
  var width, height, bitDepth, colorType: int
  while pos < data.len - 8:
    var length = readUint32BE(data, pos).int
    var chunkType = data[pos+4..pos+7]
    pos += 8
    if chunkType == "IHDR":
      width = readUint32BE(data, pos).int
      height = readUint32BE(data, pos+4).int
      bitDepth = data[pos+8].int
      colorType = data[pos+9].int
      if colorType != 2 or bitDepth != 8:
        raise newException(ValueError, "Only RGB PNG with 8-bit depth supported")
    elif chunkType == "IDAT":
      idatData.add(data[pos..pos+length-1])
    pos += length + 4  # skip CRC
  var decompressed = zlib.uncompress(idatData)
  var pixelData = newSeq[byte]()
  var rowLen = width * 3
  var idx = 0
  for y in 0..<height:
    var filter = decompressed[idx]
    idx += 1
    if filter != 0:
      raise newException(ValueError, "Unsupported filter type (only None supported)")
    pixelData.add(decompressed[idx..idx+rowLen-1])
    idx += rowLen
  result = (width, height, colorType, bitDepth, pixelData)

proc embedData(pixelData: seq[byte], data: seq[byte]): seq[byte] =
  result = pixelData
  var bitIdx = 0
  for i in 0..<data.len:
    for j in 0..<8:
      if bitIdx >= result.len:
        raise newException(ValueError, "Data too large for image")
      var bit = (data[i].int shr (7-j)) and 1
      result[bitIdx] = (result[bitIdx] and 0xFE'u8) or bit.byte
      bitIdx += 1

proc extractData(pixelData: seq[byte], length: int): seq[byte] =
  result = newSeq[byte](length)
  var bitIdx = 0
  for i in 0..<length:
    var byte = 0
    for j in 0..<8:
      var bit = (pixelData[bitIdx] and 1).int
      byte = (byte shl 1) or bit
      bitIdx += 1
    result[i] = byte.byte

proc writePNG(path: string, width, height, bitDepth, colorType: int, pixelData: seq[byte]) =
  var filtered = newSeq[byte]()
  var rowLen = width * 3
  for y in 0..<height:
    filtered.add(0'u8)  # filter None
    filtered.add(pixelData[y*rowLen .. (y+1)*rowLen-1])
  var compressed = zlib.compress(filtered, stream = RAW_DEFLATE)
  var ihdrData = writeUint32BE(width.uint32) & writeUint32BE(height.uint32) & @[bitDepth.byte, colorType.byte, 0'u8, 0'u8, 0'u8]
  var ihdr = writeUint32BE(ihdrData.len.uint32) & "IHDR".toBytes & ihdrData & crc32("IHDR".toBytes & ihdrData).writeUint32BE
  var idat = writeUint32BE(compressed.len.uint32) & "IDAT".toBytes & compressed & crc32("IDAT".toBytes & compressed).writeUint32BE
  var iend = writeUint32BE(0.uint32) & "IEND".toBytes & crc32("IEND".toBytes).writeUint32BE
  var pngData = @[137'u8, 80, 78, 71, 13, 10, 26, 10] & ihdr & idat & iend
  writeFile(path, pngData)

proc main() =
  var embed, extract, capacity = false
  var inputFile, dataFile, outputFile, key = ""
  var p = initOptParser()
  for kind, keyOpt, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case keyOpt
      of "h", "help":
        showHelp()
        quit(0)
      of "e", "embed":
        embed = true
      of "x", "extract":
        extract = true
      of "c", "capacity":
        capacity = true
      of "f", "file":
        inputFile = val
      of "d", "data":
        dataFile = val
      of "o", "output":
        outputFile = val
      of "k", "key":
        key = val
    of cmdArgument:
      discard
  try:
    if capacity:
      if inputFile == "":
        raise newException(ValueError, "Input file required")
      var (width, height, _, _, pixelData) = getImageData(inputFile)
      var cap = pixelData.len div 8
      echo fmt"\e[32mCapacity: {cap} bytes ({width}x{height} image)\e[0m"
    elif embed:
      if inputFile == "" or dataFile == "" or outputFile == "" or key == "":
        raise newException(ValueError, "All options required for embed")
      var (width, height, colorType, bitDepth, pixelData) = getImageData(inputFile)
      var data = readFile(dataFile)
      var encData = encrypt(data, key)
      if encData.len > pixelData.len div 8:
        raise newException(ValueError, "Data too large for image")
      var modified = embedData(pixelData, encData)
      writePNG(outputFile, width, height, bitDepth, colorType, modified)
      echo fmt"\e[32mData embedded successfully into {outputFile}\e[0m"
    elif extract:
      if inputFile == "" or outputFile == "" or key == "":
        raise newException(ValueError, "All options required for extract")
      var (_, _, _, _, pixelData) = getImageData(inputFile)
      var cap = pixelData.len div 8
      var extracted = extractData(pixelData, cap)
      var decData = decrypt(extracted, key)
      # Find actual length, assume data ends with null or something, but for simplicity, write all
      writeFile(outputFile, decData)
      echo fmt"\e[32mData extracted successfully to {outputFile}\e[0m"
    else:
      showHelp()
  except Exception as e:
    echo fmt"\e[31mError: {e.msg}\e[0m"
    quit(1)

when isMainModule:
  main()