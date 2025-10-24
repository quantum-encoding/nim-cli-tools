# Backup Tool
# Automated file backup
#
# Usage:
#   nim c -d:release auto-backup.nim
#   ./auto-backup [command] [options]

import parseopt, os, strutils, strformat, zip, sha256, json, tables, terminal, times

proc showHelp() =
  echo """
Backup Tool - Automated file backup

Usage:
  auto-backup <command> [options]

Commands:
  backup    Perform a backup
  restore   Restore from a backup
  verify    Verify a backup integrity
  schedule  Run backups periodically (daemon mode)

Options:
  -h, --help             Show this help
  --source <dir>         Source directory for backup
  --dest <dir>           Destination directory for backup
  --compress             Compress the backup (default: false)
  --incremental          Perform incremental backup (default: false)
  --from <path>          Backup path for restore
  --to <dir>             Destination directory for restore
  --backup <path>        Backup path for verification
  --interval <minutes>   Interval in minutes for scheduling

Examples:
  auto-backup backup --source /home/user --dest /backups --compress --incremental
  auto-backup restore --from /backups/backup_20231024_120000.zip --to /restore
  auto-backup verify --backup /backups/backup_20231024_120000.zip
  auto-backup schedule --interval 60 --source /home/user --dest /backups --compress --incremental
  """

proc backup(source, dest: string, compress, incremental: bool) =
  try:
    let now = getTime()
    let backupName = "backup_" & format(now, "yyyyMMdd_HHmmss")
    let backupDir = dest / backupName
    let metaFile = dest / "meta.json"

    var lastTime = fromUnix(0)
    var lastFiles = initTable[string, Time]()

    if fileExists(metaFile):
      let meta = readFile(metaFile).parseJson()
      lastTime = fromUnix(meta["time"].getInt())
      for k, v in meta["files"].pairs:
        lastFiles[k] = fromUnix(v.getInt())

    var filesToBackup = newSeq[string]()
    for file in walkDirRec(source):
      if fileExists(file):
        let modTime = getLastModificationTime(file)
        if not incremental or modTime > lastTime:
          filesToBackup.add(file)

    if filesToBackup.len == 0:
      styledEcho fgYellow, "No files to backup"
      return

    var hashes = initTable[string, string]()
    if compress:
      let zipFile = backupDir & ".zip"
      var zipArch = newZipArchive()
      zipArch.open(zipFile, fmWrite)
      for f in filesToBackup:
        let relPath = relativePath(f, source)
        zipArch.addFile(relPath, f)
        hashes[relPath] = $secureHashFile(f)
      zipArch.close()
    else:
      createDir(backupDir)
      for f in filesToBackup:
        let relPath = relativePath(f, source)
        let target = backupDir / relPath
        createDir(target.parentDir)
        copyFile(f, target)
        hashes[relPath] = $secureHashFile(f)

    let meta = %* {"time": now.toUnix(), "files": {}, "hashes": hashes}
    for f in filesToBackup:
      let relPath = relativePath(f, source)
      meta["files"][relPath] = % getLastModificationTime(f).toUnix()
    writeFile(metaFile, $meta)

    styledEcho fgGreen, "Backup completed: ", if compress: zipFile else: backupDir
  except:
    styledEcho fgRed, "Error during backup: ", getCurrentExceptionMsg()
    quit(1)

proc restore(fromPath, toPath: string) =
  try:
    if fromPath.endsWith(".zip"):
      var zipArch = newZipArchive()
      zipArch.open(fromPath, fmRead)
      zipArch.extractAll(toPath)
      zipArch.close()
    else:
      copyDir(fromPath, toPath)
    styledEcho fgGreen, "Restore completed to: ", toPath
  except:
    styledEcho fgRed, "Error during restore: ", getCurrentExceptionMsg()
    quit(1)

proc verify(backupPath: string) =
  try:
    let metaFile = backupPath.parentDir / "meta.json"
    if not fileExists(metaFile):
      styledEcho fgRed, "Meta file not found"
      quit(1)

    let meta = readFile(metaFile).parseJson()
    let expectedHashes = meta["hashes"]

    if backupPath.endsWith(".zip"):
      var zipArch = newZipArchive()
      zipArch.open(backupPath, fmRead)
      for name in zipArch.walkFiles:
        let content = zipArch.readFile(name)
        let hash = $secureHash(content)
        if hash != expectedHashes[name].getStr():
          styledEcho fgRed, "Hash mismatch for: ", name
          quit(1)
      zipArch.close()
    else:
      for name, expHash in expectedHashes.pairs:
        let filePath = backupPath / name
        if not fileExists(filePath) or $secureHashFile(filePath) != expHash.getStr():
          styledEcho fgRed, "Mismatch for: ", name
          quit(1)

    styledEcho fgGreen, "Verification passed"
  except:
    styledEcho fgRed, "Error during verification: ", getCurrentExceptionMsg()
    quit(1)

proc schedule(interval: int, source, dest: string, compress, incremental: bool) =
  styledEcho fgBlue, "Starting scheduled backups every ", interval, " minutes"
  try:
    while true:
      backup(source, dest, compress, incremental)
      sleep(interval * 60 * 1000)
  except:
    styledEcho fgRed, "Error in scheduled backup: ", getCurrentExceptionMsg()
    quit(1)

proc main() =
  var command = ""
  var source = ""
  var dest = ""
  var fromPath = ""
  var toPath = ""
  var backupPath = ""
  var compress = false
  var incremental = false
  var interval = 0

  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "source": source = val
      of "dest": dest = val
      of "compress": compress = true
      of "incremental": incremental = true
      of "from": fromPath = val
      of "to": toPath = val
      of "backup": backupPath = val
      of "interval": interval = parseInt(val)
    of cmdArgument:
      command = key

  case command
  of "backup":
    if source == "" or dest == "":
      styledEcho fgRed, "Source and dest required for backup"
      quit(1)
    backup(source, dest, compress, incremental)
  of "restore":
    if fromPath == "" or toPath == "":
      styledEcho fgRed, "From and to required for restore"
      quit(1)
    restore(fromPath, toPath)
  of "verify":
    if backupPath == "":
      styledEcho fgRed, "Backup path required for verify"
      quit(1)
    verify(backupPath)
  of "schedule":
    if interval <= 0 or source == "" or dest == "":
      styledEcho fgRed, "Interval, source, and dest required for schedule"
      quit(1)
    schedule(interval, source, dest, compress, incremental)
  else:
    showHelp()
    quit(1)

when isMainModule:
  main()