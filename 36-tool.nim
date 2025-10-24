```nim
# Gzip Compression
# Compress and decompress gzip files
#
# Usage:
#   nim c -d:release compress-gzip.nim
#   ./compress-gzip [options]

import parseopt, os, strutils, strformat, gzip, times, terminal

proc showHelp() =
  echo """
Gzip Compression - Compress and decompress gzip files

Usage:
  compress-gzip [options] <file1> [file2] ...

Options:
  -c, --compress     Compress files (default mode if no -d)
  -d, --decompress   Decompress files
  -l, --level <num>  Compression level (0-9, default: 6)
  -b, --benchmark    Show benchmarking time
  -B, --batch        Process multiple files in batch mode
  -h, --help         Show this help

Examples:
  compress-gzip -c file.txt
  compress-gzip -d file.txt.gz
  compress-gzip -c -l 9 -b file.txt
  compress-gzip -d -B file1.gz file2.gz
  """

proc compressFile(file: string, level: int, benchmark: bool) =
  try:
    let out = file & ".gz"
    let start = if benchmark: cpuTime() else: 0.0
    let data = readFile(file)
    let compressed = compress(data, level)
    writeFile(out, compressed)
    if benchmark:
      let elapsed = cpuTime() - start
      styledWrite(stdout, fgYellow, fmt"Time: {elapsed:.3f}s", resetStyle, "\n")
    styledWrite(stdout, fgGreen, "Compressed ", file, " to ", out, resetStyle, "\n")
  except:
    styledWrite(stdout, fgRed, "Error compressing ", file, ": ", getCurrentExceptionMsg(), resetStyle, "\n")
    quit(1)

proc decompressFile(file: string, benchmark: bool) =
  if not file.endsWith(".gz"):
    styledWrite(stdout, fgRed, "Error: ", file, " does not have .gz extension", resetStyle, "\n")
    quit(1)
  try:
    let out = file[0..^4]
    let start = if benchmark: cpuTime() else: 0.0
    let data = readFile(file)
    let decompressed = uncompress(data)
    writeFile(out, decompressed)
    if benchmark:
      let elapsed = cpuTime() - start
      styledWrite(stdout, fgYellow, fmt"Time: {elapsed:.3f}s", resetStyle, "\n")
    styledWrite(stdout, fgGreen, "Decompressed ", file, " to ", out, resetStyle, "\n")
  except:
    styledWrite(stdout, fgRed, "Error decompressing ", file, ": ", getCurrentExceptionMsg(), resetStyle, "\n")
    quit(1)

proc main() =
  var compress = false
  var decompress = false
  var level = 6
  var benchmark = false
  var batch = false
  var files: seq[string]

  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "c", "compress":
        compress = true
      of "d", "decompress":
        decompress = true
      of "l", "level":
        try:
          level = parseInt(val)
          if level < 0 or level > 9:
            styledWrite(stdout, fgRed, "Error: level must be 0-9", resetStyle, "\n")
            quit(1)
        except:
          styledWrite(stdout, fgRed, "Error: invalid level ", val, resetStyle, "\n")
          quit(1)
      of "b", "benchmark":
        benchmark = true
      of "B", "batch":
        batch = true
      of "h", "help":
        showHelp()
        quit(0)
      else:
        styledWrite(stdout, fgRed, "Unknown option: ", key, resetStyle, "\n")
        quit(1)
    of cmdArgument:
      files.add(key)

  if compress and decompress:
    styledWrite(stdout, fgRed, "Error: cannot specify both compress and decompress", resetStyle, "\n")
    quit(1)
  if not compress and not decompress:
    compress = true  # default to compress

  if files.len == 0:
    styledWrite(stdout, fgRed, "Error: no files specified", resetStyle, "\n")
    quit(1)
  if not batch and files.len > 1:
    styledWrite(stdout, fgRed, "Error: multiple files require batch mode (-B)", resetStyle, "\n")
    quit(1)

  for file in files:
    if not fileExists(file):
      styledWrite(stdout, fgRed, "Error: file ", file, " does not exist", resetStyle, "\n")
      quit(1)
    if compress:
      compressFile(file, level, benchmark)
    elif decompress:
      decompressFile(file, benchmark)

when isMainModule:
  main()
```