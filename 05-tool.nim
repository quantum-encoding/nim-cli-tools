# Permission Analyzer
# Analyze and modify file permissions recursively
#
# Usage:
#   nim c -d:release file-permissions.nim
#   ./file-permissions [options]

import parseopt, os, strutils, strformat, terminal

type
  DisplayMode = enum
    dmSymbolic, dmOctal

proc showHelp() =
  echo """
Permission Analyzer - Analyze and modify file permissions recursively

Usage:
  file-permissions [options] <path>

Options:
  -h, --help             Show this help
  -r, --recursive        Recursive scan (default: true)
  -c, --chmod <mode>     Change permissions to octal mode (e.g., 755)
  -o, --octal            Display permissions in octal (default: symbolic)
  -d, --dry-run          Dry run for chmod operations
  --no-recursive         Disable recursive scan

Examples:
  file-permissions /home/user
  file-permissions -r /home/user
  file-permissions -c 755 /home/user
  file-permissions -o -r /home/user
  """

proc permissionsToSymbolic(perms: set[FilePermission]): string =
  var sym = ""
  # User
  sym.add(if fpUserRead in perms: 'r' else: '-')
  sym.add(if fpUserWrite in perms: 'w' else: '-')
  sym.add(if fpUserExec in perms: 'x' else: '-')
  # Group
  sym.add(if fpGroupRead in perms: 'r' else: '-')
  sym.add(if fpGroupWrite in perms: 'w' else: '-')
  sym.add(if fpGroupExec in perms: 'x' else: '-')
  # Others
  sym.add(if fpOthersRead in perms: 'r' else: '-')
  sym.add(if fpOthersWrite in perms: 'w' else: '-')
  sym.add(if fpOthersExec in perms: 'x' else: '-')
  return sym

proc permissionsToOctal(perms: set[FilePermission]): string =
  var octal = 0
  # User
  if fpUserRead in perms: octal += 400
  if fpUserWrite in perms: octal += 200
  if fpUserExec in perms: octal += 100
  # Group
  if fpGroupRead in perms: octal += 40
  if fpGroupWrite in perms: octal += 20
  if fpGroupExec in perms: octal += 10
  # Others
  if fpOthersRead in perms: octal += 4
  if fpOthersWrite in perms: octal += 2
  if fpOthersExec in perms: octal += 1
  return fmt"{octal:03o}"

proc octalToPermissions(mode: int): set[FilePermission] =
  var perms: set[FilePermission] = {}
  let user = (mode div 100) mod 10
  let group = (mode div 10) mod 10
  let others = mode mod 10
  # User
  if (user and 4) != 0: perms.incl(fpUserRead)
  if (user and 2) != 0: perms.incl(fpUserWrite)
  if (user and 1) != 0: perms.incl(fpUserExec)
  # Group
  if (group and 4) != 0: perms.incl(fpGroupRead)
  if (group and 2) != 0: perms.incl(fpGroupWrite)
  if (group and 1) != 0: perms.incl(fpGroupExec)
  # Others
  if (others and 4) != 0: perms.incl(fpOthersRead)
  if (others and 2) != 0: perms.incl(fpOthersWrite)
  if (others and 1) != 0: perms.incl(fpOthersExec)
  return perms

proc analyzePath(path: string, displayMode: DisplayMode, recursive: bool) =
  try:
    if recursive:
      for p in walkDirRec(path):
        let info = getFileInfo(p)
        let perms = getFilePermissions(p)
        let permStr = if displayMode == dmOctal: permissionsToOctal(perms) else: permissionsToSymbolic(perms)
        let kind = if info.kind == pcDir: "d" else: "f"
        styledEcho fgCyan, kind, " ", fgYellow, permStr, " ", fgGreen, $info.uid, " ", fgMagenta, $info.gid, " ", fgWhite, p
    else:
      let info = getFileInfo(path)
      let perms = getFilePermissions(path)
      let permStr = if displayMode == dmOctal: permissionsToOctal(perms) else: permissionsToSymbolic(perms)
      let kind = if info.kind == pcDir: "d" else: "f"
      styledEcho fgCyan, kind, " ", fgYellow, permStr, " ", fgGreen, $info.uid, " ", fgMagenta, $info.gid, " ", fgWhite, path
  except OSError as e:
    styledEcho fgRed, "Error analyzing ", path, ": ", e.msg

proc chmodPath(path: string, mode: int, recursive: bool, dryRun: bool) =
  let newPerms = octalToPermissions(mode)
  try:
    if recursive:
      for p in walkDirRec(path):
        if dryRun:
          styledEcho fgBlue, "Would change ", p, " to ", permissionsToSymbolic(newPerms)
        else:
          setFilePermissions(p, newPerms)
          styledEcho fgGreen, "Changed ", p, " to ", permissionsToSymbolic(newPerms)
    else:
      if dryRun:
        styledEcho fgBlue, "Would change ", path, " to ", permissionsToSymbolic(newPerms)
      else:
        setFilePermissions(path, newPerms)
        styledEcho fgGreen, "Changed ", path, " to ", permissionsToSymbolic(newPerms)
  except OSError as e:
    styledEcho fgRed, "Error changing permissions for ", path, ": ", e.msg

proc main() =
  var path = ""
  var recursive = true
  var displayMode = dmSymbolic
  var mode = -1
  var dryRun = false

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
      of "r", "recursive":
        recursive = true
      of "no-recursive":
        recursive = false
      of "o", "octal":
        displayMode = dmOctal
      of "c", "chmod":
        try:
          mode = parseInt(val)
        except ValueError:
          styledEcho fgRed, "Invalid mode: ", val
          quit(1)
      of "d", "dry-run":
        dryRun = true
    of cmdArgument:
      if path == "":
        path = key
      else:
        styledEcho fgRed, "Too many arguments"
        quit(1)

  if path == "":
    styledEcho fgRed, "Path required"
    showHelp()
    quit(1)

  if not fileExists(path) and not dirExists(path):
    styledEcho fgRed, "Path does not exist: ", path
    quit(1)

  # Main tool logic
  if mode != -1:
    chmodPath(path, mode, recursive, dryRun)
  else:
    analyzePath(path, displayMode, recursive)

when isMainModule:
  main()