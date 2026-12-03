#!/usr/bin/env python3
"""Refuse a Bash call that starts a test run without a worker limit. No model.

A PreToolUse hook (matcher "Bash") for the supervised project's .claude/settings.local.json;
references/test-run-guard.md has the snippet. It reads the hook JSON on stdin and checks
tool_input.command, split into segments on ; && || | & and newlines:

  - a segment run through heavy-run.sh passes: the lock owns that run;
  - a project script through a package manager or task runner passes (npm test -- <paths>,
    pnpm test, yarn test, bun run test, deno task, make, just, ...): the script holds the
    project's limits;
  - workspace fan-out (pnpm -r|--filter, yarn workspaces foreach -p, turbo run, nx run-many,
    lerna run) needs a concurrency of at most the limit;
  - a test runner (RUNNERS below), also through a launcher (npx, bunx, pnpm exec|dlx,
    yarn exec|dlx, npm exec, bun x, uv run, poetry run, pipenv run, pipx run, hatch run,
    pdm run, python -m, node <runner bin>, xargs, sh -c), needs its limit flag: parallel
    runners always, serial runners when a parallel flag is given;
  - a runner started through inline code (node -e, python -c, ruby -e) is always refused.

Refused: exit 2 with one message on stderr naming the fix. Anything else, and input that is
not JSON, not a Bash call or has no command: exit 0 with no output (the guard fails open on
input it cannot read). The limit is TEST_RUN_GUARD_MAX_WORKERS (default 2); a percentage,
"auto" or a per-core value is refused because it grows with the machine.

Not seen: a runner started under another name or from inside a program or script file, and
parallel settings in the project's own config (maxWorkers in jest.config, pytest addopts).
"""
import json
import os
import re
import shlex
import sys

try:
    MAX = int(os.environ.get("TEST_RUN_GUARD_MAX_WORKERS", "2"))
except ValueError:
    MAX = 2
if MAX < 1:
    MAX = 2

SEPARATORS = {";", ";;", "&", "&&", "|", "||", "|&", "\n", "(", ")"}
KEYWORDS = {"{", "}", "!", "if", "then", "else", "elif", "do", "while", "until", "exec", "command", "nohup", "builtin"}
SHELLS = {"sh", "bash", "zsh", "dash", "ksh", "fish"}
INFO_FLAGS = {"--help", "-h", "--version", "--listTests", "--showConfig", "--clearCache", "--collect-only", "--co", "--list",
              "--no-run", "-list"}

# Runner APIs called from inline code: never a bounded run.
INLINE_API = re.compile(
    r"""(?:require|import|from)\s*\(?\s*['"`](?:jest|jest-cli|@jest/[\w-]+|vitest|mocha|@playwright/test)(?:/[^'"`]*)?['"`]"""
    r"""|\bstartVitest\b|\brunCLI\b|\bpytest\.main\b|\bunittest\.main\b|run_module\(\s*['"]pytest"""
    r"""|require\s*\(?\s*['"]rspec|RSpec::Core::Runner""")

