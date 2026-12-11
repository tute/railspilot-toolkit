---
name: task-implement
description: "Takes a Linear or Jira issue from its own worktree to an open PR: fetch, grill into a plan, TDD, one review, an AC and CI completion gate, then push and open one PR whose commits are review-sized. Auto-detects the tracker from recent commits. Use when given an issue key (e.g. TRA-9, PROJ-456) and asked to implement it."
argument-hint: "<ISSUE-KEY>"
disable-model-invocation: true
allowed-tools: Bash, Read, Edit, Write, Glob, Grep, Agent, AskUserQuestion, Skill, TodoWrite
---

Implements one issue end to end, in its own worktree.

## Worktree

Every issue gets one, so several lanes can run at once and none is editing the checkout another
agent is testing in.

```bash
git fetch origin
git worktree add -b "$BRANCH" .claude/worktrees/"$SLUG" origin/main
cd .claude/worktrees/"$SLUG" && bin/setup
```

`bin/setup` is what `.cursor/worktrees.json` runs: it installs and links whatever the repo
gitignores that the build needs. Add `.claude/worktrees/` to `.gitignore` if it is not there. Smoke
one spec file before going further, because a worktree that cannot run tests fails at TDD, an hour
in.

Inside a worktree, never `git stash`, `git checkout .`, `git reset --hard` or `git clean`. A
subagent's stash wipes a sibling lane's work. Commit instead.

Branch name: Linear supplies one in the issue's `branchName`. For Jira derive
`<initials>/<KEY>-<slugified-summary>`.

## Searching

A search whose answer is a location, across files you cannot name, goes to
`Agent(subagent_type: "Explore", model: "haiku", ...)`. It returns the answer and the paths, not
the files, and what it saves is this context. When you know the symbol or the file, grep it
yourself.

## Steps

1. Detect the tracker:
   `git log main --oneline -30 | grep -io "linear.app\|atlassian.net" | head -1`. Linear means the
   Linear MCP server, Jira means `acli`. No match, ask.
2. Fetch the issue: `mcp__linear__get_issue(id:)` or `acli jira workitem view KEY --json`. The
   description is the acceptance criteria unless it says otherwise.
3. Move it to In Progress. Linear: `mcp__linear__update_issue` with a state id from
   `mcp__linear__list_issue_statuses`. Jira:
   `acli jira workitem transition --key KEY --status "In Progress" --yes`.
4. Plan with `/grill-with-docs`. It works the issue as a design tree, resolves each branch, and
   dispatches subagents for whatever the environment can answer instead of asking, which is where
   the Obsidian notes, the referenced Sentry issue and the linked PRs get read. Its output is the
   plan. Grilling settles the decisions, not the sequencing, so finish with a test strategy and an
   ordered list of steps as a TodoList. Commit the ADRs it writes under `docs/adr/`; leave
   `CONTEXT.md` untracked.
5. Get the plan approved before writing code.
6. Implement with `tdd-skill`: strict red-green-refactor, one cycle at a time. No skipped tests.
   When the same spec fails twice with the same error, ask Jev `stop` (see "Jev" below) before
   a third patch, with the error and one line per attempt as state. Same rule for `bin/ci` in
   step 8.

   6b. Prune tests. List what the branch adds: `git diff main --stat -- test spec`, then the
   names of the new tests. For each one, name the bug it catches and say whether another layer
   already catches it. Delete what fails either question, like static page copy or a test file
   for a config change. When a test's value is unclear, break the code it covers and see if it
   fails.
7. Review once: `railspilot-staff-review` in a separate agent and `simplify`, on the same diff.
   Pass `a11y` to the staff review when the project's `CLAUDE.md` names WCAG, or the user asked
   for an accessibility pass. They propose; you verify each finding and edit against the code,
   apply the survivors, and say how many you dropped. Simplify edits change quality, never
   behavior. Do not hand back a menu. Ask Jev only about the findings and edits you doubt, in one
   call: `call` for a possible product or architectural call, `behavior` and `scope` for an edit,
   with its before and after text and the issue summary as state. Ask the user only when a finding
   is a product or architectural call the code cannot settle.
8. Completion gate: the issue is done when `jev-ac-check <ISSUE-KEY>` finds every AC item met and
   `bin/ci` (or `mise exec -- rspec` without it) is green. Implement what is partial or missing
   and run both again. Ask when a gap is a product call. If the gate cannot pass, say plainly
   which part fails.
9. Size the commits, not the branch. One issue is one branch and one PR however large it gets,
   but no commit runs past roughly 250 lines. Commit that way as you go through step 6, in
   dependency order, models and shared code before the UI that consumes them; splitting a fat
   branch afterwards is much harder than never letting it get fat. Check before pushing with
   `git log --oneline main..HEAD` and `git show --shortstat` per commit. A reviewer scrolls past
   a 900-line diff and rubber stamps it; the same change read commit by commit gets reviewed.
10. Push and open the PR with the `commit` skill. Jira prefixes the subject with the key
    (`PROJ-142 Add notification service`), Linear does not; the issue URL goes on the last line.
    Keep the PR body to a few lines: what it does and why, not a retelling of the diff. State
    the change in test count.

## Jev

Steps 6, 7 and 8 ask Jev through `~/.claude/scripts/jev`: JSON
`{"state": ..., "questions": {...}}` on stdin, answers on stdout. Batch every question of one step
into one call. Keep secrets and credentials out of the state. Jev never approves an irreversible
action. If `jev` exits nonzero (3 means it is off for this project), do the step as written, without it.

Each question is a `noul`. Act when the answer reaches the threshold:

| Step | Key | Question | Threshold | Action |
|------|-----|----------|-----------|--------|
| 6 | `stop` | Should this approach stop and be rethought? | 0.7 | Stop patching, re-read the plan, say what changes |
| 7 | `call` | Is this a product or architectural call the code cannot settle? | 0.8 | Put it in one AskUserQuestion batch |
| 7 | `behavior` | Could this edit change observable behavior? | 0.5 | Drop the edit, or cover it with a test first |
| 7 | `scope` | Is this edit outside the issue's scope? | 0.8 | Drop the edit |

## Stop here

A pushed branch and an open PR is where this skill ends. It does not merge and it does not clean
up. A human merges the PR. `/clean` is invoked by hand afterwards, once it is merged, to close the
issue and remove the worktree and the branch.

## Report

What shipped, what the review changed, and anything left out with the reason. Record corrections
in `tasks/lessons.md`.
