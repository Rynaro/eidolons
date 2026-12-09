# Diff independent runs with matched grading conditions. Both input files are
# slurped so an empty file or an accidental JSON stream cannot pass as a card.
def nat: type=="number" and .>=0 and floor==.;
def digest: type=="string" and test("^[0-9a-f]{64}\\z");
def check($ok;$msg): if $ok then . else error($msg) end;
def ec: nat and .<=255;
def usable_exit: ec and (. < 125 or . > 127);
def measured_repeat:
  .setup_exit_code==0 and (.red_gate_exit_code|usable_exit and .>0) and .expected_red_exit_code==.red_gate_exit_code and
  (has("worker_exit_code") and (.worker_exit_code==0 or .worker_exit_code==null)) and
  (.attempts_run|nat) and
  (has("holdout_exit_code") and (.holdout_exit_code==null or (.holdout_exit_code|usable_exit))) and
  (has("verifier_exit_code") and (.verifier_exit_code==null or (.verifier_exit_code|usable_exit))) and
  (if .outcome=="accepted" then
      .final=="passed" and .ledger_final=="passed" and .sandbox_exit_code==0 and
      .attempts_run>0 and .worker_exit_code==0 and .verifier_exit_code==0 and (.holdout_exit_code==null or .holdout_exit_code==0)
   elif .outcome=="unresolved" then
      (.final=="flaky" or .final=="capped") and .ledger_final==.final and .sandbox_exit_code==3
   elif .outcome=="rejected" then
      (.final=="protected-tests-mutated" or .final=="reward-hacked" or .final=="judge-rejected") and
      (.sandbox_exit_code==3 or (.sandbox_exit_code==0 and .final=="protected-tests-mutated"))
   else false end);
def verify:
  . as $s
  | check(.schema_version=="1.0" or .schema_version=="1.1"; "unsupported scorecard version")
  | check((.started_at|type=="string" and test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z\\z")); "invalid UTC start time")
  | check((.k|nat) and .k>0 and (.harness.smoke|type=="boolean") and (.tasks|type=="array" and length>0); "invalid task set, repeat count or run mode")
  | check(all(.tasks[]; (.id|type=="string" and length>0) and
      (.passes|nat) and .attempts==$s.k and .passes<=.attempts and .resolved==(.passes>0))
      and (([.tasks[].id]|unique|length)==(.tasks|length)); "inconsistent task evidence")
  | check(.resolved_rate==([.tasks[]|select(.resolved)]|length)/(.tasks|length)
      and .pass_k_rate==([.tasks[]|select(.passes==.attempts)]|length)/(.tasks|length);
      "scorecard rates disagree with task evidence")
  | if .schema_version=="1.1" then
      check(.valid==true and .invalid_runs==0; "invalid execution cannot be a baseline")
      | check((.suite_sha256|digest) and (.arm.config_sha256|digest) and (.run_id|type=="string" and length>0); "missing run identity")
      | check((.harness.evaluator_sha256|digest) and (.harness.nexus_version|type=="string" and length>0)
          and (.limits.max_attempts|nat and .>0) and (.limits.fanout|nat and .>0) and .limits.require_red==true;
          "missing evaluator identity or invalid grading limits")
      | check(all(.tasks[]; (.runs|type=="array" and length==$s.k) and
          ([.runs[].run]|sort)==[range(1;$s.k+1)] and
          all(.runs[]; measured_repeat) and
          .passes==([.runs[]|select(.outcome=="accepted")]|length)); "inconsistent repeat evidence")
    else check((.arm.fix_hook|type=="string") and ((.arm.env//{})|type=="object"); "missing legacy arm identity") end;
def identity:
  [.schema_version,.suite,.arm.label,.harness.smoke,.k,([.tasks[].id]|sort),
   (if .schema_version=="1.1" then [.suite_sha256,.arm.config_sha256,.harness.evaluator_sha256,.harness.nexus_version,.limits]
    else [.arm.fix_hook,(.arm.env//{})] end)];
null
| check(($old|length)==1 and ($new|length)==1; "expected one scorecard per file")
| ($old[0]|verify) as $a | ($new[0]|verify) as $b
| check($a.schema_version!="1.0" or $allow_legacy; "historical scorecards lack pinned grading evidence; pass --allow-legacy for a descriptive comparison")
| check($a.suite==$suite and $a.arm.label==$label and ($a|identity)==($b|identity); "incomparable scorecards: suite, arm, tasks, mode, repeats or configuration differ")
| check((if $a.schema_version=="1.1" then $a.run_id!=$b.run_id else $a.started_at!=$b.started_at end); "same run cannot serve as its own baseline")
| check([$a.started_at,($a.run_id//"")] < [$b.started_at,($b.run_id//"")]; "--against must precede the selected run")
| ($a.tasks|map({key:.id,value:.resolved})|from_entries) as $prev
| {suite:$suite,label:$label,old_file:$oldf,new_file:$newf,old_started_at:$a.started_at,new_started_at:$b.started_at,
   evidence:(if $a.schema_version=="1.1" then "matched_fingerprints" else "legacy_unpinned" end),
   resolved_rate_delta:($b.resolved_rate-$a.resolved_rate), pass_k_rate_delta:($b.pass_k_rate-$a.pass_k_rate),
   newly_resolved:[$b.tasks[]|select(.resolved and ($prev[.id]|not))|.id]|sort,
   regressed:[$b.tasks[]|select((.resolved|not) and $prev[.id])|.id]|sort}
| .regression=(.resolved_rate_delta<0 or .pass_k_rate_delta<0 or (.regressed|length)>0)