# One entry per runner. kind "parallel": refused unless an ok flag, or every group of limit
# flags, is present with values within the limit. kind "serial": refused only when a switch
# turns on parallel runs without an accepted limit value, or a limit value is too wide.
# Flag options: space (the value may be the next word), colon (-m:N), attach (short flags
# that take the value glued on, -n4), zero (0 means no parallel workers).
RUNNERS = {
    "jest": dict(kind="parallel", ok=["--runInBand", "-i"], groups=[["--maxWorkers", "-w"]], attach={"-w"},
                 fix="--runInBand (or --maxWorkers=N)"),
    "vitest": dict(kind="parallel", ok=["--no-file-parallelism", "--fileParallelism=false", "--file-parallelism=false"],
                   groups=[["--maxWorkers"]], fix="--no-file-parallelism (or --maxWorkers=N)"),
    "playwright test": dict(kind="parallel", groups=[["--workers", "-j"]], fix="--workers=1"),
    "node --test": dict(kind="parallel", ok=["--test-isolation=none", "--experimental-test-isolation=none"],
                        groups=[["--test-concurrency"]], fix="--test-concurrency=1"),
    "go test": dict(kind="parallel", groups=[["-p"]], info=["-c"], fix="-p 1 (packages at once)"),
    "cargo test": dict(kind="parallel", groups=[["--jobs", "-j"], ["--test-threads"]], attach={"-j"},
                       fix="-j 2 -- --test-threads=2"),
    "cargo nextest": dict(kind="parallel", groups=[["--test-threads", "--jobs", "-j"]], attach={"-j"},
                          fix="-j 2 (or --test-threads=2)"),
    "gradle": dict(kind="parallel", groups=[["--max-workers", "-Dorg.gradle.workers.max"]], fix="--max-workers=2"),
    "dotnet test": dict(kind="parallel", groups=[["--maxcpucount", "-maxcpucount", "/maxcpucount", "-m", "/m"]],
                        space=False, colon=True, fix="-m:1"),
    "parallel_test": dict(kind="parallel", groups=[["-n"]], attach={"-n"}, fix="-n 2"),
    "mocha": dict(kind="serial", switch=["--parallel", "-p"], groups=[["--jobs", "-j"]], fix="--jobs 2 (or no --parallel)"),
    "pytest": dict(kind="serial", groups=[["--numprocesses", "-n"]], attach={"-n"}, zero=True, fix="-n 2 (or no -n)"),
    "mvn": dict(kind="serial", groups=[["--threads", "-T"]], attach={"-T"}, fix="-T 2 (or no -T)"),
    "bun test": dict(kind="serial", switch=["--parallel"], groups=[["--parallel"]], space=False,
                     fix="--parallel=2 (or no --parallel)"),
    "deno test": dict(kind="serial", switch=["--parallel"], groups=[], fix="no --parallel"),
}
JS_RUNNERS = {"jest": "jest", "jest-cli": "jest", "vitest": "vitest", "mocha": "mocha", "_mocha": "mocha",
              "playwright": "playwright", "@playwright/test": "playwright"}


class Refuse(Exception):
    pass


def tokenize(text):
    lex = shlex.shlex(text, posix=True, punctuation_chars="();<>|&\n")
    lex.whitespace = " \t\r"
    lex.whitespace_split = True
    lex.commenters = ""
    return list(lex)


def segments(tokens):
    seg, out, skip = [], [], False
    for t in tokens:
        if skip:
            skip = False
            continue
        # shlex glues neighbouring punctuation together: "&&\n", ")&&", ";(", "<(".
        if t in SEPARATORS or (t and set(t) <= set(";&|()\n")) or t.startswith(("<(", ">(")):
            out.append(seg)
            seg = []
        elif set(t) <= set("<>&") and ("<" in t or ">" in t):
            skip = True  # a redirection and its target
        else:
            seg.append(t)
    out.append(seg)
    return [s for s in out if s]


def strip_prefixes(seg):
    """Drop what does not change the program that runs: VAR=x, env, timeout N, nice, keywords."""
    i = 0
    while i < len(seg):
        t, name = seg[i], os.path.basename(seg[i])
        if re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", t) or t in KEYWORDS:
            i += 1
        elif name == "env":
            i += 1
            for j in range(i, len(seg) - 1):
                if seg[j] in ("-S", "--split-string"):
                    check_command(seg[j + 1], 1)
            while i < len(seg) and seg[i].startswith("-"):
                i += 2 if seg[i] in ("-u", "--unset", "-C", "--chdir", "-S") else 1
        elif name in ("timeout", "gtimeout"):
            i += 1
            while i < len(seg) and seg[i].startswith("-"):
                i += 2 if seg[i] in ("-s", "-k", "--signal", "--kill-after") else 1
            i += 1  # the duration
        elif name == "nice":
            i += 1
            if i < len(seg) and seg[i] == "-n":
                i += 2
            elif i < len(seg) and re.match(r"^-\d+$", seg[i]):
                i += 1
        elif name == "watch":
            i += 1
            while i < len(seg) and seg[i].startswith("-"):
                i += 2 if seg[i] in ("-n", "--interval", "-d") and not seg[i].startswith("--differences") else 1
        elif name in ("time", "caffeinate", "sudo", "stdbuf", "ionice", "setsid"):
            i += 1
            while i < len(seg) and seg[i].startswith("-"):
                i += 1
        else:
            break
    return seg[i:]


def positional(args, takes_value=(), start=0):
    """Index of the first argument that is not an option (skipping the values of takes_value)."""
    i = start
    while i < len(args):
        a = args[i]
        if a == "--":
            return i + 1 if i + 1 < len(args) else None
        if not a.startswith("-") or a == "-":
            return i
        i += 2 if a in takes_value else 1
    return None


