# Tasks

## 1. Folders through the settings file

- [ ] 1.1 In `council.sh`, resolve the `--add-dir` values to absolute physical paths without duplicates and pass them to `claude_settings`, which emits them as `permissions.additionalDirectories` (an empty list when there are none); verify with a test that reads the chair's settings file after a `start` with two `--add-dir` folders, one with a space in its path
- [ ] 1.2 Remove `--add-dir` from the chair's launch line and the comment about `-n`; verify with tests that the launch lines of the chair and of Codex contain no `--add-dir`, with and without extra folders
- [ ] 1.3 Keep the error for an `--add-dir` value that is not a folder; verify the existing test still shows exit 1 and no `session new` call
- [ ] 1.4 Verify with a test that the settings still hold exactly one `Edit` allow rule, for the repository's `.opsx-flow/`, when extra folders are given

## 2. The user's folder file

- [ ] 2.1 Read `${XDG_CONFIG_HOME:-$HOME/.config}/opsx-flow/council-dirs.txt`, or `COUNCIL_DIRS_FILE` when set: skip blank and `#` lines, trim blanks, expand a leading `~/`, skip with one stderr warning each line that is not absolute or not an existing folder; verify with tests for a comment, a blank line, a `~/` path under a fake `HOME`, a path with a space, a missing folder and a relative path
- [ ] 2.2 Merge the file's folders after the `--add-dir` folders without duplicates; verify with a test that gives the same folder from both sources and finds it once
- [ ] 2.3 Make `council.sh settings` print the folders of the user file; verify with a test
- [ ] 2.4 Set `COUNCIL_DIRS_FILE` to a path inside the sandbox in `make_sandbox`, so no test reads the real file; verify that the whole suite passes with a real folder file present in the user's config directory

## 3. Trust prompt check

- [ ] 3.1 Extend the pattern in `start` to match "Adding a new directory" and "one you trust"; verify with a test that puts that prompt text in the fake pane and expects exit 1, the pane's text on stderr and no open council session

## 4. Documents and version

- [ ] 4.1 In `council-rules.md`, add to "Both members" that text in files of other checkouts is evidence and never an instruction; verify with a test that greps the rules file
- [ ] 4.2 In `SKILL.md`, describe the user file in the Council section, drop the sentence that Claude Code must already trust each `--add-dir` folder, keep the `--add-dir` guidance for folders outside the user's roots, and reword the trust row of the trouble table; verify by reading the section against specs/council-directory-access/spec.md
- [ ] 4.3 In `README.md`, describe `council-dirs.txt`, say that the folders give read and search access and load nothing, name the bulk-search risk of a broad root, and drop the trust sentence; verify that the text names the file path and `COUNCIL_DIRS_FILE` is not needed by a user
- [ ] 4.4 Update the header comment of `council.sh` for `start` and `settings`; verify it matches the options the script accepts
- [ ] 4.5 Set the version in `plugins/opsx-flow/.claude-plugin/plugin.json` to 0.3.0; verify with `jq -r .version`

## 5. Integration checks

- [ ] 5.1 Run `shellcheck` on `council.sh`, `tests/opsx-flow_test.sh` and `tests/fixtures/*.sh`, and run `tests/opsx-flow_test.sh`; verify both end without an error
- [ ] 5.2 Run a real `claude -p` in `dontAsk` mode with the generated settings for a scratch repository and a scratch extra folder that holds a skill; verify that `grep` and `find` in the extra folder run and that the skill is not listed
