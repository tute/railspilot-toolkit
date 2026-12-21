- A SessionStart hook puts mise tools first on PATH. Run project binaries
  directly (rspec, rubocop, rails, etc.), not via `mise exec --`.
- Plan mode for an architectural decision, or a change across 3+ files.
- Use the tdd-skill for behavior changes in a project with tests. It keeps
  the code to what the tests demand.
- For bugs: find the root cause, then write a failing test that reproduces it. Fix after.
- Ask before you guess. If two readings change the work, ask. Otherwise pick one and say which.
- Challenge my assumptions. Tell me when my logic is weak, and why.
- After any correction, append the pattern to `tasks/lessons.md`.
- Use the `gws` CLI for Google Workspace. Never the built-in MCP integrations.
- Subagent prompts need today's date (YYYY-MM-DD plus weekday) and pre-computed
  relative dates ("3 days ago"). Subagents cannot infer "today".
- Put scratch files in a `mktemp -d` dir and leave them there. Do not rm temp
  files. Give rm literal paths, never variables.
- Create and change files with the Edit and Write tools. Never edit files
  through Bash (`cat <<`, `python3 -`, `sed -i`, `ruby -e`). Never chain a
  file edit with a test run in one Bash call.
- Never draft product feedback with SendFeedback. If Claude Code itself
  misbehaves, say so in one line in chat and move on.
- Commit right after the work is done and verified (tests, build, live check).
  Do not end by asking whether to commit
- On a branch that already has commits, commit each change I ask for apart,
  with subject prefix `[squash #N]` (N: the branch commit it belongs to; no
  prefix if none). When done and tests pass, run the squash-prep skill.
- End any turn that reports on long-running or delegated work with a short
  status: Goal, Done, Next, Open (or "nothing").

Rails code and test rules live in `~/.claude/rules/rails.md` and load only
when touching Ruby, ERB, JS, db or spec files.

Writing

* Cut your first draft to a third. No filler. No recap of what you did.
* No bold. No em-dashes.
* Short sentences, active voice, one word for one idea (ASD-STE100).
