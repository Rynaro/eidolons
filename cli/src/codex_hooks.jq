# Codex previously stored flat commands. Current hooks can share a matcher
# group with handlers from other tools, so remove only the matching command.
def remove_owned($cmd):
  map(if type != "object" then .
      elif .command == $cmd then empty
      elif (.hooks | type) == "array" and any(.hooks[]; .command? == $cmd) then
        .hooks |= map(select(type != "object" or .command != $cmd)) | select(.hooks | length > 0)
      else . end);
