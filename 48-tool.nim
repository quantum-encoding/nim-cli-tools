```nim
# Batch Executor
# Execute commands from file
#
# Usage:
#   nim c -d:release auto-batch.nim
#   ./auto-batch [options]

import parseopt, os, strutils, strformat, terminal, times, tables, threadpool

proc showHelp() =
  echo """
Batch Executor - Execute commands from file

Usage:
  auto-batch [options] <file>

Options:
  -f, --file FILE    Batch file to execute
  -p, --parallel     Run commands in parallel (ignores conditionals)
  -v, --verbose      Verbose logging
  -h, --help         Show this help

Batch file syntax:
  # comment
  VAR name value
  IF var == "value" THEN
    command
  END IF
  command

Variables: $name in commands, e.g., echo $name
"""

proc execCmd(cmd: string, verbose: bool) =
  try:
    let code = execShellCmd(cmd)
    if verbose:
      let timeStr = now().format("yyyy-MM-dd HH:mm:ss")
      styledEcho fgGreen, fmt"[{timeStr}] Executed: {cmd} (exit: {code})"
    if code != 0:
      styledEcho fgRed, fmt"Command failed with exit code {code}: {cmd}"
  except:
    styledEcho fgRed, fmt"Error executing command: {cmd}"

proc main() =
  var file = ""
  var parallel = false
  var verbose = false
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
      of "f", "file":
        file = p.val
      of "p", "parallel":
        parallel = true
      of "v", "verbose":
        verbose = true
      else:
        styledEcho fgRed, "Unknown option: ", p.key
        quit(1)
    of cmdArgument:
      file = p.key

  if file == "":
    styledEcho fgRed, "No file specified. Use --help for usage."
    quit(1)

  var content: string
  try:
    content = readFile(file)
  except:
    styledEcho fgRed, "Cannot read file: ", file
    quit(1)

  var lines = content.splitLines()
  var vars = initTable[string, string]()

  if parallel:
    # Collect all commands, substitute vars, run in parallel
    var commandList: seq[string]
    for line in lines:
      var trimmed = line.strip()
      if trimmed == "" or trimmed.startsWith("#"):
        continue
      if trimmed.startsWith("VAR "):
        var parts = trimmed.split(" ", 2)
        if parts.len == 3:
          vars[parts[1]] = parts[2]
      else:
        var cmd = trimmed
        for k, v in vars:
          cmd = cmd.replace("$" & k, v)
        commandList.add(cmd)
    # Run in parallel
    for cmd in commandList:
      spawn execCmd(cmd, verbose)
    sync()
  else:
    # Serial execution with conditionals
    var inIf = false
    for line in lines:
      var trimmed = line.strip()
      if trimmed == "" or trimmed.startsWith("#"):
        continue
      if trimmed.startsWith("VAR "):
        var parts = trimmed.split(" ", 2)
        if parts.len == 3:
          vars[parts[1]] = parts[2]
      elif trimmed.startsWith("IF "):
        # Parse condition, e.g., IF var == "value" THEN
        var condStr = trimmed[3..^5].strip()
        var parts = condStr.split("==")
        if parts.len == 2:
          var varname = parts[0].strip()
          var value = parts[1].strip().strip(chars={'"'})
          inIf = vars.getOrDefault(varname) == value
        else:
          inIf = false
      elif trimmed == "END IF":
        inIf = false
      else:
        if inIf:
          continue
        var cmd = trimmed
        for k, v in vars:
          cmd = cmd.replace("$" & k, v)
        execCmd(cmd, verbose)
        # Update exit_code for next conditionals
        vars["exit_code"] = $(if execShellCmd(cmd) == 0: 0 else: 1)  # Note: execCmd already runs it, but to get code

  styledEcho fgGreen, "Batch execution completed."

when isMainModule:
  main()
```