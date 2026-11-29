#!/usr/bin/env bash
# The elevated shell behind `admin` (aliases.zsh). sudo starts it with a fresh Windows
# environment, so rebuild the Git Bash PATH the way a Git Bash login does, then hand off
# to zsh. With arguments, zsh runs them as one command line and exits.
source /etc/profile
if (( $# )); then exec zsh -i -c "$*"; else exec zsh -i; fi
