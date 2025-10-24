# Directory Sync
# Synchronize directory contents
#
# Usage:
#   nim c -d:release auto-sync.nim
#   ./auto-sync [options]

import parseopt, os, strutils, strformat, times, re, terminal

type
  Config = object
    source: string
    dest: string
    dryRun: bool
    bidirectional: bool
    delete: bool
    includes: seq[string]
    excludes: seq[string]
    logFile: string

proc showHelp() =
  echo """
Directory Sync - Synchronize directory contents

Usage:
  auto-sync [options] <source_dir> <dest_dir>

Options:
  -h, --help             Show this help
  --dry-run              Show what would be done without doing it
  --bidirectional        Sync in both directions
  --delete               Delete files in destination not present in source
  --include <pattern>    Include files matching pattern (can be used multiple times)
  --exclude <pattern>    Exclude files matching pattern (can be used multiple times)
  --log <file>           Log actions to file

Examples:
  auto-sync --help
  auto-sync --dry-run /src /dst
  auto-sync --bidirectional --delete /dir1 /dir2
  """

proc matchesFilters(path: string, includes, excludes: seq[string]): bool =
  for ex in excludes:
    if path.contains(ex):
      return false
  if includes.len == 0:
    return true
  for inc in includes:
    if path.contains(inc):
      return true
  return false

proc logAction(action: string, logFile: string, isDelete: bool = false) =
  if logFile != "":
    try:
      writeFile(logFile, action & "\n", fmAppend)
    except:
      echo "Error writing to log file"
  else:
    if isDelete:
      styledWrite(stdout, fgRed, action, "\n")
    else:
      styledWrite(stdout, fgGreen, action, "\n")

proc sync(src, dst: string, config: Config) =
  # Copy phase
  for f in walkDirRec(src):
    if dirExists(f): continue  # Skip directories for now, handle files
    let relPath = relativePath(f, src)
    if matchesFilters(relPath, config.includes, config.excludes):
      let dstFile = dst / relPath
      let srcTime = getLastModificationTime(f)
      var dstTime: Time
      if fileExists(dstFile):
        dstTime = getLastModificationTime(dstFile)
      else:
        dstTime = Time(0)
      if not fileExists(dstFile) or srcTime > dstTime:
        let action = fmt"Copy {f} to {dstFile}"
        logAction(action, config.logFile, false)
        if not config.dryRun:
          let dstDir = parentDir(dstFile)
          if not dirExists(dstDir):
            createDir(dstDir)
          copyFile(f, dstFile)
  # Delete phase
  if config.delete:
    for f in walkDirRec(dst):
      if dirExists(f): continue
      let relPath = relativePath(f, dst)
      if matchesFilters(relPath, config.includes, config.excludes):
        let srcFile = src / relPath
        if not fileExists(srcFile):
          let action = fmt"Delete {f}"
          logAction(action, config.logFile, true)
          if not config.dryRun:
            removeFile(f)

proc main() =
  var config = Config(dryRun: false, bidirectional: false, delete: false, includes: @[], excludes: @[], logFile: "")
  var args: seq[string]
  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "dry-run":
        config.dryRun = true
      of "bidirectional":
        config.bidirectional = true
      of "delete":
        config.delete = true
      of "include":
        config.includes.add(val)
      of "exclude":
        config.excludes.add(val)
      of "log":
        config.logFile = val
    of cmdArgument:
      args.add(key)
  if args.len != 2:
    echo "Error: Need exactly two arguments: source and destination directories"
    quit(1)
  config.source = args[0]
  config.dest = args[1]
  if not dirExists(config.source):
    echo fmt"Error: Source directory '{config.source}' does not exist"
    quit(1)
  if not dirExists(config.dest):
    try:
      createDir(config.dest)
    except:
      echo fmt"Error: Cannot create destination directory '{config.dest}'"
      quit(1)
  try:
    if config.bidirectional:
      sync(config.source, config.dest, config)
      sync(config.dest, config.source, config)
    else:
      sync(config.source, config.dest, config)
  except:
    echo "Error during sync"
    quit(1)

when isMainModule:
  main()