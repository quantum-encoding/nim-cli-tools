# Build System
# Simple build automation tool
#
# Usage:
#   nim c -d:release auto-make.nim
#   ./auto-make [options] [target]

import parseopt, os, strutils, strformat, times, tables, osproc, threadpool, terminal, sets

type Task = object
  name: string
  deps: seq[string]
  commands: seq[string]
  output: string

proc showHelp() =
  echo """
Build System - Simple build automation tool

Usage:
  auto-make [options] [target]

Options:
  -h, --help       Show this help
  -f, --file FILE  Build file (default: auto-make.txt)
  -v, --verbose    Verbose logging
  -j, --jobs N     Number of parallel jobs (default: 1, not fully implemented yet)
  -n, --dry-run    Dry run, show what would be done

Examples:
  auto-make
  auto-make -f build.txt build
  auto-make --help
  """

proc parseBuildFile(path: string): (Table[string, string], seq[Task]) =
  var variables = initTable[string, string]()
  var tasks = newSeq[Task]()
  if not fileExists(path):
    raise newException(IOError, "Build file not found: " & path)
  var currentTask: Task
  var inTask = false
  for line in lines(path):
    let trimmed = line.strip()
    if trimmed.startsWith("#") or trimmed == "":
      continue
    if trimmed.startsWith("var "):
      let parts = trimmed[4..^1].split('=', 1)
      if parts.len == 2:
        variables[parts[0].strip()] = parts[1].strip()
      continue
    if trimmed.startsWith("task "):
      if inTask:
        tasks.add(currentTask)
      let parts = trimmed[5..^1].split(':', 1)
      let namePart = parts[0].strip()
      var output = namePart
      var deps: seq[string] = @[]
      if parts.len > 1:
        let depPart = parts[1].strip()
        if depPart.contains("|"):
          let dparts = depPart.split('|', 1)
          deps = dparts[0].strip().splitWhitespace()
          output = dparts[1].strip()
        else:
          deps = depPart.splitWhitespace()
      currentTask = Task(name: namePart, deps: deps, commands: @[], output: output)
      inTask = true
      continue
    if inTask and trimmed.startsWith("  "):
      currentTask.commands.add(trimmed.strip())
      continue
  if inTask:
    tasks.add(currentTask)
  return (variables, tasks)

proc substituteVars(line: string, vars: Table[string, string]): string =
  var res = line
  for k, v in vars:
    res = res.replace("$" & k, v)
  return res

proc needsRebuild(task: Task, tasks: seq[Task], built: var HashSet[string]): bool =
  let outputPath = task.output
  if not fileExists(outputPath):
    return true
  try:
    let outputTime = getLastModificationTime(outputPath)
    for dep in task.deps:
      if dep in built:
        continue
      var depTask: Task
      for t in tasks:
        if t.name == dep:
          depTask = t
          break
      if depTask.name != "":
        if needsRebuild(depTask, tasks, built):
          return true
        let depOutput = depTask.output
        if fileExists(depOutput) and getLastModificationTime(depOutput) > outputTime:
          return true
      else:
        if fileExists(dep) and getLastModificationTime(dep) > outputTime:
          return true
  except OSError:
    return true
  return false

proc runCommand(cmd: string, verbose: bool, dryRun: bool): int =
  if verbose or dryRun:
    echo "Running: " & cmd
  if dryRun:
    return 0
  try:
    let p = startProcess(cmd, options = {poUsePath, poStdErrToStdOut})
    let output = p.outputStream.readAll()
    let exitCode = p.waitForExit()
    if verbose and output != "":
      echo output
    if exitCode != 0:
      styledEcho fgRed, "Command failed: ", cmd
      echo output
    return exitCode
  except OSError:
    styledEcho fgRed, "Failed to run command: ", cmd
    return 1

proc buildTask(task: Task, tasks: seq[Task], vars: Table[string, string], verbose: bool, dryRun: bool, built: var HashSet[string], jobs: int): int =
  if task.name in built:
    return 0
  for dep in task.deps:
    var depTask: Task
    for t in tasks:
      if t.name == dep:
        depTask = t
        break
    if depTask.name != "":
      let res = buildTask(depTask, tasks, vars, verbose, dryRun, built, jobs)
      if res != 0:
        return res
  if not needsRebuild(task, tasks, built):
    if verbose:
      styledEcho fgGreen, "Skipping ", task.name
    return 0
  for cmd in task.commands:
    let subCmd = substituteVars(cmd, vars)
    let res = runCommand(subCmd, verbose, dryRun)
    if res != 0:
      return res
  built.incl(task.name)
  styledEcho fgGreen, "Built ", task.name
  return 0

proc main() =
  var file = "auto-make.txt"
  var verbose = false
  var dryRun = false
  var jobs = 1
  var target = "all"
  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "f", "file":
        file = val
      of "v", "verbose":
        verbose = true
      of "n", "dry-run":
        dryRun = true
      of "j", "jobs":
        try:
          jobs = parseInt(val)
        except ValueError:
          styledEcho fgRed, "Invalid jobs number: ", val
          quit(1)
    of cmdArgument:
      target = key
  try:
    let (vars, tasks) = parseBuildFile(file)
    var taskMap = initTable[string, Task]()
    for t in tasks:
      taskMap[t.name] = t
    var built = initHashSet[string]()
    if target notin taskMap:
      styledEcho fgRed, "Target not found: ", target
      quit(1)
    styledEcho fgBlue, "Starting build for ", target
    let res = buildTask(taskMap[target], tasks, vars, verbose, dryRun, built, jobs)
    if res == 0:
      styledEcho fgGreen, "Build successful"
    else:
      styledEcho fgRed, "Build failed"
      quit(1)
  except Exception as e:
    styledEcho fgRed, "Error: ", e.msg
    quit(1)

when isMainModule:
  main()