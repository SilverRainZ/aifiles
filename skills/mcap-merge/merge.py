#!/usr/bin/env python3
"""Merge N MCAP files into one, interleaved by log_time.

Channels are deduped by topic; a topic that carries a different schema or
encoding in another input aborts the merge (aliasing it to the first would
mislabel its messages). Metadata records are carried over, except a name that
already appeared — every visio stage mcap has its own ``visio.derived``, so
only the first input's survives.

  python merge.py out.mcap a.mcap b.mcap [c.mcap ...]
  python merge.py --selftest

Needs the ``mcap`` package (``pip install mcap``); system python3 has it here.
"""

import contextlib
import heapq
import os
import sys

from mcap.reader import make_reader
from mcap.writer import Writer


def messages(path):
    """(log_time, schema, channel, message) tuples of one file, log_time order."""
    with open(path, 'rb') as fh:
        for schema, channel, message in make_reader(fh).iter_messages():
            yield (message.log_time, schema, channel, message)


def expected_count(path):
    """Message count from the file's summary, or None when it has none."""
    with open(path, 'rb') as fh:
        stats = make_reader(fh).get_summary().statistics
    return stats.message_count if stats else None


def _write(tmp, inputs):
    schemas = {}  # (name, encoding, data) -> schema id
    channel_ids = {}  # topic -> channel id
    channel_key = {}  # topic -> (message_encoding, schema id), the clash guard
    kept, dropped = [], []
    written = 0
    with open(tmp, 'wb') as fh:
        writer = Writer(fh)
        writer.start()
        merged = heapq.merge(*(messages(p) for p in inputs), key=lambda t: t[0])
        for _log_time, schema, channel, message in merged:
            schema_id = 0
            if schema is not None:
                skey = (schema.name, schema.encoding, schema.data)
                if skey not in schemas:
                    schemas[skey] = writer.register_schema(
                        name=schema.name, encoding=schema.encoding, data=schema.data
                    )
                schema_id = schemas[skey]
            ckey = (channel.message_encoding, schema_id)
            if channel.topic not in channel_ids:
                channel_ids[channel.topic] = writer.register_channel(
                    topic=channel.topic,
                    message_encoding=channel.message_encoding,
                    schema_id=schema_id,
                    metadata=dict(channel.metadata or {}),
                )
                channel_key[channel.topic] = ckey
            elif channel_key[channel.topic] != ckey:
                raise ValueError(
                    f'topic {channel.topic!r} carries another schema/encoding in '
                    'one of the inputs — merging would mislabel its messages'
                )
            writer.add_message(
                channel_id=channel_ids[channel.topic],
                log_time=message.log_time,
                data=message.data,
                publish_time=message.publish_time,
                sequence=message.sequence,
            )
            written += 1
        for path in inputs:
            with open(path, 'rb') as fh:
                for record in make_reader(fh).iter_metadata():
                    if record.name in kept:
                        dropped.append(record.name)
                        continue
                    kept.append(record.name)
                    writer.add_metadata(name=record.name, data=dict(record.metadata))
        writer.finish()
    return written, len(channel_ids), kept, dropped


def merge(out, inputs):
    tmp = out + '.part'  # a killed merge must not leave a short file as the output
    try:
        written, channels, kept, dropped = _write(tmp, inputs)
        counts = [expected_count(p) for p in inputs]
        if all(c is not None for c in counts) and sum(counts) != written:
            raise ValueError(f'wrote {written} messages, inputs hold {sum(counts)}')
    except BaseException:
        with contextlib.suppress(FileNotFoundError):
            os.unlink(tmp)
        raise
    os.replace(tmp, out)
    print(f'{written} messages, {channels} channels -> {out}')
    print(f'  metadata kept: {kept}')
    if dropped:
        print(f'  metadata dropped, duplicate name: {sorted(set(dropped))}')


def _selftest():
    import tempfile

    def make(path, base, encoding='json', meta=None):
        with open(path, 'wb') as fh:
            w = Writer(fh)
            w.start()
            sid = w.register_schema(name='S', encoding='jsonschema', data=b'{}')
            cid = w.register_channel(
                topic='t', message_encoding=encoding, schema_id=sid
            )
            for i in range(3):
                w.add_message(
                    channel_id=cid, log_time=base + i * 10, data=b'{}', publish_time=0
                )
            if meta:
                w.add_metadata(name=meta, data={'a': '1'})
            w.finish()

    with tempfile.TemporaryDirectory() as d:
        a, b, c = (os.path.join(d, n + '.mcap') for n in 'abc')
        out, bad = os.path.join(d, 'm.mcap'), os.path.join(d, 'bad.mcap')
        make(a, 0, meta='visio.derived')
        make(b, 5, meta='visio.derived')
        merge(out, [a, b])
        with open(out, 'rb') as fh:
            log_times = [m.log_time for _, _, m in make_reader(fh).iter_messages()]
        assert log_times == [0, 5, 10, 15, 20, 25], log_times
        with open(out, 'rb') as fh:
            names = [r.name for r in make_reader(fh).iter_metadata()]
        assert names == ['visio.derived'], names
        make(c, 0, encoding='protobuf')
        try:
            merge(bad, [a, c])
        except ValueError as e:
            assert 'another schema/encoding' in str(e)
        else:
            raise AssertionError('clashing topic encoding was not refused')
        assert not os.path.exists(bad + '.part')
        print('selftest ok')


if __name__ == '__main__':
    if sys.argv[1:2] == ['--selftest']:
        _selftest()
    else:
        merge(sys.argv[1], sys.argv[2:])
