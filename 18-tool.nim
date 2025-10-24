# Disk Usage Analyzer
# Analyze disk space usage with visual tree
#
# Usage:
#   nim c -d:release sys-disk.nim
#   ./sys-disk [options]

import parseopt, os, strutils, strformat, terminal, algorithm

type Entry = ref object
  name: string
  size: int64
  isDir: bool
  children: seq[Entry]

proc getDirSize(path: string): int64 =
  var total: int64 = 0
  try:
    for kind, file in walkDir(path):
      if kind == pcFile:
        total += getFileSize(file)
      elif kind == pcDir:
        total += getDirSize(file)
  except:
    discard
  total

proc buildTree(path: string, maxDepth: int, depth: int = 0): Entry =
  let entry = Entry(name: path.splitPath.tail, isDir: true, size: 0, children: @[])
  if depth >= maxDepth: return entry
  try:
    for kind, file in walkDir(path):
      if kind == pcFile:
        let sz = getFileSize(file)
        entry.children.add(Entry(name: file.splitPath.tail, size: sz, isDir: false))
        entry.size += sz
      elif kind == pcDir:
        let child = buildTree(file, maxDepth, depth+1)
        entry.size += child.size
        entry.children.add(child)
  except:
    discard
  entry

proc sortTree(entry: Entry) =
  entry.children.sort(proc(a,b: Entry): int = cmp(b.size, a.size))
  for child in entry.children:
    if child.isDir: sortTree(child)

proc printTree(entry: Entry, prefix: string = "", depth: int = 0, maxDepth: int = -1, filterExt: string = "") =
  if depth > maxDepth and maxDepth != -1: return
  let sizeStr = formatSize(entry.size)
  if not entry.isDir or (entry.isDir and entry.children.len > 0):
    if entry.isDir:
      setForegroundColor(fgBlue)
    else:
      setForegroundColor(fgGreen)
    stdout.write prefix & entry.name
    setForegroundColor(fgYellow)
    stdout.write " (" & sizeStr & ")"
    resetAttributes()
    echo ""
  if entry.isDir:
    for i, child in entry.children:
      if filterExt != "" and not child.isDir and not child.name.toLower.endsWith(filterExt.toLower): continue
      let isLast = i == entry.children.high
      let newPrefix = prefix & (if isLast: "└── " else: "├── ")
      let contPrefix = prefix & (if isLast: "    " else: "│   ")
      printTree(child, contPrefix, depth+1, maxDepth, filterExt)

proc printChart(root: Entry, maxBars: int = 10) =
  var items: seq[tuple[name: string, size: int64]] = @[]
  proc collect(entry: Entry, path: string = "") =
    let fullName = if path == "": entry.name else: path & "/" & entry.name
    if not entry.isDir:
      items.add((fullName, entry.size))
    else:
      for child in entry.children:
        collect(child, fullName)
  collect(root)
  items.sort(proc(a,b: auto): int = cmp(b[1], a[1]))
  if items.len == 0: return
  let maxSize = items[0][1]
  echo "Top disk usage:"
  for i in 0..<min(maxBars, items.len):
    let (name, size) = items[i]
    let barLen = if maxSize > 0: (size * 50) div maxSize else: 0
    let bar = "█".repeat(barLen)
    setForegroundColor(fgCyan)
    stdout.write name
    setForegroundColor(fgYellow)
    stdout.write fmt" [{formatSize(size)}] "
    setForegroundColor(fgRed)
    stdout.write bar
    resetAttributes()
    echo ""

proc showHelp() =
  echo """
Disk Usage Analyzer - Analyze disk space usage with visual tree

Usage:
  sys-disk [options] [path]

Options:
  -h, --help           Show this help
  -d, --depth <int>    Set maximum depth for tree (default: 10)
  -f, --filter <ext>   Filter files by extension (e.g., .txt)
  -c, --chart          Show disk usage chart
  -s, --sort           Sort by size (default: enabled)

Examples:
  sys-disk
  sys-disk -d 5 /home
  sys-disk -f .nim -c .
  sys-disk --help
  """

proc main() =
  var depth = 10
  var filter = ""
  var chart = false
  var sort = true
  var path = "."
  try:
    var p = initOptParser()
    for kind, key, val in p.getopt():
      case kind
      of cmdEnd: break
      of cmdShortOption, cmdLongOption:
        case key
        of "h", "help":
          showHelp()
          quit(0)
        of "d", "depth":
          depth = parseInt(val)
        of "f", "filter":
          filter = val
        of "c", "chart":
          chart = true
        of "s", "sort":
          sort = true
        else:
          echo "Unknown option: " & key
          quit(1)
      of cmdArgument:
        path = key
    if path == "." and p.remainingArgs.len > 0:
      path = p.remainingArgs[0]
    if not dirExists(path) and not fileExists(path):
      echo "Error: Path '" & path & "' does not exist"
      quit(1)
    let root = buildTree(path, depth)
    if sort: sortTree(root)
    if chart:
      printChart(root)
    else:
      printTree(root, maxDepth=depth, filterExt=filter)
  except Exception as e:
    echo "Error: " & e.msg
    quit(1)

when isMainModule:
  main()