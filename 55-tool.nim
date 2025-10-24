# File Type Detector
# Detect file types by magic numbers
#
# Usage:
#   nim c -d:release file-type.nim
#   ./file-type [options]

import parseopt, os, strutils, strformat, terminal, json

type FileType = object
  mime: string
  ext: string
  name: string

proc showHelp() =
  echo """
File Type Detector - Detect file types by magic numbers

Usage:
  file-type [options] <file1> [<file2> ...]

Options:
  -h, --help       Show this help
  -j, --json       Output in JSON format

Examples:
  file-type --help
  file-type file.png
  file-type -j file1.txt file2.jpg
  """

proc getFileType(path: string): FileType =
  let unknown = FileType(mime: "application/octet-stream", ext: "", name: "Unknown")
  if not fileExists(path):
    return FileType(mime: "error", ext: "", name: "File not found")
  try:
    let content = readFile(path)
    if len(content) == 0:
      return unknown
    if content.startsWith("\x89PNG"):
      return FileType(mime: "image/png", ext: ".png", name: "PNG image")
    if content.startsWith("\xFF\xD8"):
      return FileType(mime: "image/jpeg", ext: ".jpg", name: "JPEG image")
    if content.startsWith("GIF87a") or content.startsWith("GIF89a"):
      return FileType(mime: "image/gif", ext: ".gif", name: "GIF image")
    if content.startsWith("%PDF-"):
      return FileType(mime: "application/pdf", ext: ".pdf", name: "PDF document")
    if content.startsWith("PK\x03\x04"):
      return FileType(mime: "application/zip", ext: ".zip", name: "ZIP archive")
    if content.startsWith("\x7FELF"):
      return FileType(mime: "application/x-elf", ext: "", name: "ELF executable")
    if content.startsWith("MZ"):
      return FileType(mime: "application/x-msdos-program", ext: ".exe", name: "PE executable")
    if content.startsWith("\xFF\xFB") or content.startsWith("ID3"):
      return FileType(mime: "audio/mpeg", ext: ".mp3", name: "MP3 audio")
    return unknown
  except:
    return FileType(mime: "error", ext: "", name: "Error reading file")

proc main() =
  var files: seq[string]
  var jsonOutput = false
  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "j", "json":
        jsonOutput = true
      else:
        echo "Unknown option: ", key
        showHelp()
        quit(1)
    of cmdArgument:
      files.add(key)
  if files.len == 0:
    echo "Error: No files specified"
    showHelp()
    quit(1)
  if jsonOutput:
    var results = newJArray()
    for file in files:
      let ft = getFileType(file)
      let obj = %* {
        "file": file,
        "mime": ft.mime,
        "extension": ft.ext,
        "name": ft.name
      }
      results.add(obj)
    echo $results
  else:
    for file in files:
      let ft = getFileType(file)
      styledEcho fgGreen, file, resetStyle, ": ", fgBlue, ft.name, resetStyle, " (", ft.mime, ", ", ft.ext, ")"

when isMainModule:
  main()