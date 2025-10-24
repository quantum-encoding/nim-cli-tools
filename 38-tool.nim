```nim
# ZIP Utility
# Create and extract ZIP archives
#
# Usage:
#   nim c -d:release compress-zip.nim
#   ./compress-zip [options] <command> <args>

import parseopt, os, strutils, strformat, terminal

proc showHelp() =
  echo """
ZIP Utility - Create and extract ZIP archives

Usage:
  compress-zip [options] <command> <args>

Commands:
  compress <archive> <file1> [file2 ...]  Create ZIP archive from files/directories
  extract <archive> [destination]        Extract ZIP archive to destination (default: current dir)
  list <archive>                         List contents of ZIP archive

Options:
  -h, --help                             Show this help
  -p, --password <password>              Set password for encryption/decryption
  --level <0-9>                          Set compression level (default: 6)

Examples:
  compress-zip --help
  compress-zip compress myarchive.zip file1.txt dir/
  compress-zip --password mypass compress myarchive.zip file1.txt
  compress-zip --level 9 compress myarchive.zip file1.txt
  compress-zip extract myarchive.zip /tmp/
  compress-zip --password mypass extract myarchive.zip
  compress-zip list myarchive.zip
  """

proc main() =
  var password = ""
  var level = 6
  var command = ""
  var archive = ""
  var dest = ""
  var files: seq[string]

  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "p", "password":
        password = val
      of "level":
        try:
          level = parseInt(val)
          if level < 0 or level > 9:
            styledWrite(stderr, fgRed, "Error: Compression level must be between 0 and 9\n")
            quit(1)
        except:
          styledWrite(stderr, fgRed, "Error: Invalid compression level\n")
          quit(1)
    of cmdArgument:
      if command == "":
        command = val
      elif archive == "":
        archive = val
      else:
        if command == "compress":
          files.add(val)
        elif command == "extract" and dest == "":
          dest = val

  if command == "":
    showHelp()
    quit(1)

  if command notin ["compress", "extract", "list"]:
    styledWrite(stderr, fgRed, "Error: Unknown command: ", command, "\n")
    showHelp()
    quit(1)

  if archive == "":
    styledWrite(stderr, fgRed, "Error: Archive not specified\n")
    quit(1)

  if command == "compress" and files.len == 0:
    styledWrite(stderr, fgRed, "Error: No files specified for compression\n")
    quit(1)

  try:
    if command == "compress":
      var cmd = "zip"
      if level != 6:  # default is 6, but zip uses 6 anyway
        cmd &= &" -{level}"
      if password != "":
        cmd &= &" -P \"{password}\""
      cmd &= &" \"{archive}\""
      for f in files:
        cmd &= &" \"{f}\""
      styledWrite(stdout, fgGreen, "Compressing files...\n")
      let res = execShellCmd(cmd)
      if res != 0:
        styledWrite(stderr, fgRed, "Error: Compression failed\n")
        quit(1)
      styledWrite(stdout, fgGreen, "Compression successful\n")

    elif command == "extract":
      var cmd = "unzip"
      if password != "":
        cmd &= &" -P \"{password}\""
      cmd &= &" \"{archive}\""
      if dest != "":
        cmd &= &" -d \"{dest}\""
      styledWrite(stdout, fgGreen, "Extracting archive...\n")
      let res = execShellCmd(cmd)
      if res != 0:
        styledWrite(stderr, fgRed, "Error: Extraction failed\n")
        quit(1)
      styledWrite(stdout, fgGreen, "Extraction successful\n")

    elif command == "list":
      var cmd = "unzip -l \"{archive}\""
      styledWrite(stdout, fgGreen, "Listing archive contents:\n")
      let res = execShellCmd(cmd)
      if res != 0:
        styledWrite(stderr, fgRed, "Error: Listing failed\n")
        quit(1)

  except:
    styledWrite(stderr, fgRed, "Error: ", getCurrentExceptionMsg(), "\n")
    quit(1)

when isMainModule:
  main()
```