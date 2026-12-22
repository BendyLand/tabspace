import std.os.Sys
import utils

def run(file: Option[String], mode: utils.Mode, fromWidth: Option[Int], toWidth: Option[Int]): Result[Unit, String] =
	val text = file match
		case Some(path) =>
			utils.readFile(path) match
				case Err(e) => return Err(s"failed to read '$path': $e")
				case Ok(t) => t
		case None =>
			utils.readStdin()

	val updated = utils.applyChanges(text, mode, fromWidth, toWidth)

	file match
		case Some(path) =>
			utils.writeFile(path, updated) match
				case Err(e) => Err(s"failed to write '$path': $e")
				case Ok(_) => Ok(())
		case None =>
			print(updated)
			Ok(())

@main def main() =
	utils.parseCli(utils.parseArgs()) match
		case utils.CliAction.ShowHelp(help) =>
			println(help)
		case utils.CliAction.Fail(msg) =>
			eprintln(s"Error: $msg")
			utils.printHelp()
			Sys.exit(1)
		case utils.CliAction.Run(file, mode, fromWidth, toWidth) =>
			run(file, mode, fromWidth, toWidth) match
				case Err(msg) =>
					eprintln(s"Error: $msg")
					Sys.exit(1)
				case Ok(_) => ()
