#!/usr/bin/env nu
# Pass: docker — build cache, non-latest images, dangling volumes.
use ../lib.nu *

def docker-ok [] {
  (which docker | is-not-empty) and ((do -i { ^docker info } | complete).exit_code == 0)
}

def scan [] {
  if not (docker-ok) { print "(docker 未运行)"; return }
  print (^docker system df)

  mut rows = []
  # build cache: pure cache, always safe
  let df = (do -i { ^docker system df --format '{{.Type}}\t{{.Reclaimable}}' } | complete)
  if $df.exit_code == 0 {
    for l in ($df.stdout | lines) {
      let p = ($l | split row "\t")
      if ($p | get 0) == "Build Cache" {
        $rows ++= [{id: "build-cache", size: ($p | get 1), cold: "-", safety: "🟢纯缓存", detail: "docker builder prune"}]
      }
    }
  }
  # images: keep every `latest` tag, plus the newest tag of repos without one
  # (docker images output is ordered newest-first, so first occurrence per repo is protected)
  let imgs = (do -i { ^docker images --format '{{.Repository}}\t{{.Tag}}\t{{.Size}}' } | complete)
  if $imgs.exit_code == 0 {
    mut seen = []
    for l in ($imgs.stdout | lines | where $it != '') {
      let p = ($l | split row "\t")
      let repo = ($p | get 0); let tag = ($p | get 1)
      if $tag == "<none>" { continue }
      let is_newest = ($repo not-in $seen)
      $seen ++= [$repo]
      if $tag == "latest" or $is_newest { continue }
      $rows ++= [{id: $"image:($repo):($tag)", size: ($p | get 2), cold: "-", safety: "🟢旧tag", detail: $"($repo | path basename) 最新tag已保留"}]
    }
    # dangling images without any tag
    let dang = (do -i { ^docker images -f dangling=true -q } | complete)
    let n_dang = ($dang.stdout | lines | where $it != '' | length)
    if $n_dang > 0 {
      $rows ++= [{id: "dangling-images", size: "-", cold: "-", safety: "🟢悬空", detail: $"($n_dang) 个无 tag 镜像"}]
    }
  }
  # dangling (usually anonymous) volumes — confirm one by one, named volumes may be real data
  let vols = (do -i { ^docker volume ls -qf dangling=true } | complete)
  if $vols.exit_code == 0 {
    for v in ($vols.stdout | lines | where $it != '') {
      $rows ++= [{id: $"volume:($v)", size: "-", cold: "-", safety: "🟡逐个确认", detail: "孤儿 volume"}]
    }
  }
  report "DOCKER 候选" $rows
}

def clean [ids: list<string>] {
  if not (docker-ok) { error make {msg: "docker 未运行"} }
  for id in $ids {
    if $id == "build-cache" {
      ^docker builder prune -f
    } else if $id == "dangling-images" {
      ^docker image prune -f
    } else if ($id | str starts-with "image:") {
      ^docker rmi ($id | str replace "image:" "")
    } else if ($id | str starts-with "volume:") {
      ^docker volume rm ($id | str replace "volume:" "")
    } else {
      print $"跳过未知 id: ($id)"
    }
  }
  print "--- 清理后 ---"
  print (^docker system df)
}

def main [action: string = "scan", ...ids: string] {
  main-dispatch $action $ids { scan } {|ids| clean $ids }
}
