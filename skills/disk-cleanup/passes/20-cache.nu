#!/usr/bin/env nu
# Pass: ~/.cache cold dirs. uv/pip go through their own prune commands, never rm.
use ../lib.nu *

const THRESHOLD = 200MB
const PRUNE_CMDS = {uv: "uv cache prune", pip: "pip cache purge"}
# uv prune only drops entries no venv references (safe); pip purge wipes everything
const PRUNE_NOTE = {uv: "🟢prune(仅清无引用)", pip: "🟡purge(全清,重下载)"}

def scan [] {
  let rows = (ls ~/.cache | where type == dir | each {|d|
    let size = (dir-size $d.name)
    if $size < $THRESHOLD { null } else {
      let n = ($d.name | path basename)
      let prune = ($PRUNE_CMDS | get -o $n)
      let note = ($PRUNE_NOTE | get -o $n)
      {
        id: $n
        size: $size
        cold: (cold-days $d.name)
        safety: (if $note != null { $note } else { "🟢rm" })
        detail: ""
      }
    }
  } | where $it != null | sort-by size -r)
  report "CACHES (~/.cache, 冷的可清)" $rows
}

def clean [ids: list<string>] {
  for id in $ids {
    # hard guard: plain dir name only, must live under ~/.cache
    if ($id | str contains "/") or ($id | str contains "..") or $id in ["", "."] {
      print $"拒绝非法 id: ($id)"; continue
    }
    let path = ($env.HOME | path join ".cache" $id)
    if not ($path | path exists) { print $"不存在,跳过: ($path)"; continue }
    let before = (dir-size $path)
    let prune = ($PRUNE_CMDS | get -o $id)
    if $prune != null {
      ^sh -c $prune
      print $"已 prune ($id): ($before) -> (dir-size $path)"
    } else {
      ^rm -rf $path
      print $"已删 ($path),释放 ($before)"
    }
  }
}

def main [action: string = "scan", ...ids: string] {
  main-dispatch $action $ids { scan } {|ids| clean $ids }
}