def values(args, names, space=True, colon=False, attach=()):
    found = []
    for i, a in enumerate(args):
        for n in names:  # longer names first in each list, so "-maxcpucount:4" never reads as "-m"
            if a == n:
                found.append(args[i + 1] if space and i + 1 < len(args) else "")
            elif a.startswith(n + "=") or (colon and a.startswith(n + ":")):
                found.append(a[len(n) + 1:])
            elif n in attach and a.startswith(n) and len(a) > len(n):
                found.append(a[len(n):])
            else:
                continue
            break
    return found


def within(v, zero=False):
    return v.isdigit() and (int(v) == 0 and zero or 1 <= int(v) <= MAX)


def check_runner(name, args):
    spec = RUNNERS[name]
    if any(a in INFO_FLAGS or a in spec.get("info", ()) for a in args):
        return
    opts = dict(space=spec.get("space", True), colon=spec.get("colon", False), attach=spec.get("attach", ()))
    zero = spec.get("zero", False)
    groups = [values(args, g, **opts) for g in spec["groups"]]
    wide = [v for g in groups for v in g if not within(v, zero)]
    if spec["kind"] == "parallel":
        if any(a in spec.get("ok", []) for a in args):
            return
        if all(groups) and not wide:
            return
        raise Refuse(f"{name} starts several workers by default and this call sets no limit of at most {MAX}. "
                     f"Add {spec['fix']}")
    on = any(a in spec.get("switch", []) for a in args)
    if wide or (on and not any(groups)):
        raise Refuse(f"{name} is asked to run in parallel without a limit of at most {MAX} "
                     f"(a percentage, auto or a per-core value is refused). Use {spec['fix']}")


def check_fanout(tool, args, need, allow_false=False, forbid=("--parallel",)):
    """Workspace fan-out: needs[0] is the flag the message names; the others are its aliases."""
    needs = [need] if isinstance(need, str) else need
    if any(a in forbid for a in args):
        raise Refuse(f"{tool} runs package scripts in parallel here. Drop {forbid[0]} and use {needs[0]}=N with N at most {MAX}")
    vals = values(args, needs)
    if not vals or not all(within(v) or (allow_false and v == "false") for v in vals):
        raise Refuse(f"{tool} runs several package scripts at once. Add {needs[0]}=N with N at most {MAX}")


def inline_bypass(prog, args):
    code_flags = {"node": ("-e", "--eval", "-p", "--print"), "nodejs": ("-e", "--eval", "-p", "--print"),
                  "bun": ("-e", "--eval", "-p", "--print"), "ruby": ("-e",)}
    flags = code_flags.get(prog)
    if prog == "deno" and args[:1] == ["eval"]:
        code = args[1:]
    elif re.match(r"^python[\d.]*$", prog):
        code = [args[i + 1] for i, a in enumerate(args[:-1]) if a == "-c"]
    elif flags:
        code = [args[i + 1] for i, a in enumerate(args[:-1]) if a in flags]
        code += [a.split("=", 1)[1] for a in args if a.startswith(("--eval=", "--print="))]
    else:
        return
    for c in code:  # a runner started from the code through a child process
        for lit in re.findall(r"""'([^']*)'|"([^"]*)"|`([^`]*)`""", c):
            check_command(next(x for x in lit if x) if any(lit) else "", 1)
    if any(INLINE_API.search(c) for c in code):
        raise Refuse(f"a test runner is started through inline code ({prog} {'-c' if prog.startswith('python') else '-e'}), "
                     "which skips the project's test script and its limits. Use the project's script "
                     "(npm test -- <paths>, pnpm test, make test)")


def js_bin(path):
    """Runner behind `node <path>`: node_modules/<pkg>/... or node_modules/.bin/<name> or jest.js."""
    parts = path.split("/")
    if "node_modules" in parts:
        rest = parts[len(parts) - 1 - parts[::-1].index("node_modules") + 1:]
        if rest[:1] == [".bin"] and len(rest) > 1:
            return JS_RUNNERS.get(rest[1])
        if rest and rest[0].startswith("@") and len(rest) > 1:
            return JS_RUNNERS.get(rest[0] + "/" + rest[1])
        if rest:
            return JS_RUNNERS.get(rest[0])
    return JS_RUNNERS.get(re.sub(r"\.(c|m)?js$", "", os.path.basename(path)))


