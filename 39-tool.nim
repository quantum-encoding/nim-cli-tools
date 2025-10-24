# LZ4 Compressor
# Fast LZ4 compression
#
# Usage:
#   nim c -d:release compress-lz4.nim
#   ./compress-lz4 [options]

import parseopt, os, strutils, strformat, times

type ByteSeq = seq[byte]

proc compressLZ4(input: ByteSeq): ByteSeq =
  if input.len == 0:
    return @[]
  var output: ByteSeq = @[]
  var pos = 0
  var literals: seq[byte] = @[]
  while pos < input.len:
    var matchLen = 0
    var matchOffset = 0
    for i in 1..min(255, pos):
      var len = 0
      while len < 255 and pos + len < input.len and input[pos - i + len] == input[pos + len]:
        len.inc
      if len > matchLen:
        matchLen = len
        matchOffset = i
    if matchLen >= 4:
      # output literals
      var litLen = literals.len
      while litLen > 0:
        var l = min(litLen, 255)
        output.add(l.uint8)
        for j in 0..<l:
          output.add(literals[j])
        litLen -= l
      literals.setLen(0)
      # output match
      output.add(matchLen.uint8)
      output.add((matchOffset shr 8).uint8)
      output.add((matchOffset and 255).uint8)
      pos += matchLen
    else:
      literals.add(input[pos])
      pos.inc
  # output remaining literals
  var litLen = literals.len
  while litLen > 0:
    var l = min(litLen, 255)
    output.add(l.uint8)
    for j in 0..<l:
      output.add(literals[j])
    litLen -= l
  # add end marker
  output.add(0.uint8)
  return output

proc decompressLZ4(input: ByteSeq): ByteSeq =
  var output: ByteSeq = @[]
  var pos = 0
  while pos < input.len:
    var litLen = input[pos].int
    pos.inc
    for i in 0..<litLen:
      if pos >= input.len:
        break
      output.add(input[pos])
      pos.inc
    if litLen == 0:
      break
    if pos + 2 >= input.len:
      break
    var matchLen = input[pos].int
    pos.inc
    var offset = (input[pos].int shl 8) or input[pos+1].int
    pos += 2
    for i in 0..<matchLen:
      if offset > output.len:
        break
      output.add(output[output.len - offset])
  return output

proc showHelp() =
  echo """
LZ4 Compressor - Fast LZ4 compression

Usage:
  compress-lz4 [options] <input> <output>

Options:
  -h, --help       Show this help
  -c, --compress   Compress input to output
  -d, --decompress Decompress input to output
  -b, --benchmark  Benchmark compression of input

Examples:
  compress-lz4 -c file.txt file.lz4
  compress-lz4 -d file.lz4 file.txt
  compress-lz4 -b file.txt
  """

proc error(msg: string) =
  echo "\e[31mError: " & msg & "\e[0m"
  quit(1)

proc success(msg: string) =
  echo "\e[32m" & msg & "\e[0m"

proc main() =
  var compress = false
  var decompress = false
  var benchmark = false
  var inputFile = ""
  var outputFile = ""
  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "c", "compress":
        compress = true
      of "d", "decompress":
        decompress = true
      of "b", "benchmark":
        benchmark = true
    of cmdArgument:
      if inputFile == "":
        inputFile = key
      elif outputFile == "":
        outputFile = key
      else:
        error("Too many arguments")
  if benchmark:
    if inputFile == "":
      error("Input file required for benchmark")
  elif compress or decompress:
    if inputFile == "" or outputFile == "":
      error("Input and output files required")
  else:
    showHelp()
    quit(0)
  try:
    if benchmark:
      var data = readFile(inputFile).mapIt(it.byte)
      var start = cpuTime()
      var compressed = compressLZ4(data)
      var compTime = cpuTime() - start
      start = cpuTime()
      var decompressed = decompressLZ4(compressed)
      var decompTime = cpuTime() - start
      echo fmt"Original size: {data.len}"
      echo fmt"Compressed size: {compressed.len}"
      echo fmt"Compression ratio: {compressed.len.float / data.len.float * 100:.2f}%"
      echo fmt"Compression time: {compTime:.3f}s"
      echo fmt"Decompression time: {decompTime:.3f}s"
      if decompressed != data:
        error("Decompression failed")
      success("Benchmark completed")
    elif compress:
      var data = readFile(inputFile).mapIt(it.byte)
      var compressed = compressLZ4(data)
      writeFile(outputFile, cast[string](compressed))
      success("Compressed successfully")
    elif decompress:
      var data = readFile(inputFile).mapIt(it.byte)
      var decompressed = decompressLZ4(data)
      writeFile(outputFile, cast[string](decompressed))
      success("Decompressed successfully")
  except:
    error(getCurrentExceptionMsg())

when isMainModule:
  main()