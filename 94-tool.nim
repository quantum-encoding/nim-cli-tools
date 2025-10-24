```nim
# Task Scheduler
# Schedule and run tasks
#
# Usage:
#   nim c -d:release auto-scheduler.nim
#   ./auto-scheduler [options]

import parseopt, os, strutils, strformat, json, times, osproc, random, sequtils

const
  green = "\e[32m"
  red = "\e[31m"
  reset = "\e[0m"
  tasksFile = "tasks.json"

type
  TaskStatus = enum tsPending, tsRunning, tsSuccess, tsFailed
  ScheduleType = enum stCron, stOneTime, stRecurring
  Schedule = object
    case kind: ScheduleType
    of stCron: cronStr: string
    of stOneTime: runAtStr: string
    of stRecurring: intervalSeconds: float
  Task = object
    id: string
    name: string
    command: string
    schedule: Schedule
    dependencies: seq[string]
    lastRunStr: string
    status: TaskStatus
    log: string

proc toJson(s: Schedule): JsonNode =
  case s.kind
  of stCron: %*{"kind": "cron", "cronStr": s.cronStr}
  of stOneTime: %*{"kind": "onetime", "runAtStr": s.runAtStr}
  of stRecurring: %*{"kind": "recurring", "intervalSeconds": s.intervalSeconds}

proc toJson(t: Task): JsonNode =
  %*{
    "id": t.id,
    "name": t.name,
    "command": t.command,
    "schedule": t.schedule.toJson,
    "dependencies": t.dependencies,
    "lastRunStr": t.lastRunStr,
    "status": $t.status,
    "log": t.log
  }

proc parseSchedule(j: JsonNode): Schedule =
  let kind = j["kind"].getStr
  case kind
  of "cron": Schedule(kind: stCron, cronStr: j["cronStr"].getStr)
  of "onetime": Schedule(kind: stOneTime, runAtStr: j["runAtStr"].getStr)
  of "recurring": Schedule(kind: stRecurring, intervalSeconds: j["intervalSeconds"].getFloat)

proc parseTask(j: JsonNode): Task =
  Task(
    id: j["id"].getStr,
    name: j["name"].getStr,
    command: j["command"].getStr,
    schedule: parseSchedule(j["schedule"]),
    dependencies: j["dependencies"].getElems.mapIt(it.getStr),
    lastRunStr: j["lastRunStr"].getStr,
    status: parseEnum[TaskStatus](j["status"].getStr),
    log: j["log"].getStr
  )

proc loadTasks(): seq[Task] =
  if fileExists(tasksFile):
    let j = parseJson(readFile(tasksFile))
    for item in j.getElems:
      result.add parseTask(item)
  else:
    @[]

proc saveTasks(tasks: seq[Task]) =
  let j = %tasks.mapIt(it.toJson)
  writeFile(tasksFile, $j)

proc generateId(): string =
  randomize()
  $rand(1000000)

proc parseScheduleStr(s: string): Schedule =
  if s.startsWith("cron:"):
    Schedule(kind: stCron, cronStr: s[5..^1])
  elif s.startsWith("onetime:"):
    Schedule(kind: stOneTime, runAtStr: s[8..^1])
  elif s.startsWith("recurring:"):
    Schedule(kind: stRecurring, intervalSeconds: parseFloat(s[10..^1]))
  else:
    raise newException(ValueError, "Invalid schedule format")

proc parseField(field: string, minV, maxV: int): seq[int] =
  if field == "*":
    for i in minV..maxV: result.add i
  else:
    for part in field.split(','):
      if '-' in part:
        let parts = part.split('-')
        if parts.len == 2:
          let start = parseInt(parts[0])
          let end = parseInt(parts[1])
          for i in start..end: result.add i
      elif '/' in part:
        let parts = part.split('/')
        if parts.len == 2:
          let base = if parts[0] == "*": minV else parseInt(parts[0])
          let step = parseInt(parts[1])
          var i = base
          while i <= maxV:
            result.add i
            i += step
      else:
        result.add parseInt(part)

proc isCronMatch(cron: string, now: DateTime): bool =
  let parts = cron.splitWhitespace()
  if parts.len != 5: return false
  let minSet = parseField(parts[0], 0, 59)
  let hourSet = parseField(parts[1], 0, 23)
  let domSet = parseField(parts[2], 1, 31)
  let monSet = parseField(parts[3], 1, 12)
  let dowSet = parseField(parts[4], 0, 6)
  let dow = ord(now.weekday)
  let dowCron = if dow == 6: 0 else: dow + 1
  return now.minute in minSet and now.hour in hourSet and now.monthday in domSet and (now.month.ord + 1) in monSet and dowCron in dowSet

proc showHelp() =
  echo """
Task Scheduler - Schedule and run tasks

Usage:
  auto-scheduler <subcommand> [options]

Subcommands:
  add --name <name> --command <cmd> --schedule <sched> [--deps <ids>]
    Add a new task.
    <sched>: cron:<cron> | onetime:<yyyy-MM-dd HH:mm:ss> | recurring:<seconds>
    <ids>: comma-separated task ids

  list
    List all tasks.

  remove --id <id>
    Remove a task by id.

  run
    Start the scheduler to run tasks.

  -h, --help
    Show this help.

Examples:
  auto-scheduler add --name "hello" --command "echo hello" --schedule "recurring:60"
  auto-scheduler list
  auto-scheduler run
  """

proc main() =
  var args: seq[string]
  var name, command, schedule, deps, id: string
  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdArgument: args.add val
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "name": name = val
      of "command": command = val
      of "schedule": schedule = val
      of "deps": deps = val
      of "id": id = val
      else: discard

  if args.len == 0:
    showHelp()
    quit(1)

  let subcmd = args[0]

  try:
    case subcmd
    of "add":
      if name == "" or command == "" or schedule == "":
        echo "Error: name, command, and schedule are required"
        quit(1)
      let sched = parseScheduleStr(schedule)
      let depList = if deps != "": deps.split(',') else @[]
      var tasks = loadTasks()
      let task = Task(
        id: generateId(),
        name: name,
        command: command,
        schedule: sched,
        dependencies: depList,
        lastRunStr: "",
        status: tsPending,
        log: ""
      )
      tasks.add task
      saveTasks(tasks)
      echo green & "Task added: " & task.id & reset

    of "list":
      let tasks = loadTasks()
      if tasks.len == 0:
        echo "No tasks"
      else:
        for t in tasks:
          echo fmt"ID: {t.id}, Name: {t.name}, Status: {t.status}, Last Run: {t.lastRunStr}"

    of "remove":
      if id == "":
        echo "Error: id is required"
        quit(1)
      var tasks = loadTasks()
      tasks = tasks.filterIt(it.id != id)
      saveTasks(tasks)
      echo green & "Task removed" & reset

    of "run":
      var tasks = loadTasks()
      echo "Starting scheduler..."
      while true:
        let now = now()
        let nowStr = now.format("yyyy-MM-dd HH:mm:ss")
        for i in 0..<tasks.len:
          if tasks[i].status == tsRunning: continue
          var due = false
          case tasks[i].schedule.kind
          of stCron:
            due = isCronMatch(tasks[i].schedule.cronStr, now)
          of stOneTime:
            if tasks[i].lastRunStr == "":
              let runAt = parse(tasks[i].schedule.runAtStr, "yyyy-MM-dd HH:mm:ss")
              due = now >= runAt
          of stRecurring:
            if tasks[i].lastRunStr != "":
              let last = parse(tasks[i].lastRunStr, "yyyy-MM-dd HH:mm:ss")
              due = (now - last).inSeconds >= tasks[i].schedule.intervalSeconds
            else:
              due = true
          if due:
            var depsOk = true
            for dep in tasks[i].dependencies:
              let depTask = tasks.findIt(it.id == dep)
              if depTask.status != tsSuccess:
                depsOk = false
                break
            if depsOk:
              tasks[i].status = tsRunning
              saveTasks(tasks)
              let (output, exitCode) = execCmdEx(tasks[i].command)
              tasks[i].lastRunStr = nowStr
              tasks[i].status = if exitCode == 0: tsSuccess else: tsFailed
              tasks[i].log = output
              let color = if exitCode == 0: green else: red
              echo color & fmt"Task {tasks[i].name} ({tasks[i].id}) ran: {tasks[i].status}" & reset
              if output.len > 0:
                echo "Log: " & output
              saveTasks(tasks)
        sleep(1000)
    else:
      echo "Unknown subcommand"
      showHelp()
      quit(1)
  except Exception as e:
    echo red & "Error: " & e.msg & reset
    quit(1)

when isMainModule:
  main()
```