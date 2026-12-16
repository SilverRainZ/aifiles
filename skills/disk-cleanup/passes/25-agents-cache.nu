#!/usr/bin/env nu
# Pass: ~/.cache/agents task temp dirs (per AGENTS.md convention: 用完即清).
use ../lib.nu *

const COLD_DAYS = 21  # ≥ this counts as cold (safe to delete)

def scan [] {
  let dir = ($env.HOME | path join ".cache" "agents")
  if not ($dir | path exists) { print "(没有 ~/.cache/agents)"; return }
  let rows = (ls $dir | where type == dir | each {|d|
    let size = (dir-size $d.name)
    if $size < 100MB { null } else {
      let cold = (cold-days $d.name)
      {
        id: ($d.name | path basename)
        size: $size
        cold: $cold
        safety: (if $cold >= $COLD_DAYS { "🟢冷" } else if $cold >= 3 { "🟡近期" } else { "🔴活跃" })
        detail: ""
      }
    }
  } | where $it != null | sort-by size -r)
  report "AGENTS 任务缓存 (~/.cache/agents)" $rows
}

def clean [ids: list<string>] {
  for id in $ids {
    # hard guard: plain dir name only, must live under ~/.cache/agents
    if ($id | str contains "/") or ($id | str contains "..") or $id in ["", "."] {
      print $"拒绝非法 id: ($id)"; continue
    }
    let path = ($env.HOME | path join ".cache" "agents" $id)
    if not ($path | path exists) { print $"不存在,跳过: ($path)"; continue }
    let before = (dir-size $path)
    ^rm -rf $path
    print $"已删 ($path),释放 ($before)"
  }
}

def main [action: string = "scan", ...ids: string] {
  main-dispatch $action $ids { scan } {|ids| clean $ids }
}