LAUNCH_OPTS = {
    "npx": ("-p", "--package", "-w", "--workspace"), "bunx": ("-p", "--package"),
    "uv": ("--with", "--with-requirements", "--with-editable", "-p", "--python", "--extra", "--group",
           "--package", "--env-file", "--directory", "--project", "--index", "--index-url"),
    "uvx": ("--with", "--from", "-p", "--python"), "pipx": ("--spec", "--python"),
    "poetry": ("-C", "--directory", "-P", "--project"), "pipenv": (), "pdm": ("-p", "--project"), "hatch": ("-e", "--env"),
    "xargs": ("-n", "-P", "--max-procs", "-I", "-L", "-s", "-E", "-d", "-a"),
    "parallel": ("-j", "--jobs", "-P", "-S", "--sshlogin", "--joblog", "--results", "--delay", "--timeout"),
}
PM_OPTS = {
    "npm": ("-w", "--workspace", "--prefix", "-C"),
    "pnpm": ("-C", "--dir", "--filter", "-F", "--filter-prod", "--workspace-concurrency", "--reporter"),
    "yarn": ("--cwd",),
    "bun": ("--cwd", "-c", "--config", "--filter", "-F"),
}
# Package-manager commands that never start a project script or a binary.
PM_BUILTIN = {"install", "i", "ci", "add", "remove", "rm", "uninstall", "update", "up", "upgrade", "outdated", "list", "ls",
              "why", "info", "view", "audit", "publish", "pack", "link", "unlink", "init", "create", "config", "set",
              "get", "store", "prune", "dedupe", "import", "rebuild", "fetch", "patch", "login", "logout", "whoami",
              "version", "cache", "node", "env", "setup", "help", "plugin", "constraints", "npm", "pm"}


def unwrap(prog, args):
    """The command a launcher or package manager starts: a token list, or None when it is not one."""
    if prog in ("xargs", "parallel"):
        i = positional(args, LAUNCH_OPTS[prog])
        inner = args[i:] if i is not None else []
        if prog == "parallel" and ":::" in inner:
            inner = inner[:inner.index(":::")]
        if inner and starts_tests(inner):
            width = values(args, ["--max-procs", "-P", "--jobs", "-j"], attach={"-P", "-j"})
            if (width and not all(within(v) for v in width)) or (prog == "parallel" and not width):
                raise Refuse(f"{prog} starts several test runs at once. Use {'-P 1' if prog == 'xargs' else '-j 1'}")
        return inner
    if prog in ("npx", "bunx", "uvx", "pipx"):
        if prog == "npx" and "-c" in args[:-1]:
            check_command(args[args.index("-c") + 1])
            return []
        rest = args[1:] if prog == "pipx" and args[:1] == ["run"] else args
        i = positional(rest, LAUNCH_OPTS[prog])
        return rest[i:] if i is not None else []
    if prog in ("cross-env", "cross-env-shell", "dotenv", "env-cmd"):
        i = 0
        while i < len(args):
            a = args[i]
            if a == "--":
                i += 1
                break
            if re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", a):
                i += 1
            elif a.startswith("-"):
                i += 2 if a in ("-e", "-f", "--file", "-v", "-p", "-c", "--environments", "-r", "--rc-file") else 1
            else:
                break
        if prog == "cross-env-shell" and i < len(args):
            check_command(" ".join(args[i:]), 1)
            return []
        return args[i:]
    if prog == "bundle":
        return args[1:] if args[:1] == ["exec"] else None
    if prog in ("uv", "poetry", "pipenv", "pdm", "hatch"):
        if prog == "uv" and args[:2] == ["tool", "run"]:
            args = args[1:]
        if args[:1] != ["run"]:
            return None
        i = positional(args[1:], LAUNCH_OPTS[prog])
        rest = args[1:][i:] if i is not None else []
        if prog == "hatch" and rest and ":" in rest[0]:
            rest = [rest[0].split(":", 1)[1]] + rest[1:]
        return rest
    if re.match(r"^python[\d.]*$", prog):
        i = 0
        while i < len(args):
            if args[i] == "-m" and i + 1 < len(args):
                return args[i + 1:]
            if not args[i].startswith("-"):
                return None
            i += 2 if args[i] in ("-X", "-W") else 1
        return None
    if prog in ("node", "nodejs"):
        i = 0
        while i < len(args) and args[i].startswith("-"):
            if args[i] == "--test":
                check_runner("node --test", args)
                return []
            i += 2 if args[i] in ("-r", "--require", "--import", "--loader", "-C", "--conditions") else 1
        if i < len(args):
            runner = js_bin(args[i])
            if runner:
                return [runner] + args[i + 1:]
        return None
    if prog in PM_OPTS:
        return package_manager(prog, args)
    return None


