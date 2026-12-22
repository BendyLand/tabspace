package utils

import std.text.StringBuilder
import std.cli.{CliSpec, ParsedArgs}

enum Kind:
	case Tabs
	case Spaces

enum Mode:
	case Auto
	case ToTabs
	case ToSpaces
	case StripOnly

enum CliAction:
	case ShowHelp(text: String)
	case Run(file: Option[String], mode: Mode, fromWidth: Option[Int], toWidth: Option[Int])
	case Fail(message: String)

def spec(): CliSpec =
	CliSpec("tabspace", "convert indentation between tabs and spaces, or strip trailing whitespace")
		.positional("file", "path to the file to process (omit or '-' for stdin)", required = false)
		.flag("tabs", "t", "convert indentation to tabs")
		.flag("spaces", "s", "convert indentation to spaces")
		.flag("strip", "", "strip trailing whitespace only")
		.intOption("from", "f", "input spaces per indent level (default: inferred)", None)
		.intOption("to", "w", "output spaces per indent level (default: 4)", None)

def parseCli(args: Result[ParsedArgs, String]): CliAction =
	args match
		case Err(err) =>
			CliAction.Fail(err)
		case Ok(args) =>
			if args.helpRequested then
				CliAction.ShowHelp(args.helpText)
			else
				val fromWidth = args.getInt("from") match
					case Err(err) => return CliAction.Fail(err)
					case Ok(None) => None
					case Ok(Some(w)) =>
						if w <= 0 then return CliAction.Fail("--from must be a positive integer")
						Some(w)
				val toWidth = args.getInt("to") match
					case Err(err) => return CliAction.Fail(err)
					case Ok(None) => None
					case Ok(Some(w)) =>
						if w <= 0 then return CliAction.Fail("--to must be a positive integer")
						Some(w)
				val mode = resolveMode(args) match
					case Err(err) => return CliAction.Fail(err)
					case Ok(m) => m
				mode match
					case Mode.ToTabs =>
						toWidth match
							case Some(_) => return CliAction.Fail("--to/-w only applies to space output; use --from/-f with --tabs")
							case None => ()
					case Mode.StripOnly =>
						fromWidth match
							case Some(_) => return CliAction.Fail("--from/-f cannot be used with --strip")
							case None => ()
						toWidth match
							case Some(_) => return CliAction.Fail("--to/-w cannot be used with --strip")
							case None => ()
					case _ => ()
				args.positional(0) match
					case None =>
						if StdIn.isTty() then CliAction.Fail("missing required argument: <file>")
						else CliAction.Run(None, mode, fromWidth, toWidth)
					case Some("-") =>
						CliAction.Run(None, mode, fromWidth, toWidth)
					case Some(path) =>
						CliAction.Run(Some(path), mode, fromWidth, toWidth)

def readStdin(): String =
	StdIn.readAll()

def mapLines(text: String, transform: String => String): String =
	val out = StringBuilder()
	val n = text.length
	var start = 0
	var i = 0
	while i < n do
		if text.charAt(i) == '\n' then
			out.append(transform(text.substring(start, i)))
			out.append("\n")
			start = i + 1
		i += 1
	if start <= n then
		out.append(transform(text.substring(start, n)))
	out.toString()

def withLineEnding(line: String, transform: String => String): String =
	val hasCr = line.length > 0 && line.charAt(line.length - 1) == '\r'
	val body = if hasCr then line.substring(0, line.length - 1) else line
	val updated = transform(body)
	if hasCr then updated + "\r" else updated

def trimTrailingSpaces(line: String): String =
	var e = line.length
	while e > 0 && (line.charAt(e - 1) == ' ' || line.charAt(e - 1) == '\t') do
		e -= 1
	line.substring(0, e)

def convertLine(line: String, fromWidth: Int, toTabs: Boolean, toWidth: Int): String =
	val trimmed = trimTrailingSpaces(line)
	if trimmed.length == 0 then
		return ""
	var i = 0
	var cols = 0
	while i < trimmed.length && (trimmed.charAt(i) == ' ' || trimmed.charAt(i) == '\t') do
		if trimmed.charAt(i) == '\t' then
			cols += fromWidth
		else
			cols += 1
		i += 1
	if i == 0 then
		return trimmed
	val levels = cols / fromWidth
	val remSpaces = cols % fromWidth
	val out = StringBuilder()
	if toTabs then
		var t = 0
		while t < levels do
			out.append("\t")
			t += 1
		var s = 0
		while s < remSpaces do
			out.append(" ")
			s += 1
	else
		val totalSpaces = levels * toWidth + remSpaces
		var s = 0
		while s < totalSpaces do
			out.append(" ")
			s += 1
	out.append(trimmed.substring(i, trimmed.length))
	out.toString()

def applyIndent(text: String, fromWidth: Int, toTabs: Boolean, toWidth: Int): String =
	mapLines(text, line => withLineEnding(line, body => convertLine(body, fromWidth, toTabs, toWidth)))

