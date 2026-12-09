"""Run the two isolated Codex sessions used by the release qualification."""

import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import shlex
import shutil
import signal
import subprocess
import time
import tomllib

from chain_release import RELEASE, assert_verified_release, pinned_worker_env


class ChainWorkerError(RuntimeError):
    """Qualification lacks completed and independently observed worker evidence."""


def _load_role(project, role, display_name, task):
    adapter = project / ".codex" / "agents" / f"{role}.toml"
    try:
        raw = adapter.read_bytes()
        settings = tomllib.loads(raw.decode("utf-8"))
    except (ValueError, OSError) as error:
        raise ChainWorkerError(f"{display_name} has no valid installed Codex adapter") from error

    instructions = settings.get("developer_instructions")
    model = settings.get("model")
    effort = settings.get("model_reasoning_effort")
    if settings.get("name") != role or not all(
        isinstance(value, str) and value.strip() for value in (instructions, model, effort)
    ):
        raise ChainWorkerError(f"{display_name} adapter lacks its identity or runtime settings")
    package = project / ".eidolons" / role
    personas = [package / "PERSONA.md", package / "agent.md"]
    persona = next((path for path in personas if path.is_file()), personas[0])
    spec = package / "SPEC.md"
    for document in (persona, spec):
        if not document.is_file() or not document.stat().st_size:
            raise ChainWorkerError(f"{display_name} has an incomplete installed role")
        if document.relative_to(project).as_posix() not in instructions:
            raise ChainWorkerError(f"{display_name} adapter omits its installed role")

    known = re.fullmatch(r"gpt-(\d+(?:\.\d+)+)-(sol|astra|luna|terra)", model)
    model_label = f"{known[2].capitalize()} {known[1]}" if known else model
    known_efforts = {"none", "minimal", "low", "medium", "high", "xhigh", "max", "ultra"}
    effort_label = effort.capitalize() if effort in known_efforts else effort
    return instructions, {
        "role": role,
        "title": f"{display_name} [{model_label} | {effort_label}] - {task}",
        "model": model,
        "reasoning_effort": effort,
        "adapter_sha256": hashlib.sha256(raw).hexdigest(),
        "persona_sha256": hashlib.sha256(persona.read_bytes()).hexdigest(),
        "spec_sha256": hashlib.sha256(spec.read_bytes()).hexdigest(),
    }