def package_manager(prog, args):
    i = positional(args, PM_OPTS[prog])
    if i is None:
        return []
    sub, rest = args[i], args[i + 1:]
    filters = values(args, ["--filter-prod", "--filter", "-F"])
    several = len(filters) > 1 or any(re.search(r"[*{}\[]|\.\.\.|\^", f) for f in filters)
    if prog == "pnpm" and sub == "recursive":
        sub, rest = (rest[0], rest[1:]) if rest else ("", [])
        check_fanout("pnpm recursive", args, "--workspace-concurrency")
    elif prog == "pnpm" and (any(a in ("-r", "--recursive") for a in args) or several) and sub not in PM_BUILTIN:
        check_fanout("pnpm -r/--filter", args, "--workspace-concurrency")
    if prog == "yarn" and sub == "workspaces" and rest[:1] == ["foreach"]:
        opts = rest[1:]
        if any(a == "--parallel" or re.match(r"^-[a-zA-Z]*p[a-zA-Z]*$", a) for a in opts):
            check_fanout("yarn workspaces foreach -p", opts, ["--jobs", "-j"], forbid=())
        j = positional(opts, ("-j", "--jobs", "--from", "--include", "--exclude", "--since"))
        return ["yarn"] + opts[j:] if j is not None else []
    if prog == "yarn" and sub == "workspace":
        return ["yarn"] + rest[1:]
    if prog == "bun" and (several or "--workspaces" in args) and "--sequential" not in args:
        raise Refuse("bun --filter/--workspaces runs the scripts of several packages at once. Add --sequential")
    if prog == "bun" and sub == "test":
        check_runner("bun test", rest)
        return []
    if (prog, sub) in (("bun", "x"), ("npm", "exec"), ("npm", "x"), ("pnpm", "exec"), ("pnpm", "dlx"),
                       ("yarn", "exec"), ("yarn", "dlx")):
        j = positional(rest, ("-p", "--package", "-c", "--call"))
        return rest[j:] if j is not None else []
    if prog == "npm" or sub in PM_BUILTIN or sub in ("test", "t", "run", "run-script", "start"):
        # A project script: it holds the project's limits. `yarn run jest` and `bun run jest`
        # may start the binary itself, so a runner name is still checked.
        if sub == "run" and prog in ("yarn", "bun") and rest and runner_of(rest[0], rest[1:]):
            return rest
        return []
    # `pnpm vitest`, `yarn jest`, `bun jest`: a script of that name, or else the binary.
    return [sub] + rest


def runner_of(prog, args):
    """The RUNNERS key this call starts, if any."""
    prog = re.sub(r"(?<=.)@[^/@]*$", "", prog)  # npx jest@29
    prog = JS_RUNNERS.get(prog, prog)
    sub = args[0] if args else ""
    if prog in ("jest", "vitest", "mocha", "pytest", "py.test", "mvn", "mvnw", "parallel_test", "parallel_rspec"):
        return {"py.test": "pytest", "mvnw": "mvn", "parallel_rspec": "parallel_test"}.get(prog, prog)
    if prog in ("playwright", "go", "dotnet", "deno") and sub == "test":
        return f"{prog} test"
    if prog == "cargo":
        a = [x for x in args if not x.startswith("+")]
        if a[:1] == ["test"] or a[:1] == ["t"]:
            return "cargo test"
        if a[:2] == ["nextest", "run"]:
            return "cargo nextest"
    if prog in ("gradle", "gradlew") and any(re.match(r"^(:?[\w-]+:)*(test|check|build|\w*Test)$", a) for a in args):
        return "gradle"
    return None


def starts_tests(seg):
    """Whether a command, unwrapped through launchers, starts a test runner or a project script."""
    for _ in range(6):
        seg = strip_prefixes(seg)
        if not seg:
            return False
        prog, args = os.path.basename(seg[0]), seg[1:]
        if runner_of(prog, args) or prog in PM_OPTS:
            return True
        try:
            inner = unwrap(prog, args)
        except Refuse:
            return True
        if not inner:
            return False
        seg = inner
    return False


