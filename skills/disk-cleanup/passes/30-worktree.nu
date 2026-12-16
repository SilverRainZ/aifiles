#!/usr/bin/env nu
# Pass: git worktrees under ~/git — real PR merge state via gh + push state + coldness.
# id format: <repo>:<worktree-basename>
use ../lib.nu *

const COLD_DAYS = 7

# Parse `git worktree list --porcelain` into [{path, branch}]
def parse-worktrees [text: string] {
  mut wts = []
  mut cur = {}
  for line in ($text | lines) {
    if ($line | str starts-with "worktree ") {
      if ($cur | is-not-empty) { $wts ++= [$cur] }
      $cur = {path: ($line | str replace "worktree " ""), branch: ""}
    } else if ($line | str starts-with "branch ") {
      $cur = ($cur | upsert branch ($line | str replace "branch refs/heads/" ""))
    }
  }
  if ($cur | is-not-empty) { $wts ++= [$cur] }
  $wts
}

# Is branch fully pushed to origin?
def is-pushed [repo: string, branch: string] {
  if $branch == "" { return false }
  let has_remote = ((do -i { ^git -C $repo show-ref -q --verify $"refs/remotes/origin/($branch)" } | complete).exit_code == 0)
  if not $has_remote { return false }
  let ahead = (do -i { ^git -C $repo rev-list --count $"origin/($branch)..($branch)" } | complete).stdout | str trim
  ($ahead | into int) == 0
}

def scan [] {
  for repo in (ls ~/git | where type == dir | get name) {
    let wl = (do -i { ^git -C $repo worktree list --porcelain } | complete)
    if $wl.exit_code != 0 { continue }
    let wts = (parse-worktrees $wl.stdout)
    if ($wts | length) <= 1 { continue }
    let main_wt = ($wts | get 0.path)
    if $repo != $main_wt { continue }  # only handle from the main checkout

    let url = (do -i { ^git -C $repo remote get-url origin } | complete).stdout | str trim
    let slug = ($url | str replace --regex '.*[:/]([^/]+/[^/]+?)(\.git)?$' '$1')
    let merged = if $slug == "" { [] } else {
      (do -i { ^gh pr list -R $slug --state merged --limit 300 --json headRefName } | complete).stdout
      | from json | get -o headRefName | default []
    }

    mut rows = []
    for wt in ($wts | skip 1) {
      let b = $wt.branch
      let pushed = (is-pushed $repo $b)
      let is_merged = ($b in $merged)
      let cold = (cold-days $wt.path)
      let flag = if $pushed and ($is_merged or $cold >= $COLD_DAYS) { "🟢可删" } else if not $pushed { "🟡先push再删" } else { "🔴活跃勿动" }
      $rows ++= [{
        id: $"($repo | path basename):($wt.path | path basename)"
        size: (dir-size $wt.path)
        cold: $cold
        safety: $flag
        detail: $"push=($pushed) merged=($is_merged) @ ($b)"
        path: $wt.path
      }]
    }
    # same-basename worktrees: show full path so the ids stay distinguishable
    let dups = ($rows | group-by id | items {|k, v| if ($v | length) > 1 { $k } } | compact)
    $rows = ($rows | each {|r| if $r.id in $dups { $r | update detail $"($r.detail) [($r.path)]" } else { $r } } | reject path)
    report $"WORKTREE ($main_wt)" $rows
  }
}

def clean [ids: list<string>] {
  for id in $ids {
    let parts = ($id | split row ":")
    if ($parts | length) != 2 {
      print $"id 格式应为 <repo>:<worktree>: ($id)"; continue
    }
    let repo = ($env.HOME | path join "git" ($parts | get 0))
    let wl = (do -i { ^git -C $repo worktree list --porcelain } | complete)
    if $wl.exit_code != 0 { print $"不是 git 仓库,跳过: ($repo)"; continue }
    let wts = (parse-worktrees $wl.stdout)
    let hits = ($wts | where {|w| ($w.path | path basename) == ($parts | get 1) })
    if ($hits | is-empty) { print $"找不到 worktree,跳过: ($id)"; continue }
    if ($hits | length) > 1 {
      print $"拒绝: ($id) 匹配多个 worktree,请人工处理: ($hits | get path | str join ', ')"; continue
    }
    let hit = ($hits | get 0)
    # hard guard: never remove the main checkout, a detached HEAD, or an unpushed branch
    if $hit.path == ($wts | get 0.path) { print $"拒绝删主 checkout: ($hit.path)"; continue }
    if $hit.branch == "" { print $"拒绝: ($hit.path) 是 detached HEAD,请人工确认后 git worktree remove"; continue }
    if not (is-pushed $repo $hit.branch) {
      print $"拒绝: ($hit.branch) 未 push,代码只在本地。先 push 再删。"; continue
    }
    let before = (dir-size $hit.path)
    ^git -C $repo worktree remove --force $hit.path
    print $"已删 ($hit.path),释放 ($before)。分支仍在 origin,可 git worktree add 拉回。"
  }
}

def main [action: string = "scan", ...ids: string] {
  main-dispatch $action $ids { scan } {|ids| clean $ids }
}
