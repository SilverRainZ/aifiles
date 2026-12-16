#!/usr/bin/env nu
# Pass: overview — df + home top-level dirs >1G. Report only.
use ../lib.nu *

def scan [] {
  print "############ DISK"
  print (^df -h / | lines | last)

  let rows = (ls ~ | where type == dir | each {|d|
    let n = ($d.name | path basename)
    if $n == "sync" { {id: $n, size: 0B, cold: "-", safety: "🔒同步盘跳过", detail: ""} } else {
      let size = (dir-size $d.name)
      if $size < 1GB { null } else {
        {id: $n, size: $size, cold: (cold-days $d.name), safety: "ℹ️参考", detail: ""}
      }
    }
  } | where $it != null | sort-by size -r)
  report "HOME 顶层目录 (>1G)" $rows
}

def main [action: string = "scan", ...ids: string] {
  main-dispatch $action $ids { scan } {|_| error make {msg: "overview 只报不删"} }
}
