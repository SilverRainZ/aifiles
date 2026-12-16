---
name: mcap-merge
description: Merge two or more MCAP files into one, interleaved by log_time — combine visio stage sidecars (sample-frames + hands-detect + segment) or any Foxglove/MCAP recordings with disjoint topics into a single file a viewer can play. Use when asked to merge/combine mcap files, or to put images and their annotations in one mcap. Not for format conversion (rosbag2 → mcap), topic renaming, or trimming.
disable-model-invocation: true
---

# Merge MCAP files

`merge.py` next to this SKILL.md does it: N inputs, one output, messages merged
by `log_time` so the result plays in the same order the sources did.

```bash
python ~/.agents/skills/mcap-merge/merge.py out.mcap a.mcap b.mcap [c.mcap ...]
```

Needs the `mcap` python package; `/usr/bin/python3` has it on this box, else
`pip install mcap` in any venv. It prints the message/channel counts and the
metadata kept, so there is nothing to verify by hand.

## One collection per stream

Always pass each stream's own file once — don't pass several chunks of the same
stream expecting them combined, and don't merge two different episodes. The
inputs must be different topics (or the same topic with an identical schema and
encoding) covering the same time base; that is the visio sidecar layout:

| file | topics |
|---|---|
| `sample-frames.mcap` | `/ego/camera/1/sampled`, `/ego/camera/1/sampled/intrinsics` |
| `hands-detect.mcap` | `/ego/camera/1/sampled/hands/boxes`, `/ego/camera/1/sampled/hands/detections` |
| `segment.mcap` | `/ego/camera/1/segment/{groups,raw,sampled,steps,stretches,tasks}` |

Naming used in this workspace: `<prefix>_merged.mcap` beside the inputs, or
`merged_sampleframes+handsdetect+segment.mcap` when the inputs aren't
prefix-named. Never overwrite an existing merged file without checking what it
was made from first — a same-named file may hold other channels.

## Rules the script enforces

- Channels deduped by topic; a topic carrying a **different schema or encoding**
  in another input aborts (aliasing it to the first would mislabel messages).
- Schemas deduped by `(name, encoding, data)`.
- Metadata records are carried over, but a **duplicate name is dropped** with a
  warning: every visio stage mcap carries its own `visio.derived`, so only the
  first input's survives. Stage records with distinct names (`visio.sample_frames`,
  `visio.segment`) are all kept.
- Writes `<out>.part` and renames at the end — a killed merge never leaves a
  short file under the output name. Leftovers named `<input>.mcap.XXXXXXXX` are
  from other tools; delete them.
- Refuses to publish when the messages written don't match the inputs' summary
  counts.

## Not merged

`*.manifest.json` — one per stage run, describing that stage only. Keep them
beside the merged file; they are the lineage record.

## Check the script still works

```bash
python ~/.agents/skills/mcap-merge/merge.py --selftest
```

Builds two throwaway mcaps in a temp dir and asserts ordering, metadata dedupe
and the topic-clash refusal.
