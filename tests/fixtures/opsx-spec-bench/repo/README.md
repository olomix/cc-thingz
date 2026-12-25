# greet

A small command that prints a greeting.

```
bin/greet.sh [--log FILE] [CONFIG]
```

`CONFIG` is a file with `name=VALUE` on one line. Without it the name is
`world`. With `--log FILE` the greeting is also appended to `FILE`, with a
date in front.

The script runs under Bash 3.2, the version macOS ships, so it uses no
associative arrays and no `mapfile`.

Run the tests with `tests/greet_test.sh`.
