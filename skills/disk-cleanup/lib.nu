# Shared helpers for disk-cleanup passes.

# Directory size in bytes (external du).
export def dir-size [path: string]: nothing -> filesize {
  let out = (do -i { ^du -sb $path } | complete)
  if $out.exit_code != 0 { return 0B }
  let rows = ($out.stdout | parse "{size}\t{_path}")
  if ($rows | is-empty) { return 0B }
  $rows | get 0.size | into int | into filesize
}

# Days since the newest file mtime under $path (excluding .git); -1 if unknown.
export def cold-days [path: string]: nothing -> int {
  let out = (do -i { ^find $path -type f -not -path '*/.git/*' -printf '%T@\n' } | complete)
  if $out.exit_code != 0 { return (-1) }
  let ts = ($out.stdout | lines | where $it != '' | each { into float })
  if ($ts | is-empty) { return (-1) }
  let age_s = ((date now | into int) / 1_000_000_000) - ($ts | math max)
  ($age_s / 86400) | math floor | into int
}

# Print one pass section: title + candidate table (or a none message).
export def report [title: string, rows: list] {
  print $"############ ($title)"
  if ($rows | is-empty) {
    print "  (无可清理项)"
  } else {
    print ($rows | table --width 200)
  }
}

# Dispatch helper shared by all passes: <script> [scan|clean <id...>]
export def main-dispatch [action: string, ids: list<string>, scan_fn: closure, clean_fn: closure] {
  match $action {
    "scan" => { do $scan_fn }
    "clean" => {
      if ($ids | is-empty) {
        error make {msg: "clean 需要至少一个 id(scan 输出里的 id 列)"}
      }
      do $clean_fn $ids
    }
    _ => { error make {msg: $"用法: <pass> [scan|clean <id...>],收到: ($action)"} }
  }
}
