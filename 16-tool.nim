```nim
# Process Lister
# List system processes with details
#
# Usage:
#   nim c -d:release sys-ps.nim
#   ./sys-ps [options]

import parseopt, os, strutils, strformat, osproc, tables, sequtils, algorithm

type Process = object
  pid: int
  ppid: int
  cpu: float
  mem: float
  cmd: string

proc color(s: string, code: string): string = fmt"\e[{code}m{s}\e[0m"

proc showHelp() =
  echo """
Process Lister - List system processes with details

Usage:
  sys-ps [options]

Options:
  -h, --help             Show this help
  -t, --tree             Display processes as a tree
  -s, --sort=<field>     Sort by: pid, cpu, mem (default: pid)
  -f, --filter=<pattern> Filter processes by command name (regex)
  -r, --reverse          Reverse sort order

Examples:
  sys-ps
  sys-ps --tree
  sys-ps --sort=cpu --reverse
  sys-ps --filter=chrome
  """

proc getProcesses(): seq[Process] =
  try:
    let psOutput = execProcess("ps -eo pid,ppid,pcpu,pmem,cmd --no-headers")
    for line in psOutput.splitLines:
      let stripped = line.strip
      if stripped == "": continue
      let parts = stripped.splitWhitespace(maxsplit=4)
      if parts.len < 5: continue
      try:
        let pid = parseInt(parts[0])
        let ppid = parseInt(parts[1])
        let cpu = parseFloat(parts[2])
        let mem = parseFloat(parts[3])
        let cmd = parts[4]
        result.add Process(pid: pid, ppid: ppid, cpu: cpu, mem: mem, cmd: cmd)
      except ValueError:
        continue  # Skip invalid lines
  except OSError:
    echo "Error: Failed to execute ps command."
    quit(1)

proc buildTree(procs: seq[Process]): Table[int, seq[Process]] =
  for p in procs:
    if not result.hasKey(p.ppid):
      result[p.ppid] = @[]
    result[p.ppid].add p

proc printTree(tree: Table[int, seq[Process]], pid: int, indent: int = 0) =
  if not tree.hasKey(pid): return
  for p in tree[pid]:
    let coloredPid = color(fmt"{p.pid:>5}", "32")  # Green for PID
    let coloredCpu = color(fmt"{p.cpu:>5.1f}%", "33")  # Yellow for CPU
    let coloredMem = color(fmt"{p.mem:>5.1f}%", "34")  # Blue for MEM
    let coloredCmd = color(p.cmd, "36")  # Cyan for CMD
    echo fmt"{repeat(' ', indent)}{coloredPid} {coloredCpu} {coloredMem} {coloredCmd}"
    printTree(tree, p.pid, indent + 2)

proc printFlat(procs: seq[Process]) =
  echo color("  PID     CPU%    MEM%  COMMAND", "1;37")  # Bold white header
  for p in procs:
    let coloredPid = color(fmt"{p.pid:>5}", "32")
    let coloredCpu = color(fmt"{p.cpu:>5.1f}%", "33")
    let coloredMem = color(fmt"{p.mem:>5.1f}%", "34")
    let coloredCmd = color(p.cmd, "36")
    echo fmt"{coloredPid} {coloredCpu} {coloredMem} {coloredCmd}"

proc cmpProcesses(a, b: Process, sortBy: string, reverse: bool): int =
  var cmpVal = case sortBy
    of "cpu": cmp(a.cpu, b.cpu)
    of "mem": cmp(a.mem, b.mem)
    else: cmp(a.pid, b.pid)
  if reverse: cmpVal = -cmpVal
  cmpVal

proc filterProcesses(procs: seq[Process], pattern: string): seq[Process] =
  if pattern == "": return procs
  for p in procs:
    if p.cmd.contains(pattern):
      result.add p

proc main() =
  var optTree = false
  var optSort = "pid"
  var optFilter = ""
  var optReverse = false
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
        of "t", "tree":
          optTree = true
        of "s", "sort":
          if val notin ["pid", "cpu", "mem"]:
            echo "Error: Invalid sort field. Use pid, cpu, or mem."
            quit(1)
          optSort = val
        of "f", "filter":
          optFilter = val
        of "r", "reverse":
          optReverse = true
      of cmdArgument:
        echo "Error: Unexpected argument."
        quit(1)
  except:
    echo "Error: Invalid command line options."
    quit(1)

  var procs = getProcesses()
  if procs.len == 0:
    echo "Error: No processes found."
    quit(1)

  procs = filterProcesses(procs, optFilter)
  procs.sort(proc(a, b: Process): int = cmpProcesses(a, b, optSort, optReverse))

  if optTree:
    let tree = buildTree(procs)
    printTree(tree, 1)  # Assuming init PID 1
  else:
    printFlat(procs)

when isMainModule:
  main()
```