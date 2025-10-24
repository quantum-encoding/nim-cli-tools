```nim
# Directory Tree
# Display directory tree structure
#
# Usage:
#   nim c -d:release file-tree.nim
#   ./file-tree [options] [directory]

import parseopt, os, strutils, strformat, terminal, re

proc showHelp() =
  echo """
Directory Tree - Display directory tree structure

Usage:
  file-tree [options] [directory]

Options:
  -h, --help           Show this help
  -d, --depth <int>    Maximum depth to display (default: unlimited)
  -f, --filter <pat>   Filter files/directories by pattern (regex supported)
  -s, --size           Display file sizes
  -c, --color          Enable color output (default: enabled if terminal supports)

Examples:
  file-tree --help
  file-tree -d 2 /home/user
  file-tree -f "*.nim" -s
  """

proc formatSize(size: int64): string =
  if size < 1024:
    return $size & " B"
  elif size < 1024*1024:
    return fmt"{size.float / 1024:.1f} KB"
  elif size < 1024*1024*1024:
    return fmt"{size.float / (1024*1024):.1f} MB"
  else:
    return fmt"{size.float / (1024*1024*1024):.1f} GB"

proc printTree(path: string, prefix: string, depth: int, maxDepth: int, filterPattern: Regex, showSize: bool, useColor: bool) =
  let items = try:
    toSeq(walkDir(path, relative=true))
  except:
    echo "Error reading directory: ", path
    return

  var filteredItems: seq[tuple[kind: PathComponent, path: string]]
  for (kind, itemPath) in items:
    let fullPath = joinPath(path, itemPath)
    if filterPattern.isNil or fullPath =~ filterPattern:
      filteredItems.add((kind, itemPath))

  for i, (kind, itemPath) in filteredItems:
    let isLast = i == filteredItems.high
    let connector = if isLast: "└── " else: "├── "
    let nextPrefix = prefix & (if isLast: "    " else: "│   ")
    let fullPath = joinPath(path, itemPath)

    var displayName = itemPath
    if showSize and kind == pcFile:
      try:
        let size = getFileSize(fullPath)
        displayName &= " (" & formatSize(size) & ")"
      except:
        discard

    if useColor:
      case kind
      of pcDir:
        setForegroundColor(fgBlue, true)
      of pcFile:
        setForegroundColor(fgGreen, true)
      else:
        discard

    echo prefix & connector & displayName

    if useColor:
      resetAttributes()

    if kind == pcDir and (maxDepth == 0 or depth < maxDepth):
      printTree(fullPath, nextPrefix, depth + 1, maxDepth, filterPattern, showSize, useColor)

proc main() =
  var maxDepth = 0
  var filterPattern: Regex
  var showSize = false
  var useColor = terminal.isatty(stdout)
  var path = "."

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
        of "d", "depth":
          try:
            maxDepth = parseInt(val)
          except:
            echo "Invalid depth value: ", val
            quit(1)
        of "f", "filter":
          try:
            filterPattern = re(val)
          except:
            echo "Invalid regex pattern: ", val
            quit(1)
        of "s", "size":
          showSize = true
        of "c", "color":
          useColor = true
        else:
          echo "Unknown option: ", key
          showHelp()
          quit(1)
      of cmdArgument:
        path = val
  except:
    echo "Error parsing arguments"
    quit(1)

  if not dirExists(path):
    echo "Directory does not exist: ", path
    quit(1)

  try:
    let absPath = absolutePath(path)
    if useColor:
      setForegroundColor(fgBlue, true)
    echo absPath
    if useColor:
      resetAttributes()
    printTree(absPath, "", 1, maxDepth, filterPattern, showSize, useColor)
  except:
    echo "Error processing directory: ", path
    quit(1)

when isMainModule:
  main()
```