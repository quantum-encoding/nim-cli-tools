# Deployment Tool
# Automate deployments
#
# Usage:
#   nim c -d:release auto-deploy.nim
#   ./auto-deploy [options]

import parseopt, os, strutils, strformat, terminal, times

proc showHelp() =
  echo """
Deployment Tool - Automate deployments

Usage:
  auto-deploy [options]

Options:
  -h, --help                 Show this help
  -s, --source <dir>         Source directory to deploy from
  -t, --target <dir>         Target directory to deploy to (can be multiple)
  -r, --rollback             Rollback to previous deployment
  -p, --pre-hook <cmd>       Command to run before deployment
  -P, --post-hook <cmd>      Command to run after deployment
  -v, --verify               Verify deployment after copying
  -l, --log <file>           Log file (default: deploy.log)

Examples:
  auto-deploy -s /path/to/source -t /path/to/target1 -t /path/to/target2
  auto-deploy --rollback
  auto-deploy -s /src -t /tgt -p "echo Starting" -P "echo Done" -v -l mylog.txt
  """

proc log(message: string, logFile: string = "deploy.log") =
  let timestamp = now().format("yyyy-MM-dd HH:mm:ss")
  let entry = fmt"[{timestamp}] {message}"
  try:
    writeFile(logFile, readFile(logFile) & entry & "\n")
  except:
    discard # If log fails, continue

proc coloredEcho(color: ForegroundColor, msg: string) =
  setForegroundColor(color)
  echo msg
  resetAttributes()

proc deploy(source, target, preHook, postHook: string, verify: bool, logFile: string) =
  try:
    # Pre-hook
    if preHook != "":
      coloredEcho(fgGreen, fmt"Running pre-hook: {preHook}")
      log(fmt"Pre-hook: {preHook}", logFile)
      let res = execCmd(preHook)
      if res != 0:
        raise newException(IOError, "Pre-hook failed")

    # Backup for rollback
    let backupDir = target & ".backup"
    if dirExists(target):
      if dirExists(backupDir):
        removeDir(backupDir)
      moveDir(target, backupDir)
      log(fmt"Backup created: {backupDir}", logFile)

    # Copy source to target
    coloredEcho(fgBlue, fmt"Deploying from {source} to {target}")
    log(fmt"Deploying {source} to {target}", logFile)
    copyDir(source, target)

    # Post-hook
    if postHook != "":
      coloredEcho(fgGreen, fmt"Running post-hook: {postHook}")
      log(fmt"Post-hook: {postHook}", logFile)
      let res = execCmd(postHook)
      if res != 0:
        raise newException(IOError, "Post-hook failed")

    # Verify
    if verify:
      coloredEcho(fgYellow, "Verifying deployment...")
      log("Verifying deployment", logFile)
      # Simple verification: check if target has files
      var hasFiles = false
      for kind, path in walkDir(target):
        if kind == pcFile:
          hasFiles = true
          break
      if not hasFiles:
        raise newException(IOError, "Verification failed: no files in target")
      coloredEcho(fgGreen, "Verification passed")
      log("Verification passed", logFile)

    coloredEcho(fgGreen, "Deployment successful")
    log("Deployment successful", logFile)

  except:
    coloredEcho(fgRed, fmt"Deployment failed: {getCurrentExceptionMsg()}")
    log(fmt"Deployment failed: {getCurrentExceptionMsg()}", logFile)
    raise

proc rollback(targets: seq[string], logFile: string) =
  for target in targets:
    let backupDir = target & ".backup"
    if dirExists(backupDir):
      if dirExists(target):
        removeDir(target)
      moveDir(backupDir, target)
      coloredEcho(fgBlue, fmt"Rolled back {target}")
      log(fmt"Rolled back {target}", logFile)
    else:
      coloredEcho(fgRed, fmt"No backup found for {target}")
      log(fmt"No backup found for {target}", logFile)

proc main() =
  var source = ""
  var targets: seq[string] = @[]
  var rollback = false
  var preHook = ""
  var postHook = ""
  var verify = false
  var logFile = "deploy.log"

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
      of "s", "source":
        source = val
      of "t", "target":
        targets.add(val)
      of "r", "rollback":
        rollback = true
      of "p", "pre-hook":
        preHook = val
      of "P", "post-hook":
        postHook = val
      of "v", "verify":
        verify = true
      of "l", "log":
        logFile = val
    of cmdArgument:
      discard

  # Validate
  if not rollback and source == "":
    coloredEcho(fgRed, "Error: Source directory required for deployment")
    quit(1)
  if not rollback and targets.len == 0:
    coloredEcho(fgRed, "Error: At least one target required for deployment")
    quit(1)
  if rollback and targets.len == 0:
    coloredEcho(fgRed, "Error: Targets required for rollback")
    quit(1)

  try:
    if rollback:
      rollback(targets, logFile)
    else:
      for target in targets:
        deploy(source, target, preHook, postHook, verify, logFile)
    quit(0)
  except:
    quit(1)

when isMainModule:
  main()