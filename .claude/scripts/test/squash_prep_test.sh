#!/usr/bin/env bash
set -u

SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/squash-prep"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
failures=0

check() {
  if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got [$2], want [$3]"; failures=$((failures + 1)); fi
}

repo=""
new_repo() {
  repo="$WORK/$1"
  git init -q -b main "$repo"
  commit base.txt base "Base"
  git -C "$repo" update-ref refs/remotes/origin/main HEAD
  git -C "$repo" checkout -q -b feature
}

commit() {
  printf '%s\n' "$2" > "$repo/$1"
  git -C "$repo" add "$1"
  git -C "$repo" commit -q -m "$3"
}

sp() { (cd "$repo" && "$SCRIPT" "$@"); }

subjects() { git -C "$repo" log --reverse --format=%s "${1:-origin/main}..HEAD" | paste -sd '|' -; }

squash_command() { sp rehearse | sed -n 's/^  \(GIT_SEQUENCE_EDITOR=.*\)$/\1/p'; }

new_repo numbering
commit a.txt a1 "Add a"
commit b.txt b1 "Add b"
commit a.txt a2 "[squash #1] Fix a"
commit c.txt c1 "Add c"
commit b.txt b2 "[squash #2] Fix b"
check "list numbers only unprefixed commits" "$(sp list | sed 's/ [0-9a-f]\{7\} / /')" "base: origin/main
   1 Add a
     [squash #1] Fix a
   2 Add b
     [squash #2] Fix b
   3 Add c"

new_repo reorder
commit a.txt a1 "Add a"
commit b.txt b1 "Add b"
commit a.txt a2 "[squash #1] Fix a"
commit c.txt c1 "Add c"
commit b.txt b2 "[squash #2] Fix b"
commit a.txt a3 "[squash #1] Fix a again"
old=$(git -C "$repo" rev-parse HEAD)
sp reorder > "$WORK/out" 2>&1
check "reorder exits 0" "$?" 0
check "reorder places squash commits after targets in written order" "$(subjects)" \
  "Add a|[squash #1] Fix a|[squash #1] Fix a again|Add b|[squash #2] Fix b|Add c"
check "reorder prints old HEAD" "$(grep -c "old HEAD: $old" "$WORK/out")" 1
check "reorder keeps the tree" "$(git -C "$repo" diff "$old" | wc -l | tr -d ' ')" 0

git -C "$repo" config rebase.updateRefs true
tip=$(git -C "$repo" rev-parse HEAD)
sp rehearse > "$WORK/out"
check "rehearse exits 0" "$?" 0
check "rehearse leaves the branch unmoved" "$(git -C "$repo" rev-parse feature)" "$tip"
check "rehearse returns to the branch" "$(git -C "$repo" symbolic-ref --short HEAD)" feature
check "rehearse lists commits" "$(grep -c '\[squash #1\] Fix a again' "$WORK/out")" 1
check "rehearse prints push" "$(grep -c '^  git push --force-with-lease$' "$WORK/out")" 1

cmd=$(squash_command)
for shell in bash sh zsh; do
  command -v "$shell" > /dev/null || continue
  git -C "$repo" checkout -q -B "squash-$shell" "$tip"
  (cd "$repo" && "$shell" -c "$cmd") > /dev/null 2>&1
  check "$shell: squash command keeps unprefixed commits" "$(subjects)" "Add a|Add b|Add c"
  check "$shell: squash command keeps the tree" "$(git -C "$repo" rev-parse 'HEAD^{tree}')" "$(git -C "$repo" rev-parse "$tip^{tree}")"
done
git -C "$repo" checkout -q feature

new_repo conflict
commit f.txt one "Add one"
commit f.txt "one
two" "Add two"
commit f.txt "ONE
two" "[squash #1] Capitalize one"
old=$(git -C "$repo" rev-parse HEAD)
sp reorder > "$WORK/out" 2>&1
check "conflict exits 2" "$?" 2
check "conflict says what to run" "$(grep -c 'squash-prep continue' "$WORK/out")" 1
printf 'ONE\n' > "$repo/f.txt"; git -C "$repo" add f.txt
sp continue > "$WORK/out" 2>&1
check "second conflict exits 2" "$?" 2
printf 'ONE\ntwo\n' > "$repo/f.txt"; git -C "$repo" add f.txt
sp continue > "$WORK/out" 2>&1
check "continue exits 0" "$?" 0
check "continue checks diff against old HEAD" "$(grep -c "git diff $old is empty" "$WORK/out")" 1
check "continue finishes the order" "$(subjects)" "Add one|[squash #1] Capitalize one|Add two"
sp rehearse > /dev/null
check "rehearse after conflicts exits 0" "$?" 0

new_repo drift
commit f.txt one "Add one"
commit f.txt "one
two" "Add two"
commit f.txt "ONE
two" "[squash #1] Capitalize one"
sp reorder > /dev/null 2>&1
printf 'ONE\n' > "$repo/f.txt"; git -C "$repo" add f.txt
sp continue > /dev/null 2>&1
printf 'ONE\ntwo\nthree\n' > "$repo/f.txt"; git -C "$repo" add f.txt
sp continue > "$WORK/out" 2>&1
check "different tree exits 3" "$?" 3
check "different tree names the file" "$(grep -c 'f.txt' "$WORK/out")" 1

new_repo moved
commit a.txt a1 "Add a"
commit a.txt a2 "[squash #1] Fix a"
start=$(git -C "$repo" merge-base HEAD origin/main)
git -C "$repo" checkout -q main
commit m.txt m "Main moves"
git -C "$repo" update-ref refs/remotes/origin/main HEAD
git -C "$repo" checkout -q feature
check "base is the merge base when origin/main moved" "$(sp list | head -1)" "base: $start"
cmd=$(squash_command)
check "squash command uses the merge base" "$cmd" \
  "GIT_SEQUENCE_EDITOR=\"perl -pi -e 's/^p(?:ick)? (\\S+ (?:# )?\\[squash #)/fixup \\\$1/'\" git rebase -i $start"
(cd "$repo" && bash -c "$cmd") > /dev/null 2>&1
check "squash does not rebase onto the moved main" "$(subjects "$start")" "Add a"
check "squash keeps the branch off main" "$(git -C "$repo" log --format=%s HEAD | grep -c 'Main moves')" 0

new_repo missing
commit a.txt a1 "Add a"
commit a.txt a2 "[squash #2] Fix nothing"
sp list > /dev/null 2> "$WORK/err"
check "unknown target exits 1" "$?" 1
check "unknown target names the commit" "$(grep -c 'Fix nothing' "$WORK/err")" 1

echo
[ "$failures" -eq 0 ] && echo "all passed" || { echo "$failures failed"; exit 1; }
