# File Watcher
# Watch files for changes and run commands
#
# Usage:
#   nim c -d:release auto-watch.nim
#   ./auto-watch [options]

import parseopt, os, strutils, strformat, times, posix, osproc, terminal

proc showHelp() =
  echo """
File Watcher - Watch files for changes and run commands

Usage:
  auto-watch [options] [directory]

Options:
  -h, --help             Show this help
  -p, --pattern PATTERN  File pattern to watch (default: *.nim)
  -c, --command CMD      Command to run on change (required)
  -d, --debounce MS      Debounce time in milliseconds (default: 500)
  -r, --recursive        Watch recursively
  -v, --verbose          Enable verbose logging

Examples:
  auto-watch --help
  auto-watch --pattern "*.txt" --command "echo changed" --recursive
  auto-watch --pattern "*.nim" --command "nimble build" -d 1000 -v .
  """

proc getMatchingFiles(dir: string, pattern: string, recursive: bool): seq[string] =
  if recursive:
    for path in walkDirRec(dir):
      if fnmatch(path, pattern):
        result.add(path)
  else:
    for kind, path in walkDir(dir):
      if kind == pcFile and fnmatch(path, pattern):
        result.add(path)

proc main() =
  var pattern = "*.nim"
  var command = ""
  var debounceMs = 500
  var recursive = false
  var verbose = false
  var dir = "."

  # Parse command line arguments
  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "p", "pattern":
        if val == "":
          echo "Error: --pattern requires a value"
          quit(1)
        pattern = val
      of "c", "command":
        if val == "":
          echo "Error: --command requires a value"
          quit(1)
        command = val
      of "d", "debounce":
        if val == "":
          echo "Error: --debounce requires a value"
          quit(1)
        try:
          debounceMs = parseInt(val)
        except ValueError:
          echo "Error: --debounce must be an integer"
          quit(1)
      of "r", "recursive":
        recursive = true
      of "v", "verbose":
        verbose = true
    of cmdArgument:
      dir = key

  if command == "":
    echo "Error: --command is required"
    quit(1)

  if not dirExists(dir):
    echo fmt"Error: Directory '{dir}' does not exist"
    quit(1)

  # Initialize file mtimes
  var fileMtimes = newTable[string, Time]()
  for path in getMatchingFiles(dir, pattern, recursive):
    try:
      fileMtimes[path] = getLastModificationTime(path)
    except OSError:
      if verbose:
        echo fmt"Warning: Could not get mtime for '{path}'"

  var debouncing = false
  var debounceStart: float

  setForegroundColor(fgCyan)
  echo "File Watcher started. Watching for changes..."
  resetAttributes()

  while true:
    var changed = false
    let currentFiles = getMatchingFiles(dir, pattern, recursive)

    # Check for changes or new files
    for path in currentFiles:
      try:
        let mtime = getLastModificationTime(path)
        if path notin fileMtimes or fileMtimes[path] != mtime:
          fileMtimes[path] = mtime
          changed = true
          if verbose:
            setForegroundColor(fgYellow)
            echo fmt"Change detected: {path}"
            resetAttributes()
      except OSError:
        if verbose:
          echo fmt"Warning: Could not check '{path}'"

    # Remove deleted files from tracking
    var toRemove: seq[string]
    for path in fileMtimes.keys:
      if path notin currentFiles:
        toRemove.add(path)
        if verbose:
          setForegroundColor(fgYellow)
          echo fmt"File removed: {path}"
          resetAttributes()
    for path in toRemove:
      fileMtimes.del(path)
      changed = true

    if changed:
      if not debouncing:
        debouncing = true
        debounceStart = cpuTime()
        if verbose:
          setForegroundColor(fgBlue)
          echo "Debouncing started..."
          resetAttributes()
      else:
        debounceStart = cpuTime()
        if verbose:
          setForegroundColor(fgBlue)
          echo "Debounce reset..."
          resetAttributes()

    if debouncing and (cpuTime() - debounceStart) * 1000 > float(debounceMs):
      debouncing = false
      if verbose:
        setForegroundColor(fgGreen)
        echo "Running command..."
        resetAttributes()
      try:
        let res = execShellCmd(command)
        if res == 0:
          setForegroundColor(fgGreen)
          echo "Command succeeded"
          resetAttributes()
        else:
          setForegroundColor(fgRed)
          echo fmt"Command failed with exit code {res}"
          resetAttributes()
      except OSError:
        setForegroundColor(fgRed)
        echo "Error: Failed to execute command"
        resetAttributes()

    sleep(1000)  # Check every 1 second

when isMainModule:
  main()