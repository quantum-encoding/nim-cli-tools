# Multi-Algorithm Checksum
# Calculate MD5, SHA1, SHA256, CRC32 checksums
#
# Usage:
#   nim c -d:release file-checksum.nim
#   ./file-checksum [options]

import parseopt, os, strutils, strformat, tables, times, terminal, streams, md5, sha1, crc32, json

type ChecksumResult = object
  path*: string
  checksums*: Table[string, string]
  time*: float

proc showHelp() =
  echo """
Multi-Algorithm Checksum - Calculate MD5, SHA1, SHA256, CRC32 checksums

Usage:
  file-checksum [options] <files>

Options:
  -h, --help                Show this help
  -r, --recursive           Process directories recursively
  -a, --algorithms <algos>  Comma-separated list of algorithms (default: md5,sha1,sha256,crc32)
  -f, --format <fmt>        Output format: text or json (default: text)
  -b, --benchmark           Show computation time
  -v, --verify <file>       Verify against checksums in file (format: path checksum)
  --verify-algo <algo>      Algorithm to verify (default: md5)

Examples:
  file-checksum file.txt
  file-checksum -r -b directory/
  file-checksum -a md5,sha256 -f json file.txt
  file-checksum -v checksums.txt --verify-algo sha256 file.txt
  """

proc computeChecksums(path: string, algos: seq[string], benchmark: bool): ChecksumResult =
  var checksums = initTable[string, string]()
  var startTime = 0.0
  if benchmark:
    startTime = cpuTime()
  
  var fs: FileStream
  try:
    fs = newFileStream(path, fmRead)
    if fs == nil:
      raise newException(IOError, "Cannot open file: " & path)
    
    var md5ctx: MD5Context
    var sha1ctx: SHA1Context
    var sha256ctx: SHA256Context
    var crc32val: uint32 = 0
    
    if "md5" in algos: md5ctx = newMD5Context()
    if "sha1" in algos: sha1ctx = newSHA1Context()
    if "sha256" in algos: sha256ctx = newSHA256Context()
    
    while not fs.atEnd():
      var buf = fs.readStr(4096)
      if "md5" in algos: md5ctx.update(buf)
      if "sha1" in algos: sha1ctx.update(buf)
      if "sha256" in algos: sha256ctx.update(buf)
      if "crc32" in algos: crc32val = crc32.crc32(buf, crc32val)
    
    if "md5" in algos: checksums["md5"] = toHex(md5ctx.finalize(), 32).toLowerAscii()
    if "sha1" in algos: checksums["sha1"] = toHex(sha1ctx.finalize(), 40).toLowerAscii()
    if "sha256" in algos: checksums["sha256"] = toHex(sha256ctx.finalize(), 64).toLowerAscii()
    if "crc32" in algos: checksums["crc32"] = toHex(crc32val.int, 8).toLowerAscii()
    
  finally:
    if fs != nil: fs.close()
  
  var endTime = cpuTime()
  return ChecksumResult(path: path, checksums: checksums, time: endTime - startTime)

proc loadChecksums(file: string): Table[string, string] =
  var t = initTable[string, string]()
  try:
    for line in lines(file):
      let parts = line.splitWhitespace()
      if parts.len >= 2:
        t[parts[0]] = parts[1]
  except:
    echo fgRed, "Error loading checksum file: ", getCurrentExceptionMsg(), fgDefault
    quit(1)
  return t

proc outputResults(results: seq[ChecksumResult], format: string, verify: bool, verifyAlgo: string, expected: Table[string, string]) =
  if format == "json":
    var jsonResults = newJArray()
    for r in results:
      var obj = %*{"path": r.path, "checksums": r.checksums}
      if verify:
        if expected.getOrDefault(r.path, "") == r.checksums.getOrDefault(verifyAlgo, ""):
          obj["verified"] = %true
        else:
          obj["verified"] = %false
      if r.time > 0:
        obj["time"] = %r.time
      jsonResults.add(obj)
    echo $jsonResults
  else:
    for r in results:
      echo fgGreen, r.path, fgDefault
      for algo, sum in r.checksums:
        if verify and algo == verifyAlgo:
          if expected.getOrDefault(r.path, "") == sum:
            echo "  ", algo, ": ", fgGreen, sum, " (MATCH)", fgDefault
          else:
            echo "  ", algo, ": ", fgRed, sum, " (MISMATCH)", fgDefault
        else:
          echo "  ", algo, ": ", sum
      if r.time > 0:
        echo fmt"  Time: {r.time:.3f}s"

proc main() =
  var algorithms = @["md5", "sha1", "sha256", "crc32"]
  var recursive = false
  var outputFormat = "text"
  var benchmark = false
  var verifyMode = false
  var verifyFile = ""
  var verifyAlgo = "md5"
  var files: seq[string]
  
  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "r", "recursive":
        recursive = true
      of "a", "algorithms":
        algorithms = val.split(',').mapIt(it.strip())
      of "f", "format":
        if val notin ["text", "json"]:
          echo fgRed, "Invalid format: ", val, fgDefault
          quit(1)
        outputFormat = val
      of "b", "benchmark":
        benchmark = true
      of "v", "verify":
        verifyMode = true
        verifyFile = val
      of "verify-algo":
        verifyAlgo = val
      else:
        echo fgRed, "Unknown option: ", key, fgDefault
        quit(1)
    of cmdArgument:
      files.add(key)
  
  if files.len == 0:
    echo fgRed, "No files specified", fgDefault
    showHelp()
    quit(1)
  
  var expected = initTable[string, string]()
  if verifyMode:
    if verifyFile == "":
      echo fgRed, "Verify file not specified", fgDefault
      quit(1)
    expected = loadChecksums(verifyFile)
    if verifyAlgo notin algorithms:
      algorithms.add(verifyAlgo)
  
  var results: seq[ChecksumResult]
  for f in files:
    if dirExists(f):
      if recursive:
        for p in walkDirRec(f):
          if fileExists(p):
            try:
              results.add computeChecksums(p, algorithms, benchmark)
            except:
              echo fgRed, "Error processing ", p, ": ", getCurrentExceptionMsg(), fgDefault
      else:
        echo fgRed, "Skipping directory ", f, ", use --recursive", fgDefault
    elif fileExists(f):
      try:
        results.add computeChecksums(f, algorithms, benchmark)
      except:
        echo fgRed, "Error processing ", f, ": ", getCurrentExceptionMsg(), fgDefault
    else:
      echo fgRed, "File not found: ", f, fgDefault
  
  outputResults(results, outputFormat, verifyMode, verifyAlgo, expected)

when isMainModule:
  main()