def check_segment(seg, depth):
    seg = strip_prefixes(seg)
    if not seg or depth > 6:
        return
    prog, args = os.path.basename(seg[0]), seg[1:]
    if prog == "heavy-run.sh":
        return
    if prog in SHELLS:
        # `bash -lc '<cmd>'` runs <cmd>; `bash heavy-run.sh -c '...'` runs a script, whose own -c is not bash's.
        opts = []
        for a in args:
            if not a.startswith("-") or a == "-":
                break
            opts.append(a)
        if any(re.match(r"^-[a-z]*c[a-z]*$", o) for o in opts) and len(args) > len(opts):
            check_command(args[len(opts)], depth + 1)
        return
    if prog == "eval":
        check_command(" ".join(args), depth + 1)
        return
    inline_bypass(prog, args)
    if prog == "turbo":
        i = positional(args, ("--filter", "-F", "--cwd"))
        if i is not None and args[i] not in ("login", "logout", "link", "unlink", "prune", "daemon", "gen", "generate",
                                             "ls", "info", "telemetry", "bin", "completion", "query", "scan"):
            filters = values(args, ["--filter", "-F"])
            if len(filters) != 1 or re.search(r"[*{}\[]|\.\.\.|\^", filters[0]):
                check_fanout("turbo run", args, "--concurrency")
        return
    if prog == "nx" and args[:1] and (args[0] in ("run-many", "affected") or args[0].startswith("affected:")):
        check_fanout("nx " + args[0], args, "--parallel", allow_false=True, forbid=())
        return
    if prog == "lerna" and args[:1] in (["run"], ["exec"]):
        check_fanout("lerna " + args[0], args, "--concurrency")
        return
    runner = runner_of(prog, args)
    if runner:
        check_runner(runner, args)  # subcommand words such as "test" are never flags
        return
    inner = unwrap(prog, args)
    if inner:
        check_segment(inner, depth + 1)


HEREDOC = re.compile(r"<<-?\s*(['\"]?)([A-Za-z_][\w-]*)\1")
INTERPRETERS = re.compile(r"(?:^|[\s;&|(])(?:node|nodejs|bun|deno|ruby|python[\d.]*)(?:\s|$)")


def split_heredocs(text):
    """The command text without heredoc bodies, and each body with the line that feeds it."""
    lines, out, bodies, i = text.split("\n"), [], [], 0
    while i < len(lines):
        line = lines[i]
        out.append(line)
        i += 1
        for m in HEREDOC.finditer(line):
            body = []
            while i < len(lines) and lines[i].strip() != m.group(2):
                body.append(lines[i])
                i += 1
            i += 1
            bodies.append((line, "\n".join(body)))
    return "\n".join(out), bodies


def check_command(text, depth=0):
    text, bodies = split_heredocs(text)
    text = text.replace("\\\n", " ")  # a line continuation joins the lines
    # Backtick substitutions run, except inside single quotes.
    # $(...) inside double quotes runs too; tokenizing keeps it inside one word.
    live = re.sub(r"'[^']*'", "''", text)
    spans = re.findall(r"`([^`]*)`", live)
    start = live.find("$(")
    while start != -1:
        level, i = 0, start + 1
        while i < len(live):
            level += {"(": 1, ")": -1}.get(live[i], 0)
            if level == 0:
                break
            i += 1
        spans.append(live[start + 2:i])
        start = live.find("$(", start + 2)
    for span in spans:
        if depth < 6:
            check_command(span, depth + 1)
    for line, body in bodies:  # code or commands fed on stdin: `python3 - <<PY`, `bash <<EOF`
        if INTERPRETERS.search(line.split("<<")[0]) and INLINE_API.search(body):
            raise Refuse("a test runner is started through inline code fed on stdin, which skips the project's test "
                         "script and its limits. Use the project's script (npm test -- <paths>, pnpm test, make test)")
        if re.search(r"(?:^|[\s;&|(])(?:ba|z|da|k)?sh(?:\s|$)", line.split("<<")[0]):
            check_command(body, depth + 1)
    try:
        tokens = tokenize(text)
    except ValueError:
        # Unbalanced quotes: still refuse a runner started through inline code.
        if INLINE_API.search(text):
            raise Refuse("a test runner is started through inline code, which skips the project's test script and its limits")
        return
    for seg in segments(tokens):
        check_segment(seg, depth)


def main():
    try:
        data = json.load(sys.stdin)
        if data.get("tool_name") != "Bash":
            return 0
        command = (data.get("tool_input") or {}).get("command")
        if not isinstance(command, str) or not command.strip():
            return 0
    except Exception:
        return 0
    try:
        check_command(command)
    except Refuse as why:
        print(f"test-run-guard: {why}, or run the command through heavy-run.sh. Never start a test runner "
              "through inline code; if the runner or package manager is blocked, report it to the supervisor.",
              file=sys.stderr)
        return 2
    except Exception:
        return 0
    return 0


if __name__ == "__main__":
    sys.exit(main())
