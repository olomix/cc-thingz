# Tasks

## 1. The greeting

- [ ] 1.1 In `main` of `bin/greet.sh`, select the format string of the stdout `printf` with a `case` on `CONFIG_language` (`en` and unset: English, `es`: Spanish, other: message on stderr and exit 2). Verify: new cases in `tests/greet_test.sh` for `es`, for no key and for `fr` pass.
- [ ] 1.2 In `main`, select the format string of the log `printf` with the same `case`. Verify: a new case in `tests/greet_test.sh` checks the Spanish log line.
- [ ] 1.3 Document the `language` key in `README.md`. Verify: the README names `en`, `es` and the error for another value.
