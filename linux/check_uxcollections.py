"""Check public GLib collection entry points against their declared C ABI."""
import ctypes as c
from math import isclose, sqrt
from pathlib import Path
import re


def check_collections(call):
    header = Path(__file__).resolve().parents[1] / 'runtime_ext/uxcollections/uxcollections.h'
    types = {'void': None, 'void*': c.c_void_p, 'int': c.c_int, 'int64_t': c.c_int64,
             'const char*': c.c_char_p, 'double': c.c_double}
    signatures = {}
    for line in header.read_text().splitlines():
        if line.startswith('UXC_API '):
            result, name, params = re.fullmatch(r'UXC_API (.+?) (\w+)\((.*)\);', line).groups()
            args = [] if params == 'void' else [types[t.strip()] for t in params.split(',')]
            signatures[name] = types[result], args
    seen = set()

    def run(action, *values, expect=None):
        name = action if action.startswith('uxcollections_') else 'uxc_' + action
        result, args = signatures[name]
        if len(values) != len(args):
            raise ValueError(name)
        value = call('uxcollections', name, result, args, *values)
        seen.add(name)
        if result == c.c_void_p and not value:
            raise RuntimeError(name)
        if expect is not None and not (isclose(value, expect) if isinstance(expect, float) else value == expect):
            raise ValueError(f'{name}: {value!r} != {expect!r}')
        return value

    def consume(kind, handle, count):
        run(kind + '_count', handle, expect=count)
        run(kind + '_free', handle)

    run('uxcollections_version', expect=1)
    run('uxcollections_uses_glib', expect=1)
    samples = [('i64', 2**45), ('f64', -2.5), ('str', 'Türkçe'.encode())]
    seq = run('list_new')
    for tag, (suffix, value) in enumerate(samples, 1):
        run('list_push_' + suffix, seq, value)
        run('list_get_kind', seq, 0, expect=tag)
        run('list_set_' + suffix, seq, 0, value, expect=1)
        run('list_insert_at_' + suffix, seq, 0, value, expect=1)
        run('list_get_' + suffix, seq, 0, expect=value)
        run('list_contains_' + suffix, seq, value, expect=1)
        run('list_index_of_' + suffix, seq, value, expect=0)
        run('list_count_value_' + suffix, seq, value, expect=2)
        run('list_remove_at', seq, 1, expect=1)
        run('list_clear', seq)
    for value in (3, 1, 2, 2):
        run('list_push_i64', seq, value)
    run('list_sort', seq)
    run('list_join', seq, b',', expect=b'1,2,2,3')
    run('list_reverse', seq)
    run('list_get_i64', seq, 0, expect=3)
    for op, expected in dict(sum=8, average=2, min=1, max=3, range=2, median=2, mode=2,
                             variance=0.5, stddev=sqrt(0.5), stderr=sqrt(0.5)/2).items():
        run('list_' + op, seq, expect=expected)
    run('list_percentile', seq, 50, expect=2)
    consume('list', run('list_unique', seq), 3)
    part = run('list_slice', seq, 1, 3)
    run('list_extend', part, seq)
    run('list_extend', part, part)
    consume('list', part, 12)
    consume('list', run('list_clone', seq), 4)
    words = run('list_split_to_list', b'zoo,alpha', b',')
    run('list_sort_alpha', words)
    for op, expected in [('to_upper', b'ALPHA'), ('to_lower', b'alpha'),
                         ('capitalize', b'Alpha'), ('trim', b'alpha')]:
        mapped = run('list_' + op, words)
        run('list_get_str', mapped, 0, expect=expected)
        consume('list', mapped, 2)
    for op, needle in [('by_prefix', b'al'), ('by_suffix', b'oo'), ('contains', b'ph')]:
        consume('list', run('list_filter_' + op, words, needle), 1)

    for kind in ('stack', 'queue', 'deque'):
        obj = run(kind + '_new')
        for end in (['_front', '_back'] if kind == 'deque' else ['']):
            for tag, (suffix, value) in enumerate(samples, 1):
                run(kind + '_push' + end + '_' + suffix, obj, value)
                run(kind + '_contains_' + suffix, obj, value, expect=1)
                run(kind + '_peek' + end + '_kind', obj, expect=tag)
                run(kind + '_peek' + end + '_' + suffix, obj, expect=value)
                run(kind + '_pop' + end + '_' + suffix, obj, expect=value)
            run(kind + '_push_range' + end, obj, seq)
            if kind == 'deque':
                run('deque_rotate', obj, 1)
            consume(kind, run(kind + '_clone', obj), 4)
            consume('list', run(kind + '_to_list', obj), 4)
            run(kind + '_clear', obj)
            run(kind + '_is_empty', obj, expect=1)
        consume(kind, obj, 0)

    for kind in ('tree', 'dict'):
        obj = run(kind + '_new')
        for tag, (suffix, value) in enumerate(samples, 1):
            key = suffix.encode()
            run(kind + '_set_' + suffix, obj, key, value)
            run(kind + '_has', obj, key, expect=1)
            run(kind + '_get_kind', obj, key, expect=tag)
            run(kind + '_get_' + suffix, obj, key, expect=value)
            if kind == 'dict':
                run('dict_contains_value_' + suffix, obj, value, expect=1)
                run('dict_get_or_default_' + suffix, obj, b'missing', value, expect=value)
                run('dict_set_default_' + suffix, obj, b'missing', value, expect=value)
                run('dict_pop_' + suffix, obj, b'missing', expect=value)
        if kind == 'dict':
            run('dict_first_key', obj, expect=b'i64')
            run('dict_last_key', obj, expect=b'str')
            run('dict_key_at', obj, 1, expect=b'f64')
            for field in ('keys', 'values'):
                consume('list', run('dict_' + field + '_as_list', obj), 3)
            copy = run('dict_clone', obj)
            run('dict_equals', obj, copy, expect=1)
            run('dict_pop_first', copy, expect=1)
            run('dict_pop_last', copy, expect=1)
            run('dict_remove', copy, b'f64', expect=1)
            run('dict_is_empty', copy, expect=1)
            run('dict_update', copy, obj)
            consume('dict', run('dict_merge', obj, copy), 3)
            consume('dict', run('dict_invert', obj), 3)
            consume('dict', copy, 3)
            consume(kind, obj, 3)
        else:
            run('tree_height', obj, expect=2)
            run('tree_remove', obj, b'i64', expect=1)
            consume(kind, obj, 2)

    keys = run('set_new')
    run('set_add_range', keys, words)
    run('set_key_at', keys, 0, expect=b'alpha')
    run('set_contains', keys, b'zoo', expect=1)
    consume('list', run('set_to_list', keys), 2)
    other = run('set_clone', keys)
    run('set_equals', other, keys, expect=1)
    run('set_add', other, b'extra')
    run('set_is_superset_of', other, keys, expect=1)
    run('set_is_subset_of', keys, other, expect=1)
    run('set_is_disjoint', keys, other, expect=0)
    for op, count in [('union', 3), ('intersect', 2), ('difference', 1), ('symmetric_difference', 1)]:
        consume('set', run('set_' + op, other, keys), count)
    run('set_remove_range', other, words)
    run('set_pop', other, expect=b'extra')
    run('set_is_empty', other, expect=1)
    run('set_remove', keys, b'zoo', expect=1)
    consume('set', keys, 1)
    consume('set', other, 0)
    consume('list', words, 2)
    consume('list', seq, 4)

    parent = run('node_new_str', b'root')
    child = run('node_append_child_str', parent, b'leaf')
    run('node_child_count', parent, expect=1)
    run('node_depth', child, expect=2)
    run('node_max_height', parent, expect=2)
    run('node_get_str', child, expect=b'leaf')
    run('node_free', child)
    run('node_child_count', parent, expect=0)
    child = run('node_append_child_str', parent, b'branch')
    run('node_append_child_str', child, b'leaf')
    run('node_free', parent)
    run('graph_backend_available', expect=1)
    if run('dataframe_backend_available') not in (0, 1):
        raise ValueError('dataframe backend')
    if seen != signatures.keys():
        raise ValueError(sorted(signatures.keys() - seen))
    print('PASS uxcollections', len(seen))
