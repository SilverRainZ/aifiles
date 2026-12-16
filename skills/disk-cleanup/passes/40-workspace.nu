#!/usr/bin/env nu
# Pass: old big projects under ~/workspace. User data — list for the user's
# judgement only; clean only fires on explicitly passed ids.
use ../lib.nu *

const MIN_SIZE = 1GB
const MIN_COLD_DAYS = 30

def scan [] {
  let dir = ($env.HOME | path join "workspace")
  if not ($dir | path exists) { print "(没有 ~/workspace)"; return }
  let rows = (ls $dir | where type == dir | each {|d|
    let size = (dir-size $d.name)
    let cold = (cold-days $d.name)
    if $size < $MIN_SIZE or $cold < $MIN_COLD_DAYS { null } else {
      {id: ($d.name | path basename), size: $size, cold: $cold, safety: "🟡用户判断", detail: ""}
    }
  } | where $it != null | sort-by size -r)
  report "WORKSPACE 老项目 (>1G 且 ≥30天未动)" $rows
}

def clean [ids: list<string>] {
  for id in $ids {
    # hard guard: plain dir name only, must live under ~/workspace
    if ($id | str contains "/") or ($id | str contains "..") or $id in ["", "."] {
      print $"拒绝非法 id: ($id)"; continue
    }
    let path = ($env.HOME | path join "workspace" $id)
    if not ($path | path exists) { print $"不存在,跳过: ($path)"; continue }
    let before = (dir-size $path)
    ^rm -rf $path
    print $"已删 ($path),释放 ($before)"
  }
}

def main [action: string = "scan", ...ids: string] {
  main-dispatch $action $ids { scan } {|ids| clean $ids }
}
