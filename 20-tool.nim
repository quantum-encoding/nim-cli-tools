```nim
# System Information
# Display comprehensive system information
#
# Usage:
#   nim c -d:release sys-info.nim
#   ./sys-info [options]

import parseopt, os, strutils, strformat, terminal, json, osproc

proc showHelp() =
  echo """
System Information - Display comprehensive system information

Usage:
  sys-info [options]

Options:
  -h, --help       Show this help
  -j, --json       Export information as JSON

Examples:
  sys-info
  sys-info --json
  """

proc getCPUInfo(): string =
  try:
    when defined(linux):
      let output = execProcess("lscpu").strip()
      if output.len > 0:
        return output
      else:
        return "Unable to retrieve CPU info"
    elif defined(macosx):
      let output = execProcess("sysctl -n machdep.cpu.brand_string").strip()
      if output.len > 0:
        return fmt"CPU: {output}"
      else:
        return "Unable to retrieve CPU info"
    elif defined(windows):
      let output = execProcess("wmic cpu get name").strip()
      if output.len > 0:
        return fmt"CPU: {output}"
      else:
        return "Unable to retrieve CPU info"
    else:
      return fmt"CPU Architecture: {getHostCPU()}"
  except:
    return "Error retrieving CPU info"

proc getMemoryInfo(): string =
  try:
    when defined(linux):
      let output = execProcess("free -h").strip()
      if output.len > 0:
        return output
      else:
        return "Unable to retrieve memory info"
    elif defined(macosx):
      let output = execProcess("vm_stat").strip()
      if output.len > 0:
        return output
      else:
        return "Unable to retrieve memory info"
    elif defined(windows):
      let output = execProcess("wmic OS get FreePhysicalMemory,TotalVisibleMemorySize /Value").strip()
      if output.len > 0:
        return output
      else:
        return "Unable to retrieve memory info"
    else:
      return "Memory info not available on this platform"
  except:
    return "Error retrieving memory info"

proc getOSDetails(): string =
  try:
    let osName = getHostOS()
    let cpuArch = getHostCPU()
    when defined(linux) or defined(macosx):
      let output = execProcess("uname -a").strip()
      if output.len > 0:
        return fmt"OS: {osName} ({cpuArch})\n{output}"
      else:
        return fmt"OS: {osName} ({cpuArch})"
    elif defined(windows):
      let output = execProcess("ver").strip()
      if output.len > 0:
        return fmt"OS: {osName} ({cpuArch})\n{output}"
      else:
        return fmt"OS: {osName} ({cpuArch})"
    else:
      return fmt"OS: {osName} ({cpuArch})"
  except:
    return "Error retrieving OS details"

proc getNetworkInfo(): string =
  try:
    when defined(linux):
      let output = execProcess("ip addr show").strip()
      if output.len > 0:
        return output
      else:
        return "Unable to retrieve network info"
    elif defined(macosx):
      let output = execProcess("ifconfig").strip()
      if output.len > 0:
        return output
      else:
        return "Unable to retrieve network info"
    elif defined(windows):
      let output = execProcess("ipconfig").strip()
      if output.len > 0:
        return output
      else:
        return "Unable to retrieve network info"
    else:
      return "Network info not available on this platform"
  except:
    return "Error retrieving network info"

proc printColored(text: string, color: ForegroundColor) =
  setForegroundColor(color)
  echo text
  resetAttributes()

proc main() =
  var jsonExport = false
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
        jsonExport = true
    of cmdArgument:
      echo "Unknown argument: ", key
      quit(1)

  try:
    let cpuInfo = getCPUInfo()
    let memInfo = getMemoryInfo()
    let osDetails = getOSDetails()
    let netInfo = getNetworkInfo()

    if jsonExport:
      let data = %*{
        "cpu": cpuInfo,
        "memory": memInfo,
        "os": osDetails,
        "network": netInfo
      }
      echo $data
    else:
      printColored("System Information", fgCyan)
      printColored("==================", fgCyan)
      echo ""
      printColored("CPU Info:", fgGreen)
      echo cpuInfo
      echo ""
      printColored("Memory Info:", fgGreen)
      echo memInfo
      echo ""
      printColored("OS Details:", fgGreen)
      echo osDetails
      echo ""
      printColored("Network Info:", fgGreen)
      echo netInfo
  except:
    printColored("Error: Failed to retrieve system information", fgRed)
    quit(1)

when isMainModule:
  main()
```