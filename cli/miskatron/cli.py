"""Register the msk subcommands and report command failures to the terminal."""

import argparse
import subprocess

import yaml

from miskatron.commands import dist, generate


def main() -> None:
	"""Parse the command line, call the selected handler, and report publishing errors with exit code 2."""

	parser = argparse.ArgumentParser(prog="msk")
	commands = parser.add_subparsers(dest="command", required=True)

	generate.configure(
		commands.add_parser(
			"generate", aliases=["build"], help="Generate reviewable story editions"
		)
	)
	dist.configure(
		commands.add_parser(
			"dist", help="Generate a library and package its site and downloads"
		)
	)

	args = parser.parse_args()

	# Each subparser attaches its own run function to the parsed arguments.
	try:
		args.run(args)
	except (
		OSError,
		ValueError,
		TypeError,
		subprocess.CalledProcessError,
		RuntimeError,
		yaml.YAMLError,
	) as error:
		parser.error(str(error))
