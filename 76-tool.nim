# ASCII Art Generator
# Generate ASCII art from images
#
# Usage:
#   nim c -d:release gen-ascii.nim
#   ./gen-ascii [options]

import parseopt, os, strutils, strformat, streams, sequtils, math

type
  RGB = tuple[r, g, b: uint8]
  BMPHeader = object
    signature: array[2, char]
    fileSize: int32
    reserved: int32
    dataOffset: int32
  DIBHeader = object
    headerSize: int32
    width: int32
    height: int32
    planes: int16
    bitsPerPixel: int16
    compression: int32
    imageSize: int32
    xPixelsPerMeter: int32
    yPixelsPerMeter: int32
    colorsUsed: int32
    importantColors: int32

const defaultCharset = " .:-=+*#%@"

proc showHelp() =
  echo """
ASCII Art Generator - Generate ASCII art from images

Usage:
  gen-ascii [options]

Options:
  -h, --help             Show this help
  -i, --input FILE       Input image file (BMP format, 24-bit)
  -o, --output FILE      Output file (default: stdout)
  -w, --width INT        Output width in characters (default: 80)
  -t, --height INT       Output height in characters (default: auto)
  -c, --charset STRING   Character set (default: " .:-=+*#%@")
  -C, --color            Enable color output (ANSI truecolor)

Examples:
  gen-ascii --help
  gen-ascii -i image.bmp
  gen-ascii -i image.bmp -o art.txt -w 100 -C
  """

proc loadBMP(path: string): seq[seq[RGB]] =
  var fs = newFileStream(path, fmRead)
  if fs.isNil:
    raise newException(IOError, "Cannot open file: " & path)
  
  var bmpHeader: BMPHeader
  discard fs.readData(addr bmpHeader, sizeof(BMPHeader))
  if bmpHeader.signature != ['B', 'M']:
    raise newException(ValueError, "Not a valid BMP file")
  
  var dibHeader: DIBHeader
  discard fs.readData(addr dibHeader, sizeof(DIBHeader))
  if dibHeader.bitsPerPixel != 24 or dibHeader.compression != 0:
    raise newException(ValueError, "Only 24-bit uncompressed BMP supported")
  
  let width = dibHeader.width.int
  let height = dibHeader.height.int
  fs.setPosition(bmpHeader.dataOffset.int)
  
  result = newSeq[seq[RGB]](height)
  let rowSize = ((width * 3 + 3) div 4) * 4  # Padded to 4 bytes
  for y in countdown(height - 1, 0):  # BMP rows are bottom to top
    result[y] = newSeq[RGB](width)
    for x in 0..<width:
      let b = fs.readUint8()
      let g = fs.readUint8()
      let r = fs.readUint8()
      result[y][x] = (r, g, b)
    # Skip padding
    for i in 0..< (rowSize - width * 3):
      discard fs.readUint8()
  fs.close()

proc resize(image: seq[seq[RGB]], newWidth, newHeight: int): seq[seq[RGB]] =
  let oldHeight = image.len
  let oldWidth = if oldHeight > 0: image[0].len else: 0
  result = newSeq[seq[RGB]](newHeight)
  for y in 0..<newHeight:
    result[y] = newSeq[RGB](newWidth)
    for x in 0..<newWidth:
      let srcY = (y * oldHeight) div newHeight
      let srcX = (x * oldWidth) div newWidth
      result[y][x] = image[srcY][srcX]

proc toGrayscale(image: seq[seq[RGB]]): seq[seq[float]] =
  result = newSeq[seq[float]](image.len)
  for y in 0..<image.len:
    result[y] = newSeq[float](image[y].len)
    for x in 0..<image[y].len:
      let (r, g, b) = image[y][x]
      result[y][x] = 0.299 * r.float + 0.587 * g.float + 0.114 * b.float

proc generateASCII(grayscale: seq[seq[float]], charset: string, color: bool, image: seq[seq[RGB]]): string =
  let height = grayscale.len
  if height == 0: return ""
  let width = grayscale[0].len
  let numChars = charset.len
  var lines: seq[string]
  for y in 0..<height:
    var line = ""
    for x in 0..<width:
      let gray = grayscale[y][x]
      let index = clamp(int((gray / 255.0) * (numChars - 1).float), 0, numChars - 1)
      let ch = charset[numChars - 1 - index]  # Darker chars for brighter
      if color:
        let (r, g, b) = image[y][x]
        line.add fmt"\e[38;2;{r};{g};{b}m{ch}\e[0m"
      else:
        line.add ch
    lines.add(line)
  result = lines.join("\n")

proc main() =
  var inputFile = ""
  var outputFile = ""
  var width = 80
  var height = 0
  var charset = defaultCharset
  var color = false
  
  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "i", "input":
        inputFile = val
      of "o", "output":
        outputFile = val
      of "w", "width":
        try:
          width = parseInt(val)
        except:
          echo "Invalid width: " & val
          quit(1)
      of "t", "height":
        try:
          height = parseInt(val)
        except:
          echo "Invalid height: " & val
          quit(1)
      of "c", "charset":
        charset = val
      of "C", "color":
        color = true
    of cmdArgument:
      if inputFile == "":
        inputFile = key
  
  if inputFile == "":
    echo "Error: Input file required"
    showHelp()
    quit(1)
  
  if not fileExists(inputFile):
    echo "Error: Input file does not exist: " & inputFile
    quit(1)
  
  try:
    var image = loadBMP(inputFile)
    if height == 0:
      height = (image.len * width) div image[0].len
    image = resize(image, width, height)
    let grayscale = toGrayscale(image)
    let asciiArt = generateASCII(grayscale, charset, color, image)
    
    if outputFile != "":
      writeFile(outputFile, asciiArt)
    else:
      echo asciiArt
  except Exception as e:
    echo "Error: " & e.msg
    quit(1)

when isMainModule:
  main()