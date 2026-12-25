# Tasks

## 1. Permission rules

- [x] 1.1 Add the new commands to the fixtures first: `git merge-base A B`, `git merge-base --is-ancestor A B` and `git rev-parse HEAD` to `council-commands-allowed.txt` and to `council-commands-optin-allowed.txt`; `git merge`, `git merge main`, `git merge --abort`, `git -C other merge-base A B` and every helper that the spec names to `council-commands-denied.txt` and `council-commands-refused.txt`, and `git rev-parse --output-object-format=storage HEAD` to the last two; verify, before the change of 1.2, with the verdict of each new line taken on its own (the suite stops at its first mismatch): with the shipped rules only the two `merge-base` lines and the `rev-parse HEAD` line of the allowed file are wrong, and with the user's `Bash(git *)` only the two `merge-base` lines of the opt-in file are wrong
- [x] 1.2 In `claude_settings` of `council.sh`, replace `Bash(git merge*)` with `Bash(git merge *)` and one deny rule for each helper of design D1, and add allow rules `Bash(git merge-base *)` and `Bash(git rev-parse *)`; verify that the tests of 1.1 pass
- [x] 1.3 In `README.md`, correct the item that names `git rev-parse` as refused in an added repository, and keep the item about programs that a repository's configuration can run true for the subcommands it counts; verify by reading both items against the allow list
- [x] 1.4 Set the version in `plugins/opsx-flow/.claude-plugin/plugin.json` to 0.5.1; verify with `jq -r .version`

## 2. Members' rules

- [x] 2.1 In `council-rules.md`, in the item about how the chair writes its commands, add the rule of the spec requirement "The chair runs one command in each call" with its reason, and make the existing sentence about `cd <folder> && git log` agree with it; verify with a test in `test_skill` that greps the rules file for the rule

- [x] 2.2 In the Report section of `SKILL.md`, add the rule of the spec requirement "The report suggests only rule lines that work", and make the README sentence about the report agree; verify with a test in `test_skill` that greps the skill for the comparison

## 3. Integration checks

- [x] 3.1 Run `shellcheck` on `council.sh` and `tests/opsx-flow_test.sh`, and run `tests/opsx-flow_test.sh` also as `PATH=/bin:$PATH tests/opsx-flow_test.sh` on macOS (Bash 3.2); verify that all end without an error
- [x] 3.2 Run a real `claude -p` in `dontAsk` mode in a scratch repository with the settings that `council.sh settings` prints, in two parts. Allow rules: with no list of the user and a scratch extra folder from `COUNCIL_DIRS_FILE`, after a `cd` into a repository in that folder, `git merge-base HEAD HEAD~1` and `git rev-parse HEAD` run, and `git ls-files` is refused as the control. Deny rules: with a scratch `COUNCIL_ALLOW_FILE` that holds `Bash(git *)`, bare `git merge`, `git merge HEAD~1`, `git merge-file a b c` and `git merge-tree HEAD HEAD~1` are refused, and `git ls-files` in the extra repository runs as the control. Record both results in the Context of design.md
