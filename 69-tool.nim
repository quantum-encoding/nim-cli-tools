# Log Viewer
# View and search system logs
#
# Usage:
#   nim c -d:release sys-log.nim
#   ./sys-log [options] <logfile>

import parseopt, os, strutils, strformat, times, terminal, sequtils, tables

const months = {"Jan": 1, "Feb": 2, "Mar": 3, "Apr": 4, "May": 5, "Jun": 6,
                "Jul": 7, "Aug": 8, "Sep": 9, "Oct": 10, "Nov": 11, "Dec": 12}.toTable

proc showHelp() =
  echo """
Log Viewer - View and search system logs

Usage:
  sys-log [options] <logfile>

Options:
  -h, --help                Show this help
  -t, --tail                Tail mode: follow log file for new entries
  -s, --search TERM         Search for TERM in log lines
  -l, --level LEVEL         Filter by level (ERROR, WARN, INFO, etc.)
  --since DATE              Filter entries since DATE (format: "Dec 10 06:00:00")
  --until DATE              Filter entries until DATE (format: "Dec 10 07:00:00")
  -e, --export FILE         Export filtered logs to FILE (not supported in tail mode)

Examples:
  sys-log /var/log/syslog
  sys-log --tail /var/log/syslog
  sys-log --search "error" /var/log/syslog
  sys-log --level ERROR --since "Dec 10 00:00:00" /var/log/syslog
  sys-log --search "sudo" --export filtered.log /var/log/syslog
  """

proc parseDate(s: string): string =
  # Assume input like "Dec 10 06:00:00", return as is for comparison
  s

proc filterLines(lines: seq[string], search, level, since, until: string): seq[string] =
  var res: seq[string] = @[]
  for line in lines:
    var ok = true
    if search != "" and not line.toLower.contains(search.toLower): ok = false
    if level != "" and not line.contains("[" & level & "]"): ok = false
    if since != "" or until != "":
      var dateStr = if line.len >= 15: line[0..14] else: ""
      if since != "" and dateStr < since: ok = false
      if until != "" and dateStr > until: ok = false
    if ok: res.add(line)
  return res

proc colorLine(line: string): string =
  if line.contains("[ERROR]"): "\e[31m" & line & "\e[0m"  # red
  elif line.contains("[WARN]"): "\e[33m" & line & "\e[0m"  # yellow
  elif line.contains("[INFO]"): "\e[32m" & line & "\e[0m"  # green
  else: line

proc main() =
  var file = ""
  var tail = false
  var search = ""
  var level = ""
  var since = ""
  var until = ""
  var exportFile = ""

  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "t", "tail":
        tail = true
      of "s", "search":
        search = val
      of "l", "level":
        level = val
      of "e", "export":
        exportFile = val
      of "since":
        since = val
      of "until":
        until = val
      else:
        echo "Unknown option: ", key
        quit(1)
    of cmdArgument:
      if file == "":
        file = key
      else:
        echo "Too many arguments. Log file: ", file
        quit(1)

  if file == "":
    echo "Log file required. Use --help for usage."
    quit(1)

  if tail and exportFile != "":
    echo "Export not supported in tail mode."
    quit(1)

  try:
    if tail:
      var f: File
      if not open(f, file):
        raise newException(IOError, "Cannot open file: " & file)
      f.setFilePos(0, fspEnd)
      var lastSize = f.getFileSize()
      while true:
        if f.getFileSize() > lastSize:
          f.setFilePos(lastSize)
          var newLines: seq[string] = @[]
          var line = ""
          while f.readLine(line):
            newLines.add(line)
          lastSize = f.getFileSize()
          var filtered = filterLines(newLines, search, level, since, until)
          for l in filtered:
            echo colorLine(l)
        sleep(1000)  # 1 second
      f.close()
    else:
      var allLines = readFile(file).splitLines()
      var filtered = filterLines(allLines, search, level, since, until)
      if exportFile != "":
        writeFile(exportFile, filtered.join("\n"))
        echo "Exported to ", exportFile
      else:
        for l in filtered:
          echo colorLine(l)
  except:
    echo "Error: ", getCurrentExceptionMsg()
    quit(1)

when isMainModule:
  main()