---
name: squash-prep
description: "Reorders a branch's [squash #N] commits next to their targets, checks that the code did not change, and rehearses the final squash without moving the branch. Use when work made of [squash #N] commits is done and tests pass, or when asked to prep the squash."
---

## Convention

On a branch that already has commits, make one commit per requested change.
Prefix its subject with `[squash #N]`, where N is the branch commit it belongs
to. N counts only commits without the prefix, from 1 at the oldest commit after
the base. A change that belongs to no commit gets no prefix and takes the next
N. `~/.claude/scripts/squash-prep list` shows the numbers.

The base is the merge base of HEAD and `origin/main` (or origin's default
branch). If main moved since the branch started, the base is that merge base,
so the squash does not also rebase.

## Procedure

`squash-prep` is `~/.claude/scripts/squash-prep`. Run it from the repository
root. Do not squash or push.

1. Run the project tests. They must pass.
2. Run `squash-prep list`. Check that each squash commit sits under the right
   target.
3. Run `squash-prep reorder`. It prints the old HEAD and moves each squash
   commit right after its target, in the order written.
   - Exit 2: a conflict. Resolve it so that each commit holds its own change
     and the last commit matches the old HEAD. Then `git add` the files and run
     `squash-prep continue`. Repeat until it exits 0 or 3. Never abort: the
     user must get no conflicts when they squash.
   - Exit 3: `git diff <old HEAD>` is not empty. Read the diff and explain each
     difference to the user.
4. Run the project tests again.
5. Run `squash-prep rehearse`. It squashes a detached copy with
   `git rebase --no-update-refs` (`rebase.updateRefs` would otherwise move the
   real branch), checks that the tree matches the branch, and returns to the
   branch. If it fails, fix the cause and go back to step 3.

## Report

Leave the squash commits separate so the user can review them. End with the
commit list (oldest first) and the two command lines that `rehearse` prints,
copied as they are.
