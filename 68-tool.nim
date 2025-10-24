# User Manager
# List and manage system users
#
# Usage:
#   nim c -d:release sys-user.nim
#   ./sys-user [options]

import parseopt, os, strutils, strformat, terminal, osproc

proc showHelp() =
  echo """
User Manager - List and manage system users

Usage:
  sys-user [options]

Options:
  -h, --help                   Show this help
  --list-users                 List all users
  --login-info <user>          Show login info for user
  --group-info <user>          Show group info for user
  --last-login <user>          Show last login for user
  --stats                      Show stats

Examples:
  sys-user --list-users
  sys-user --login-info root
  """

proc listUsers() =
  try:
    let passwd = readFile("/etc/passwd")
    setForegroundColor(fgCyan)
    echo "Users:"
    resetAttributes()
    echo fmt"{'Username':<12} {'UID':<5} {'GID':<5} {'Home':<20} {'Shell'}"
    for line in passwd.splitLines():
      if line.strip() == "":
        continue
      let parts = line.split(":")
      if parts.len >= 7:
        let user = parts[0]
        let uid = parts[2]
        let gid = parts[3]
        let home = parts[5]
        let shell = parts[6]
        echo fmt"{user:<12} {uid:<5} {gid:<5} {home:<20} {shell}"
  except:
    echo "Error reading /etc/passwd"
    quit(1)

proc loginInfo(user: string) =
  if user == "":
    echo "Missing user for --login-info"
    quit(1)
  try:
    let passwd = readFile("/etc/passwd")
    for line in passwd.splitLines():
      let parts = line.split(":")
      if parts.len >= 7 and parts[0] == user:
        setForegroundColor(fgGreen)
        echo "Login Info for ", user
        resetAttributes()
        echo "Username: ", parts[0]
        echo "UID: ", parts[2]
        echo "GID: ", parts[3]
        echo "Comment: ", parts[4]
        echo "Home: ", parts[5]
        echo "Shell: ", parts[6]
        return
    echo "User not found"
  except:
    echo "Error reading /etc/passwd"
    quit(1)

proc groupInfo(user: string) =
  if user == "":
    echo "Missing user for --group-info"
    quit(1)
  try:
    let passwd = readFile("/etc/passwd")
    let groups = readFile("/etc/group")
    var primaryGid = ""
    for line in passwd.splitLines():
      let parts = line.split(":")
      if parts[0] == user:
        primaryGid = parts[3]
        break
    if primaryGid == "":
      echo "User not found"
      return
    var primaryGroup = ""
    for line in groups.splitLines():
      let parts = line.split(":")
      if parts[2] == primaryGid:
        primaryGroup = parts[0]
        break
    setForegroundColor(fgYellow)
    echo "Groups for ", user
    resetAttributes()
    echo "Primary: ", primaryGroup
    echo "Secondary:"
    for line in groups.splitLines():
      let parts = line.split(":")
      if parts.len >= 4:
        let members = parts[3].split(",")
        if user in members:
          echo "  ", parts[0]
  except:
    echo "Error reading files"
    quit(1)

proc lastLogin(user: string) =
  if user == "":
    echo "Missing user for --last-login"
    quit(1)
  try:
    let (output, exitCode) = execCmdEx("last " & user)
    if exitCode == 0:
      setForegroundColor(fgMagenta)
      echo "Last login for ", user
      resetAttributes()
      echo output
    else:
      echo "Error getting last login"
  except:
    echo "Error executing last command"
    quit(1)

proc stats() =
  try:
    let passwd = readFile("/etc/passwd")
    let groups = readFile("/etc/group")
    let userCount = passwd.splitLines().filterIt(it.strip() != "").len()
    let groupCount = groups.splitLines().filterIt(it.strip() != "").len()
    setForegroundColor(fgRed)
    echo "Stats:"
    resetAttributes()
    echo "Total users: ", userCount
    echo "Total groups: ", groupCount
  except:
    echo "Error reading files"
    quit(1)

proc main() =
  var action = ""
  var target = ""
  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd:
      break
    of cmdShortOption:
      case key
      of "h":
        showHelp()
        quit(0)
      else:
        echo "Unknown option: -", key
        quit(1)
    of cmdLongOption:
      case key
      of "help":
        showHelp()
        quit(0)
      of "list-users":
        action = "list"
      of "login-info":
        action = "login"
        target = val
      of "group-info":
        action = "group"
        target = val
      of "last-login":
        action = "last"
        target = val
      of "stats":
        action = "stats"
      else:
        echo "Unknown option: --", key
        quit(1)
    of cmdArgument:
      discard
  if action == "":
    showHelp()
    quit(0)
  case action
  of "list":
    listUsers()
  of "login":
    loginInfo(target)
  of "group":
    groupInfo(target)
  of "last":
    lastLogin(target)
  of "stats":
    stats()
  else:
    echo "Invalid action"
    quit(1)

when isMainModule:
  main()