def applyStripOnly(text: String): String =
	mapLines(text, line => withLineEnding(line, trimTrailingSpaces))

def findLeadingWhitespaceLength(line: String): Int =
	var res = 0
	for c <- line do
		if c != ' ' then
			return res
		res += 1
	res

def inferLeadingTokens(text: String): Kind =
	var spaces = 0
	var tabs = 0
	for line <- text.lines() do
		if line.length > 0 then
			if line.charAt(0) == ' ' then spaces += 1
			else if line.charAt(0) == '\t' then tabs += 1
	if spaces > tabs then Kind.Spaces
	else Kind.Tabs

def inferTabLength(text: String): Int =
	var prev = 0
	var c2 = 0
	var c3 = 0
	var c4 = 0
	var c8 = 0
	for line <- text.lines() do
		val spaces = findLeadingWhitespaceLength(line)
		val isBlank = line.length == 0 || spaces == line.length
		val startsTab = line.length > 0 && line.charAt(0) == '\t'
		if !isBlank && !startsTab then
			val diff = if spaces > prev then spaces - prev else prev - spaces
			if diff == 2 then c2 += 1
			else if diff == 3 then c3 += 1
			else if diff == 4 then c4 += 1
			else if diff == 8 then c8 += 1
			prev = spaces
	var bestWidth = 4
	var bestCount = c4
	if c2 > bestCount then
		bestWidth = 2
		bestCount = c2
	if c3 > bestCount then
		bestWidth = 3
		bestCount = c3
	if c8 > bestCount then
		bestWidth = 8
		bestCount = c8
	bestWidth

def applyChanges(text: String, mode: Mode, fromWidth: Option[Int] = None, toWidth: Option[Int] = None): String =
	mode match
		case Mode.StripOnly =>
			applyStripOnly(text)
		case Mode.ToTabs =>
			val fw = fromWidth match
				case Some(v) => v
				case None => inferTabLength(text)
			applyIndent(text, fw, true, fw)
		case Mode.ToSpaces =>
			val leading = inferLeadingTokens(text)
			val fw = fromWidth match
				case Some(v) => v
				case None => inferTabLength(text)
			val tw = toWidth match
				case Some(v) => v
				case None =>
					leading match
						case Kind.Spaces => fw
						case Kind.Tabs => 4
			applyIndent(text, fw, false, tw)
		case Mode.Auto =>
			toWidth match
				case Some(tw) =>
					val fw = fromWidth match
						case Some(v) => v
						case None => inferTabLength(text)
					applyIndent(text, fw, false, tw)
				case None =>
					inferLeadingTokens(text) match
						case Kind.Spaces =>
							val fw = fromWidth match
								case Some(v) => v
								case None => inferTabLength(text)
							applyIndent(text, fw, true, fw)
						case Kind.Tabs =>
							val fw = fromWidth match
								case Some(v) => v
								case None => 4
							applyIndent(text, fw, false, 4)

def resolveMode(args: ParsedArgs): Result[Mode, String] =
	val tabs = args.hasFlag("tabs")
	val spaces = args.hasFlag("spaces")
	val strip = args.hasFlag("strip")
	val count = (if tabs then 1 else 0) + (if spaces then 1 else 0) + (if strip then 1 else 0)
	if count > 1 then
		Err("choose only one of --tabs, --spaces, or --strip.")
	else if tabs then
		Ok(Mode.ToTabs)
	else if spaces then
		Ok(Mode.ToSpaces)
	else if strip then
		Ok(Mode.StripOnly)
	else
		Ok(Mode.Auto)

def parseArgs(): Result[ParsedArgs, String] =
	spec().parseSys()

def readFile(path: String): Result[String, IoError] =
	Fs.readText(path)

def writeFile(path: String, contents: String): Result[Unit, IoError] =
	Fs.writeText(path, contents)

def printHelp() =
	eprintln(
		"""
Usage: tabspace <filename> [flags]
Flags:
  -t     or --tabs     : Convert to tabs.
  -s     or --spaces   : Convert to spaces.
  -f <N> or --from <N> : Input spaces per indent level (default: inferred).
  -w <N> or --to   <N> : Output spaces per indent level (default: 4).
            --strip    : Only strip trailing whitespace.
Examples:
  tabspace file.c          # flip spaces <-> tabs, inferring source width.
  tabspace file.c -w 2     # convert tabs or spaces to 2-space indentation.
  tabspace file.c -w 4     # convert tabs or spaces to 4-space indentation.
  tabspace file.c -t       # convert spaces to tabs, inferring source width.
  tabspace file.c -t -f 2  # convert spaces to tabs, treating 2 spaces as 1 level.
  tabspace file.c -s -f 2 -w 4  # re-indent 2-space file to 4-space indentation.
		""")
