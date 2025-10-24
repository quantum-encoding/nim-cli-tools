```nim
# Service Monitor
# Monitor services and restart if needed
#
# Usage:
#   nim c -d:release auto-monitor.nim
#   ./auto-monitor [options]

import parseopt, os, strutils, strformat, terminal, times, osproc

type Config = object
  service: string
  checkCmd: string
  restartCmd: string
  interval: int
  logFile: string

proc showHelp() =
  echo """
Service Monitor - Monitor services and restart if needed

Usage:
  auto-monitor [options]

Options:
  -h, --help              Show this help
  -s, --service <name>    Service name (required)
  -c, --check <cmd>       Health check command (required, e.g., 'pgrep -f myapp')
  -r, --restart <cmd>     Restart command (required, e.g., 'systemctl restart myapp')
  -i, --interval <sec>    Check interval in seconds (default: 60)
  -l, --log <file>        Log file path (default: monitor.log)

Examples:
  auto-monitor --help
  auto-monitor -s myapp -c "pgrep -f myapp" -r "systemctl restart myapp"
  """

proc main() =
  var config = Config(service: "", checkCmd: "", restartCmd: "", interval: 60, logFile: "monitor.log")
  var p = initOptParser()
  while true:
    p.next()
    case p.kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case p.key
      of "h", "help":
        showHelp()
        quit(0)
      of "s", "service":
        config.service = p.val
      of "c", "check":
        config.checkCmd = p.val
      of "r", "restart":
        config.restartCmd = p.val
      of "i", "interval":
        try:
          config.interval = parseInt(p.val)
        except ValueError:
          setForegroundColor(fgRed)
          echo "Error: Invalid interval value."
          resetAttributes()
          quit(1)
      of "l", "log":
        config.logFile = p.val
    of cmdArgument:
      discard

  if config.service == "" or config.checkCmd == "" or config.restartCmd == "":
    setForegroundColor(fgRed)
    echo "Error: service, check-command, and restart-command are required."
    resetAttributes()
    showHelp()
    quit(1)

  # Initialize stats
  var checks = 0
  var restarts = 0

  echo fmt"Starting monitoring for service: {config.service}"
  echo fmt"Check command: {config.checkCmd}"
  echo fmt"Restart command: {config.restartCmd}"
  echo fmt"Interval: {config.interval} seconds"
  echo fmt"Log file: {config.logFile}"

  while true:
    checks += 1
    let timeStr = now().format("yyyy-MM-dd HH:mm:ss")
    let logMsg = fmt"{timeStr}: Checking health for {config.service}"
    echo logMsg
    try:
      writeFile(config.logFile, logMsg & "\n", fmAppend)
    except IOError:
      setForegroundColor(fgYellow)
      echo "Warning: Failed to write to log file."
      resetAttributes()

    let (output, exitCode) = execCmdEx(config.checkCmd)
    if exitCode != 0:
      restarts += 1
      setForegroundColor(fgRed)
      echo fmt"Health check failed (exit code {exitCode}). Restarting..."
      resetAttributes()
      let restartResult = execCmdEx(config.restartCmd)
      let restartMsg = if restartResult.exitCode == 0:
        "Restarted successfully."
      else:
        fmt"Restart failed: {restartResult.output}"
      setForegroundColor(if restartResult.exitCode == 0: fgGreen else: fgRed)
      echo restartMsg
      resetAttributes()
      let fullMsg = fmt"{timeStr}: {restartMsg}"
      try:
        writeFile(config.logFile, fullMsg & "\n", fmAppend)
      except IOError:
        setForegroundColor(fgYellow)
        echo "Warning: Failed to write to log file."
        resetAttributes()
    else:
      echo "Service is healthy."

    # Print stats every 10 checks
    if checks mod 10 == 0:
      echo fmt"Stats: Total checks: {checks}, Restarts: {restarts}"

    os.sleep(config.interval * 1000)

when isMainModule:
  main()
```