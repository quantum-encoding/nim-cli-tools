```nim
# Mount Info
# Display filesystem mount information
#
# Usage:
#   nim c -d:release sys-mount.nim
#   ./sys-mount [options]

import parseopt, os, strutils, strformat, terminal, json, posix, times

type MountInfo = object
  device: string
  mountpoint: string
  fstype: string
  options: string
  total: uint64
  used: uint64
  available: uint64
  usagePercent: float

proc showHelp() =
  echo """
Mount Info - Display filesystem mount information

Usage:
  sys-mount [options]

Options:
  -h, --help          Show this help
  -t, --type TYPE     Filter by filesystem type (e.g., ext4, tmpfs)
  -u, --usage         Show usage statistics
  -j, --json          Output in JSON format
  -w, --watch         Watch mode: continuously display (default interval 2s)
  -i, --interval SEC  Interval in seconds for watch mode (default 2)

Examples:
  sys-mount
  sys-mount --usage
  sys-mount --type ext4 --json
  sys-mount --watch --interval 5
  """

proc getMounts(): seq[MountInfo] =
  var mounts: seq[MountInfo]
  try:
    let content = readFile("/proc/mounts")
    for line in content.splitLines():
      if line.len == 0: continue
      let parts = line.splitWhitespace()
      if parts.len < 6: continue
      var mount = MountInfo(
        device: parts[0],
        mountpoint: parts[1],
        fstype: parts[2],
        options: parts[3]
      )
      # Get usage if possible
      try:
        var stat: Statvfs
        if statvfs(mount.mountpoint.cstring, stat) == 0:
          let blockSize = uint64(stat.f_frsize)
          mount.total = stat.f_blocks * blockSize
          mount.available = stat.f_bavail * blockSize
          mount.used = mount.total - mount.available
          if mount.total > 0:
            mount.usagePercent = (mount.used.float / mount.total.float) * 100.0
          else:
            mount.usagePercent = 0.0
        else:
          mount.total = 0
          mount.used = 0
          mount.available = 0
          mount.usagePercent = 0.0
      except:
        mount.total = 0
        mount.used = 0
        mount.available = 0
        mount.usagePercent = 0.0
      mounts.add(mount)
  except IOError:
    stderr.writeLine("Error reading /proc/mounts")
    quit(1)
  return mounts

proc formatSize(size: uint64): string =
  const units = ["B", "KB", "MB", "GB", "TB"]
  var s = size.float
  var i = 0
  while s >= 1024.0 and i < units.high:
    s /= 1024.0
    inc i
  return fmt"{s:.1f} {units[i]}"

proc printMounts(mounts: seq[MountInfo], showUsage: bool, jsonMode: bool) =
  if jsonMode:
    var j = newJArray()
    for m in mounts:
      var obj = %*{
        "device": m.device,
        "mountpoint": m.mountpoint,
        "fstype": m.fstype,
        "options": m.options
      }
      if showUsage:
        obj["total"] = %m.total
        obj["used"] = %m.used
        obj["available"] = %m.available
        obj["usagePercent"] = %m.usagePercent
      j.add(obj)
    echo $j
  else:
    for m in mounts:
      stdout.write(fmt"{m.device} on {m.mountpoint} type {m.fstype}")
      if showUsage:
        stdout.write(fmt" ({formatSize(m.used)} used, {formatSize(m.available)} avail, {m.usagePercent:.1f}%)")
        if m.usagePercent > 90.0:
          setForegroundColor(fgRed)
        elif m.usagePercent > 70.0:
          setForegroundColor(fgYellow)
        else:
          setForegroundColor(fgGreen)
        stdout.write(fmt" [{m.usagePercent:.1f}%]")
        resetAttributes()
      stdout.write("\n")

proc main() =
  var filterType = ""
  var showUsage = false
  var jsonMode = false
  var watchMode = false
  var interval = 2.0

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
      of "t", "type":
        filterType = val
      of "u", "usage":
        showUsage = true
      of "j", "json":
        jsonMode = true
      of "w", "watch":
        watchMode = true
      of "i", "interval":
        try:
          interval = parseFloat(val)
          if interval <= 0:
            stderr.writeLine("Interval must be positive")
            quit(1)
        except ValueError:
          stderr.writeLine("Invalid interval")
          quit(1)
    of cmdArgument:
      stderr.writeLine("Unexpected argument: " & key)
      showHelp()
      quit(1)

  # Main logic
  try:
    if watchMode:
      while true:
        let mounts = getMounts()
        var filtered: seq[MountInfo]
        for m in mounts:
          if filterType == "" or m.fstype == filterType:
            filtered.add(m)
        if not jsonMode:
          eraseScreen()
          setCursorPos(0, 0)
        printMounts(filtered, showUsage, jsonMode)
        if jsonMode:
          break  # JSON mode doesn't make sense in watch
        sleep(int(interval * 1000))
    else:
      let mounts = getMounts()
      var filtered: seq[MountInfo]
      for m in mounts:
        if filterType == "" or m.fstype == filterType:
          filtered.add(m)
      printMounts(filtered, showUsage, jsonMode)
  except Exception as e:
    stderr.writeLine("Error: " & e.msg)
    quit(1)

when isMainModule:
  main()
```