# Process Killer
# Find and kill processes
#
# Usage:
#   nim c -d:release sys-kill.nim
#   ./sys-kill [options]

import parseopt, os, strutils, strformat, osproc, sequtils, tables, posix, terminal, rdstdin

proc showHelp() =
  echo """
Process Killer - Find and kill processes

Usage:
  sys-kill [options] [names/pids]

Options:
  -h, --help              Show this help
  -n, --name <name>       Kill processes by name (can be used multiple times)
  -p, --pid <pid>         Kill process by PID (can be used multiple times)
  -s, --signal <sig>      Signal to send (TERM, KILL, INT, HUP; default: TERM)
  -f, --force             Force kill (use SIGKILL)
  -b, --batch             Batch mode (no confirmation)
  -y, --yes               Assume yes for confirmation

Examples:
  sys-kill --help
  sys-kill -n firefox
  sys-kill -p 1234 -s KILL
  sys-kill -f -b -n chrome
  """

proc findPids(name: string): seq[int] =
  let (output, exitCode) = execCmdEx("pgrep", @["-f", name])
  if exitCode != 0:
    return @[]
  var pids: seq[int]
  for line in output.splitLines():
    if line.len > 0:
      try:
        pids.add(parseInt(line))
      except ValueError:
        discard
  return pids

proc killProcess(pid: int, signal: cint) =
  try:
    discard kill(pid, signal)
    echo ansiForegroundColorCode(fgGreen) & fmt"Killed process {pid}" & ansiResetCode
  except OSError:
    echo ansiForegroundColorCode(fgRed) & fmt"Error killing process {pid}: {getCurrentExceptionMsg()}" & ansiResetCode

proc main() =
  var names: seq[string]
  var pids: seq[int]
  var signal = SIGTERM
  var force = false
  var batch = false
  var yes = false
  let sigMap = {"TERM": SIGTERM, "KILL": SIGKILL, "INT": SIGINT, "HUP": SIGHUP}.toTable

  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "n", "name":
        names.add(val)
      of "p", "pid":
        try:
          pids.add(parseInt(val))
        except ValueError:
          echo ansiForegroundColorCode(fgRed) & fmt"Invalid PID: {val}" & ansiResetCode
          quit(1)
      of "s", "signal":
        let sigStr = val.toUpper
        if sigMap.hasKey(sigStr):
          signal = sigMap[sigStr]
        else:
          echo ansiForegroundColorCode(fgRed) & fmt"Unknown signal: {val}" & ansiResetCode
          quit(1)
      of "f", "force":
        force = true
        signal = SIGKILL
      of "b", "batch":
        batch = true
      of "y", "yes":
        yes = true
    of cmdArgument:
      try:
        pids.add(parseInt(key))
      except ValueError:
        names.add(key)

  if names.len == 0 and pids.len == 0:
    echo ansiForegroundColorCode(fgRed) & "No names or PIDs specified" & ansiResetCode
    showHelp()
    quit(1)

  for name in names:
    pids.add(findPids(name))

  pids = deduplicate(pids)

  if pids.len == 0:
    echo ansiForegroundColorCode(fgYellow) & "No processes found" & ansiResetCode
    quit(1)

  for pid in pids:
    if not batch and not yes:
      echo fmt"Kill process {pid}? (y/N) "
      try:
        let ans = readLineFromStdin()
        if ans.toLower notin ["y", "yes"]:
          continue
      except IOError:
        echo ansiForegroundColorCode(fgRed) & "Error reading input" & ansiResetCode
        quit(1)
    killProcess(pid, signal)

when isMainModule:
  main()