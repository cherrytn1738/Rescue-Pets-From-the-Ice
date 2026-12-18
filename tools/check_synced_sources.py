"""check_synced_sources.py - checks that every Rojo-synced script in the open Studio place has exactly the repository's
source (line endings ignored), and that Studio has no script in the synced folders that the repository doesn't.

    python tools/check_synced_sources.py

Studio open on the place in Edit mode, "Enable Studio as MCP server" on. Exits non-zero on any difference.
"""
import json, os, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402

MAPPING = {
    "src/server": ["ServerScriptService"],
    "src/replicated": ["ReplicatedStorage"],
    "src/player": ["StarterPlayer", "StarterPlayerScripts"],
}


def fnv(text):
    h = 2166136261
    for byte in text.encode("utf-8"):
        h = ((h ^ byte) * 16777619) & 0xFFFFFFFF
    return h


def repo_scripts():
    found = {}
    for folder, root in MAPPING.items():
        for dirpath, _, files in os.walk(os.path.join(ROOT, folder)):
            for name in files:
                if not name.endswith(".luau"):
                    continue
                rel = os.path.relpath(os.path.join(dirpath, name), os.path.join(ROOT, folder)).replace(os.sep, "/")
                parts = rel[: -len(".luau")].split("/")
                leaf = parts[-1]
                for suffix in (".server", ".client"):
                    if leaf.endswith(suffix):
                        leaf = leaf[: -len(suffix)]
                parts[-1] = leaf
                text = open(os.path.join(dirpath, name), encoding="utf-8").read().replace("\r", "")
                found[".".join(root + parts)] = (len(text.encode("utf-8")), fnv(text))
    return found


LUAU = r"""
local HttpService = game:GetService("HttpService")
local roots = { game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"),
	game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts") }
local function fnv(text)
	local h = 2166136261
	for i = 1, #text do
		h = bit32.bxor(h, string.byte(text, i))
		-- (h * 16777619) mod 2^32, split so the product stays exact in a double
		h = (bit32.band(h, 0xFFFF) * 16777619 + bit32.lshift((bit32.rshift(h, 16) * 16777619) % 65536, 16)) % 4294967296
	end
	return h
end
local out = {}
for _, root in roots do
	for _, item in root:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			local names, node = {}, item
			while node and node ~= game do
				table.insert(names, 1, node.Name)
				node = node.Parent
			end
			local text = string.gsub(item.Source, "\r", "")
			out[table.concat(names, ".")] = { #text, fnv(text) }
			if #out % 20 == 0 then task.wait() end
		end
	end
end
return HttpService:JSONEncode(out)
"""


def main():
    client = StudioMcp()
    studios = []
    for _ in range(15):
        studios = json.loads(client.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
        if studios:
            break
        time.sleep(2)
    if len(studios) != 1:
        sys.exit("Expected one connected Studio, found %d." % len(studios))
    answer = client.call("execute_luau", {"studio_id": studios[0]["id"], "datamodel_type": "Edit", "code": LUAU}, 300)
    start = answer.find("{")
    studio = json.loads(answer[start: answer.rfind("}") + 1])
    repo = repo_scripts()
    missing = sorted(p for p in repo if p not in studio)
    extra = sorted(p for p in studio if p not in repo)
    different = sorted(p for p in repo if p in studio and tuple(studio[p]) != tuple(repo[p]))
    print("Repository scripts: %d, Studio scripts in the synced folders: %d" % (len(repo), len(studio)))
    for label, items in (("MISSING in Studio", missing), ("NOT in the repository", extra), ("DIFFERENT", different)):
        for path in items:
            print("%s: %s" % (label, path))
    if missing or extra or different:
        return 1
    print("MATCH: every synced script in Studio is the repository's source.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
