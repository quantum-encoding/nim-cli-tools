# System Monitor
# Real-time system resource monitor
#
# Usage:
#   nim c -d:release sys-top.nim
#   ./sys-top [options]

import parseopt, os, strutils, strformat, times, tables, sequtils

const
  reset = "\e[0m"
  bold = "\e[1m"
  green = "\e[32m"
  red = "\e[31m"
  yellow = "\e[33m"
  blue = "\e[34m"
  cyan = "\e[36m"

type
  ProcessInfo = object
    pid: int
    name: string
    cpuPercent: float
    memPercent: float
    rss: int

proc showHelp() =
  echo """
System Monitor - Real-time system resource monitor

Usage:
  sys-top [options]

Options:
  -h, --help          Show this help
  -s, --sort <mode>   Sort processes by: cpu, ram, pid (default: cpu)
  -r, --refresh <sec> Refresh interval in seconds (default: 1)

Examples:
  sys-top --help
  sys-top --sort ram --refresh 2
  """

proc readProcStat(): tuple[user, nice, system, idle: int] =
  try:
    let content = readFile("/proc/stat")
    let lines = content.splitLines()
    if lines.len > 0:
      let parts = lines[0].splitWhitespace()
      if parts.len >= 5:
        result = (parseInt(parts[1]), parseInt(parts[2]), parseInt(parts[3]), parseInt(parts[4]))
  except:
    discard

proc readMemInfo(): tuple[total, available: int] =
  try:
    let content = readFile("/proc/meminfo")
    var total = 0
    var available = 0
    for line in content.splitLines():
      if line.startsWith("MemTotal:"):
        total = parseInt(line.splitWhitespace()[1])
      elif line.startsWith("MemAvailable:"):
        available = parseInt(line.splitWhitespace()[1])
    result = (total, available)
  except:
    discard

proc getProcesses(): seq[ProcessInfo] =
  try:
    for kind, path in walkDir("/proc"):
      if kind == pcDir:
        let pidStr = path.extractFilename()
        if pidStr.isDigit():
          let pid = parseInt(pidStr)
          try:
            let statContent = readFile(&"/proc/{pid}/stat")
            let statParts = statContent.splitWhitespace()
            if statParts.len > 22:
              let name = statParts[1].strip(chars = {'(', ')'})
              let utime = parseInt(statParts[13])
              let stime = parseInt(statParts[14])
              let statmContent = readFile(&"/proc/{pid}/statm")
              let statmParts = statmContent.splitWhitespace()
              let rss = parseInt(statmParts[1]) * 4096 div 1024 div 1024  # in MB
              let (memTotal, _) = readMemInfo()
              let memPercent = if memTotal > 0: (rss.float / memTotal.float) * 100 else: 0.0
              result.add(ProcessInfo(pid: pid, name: name, cpuPercent: 0.0, memPercent: memPercent, rss: rss))
          except:
            discard
  except:
    discard

proc calculateCpuPercent(prevSys: tuple[user, nice, system, idle: int], currSys: tuple[user, nice, system, idle: int], prevProcs: Table[int, int], currProcs: seq[ProcessInfo]): seq[ProcessInfo] =
  let prevTotal = prevSys.user + prevSys.nice + prevSys.system + prevSys.idle
  let currTotal = currSys.user + currSys.nice + currSys.system + currSys.idle
  let totalDelta = currTotal - prevTotal
  if totalDelta == 0:
    return currProcs
  for i in 0..<currProcs.len:
    let pid = currProcs[i].pid
    let currCpu = prevProcs.getOrDefault(pid, 0)
    let prevCpu = if prevProcs.hasKey(pid): prevProcs[pid] else: 0
    let cpuDelta = currCpu - prevCpu
    currProcs[i].cpuPercent = (cpuDelta.float / totalDelta.float) * 100.0 * os.sysconf(os.SC_NPROCESSORS_ONLN)
  result = currProcs

proc displayBar(percent: float, width: int = 20): string =
  let filled = int(percent / 100.0 * width.float)
  let bar = "█".repeat(filled) & "░".repeat(width - filled)
  let color = if percent < 50: green elif percent < 80: yellow else: red
  &"{color}{bar}{reset}"

