"""run_studio_script.py - runs a tools/studio/*.luau script in Studio's Edit mode through Studio's MCP server and prints
what it returns. Edit-mode scripts like build_templates.luau are too long to paste into the command bar comfortably.

    python tools/run_studio_script.py tools/studio/build_templates.luau --only Far
    python tools/run_studio_script.py tools/studio/build_templates.luau --only IcePickPost --studio <id>

--only replaces the script's ONLY_OVERRIDE (build_templates.luau's ONLY). Studio open on the place, "Enable Studio as
MCP server" on, Edit mode (--client: a Play's client instead).
"""
import argparse, json, os, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("script")
    parser.add_argument("--only", help="the value for ONLY_OVERRIDE (a string); left out: nil")
    parser.add_argument("--studio", help="the Studio id when several are connected")
    parser.add_argument("--timeout", type=int, default=900)
    parser.add_argument("--client", action="store_true", help="run it in a Play's client (e.g. tool_reach_check.luau)")
    parser.add_argument("--prepend", default="", help="Luau put before the script (e.g. 'TIERS = {1, 18}')")
    args = parser.parse_args()
    code = open(args.script, encoding="utf8").read()
    code = code.replace("ONLY_OVERRIDE", json.dumps(args.only) if args.only else "nil", 1)
    if args.prepend:
        code = args.prepend + chr(10) + code
    client = StudioMcp()
    studios = []
    for _ in range(15):
        studios = json.loads(client.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
        if studios:
            break
        time.sleep(2)
    if not studios:
        sys.exit("No Studio is connected.")
    call = {"datamodel_type": "Client" if args.client else "Edit", "code": code}
    if args.studio:
        call["studio_id"] = args.studio
    elif len(studios) > 1:
        sys.exit("Several Studios are connected: pass --studio <id>. " + json.dumps(studios))
    else:
        call["studio_id"] = studios[0]["id"]
    print(client.call("execute_luau", call, args.timeout))
    return 0


if __name__ == "__main__":
    sys.exit(main())
