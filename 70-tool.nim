# System Benchmark
# Benchmark CPU, disk, and memory
#
# Usage:
#   nim c -d:release sys-bench.nim
#   ./sys-bench [options]

import parseopt, os, strutils, strformat, times, math

const
  Reset = "\e[0m"
  Red = "\e[31m"
  Green = "\e[32m"
  Yellow = "\e[33m"
  Blue = "\e[34m"
  Magenta = "\e[35m"
  Cyan = "\e[36m"

proc showHelp() =
  echo """
System Benchmark - Benchmark CPU, disk, and memory

Usage:
  sys-bench [options]

Options:
  -h, --help       Show this help
  -c, --cpu        Run CPU benchmark only
  -d, --disk       Run disk I/O benchmark only
  -m, --memory     Run memory benchmark only
  -a, --all        Run all benchmarks (default)

Examples:
  sys-bench --help
  sys-bench -a
  sys-bench --cpu
  """

proc cpuBench(): float =
  let start = getTime()
  var x: float64 = 1.0
  for i in 1..10000000:
    x = x + sin(float64(i)) * cos(float64(i))
  let duration = (getTime() - start).inNanoseconds.float / 1e9
  result = duration

proc diskBench(): tuple[writeSpeed, readSpeed: float] =
  let fileName = "bench_test.tmp"
  let data = newString(10*1024*1024) # 10MB
  for i in 0..<data.len:
    data[i] = char(i mod 256)
  
  try:
    # Write
    let startWrite = getTime()
    writeFile(fileName, data)
    let writeTime = (getTime() - startWrite).inNanoseconds.float / 1e9
    let writeSpeed = (data.len.float / writeTime) / (1024*1024) # MB/s
    
    # Read
    let startRead = getTime()
    let readData = readFile(fileName)
    let readTime = (getTime() - startRead).inNanoseconds.float / 1e9
    let readSpeed = (readData.len.float / readTime) / (1024*1024) # MB/s
    
    removeFile(fileName)
    result = (writeSpeed, readSpeed)
  except:
    echo fmt"{Red}Error in disk benchmark: {getCurrentExceptionMsg()}{Reset}"
    result = (0.0, 0.0)

proc memBench(): tuple[allocTime, accessTime: float] =
  try:
    # Allocate
    let startAlloc = getTime()
    var arr = newSeq[int](10000000) # 10M ints
    let allocTime = (getTime() - startAlloc).inNanoseconds.float / 1e9
    
    # Access
    let startAccess = getTime()
    for i in 0..<arr.len:
      arr[i] = i * 2
    let accessTime = (getTime() - startAccess).inNanoseconds.float / 1e9
    
    result = (allocTime, accessTime)
  except:
    echo fmt"{Red}Error in memory benchmark: {getCurrentExceptionMsg()}{Reset}"
    result = (0.0, 0.0)

proc report(cpuTime: float, diskResults: tuple[writeSpeed, readSpeed: float], memResults: tuple[allocTime, accessTime: float]) =
  echo fmt"{Blue}System Benchmark Results{Reset}"
  echo ""
  
  echo fmt"{Green}CPU Benchmark:{Reset}"
  echo fmt"  Computation time: {cpuTime:.2f} seconds"
  echo ""
  
  echo fmt"{Yellow}Disk I/O Benchmark:{Reset}"
  echo fmt"  Write speed: {diskResults.writeSpeed:.2f} MB/s"
  echo fmt"  Read speed: {diskResults.readSpeed:.2f} MB/s"
  echo ""
  
  echo fmt"{Magenta}Memory Benchmark:{Reset}"
  echo fmt"  Allocation time: {memResults.allocTime:.2f} seconds"
  echo fmt"  Access time: {memResults.accessTime:.2f} seconds"
  echo ""
  
  echo fmt"{Cyan}Note: Results are for this system only. Higher speeds are better.{Reset}"

proc main() =
  var runCpu = false
  var runDisk = false
  var runMem = false
  var runAll = true
  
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
      of "c", "cpu":
        runCpu = true
        runAll = false
      of "d", "disk":
        runDisk = true
        runAll = false
      of "m", "memory":
        runMem = true
        runAll = false
      of "a", "all":
        runAll = true
    of cmdArgument:
      echo fmt"{Red}Unknown argument: {key}{Reset}"
      showHelp()
      quit(1)
  
  if runAll:
    runCpu = true
    runDisk = true
    runMem = true
  
  var cpuTime: float = 0.0
  var diskResults: tuple[writeSpeed, readSpeed: float] = (0.0, 0.0)
  var memResults: tuple[allocTime, accessTime: float] = (0.0, 0.0)
  
  if runCpu:
    echo fmt"{Green}Running CPU benchmark...{Reset}"
    cpuTime = cpuBench()
    echo fmt"CPU benchmark completed in {cpuTime:.2f} seconds."
  
  if runDisk:
    echo fmt"{Yellow}Running disk I/O benchmark...{Reset}"
    diskResults = diskBench()
    echo "Disk I/O benchmark completed."
  
  if runMem:
    echo fmt"{Magenta}Running memory benchmark...{Reset}"
    memResults = memBench()
    echo "Memory benchmark completed."
  
  echo ""
  report(cpuTime, diskResults, memResults)

when isMainModule:
  main()