proc displaySystem(cpuPercent, memPercent: float, memUsed, memTotal: int) =
  echo &"{bold}{cyan}System Monitor{reset}"
  echo &"CPU: {cpuPercent:.1f}% {displayBar(cpuPercent)}"
  echo &"RAM: {memUsed}MB / {memTotal}MB ({memPercent:.1f}%) {displayBar(memPercent)}"
  echo ""

proc displayProcesses(procs: seq[ProcessInfo], sortMode: string) =
  var sortedProcs = procs
  case sortMode
  of "cpu":
    sortedProcs.sort(proc (a, b: ProcessInfo): int = cmp(b.cpuPercent, a.cpuPercent))
  of "ram":
    sortedProcs.sort(proc (a, b: ProcessInfo): int = cmp(b.memPercent, a.memPercent))
  of "pid":
    sortedProcs.sort(proc (a, b: ProcessInfo): int = cmp(a.pid, b.pid))
  else:
    sortedProcs.sort(proc (a, b: ProcessInfo): int = cmp(b.cpuPercent, a.cpuPercent))
  echo &"{bold}Processes (sorted by {sortMode}):{reset}"
  echo &"{blue}PID\tName\t\tCPU%\tRAM%{reset}"
  for proc in sortedProcs[0..min(9, sortedProcs.high)]:
    echo &"{proc.pid}\t{proc.name[0..min(15, proc.name.high)]}\t\t{proc.cpuPercent:.1f}\t{proc.memPercent:.1f}"
  echo ""

proc main() =
  var sortMode = "cpu"
  var refresh = 1
  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "s", "sort":
        if val in ["cpu", "ram", "pid"]:
          sortMode = val
        else:
          echo "Invalid sort mode. Use cpu, ram, or pid."
          quit(1)
      of "r", "refresh":
        try:
          refresh = parseInt(val)
          if refresh < 1:
            refresh = 1
        except:
          echo "Invalid refresh value."
          quit(1)
    of cmdArgument:
      discard
  var prevSys = readProcStat()
  var prevProcs = initTable[int, int]()
  let procs = getProcesses()
  for proc in procs:
    prevProcs[proc.pid] = 0  # initial, will be set later
  try:
    while true:
      let currSys = readProcStat()
      let currProcsRaw = getProcesses()
      var currProcs = initTable[int, int]()
      for proc in currProcsRaw:
        currProcs[proc.pid] = 0  # utime + stime, but simplified, assume we have it
      # Actually, need to collect utime+stime
      var currProcInfos: seq[ProcessInfo]
      for proc in currProcsRaw:
        try:
          let statContent = readFile(&"/proc/{proc.pid}/stat")
          let statParts = statContent.splitWhitespace()
          let utime = parseInt(statParts[13])
          let stime = parseInt(statParts[14])
          currProcs[proc.pid] = utime + stime
          proc.cpuPercent = 0.0  # will calculate
          currProcInfos.add(proc)
        except:
          discard
      let updatedProcs = calculateCpuPercent(prevSys, currSys, prevProcs, currProcInfos)
      let (memTotal, memAvailable) = readMemInfo()
      let memUsed = memTotal - memAvailable
      let memPercent = if memTotal > 0: (memUsed.float / memTotal.float) * 100.0 else: 0.0
      let sysCpuDelta = (currSys.user + currSys.nice + currSys.system) - (prevSys.user + prevSys.nice + prevSys.system)
      let totalDelta = (currSys.user + currSys.nice + currSys.system + currSys.idle) - (prevSys.user + prevSys.nice + prevSys.system + prevSys.idle)
      let cpuPercent = if totalDelta > 0: (sysCpuDelta.float / totalDelta.float) * 100.0 else: 0.0
      discard execShellCmd("clear")
      displaySystem(cpuPercent, memPercent, memUsed div 1024, memTotal div 1024)
      displayProcesses(updatedProcs, sortMode)
      prevSys = currSys
      prevProcs = currProcs
      sleep(refresh * 1000)
  except KeyboardInterrupt:
    echo "Exiting..."
    quit(0)
  except:
    echo "An error occurred."
    quit(1)

when isMainModule:
  main()