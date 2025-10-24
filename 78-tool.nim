# Color Generator
# Generate color palettes and schemes
#
# Usage:
#   nim c -d:release gen-color.nim
#   ./gen-color [options]

import parseopt, os, strutils, strformat, random

proc showHelp() =
  echo """
Color Generator - Generate color palettes and schemes

Usage:
  gen-color [options] [args]

Options:
  -h, --help                Show this help
  -r, --random <num>        Generate <num> random colors
  -m, --harmony <type>      Generate harmony: comp/complementary, triad/triadic, analog/analogous
                             Requires base color as argument
  -g, --gradient <steps>    Generate gradient with <steps>
                             Requires two colors as arguments
  -e, --export <file>       Export palette to <file>
  -p, --preview             Preview palette in terminal

Examples:
  gen-color --help
  gen-color --random 5
  gen-color --harmony comp #ff0000
  gen-color --gradient 10 #ff0000 #0000ff
  gen-color --random 3 --preview --export palette.txt
  """

proc hexToRgb(hex: string): (int, int, int) =
  try:
    if hex.len != 7 or hex[0] != '#':
      raise newException(ValueError, "Invalid hex color")
    let r = parseHexInt(hex[1..2])
    let g = parseHexInt(hex[3..4])
    let b = parseHexInt(hex[5..6])
    (r, g, b)
  except:
    raise newException(ValueError, "Invalid hex color")

proc rgbToHex(r, g, b: int): string =
  fmt"#{r:02x}{g:02x}{b:02x}"

proc rgbToHsl(r, g, b: int): (float, float, float) =
  let rf = r.float / 255.0
  let gf = g.float / 255.0
  let bf = b.float / 255.0
  let maxv = max(rf, gf, bf)
  let minv = min(rf, gf, bf)
  let delta = maxv - minv
  var h = 0.0
  if delta == 0:
    h = 0
  elif maxv == rf:
    h = ((gf - bf) / delta) mod 6
  elif maxv == gf:
    h = (bf - rf) / delta + 2
  elif maxv == bf:
    h = (rf - gf) / delta + 4
  h *= 60
  if h < 0: h += 360
  let l = (maxv + minv) / 2
  let s = if delta == 0: 0.0 else: delta / (1 - abs(2 * l - 1))
  (h, s, l)

proc hslToRgb(h, s, l: float): (int, int, int) =
  let c = (1 - abs(2 * l - 1)) * s
  let x = c * (1 - abs((h / 60) mod 2 - 1))
  let m = l - c / 2
  var rf, gf, bf = 0.0, 0.0, 0.0
  if h < 60:
    rf = c; gf = x; bf = 0
  elif h < 120:
    rf = x; gf = c; bf = 0
  elif h < 180:
    rf = 0; gf = c; bf = x
  elif h < 240:
    rf = 0; gf = x; bf = c
  elif h < 300:
    rf = x; gf = 0; bf = c
  else:
    rf = c; gf = 0; bf = x
  ((rf + m) * 255).int, ((gf + m) * 255).int, ((bf + m) * 255).int

proc randomColor(): string =
  rgbToHex(rand(255), rand(255), rand(255))

proc generateHarmony(base: string, typ: string): seq[string] =
  try:
    let (r, g, b) = hexToRgb(base)
    let (h, s, l) = rgbToHsl(r, g, b)
    case typ
    of "comp", "complementary":
      let h2 = (h + 180) mod 360
      let (r2, g2, b2) = hslToRgb(h2, s, l)
      @[base, rgbToHex(r2, g2, b2)]
    of "triad", "triadic":
      let h2 = (h + 120) mod 360
      let h3 = (h + 240) mod 360
      let (r2, g2, b2) = hslToRgb(h2, s, l)
      let (r3, g3, b3) = hslToRgb(h3, s, l)
      @[base, rgbToHex(r2, g2, b2), rgbToHex(r3, g3, b3)]
    of "analog", "analogous":
      let h2 = (h - 30 + 360) mod 360
      let h3 = (h + 30) mod 360
      let (r2, g2, b2) = hslToRgb(h2, s, l)
      let (r3, g3, b3) = hslToRgb(h3, s, l)
      @[base, rgbToHex(r2, g2, b2), rgbToHex(r3, g3, b3)]
    else:
      raise newException(ValueError, "Unknown harmony type")
  except ValueError:
    raise

proc generateGradient(col1, col2: string, steps: int): seq[string] =
  try:
    let (r1, g1, b1) = hexToRgb(col1)
    let (r2, g2, b2) = hexToRgb(col2)
    var res: seq[string]
    for i in 0..steps-1:
      let t = i.float / (steps - 1).float
      let r = (r1.float * (1 - t) + r2.float * t).int
      let g = (g1.float * (1 - t) + g2.float * t).int
      let b = (b1.float * (1 - t) + b2.float * t).int
      res.add rgbToHex(r, g, b)
    res
  except ValueError:
    raise

proc preview(colors: seq[string]) =
  for color in colors:
    try:
      let (r, g, b) = hexToRgb(color)
      echo fmt"\e[48;2;{r};{g};{b}m  \e[0m {color}"
    except ValueError:
      echo fmt"Error: Invalid color {color}"

proc exportPalette(colors: seq[string], path: string) =
  var content = ""
  for color in colors:
    content.add color & "\n"
  try:
    writeFile(path, content)
  except:
    echo fmt"Error: Cannot write to {path}"
    quit(1)

proc main() =
  randomize()
  var p = initOptParser()
  var args: seq[string]
  var randomNum = 0
  var harmonyType = ""
  var gradSteps = 0
  var exportPath = ""
  var doPreview = false
  var mode = ""

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "r", "random":
        try:
          randomNum = parseInt(val)
          mode = "random"
        except:
          echo "Error: Invalid number for random"
          quit(1)
      of "m", "harmony":
        harmonyType = val
        mode = "harmony"
      of "g", "gradient":
        try:
          gradSteps = parseInt(val)
          mode = "gradient"
        except:
          echo "Error: Invalid number for gradient steps"
          quit(1)
      of "e", "export":
        exportPath = val
      of "p", "preview":
        doPreview = true
    of cmdArgument:
      args.add(val)

  var palette: seq[string]
  try:
    case mode
    of "random":
      for _ in 1..randomNum:
        palette.add randomColor()
    of "harmony":
      if args.len == 0:
        echo "Error: Need base color for harmony"
        quit(1)
      palette = generateHarmony(args[0], harmonyType)
    of "gradient":
      if args.len < 2:
        echo "Error: Need two colors for gradient"
        quit(1)
      palette = generateGradient(args[0], args[1], gradSteps)
    else:
      showHelp()
      quit(0)
  except ValueError as e:
    echo fmt"Error: {e.msg}"
    quit(1)

  if doPreview:
    preview(palette)
  else:
    for color in palette:
      echo color

  if exportPath != "":
    exportPalette(palette, exportPath)
    echo fmt"Exported to {exportPath}"

when isMainModule:
  main()