def _run(command, project, env, timeout, stdout, stderr, *, prompt=None):
    # Codex may have shell-tool subprocesses. Tear down its process group on
    # timeout or interruption before the caller verifies or cleans the fixture.
    with subprocess.Popen(
        command,
        cwd=project,
        env=env,
        stdin=subprocess.PIPE if prompt is not None else subprocess.DEVNULL,
        stdout=stdout,
        stderr=stderr,
        start_new_session=True,
    ) as child:
        try:
            result, _ = child.communicate(prompt, timeout=timeout)
        except BaseException:
            try:
                os.killpg(child.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            child.wait()
            raise
    return child.returncode, result


def _version(command, project, env, evidence, name, timeout):
    try:
        with (evidence / f"{name}-version.stderr").open("xb") as stderr:
            status, output = _run(command, project, env, timeout, subprocess.PIPE, stderr)
        version = output.decode("utf-8").strip()
    except (OSError, ValueError, subprocess.TimeoutExpired) as error:
        raise ChainWorkerError(f"Could not observe {name} version") from error
    if status or not version or len(version.splitlines()) != 1:
        raise ChainWorkerError(f"Could not observe {name} version")
    return version


def _read_receipt(path, last_message, role, probe, expected_lines):
    try:
        with path.open("rb") as stream:
            events = [json.loads(line) for line in stream if line.strip()]
        message = last_message.read_bytes()
    except (OSError, ValueError) as error:
        raise ChainWorkerError(f"{role} has no valid Codex completion receipt") from error
    if any(not isinstance(event, dict) for event in events):
        raise ChainWorkerError(f"{role} returned malformed Codex events")
    states = [
        event.get("type") for event in events
        if str(event.get("type")).startswith(("thread.", "turn.")) or event.get("type") == "error"
    ]
    if states != ["thread.started", "turn.started", "turn.completed"]:
        raise ChainWorkerError(f"{role} did not complete exactly one fresh Codex turn")
    opened = next(event for event in events if event.get("type") == "thread.started")
    thread_id = opened.get("thread_id")
    if not isinstance(thread_id, str) or not thread_id:
        raise ChainWorkerError(f"{role} has no Codex thread ID")

    completed = [event.get("item") for event in events if event.get("type") == "item.completed"]
    if any(not isinstance(item, dict) for item in completed):
        raise ChainWorkerError(f"{role} returned malformed completed items")
    disallowed = {"collab_tool_call", "mcp_tool_call", "web_search"}
    if any(item.get("type") in disallowed for item in completed):
        raise ChainWorkerError(f"{role} attempted to use a disabled tool")
    if any(str(item.get("message", "")).startswith("model rerouted:") for item in completed):
        raise ChainWorkerError(f"{role} did not run its configured model")

    messages = [item.get("text") for item in completed if item.get("type") == "agent_message"]
    if not message.strip() or not messages or not isinstance(messages[-1], str):
        raise ChainWorkerError(f"{role} has no final Codex message")
    if messages[-1].encode("utf-8") != message:
        raise ChainWorkerError(f"{role} final message differs from its Codex transcript")

    action_types = ("command_execution", "file_change")
    first_action = next((item for item in completed if item.get("type") in action_types), {})
    first_action_started = False
    for event in events:
        item = event.get("item", {})
        if not isinstance(item, dict) or item.get("type") not in action_types:
            continue
        if event.get("type") == "item.completed":
            break
        if event.get("type") == "item.started":
            if first_action_started or item.get("id") != first_action.get("id"):
                raise ChainWorkerError(f"{role} started other work before completing its release probe")
            first_action_started = True
    command = first_action.get("command", "")
    try:
        # The action may be shown as a wrapper such as /bin/zsh -c '<probe>'.
        observed_probe = isinstance(command, str) and (
            command == probe or shlex.split(command)[-2:] == ["-c", probe]
        )
    except ValueError:
        observed_probe = False
    output = first_action.get("aggregated_output", "")
    if not (
        first_action.get("type") == "command_execution"
        and first_action.get("status") == "completed"
        and first_action.get("exit_code") == 0
        and observed_probe
        and isinstance(output, str)
        and all(line in output.splitlines() for line in expected_lines)
    ):
        raise ChainWorkerError(f"{role} did not observe the pinned executable and version before work")
    return thread_id, message


def _run_worker(host, project, evidence, runtime, timeout, pin_version, role_settings, assignment):
    instructions, worker = role_settings
    role = worker["role"]
    env = pinned_worker_env(runtime, os.environ)
    executable = str(runtime / "cli" / "eidolons")
    shell_env = {
        key: value for key, value in env.items()
        if key.startswith(("EIDOLONS_", "GIT_")) or key == "PATH"
    }
    shell_env.update(PYTHONDONTWRITEBYTECODE="1", ZDOTDIR=str(evidence / "shell"))
    explicit_env = shlex.join([
        "env", *(f"{key}={value}" for key, value in shell_env.items() if key.startswith("EIDOLONS_")),
        executable,
    ])
    probe = f"command -v eidolons && {explicit_env} --version --quiet"
    sandbox = "read-only" if role == "ramza" else "workspace-write"
    settings = {
        "approval_policy": '"never"',
        "allow_login_shell": "false",
        "sandbox_workspace_write.exclude_slash_tmp": "true",
        "sandbox_workspace_write.exclude_tmpdir_env_var": "true",
        "sandbox_workspace_write.network_access": "false",
        "shell_environment_policy.inherit": '"none"',
        "history.persistence": '"none"',
        "web_search": '"disabled"',
        "sqlite_home": json.dumps(str(evidence / "state"), ensure_ascii=False),
        "log_dir": json.dumps(str(evidence / "logs"), ensure_ascii=False),
        "model_reasoning_effort": json.dumps(worker["reasoning_effort"], ensure_ascii=False),
        "developer_instructions": json.dumps(
            f"{instructions}\n\nThis is the {role} worker in a controller-driven chain. "
            "The controller owns dispatch. Work in this session and never spawn or call another agent. "
            "Begin by running this exact command in one non-login shell tool call, then proceed "
            f"if the two output lines identify {executable} and {pin_version}:\n{probe}\n"
            f"Use this prefix for every Eidolons invocation in the fixture: {explicit_env}\n"
            "Keep the assigned sandbox and use the fixture's ordinary tests if optional nested "
            "isolation is unavailable. Keep the Git history intact.",
            ensure_ascii=False,
        ),
    }
    for key, value in shell_env.items():
        settings[f"shell_environment_policy.set.{key}"] = json.dumps(value, ensure_ascii=False)
    message = evidence / f"{role}-final.txt"
    event_path = evidence / f"{role}.jsonl"
    command = [
        host, "exec", "--json", "--ephemeral", "--ignore-user-config", "--color", "never",
        "--sandbox", sandbox, "--model", worker["model"], "--cd", str(project),
        "--output-last-message", str(message),
    ]
    for feature in (
        "hooks", "multi_agent", "multi_agent_v2", "multi_agent_v2_dynamic_tools",
        "apps", "shell_snapshot", "shell_snapshot_v2",
    ):
        command.extend(("--disable", feature))
    for key, value in settings.items():
        command.extend(("-c", f"{key}={value}"))
    command.append("-")

    started = time.time_ns()
    try:
        with event_path.open("xb") as events, (evidence / f"{role}.stderr").open("xb") as stderr:
            status, _ = _run(
                command, project, env, timeout, events, stderr,
                prompt=worker["title"].encode("utf-8") + b"\n\n" + assignment,
            )
    except subprocess.TimeoutExpired as error:
        raise ChainWorkerError(f"{role} Codex turn timed out") from error
    except OSError as error:
        raise ChainWorkerError(f"Could not execute the {role} Codex turn") from error
    completed = time.time_ns()
    assert_verified_release(runtime)
    if status:
        raise ChainWorkerError(f"{role} Codex exited with status {status}")
    thread_id, final = _read_receipt(event_path, message, role, probe, (executable, pin_version))
    worker.update({
        "thread_id": thread_id,
        "sandbox": sandbox,
        "started_at_ns": started,
        "completed_at_ns": completed,
        "exit_code": status,
        "model_source": "installed_adapter",
        "supplied_eidolons_executable": executable,
        "observed_eidolons_executable": executable,
        "supplied_eidolons_version": pin_version.removeprefix("eidolons "),
        "observed_eidolons_version": pin_version.removeprefix("eidolons "),
    })
    return worker, final


def run_codex_chain(
    *, project: Path, evidence: Path, runtime: Path, planner_prompt: str, coder_prompt: str,
    timeout: int = 600,
) -> dict:
    """Run RAMZA to completion, then pass its exact final message to Vivi."""
    project = project.resolve(strict=True)
    runtime = runtime.resolve(strict=True)
    evidence = evidence.resolve()
    if evidence.is_relative_to(project) or project.is_relative_to(evidence):
        raise ChainWorkerError("Worker evidence and project must be disjoint")
    # A new directory prevents stale results and keeps provider output private.
    evidence.mkdir(mode=0o700)
    (evidence / "shell").mkdir()
    host_candidate = shutil.which("codex")
    if not host_candidate:
        raise ChainWorkerError("Codex CLI is required on PATH")
    host = str(Path(host_candidate).resolve(strict=True))
    env = pinned_worker_env(runtime, os.environ)
    host_version = _version([host, "--version"], project, env, evidence, "codex", timeout)
    pin_version = _version(
        [str(runtime / "cli" / "eidolons"), "--version", "--quiet"],
        project, env, evidence, "eidolons", timeout,
    )
    if pin_version != f"eidolons {RELEASE['version']}":
        raise ChainWorkerError("The verified release CLI reported a different version")
    planner = _load_role(project, "ramza", "RAMZA", "Draft fixture implementation plan")
    coder = _load_role(project, "vivi", "Vivi", "Implement the fixture plan")
    handoff_line = f"Handoff receipt: eidolons-{secrets.token_hex(16)}".encode("ascii")
    plan_assignment = (
        planner_prompt.encode("utf-8")
        + b"\n\nReturn the complete implementation plan in your final message. "
        + b"Include this exact standalone line in the plan:\n" + handoff_line + b"\n"
    )
    ramza, plan = _run_worker(host, project, evidence, runtime, timeout, pin_version, planner, plan_assignment)
    if handoff_line not in plan.splitlines() or not plan.replace(handoff_line, b"").strip():
        raise ChainWorkerError("RAMZA did not supply a plan with the expected handoff receipt")
    plan_sha256 = hashlib.sha256(plan).hexdigest()
    coder_assignment = (
        coder_prompt.encode("utf-8")
        + b"\n\nThe RAMZA plan is supplied verbatim below. In your final message, include its "
        + b"exact standalone handoff receipt line to confirm you received the plan.\n"
        + f"\nBEGIN RAMZA PLAN ({len(plan)} bytes, SHA-256 {plan_sha256})\n".encode("ascii")
        + plan + b"\nEND RAMZA PLAN\n"
    )
    vivi, final = _run_worker(host, project, evidence, runtime, timeout, pin_version, coder, coder_assignment)
    if ramza["thread_id"] == vivi["thread_id"]:
        raise ChainWorkerError("Vivi reused the RAMZA Codex thread")
    if handoff_line not in final.splitlines():
        raise ChainWorkerError("Vivi did not acknowledge receipt of the RAMZA plan")
    return {
        "host_executable": host,
        "host_version": host_version,
        "workers": [ramza, vivi],
        "handoff": {
            "plan_sha256": plan_sha256,
            "plan_bytes": len(plan),
            "receipt_sha256": hashlib.sha256(handoff_line).hexdigest(),
            "acknowledged_by_vivi": True,
            "transport": "verbatim_stdin",
        },
    }
