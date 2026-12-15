#!/bin/sh
# SPDX-License-Identifier: MIT
# Consistency check of this repository; run from the repository root before a push.
# Our patches must name the project identity (From: or a DEP-3 Author:) and carry exactly one
# Assisted-by trailer (cover letters excepted). Third-party patches (patches/pr4/ and third-party/
# directories, kept as their authors wrote them) skip the identity and e-mail checks; a port of
# someone else's patch keeps its author but needs a "[D.R.racer: ...]" note and the trailer. Every source file needs an SPDX line; no Co-Authored-By lines,
# placeholders, local paths, private hosts or addresses. This checks headers, it does not prove
# that a file is free of private details.
set -u
ID='"D.R.racer" <drracer@seznam.cz>'
ASSIST='Assisted-by: Claude:claude-opus-5-5'
bad=0
for f in $(git ls-files '*.patch' '*.diff' ':!kernel/*/patches/pr4/*' ':!*/third-party/*'); do
	ids=$(grep -E '^(From|Author): ' "$f")
	if grep -q '^\[D\.R\.racer: ' "$f"; then
		:
	elif [ -z "$ids" ]; then
		echo "$f: no From:/Author: line"; bad=1
	elif echo "$ids" | sed -E 's/^(From|Author): //' | grep -vqxF -e "$ID" -e 'D.R.racer <drracer@seznam.cz>'; then
		echo "$f: unexpected author"; bad=1
	fi
	if grep -Eq '^Subject: \[(RFC )?PATCH[^]]* 0+/[0-9]+\]' "$f"; then
		continue
	fi
	n=$(grep -cxF "$ASSIST" "$f")
	[ "$n" -eq 1 ] || { echo "$f: $n Assisted-by trailers"; bad=1; }
done
for f in $(git ls-files '*.c' '*.h' '*.dts' '*.dtsi' '*.sh' '*.conf' '*Makefile'); do
	head -3 "$f" | grep -q 'SPDX-License-Identifier:' || { echo "$f: no SPDX line"; bad=1; }
done
if git grep -nIE 'Co-Authored-By|Assisted-by: LLM|PENDING|omisak|192\.168\.|10\.[0-9]+\.[0-9]+\.[0-9]+|(^|[[:space:](])/(home|media|mnt)/' -- . ':!tools/check-public.sh' ':!kernel/*/patches/pr4/*'; then
	bad=1
fi
if git grep -IhoE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[a-z]{2,}' -- . ':!kernel/*/patches/pr4/*' ':!*/third-party/*' | grep -vx 'drracer@seznam.cz' | grep .; then
	echo "unexpected e-mail address"; bad=1
fi
[ "$bad" -eq 0 ] && echo "check-public: OK"
exit "$bad"
