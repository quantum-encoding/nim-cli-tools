# TAR Archiver
# Create and extract tar archives
#
# Usage:
#   nim c -d:release compress-tar.nim
#   ./compress-tar [options]

import parseopt, os, strutils, strformat, terminal, tarfile, gzipfiles, streams, sets, times

type
  Mode = enum
    None, Create, Extract, List

proc showHelp() =
  echo """
TAR Archiver - Create and extract tar archives

Usage:
  compress-tar [options] [files...]

Options:
  -c, --create          Create a new archive
  -x, --extract         Extract files from an archive
  -t, --list            List the contents of an archive
  -f, --file ARCHIVE    Use archive file (required for create/extract/list)
  -z, --gzip            Compress/decompress with gzip (.tar.gz)
  -C, --directory DIR   Change to directory DIR before performing operations
  -v, --verbose         Verbose output
  --include PATTERN     Include only files matching PATTERN (glob)
  --exclude PATTERN     Exclude files matching PATTERN (glob)
  -h, --help            Show this help

Examples:
  compress-tar -c -f archive.tar file1.txt file2.txt
  compress-tar -c -z -f archive.tar.gz file1.txt file2.txt
  compress-tar -x -f archive.tar
  compress-tar -t -f archive.tar
  compress-tar -c -f archive.tar --include "*.txt" dir/
"""

proc matchesPattern(filename: string, patterns: seq[string]): bool =
  if patterns.len == 0:
    return true
  for pattern in patterns:
    if filename.match(pattern):
      return true
  false

proc shouldInclude(filename: string, includes, excludes: seq[string]): bool =
  if excludes.len > 0 and matchesPattern(filename, excludes):
    return false
  if includes.len > 0:
    return matchesPattern(filename, includes)
  true

proc createArchive(archivePath: string, files: seq[string], includes, excludes: seq[string], verbose: bool, gzip: bool) =
  var stream: Stream
  if gzip:
    stream = newGZipFileStream(archivePath, fmWrite)
  else:
    stream = newFileStream(archivePath, fmWrite)
  if stream.isNil:
    echo fgRed, "Error: Cannot create archive file: ", archivePath, fgDefault
    quit(1)

  var tar: TarFile
  open(tar, stream, twrite)

  for file in files:
    if not fileExists(file):
      echo fgYellow, "Warning: File not found: ", file, fgDefault
      continue
    if not shouldInclude(file, includes, excludes):
      if verbose:
        echo fgCyan, "Skipping: ", file, fgDefault
      continue
    try:
      addFile(tar, file)
      if verbose:
        echo fgGreen, "Added: ", file, fgDefault
    except:
      echo fgRed, "Error adding file: ", file, " - ", getCurrentExceptionMsg(), fgDefault

  close(tar)
  close(stream)

proc extractArchive(archivePath: string, includes, excludes: seq[string], verbose: bool, gzip: bool) =
  var stream: Stream
  if gzip:
    stream = newGZipFileStream(archivePath, fmRead)
  else:
    stream = newFileStream(archivePath, fmRead)
  if stream.isNil:
    echo fgRed, "Error: Cannot open archive file: ", archivePath, fgDefault
    quit(1)

  var tar: TarFile
  open(tar, stream, tread)

  for entry in tar.contents:
    if not shouldInclude(entry.filename, includes, excludes):
      if verbose:
        echo fgCyan, "Skipping: ", entry.filename, fgDefault
      continue
    try:
      extractFile(tar, entry.filename)
      if verbose:
        echo fgGreen, "Extracted: ", entry.filename, fgDefault
    except:
      echo fgRed, "Error extracting file: ", entry.filename, " - ", getCurrentExceptionMsg(), fgDefault

  close(tar)
  close(stream)

proc listArchive(archivePath: string, includes, excludes: seq[string], verbose: bool, gzip: bool) =
  var stream: Stream
  if gzip:
    stream = newGZipFileStream(archivePath, fmRead)
  else:
    stream = newFileStream(archivePath, fmRead)
  if stream.isNil:
    echo fgRed, "Error: Cannot open archive file: ", archivePath, fgDefault
    quit(1)

  var tar: TarFile
  open(tar, stream, tread)

  for entry in tar.contents:
    if shouldInclude(entry.filename, includes, excludes):
      echo entry.filename
      if verbose:
        echo "  Size: ", entry.size, " bytes"
        echo "  ModTime: ", entry.mtime.format("yyyy-MM-dd HH:mm:ss")

  close(tar)
  close(stream)

proc main() =
  var mode = None
  var archivePath = ""
  var files: seq[string] = @[]
  var includes: seq[string] = @[]
  var excludes: seq[string] = @[]
  var directory = ""
  var verbose = false
  var gzip = false

  var p = initOptParser()

  try:
    for kind, key, val in p.getopt():
      case kind
      of cmdEnd: break
      of cmdShortOption, cmdLongOption:
        case key
        of "h", "help":
          showHelp()
          quit(0)
        of "c", "create":
          mode = Create
        of "x", "extract":
          mode = Extract
        of "t", "list":
          mode = List
        of "f", "file":
          archivePath = val
        of "z", "gzip":
          gzip = true
        of "C", "directory":
          directory = val
        of "v", "verbose":
          verbose = true
        of "include":
          includes.add(val)
        of "exclude":
          excludes.add(val)
      of cmdArgument:
        files.add(key)
  except:
    echo fgRed, "Error parsing arguments: ", getCurrentExceptionMsg(), fgDefault
    quit(1)

  if mode == None:
    echo fgRed, "Error: Must specify one of -c, -x, or -t", fgDefault
    showHelp()
    quit(1)

  if archivePath == "":
    echo fgRed, "Error: Archive file not specified (-f)", fgDefault
    quit(1)

  if directory != "":
    try:
      setCurrentDir(directory)
    except:
      echo fgRed, "Error changing directory to: ", directory, " - ", getCurrentExceptionMsg(), fgDefault
      quit(1)

  try:
    case mode
    of Create:
      if files.len == 0:
        echo fgRed, "Error: No files specified to archive", fgDefault
        quit(1)
      createArchive(archivePath, files, includes, excludes, verbose, gzip)
      if not verbose:
        echo fgGreen, "Archive created: ", archivePath, fgDefault
    of Extract:
      extractArchive(archivePath, includes, excludes, verbose, gzip)
      if not verbose:
        echo fgGreen, "Archive extracted: ", archivePath, fgDefault
    of List:
      listArchive(archivePath, includes, excludes, verbose, gzip)
    of None:
      discard
  except:
    echo fgRed, "Error: ", getCurrentExceptionMsg(), fgDefault
    quit(1)

when isMainModule:
  main()