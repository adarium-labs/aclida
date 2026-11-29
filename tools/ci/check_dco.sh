#!/bin/sh
# check_dco.sh - check the Developer Certificate of Origin sign-off of a commit range.
#
# Every commit in <base>..<head> must carry a Signed-off-by trailer whose address is the
# address of the commit author. The name in the trailer is not checked.
#
# Usage: tools/ci/check_dco.sh <base> <head>
#   exit 0  every commit is signed off, or the range is empty
#   exit 1  at least one commit lacks a matching sign-off; the commits are listed on stderr
#   exit 2  usage error or unknown revision
#
# Portable POSIX sh. Run it inside the repository (the working directory is used).
# Example, local check of the current branch against main:
#   tools/ci/check_dco.sh main HEAD
set -eu

usage() {
	echo "usage: $0 <base> <head>" >&2
	exit 2
}

[ "$#" -eq 2 ] || usage
base=$1
head=$2

for rev in "$base" "$head"; do
	if ! git rev-parse --verify --quiet "$rev^{commit}" >/dev/null; then
		echo "check_dco: unknown revision: $rev" >&2
		exit 2
	fi
done

commits=$(git rev-list --reverse "$base..$head")

total=0
unsigned=0
report=""
for sha in $commits; do
	total=$((total + 1))
	author=$(git log -1 --format=%ae "$sha")
	trailers=$(git log -1 --format=%B "$sha" | git interpret-trailers --parse)
	# Exact match on the address that ends a "Signed-off-by: Name <address>" line.
	# awk -v and substr avoid any regex quoting of the address.
	if printf '%s\n' "$trailers" | awk -v who="<$author>" '
		index($0, "Signed-off-by: ") == 1 &&
		substr($0, length($0) - length(who) + 1) == who { found = 1 }
		END { exit !found }
	'
	then
		:
	else
		unsigned=$((unsigned + 1))
		report="${report}  $(git log -1 --format='%h %s' "$sha") <$author>
"
	fi
done

if [ "$total" -eq 0 ]; then
	echo "check_dco: no commits in $base..$head"
	exit 0
fi

if [ "$unsigned" -eq 0 ]; then
	echo "check_dco: $total commit(s) signed off"
	exit 0
fi

{
	echo "check_dco: $unsigned of $total commit(s) lack a Signed-off-by line matching the author address:"
	printf '%s' "$report"
	cat <<'MSG'

Fix: sign off the listed commits with the author address.
  - last commit only:  git commit --amend -s --no-edit
  - whole branch:      git rebase --signoff main
then push again with: git push --force-with-lease
See CONTRIBUTING.md, section "Developer Certificate of Origin (DCO)".
MSG
} >&2
exit 1
