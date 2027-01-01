"""Compile finite, forward-only candidate paths from offline OAnim metadata.

Input is a validated Sims 4 conversion inventory. Seams are evaluated in the
same anchor space for both participants. Runtime ownership, consent and
adult actor checks remain the provider's responsibility.
"""
import collections
import hashlib
import math
import pathlib
import re
import struct

_NUMBER = re.compile(r"^(.{3,}?)\s*[_ .:-]\s*(?:(?:stage|part|phase|pt|step)[ _.-]*)?(\d{1,2})(?:\s*[:(_-].*)?$")
_HEADER = struct.Struct('<4sIIffIHHf4I')
# Root position, relative displacement, root degrees, body RMS and worst
# major-bone angle. Stricter bounds for less certain author intent.
_LIMITS = ((.19, .20, 37, 26, 69), (.14, .16, 29, 20, 57), (.09, .11, 19, 13, 39))


def _key(value):
    return ' '.join(value.casefold().split()) if isinstance(value, str) else ''


def _number(name):
    match = _NUMBER.fullmatch(_key(name))
    if match:
        stem = re.sub(r'[\s_-]+', ' ', match[1]).strip()
        if len(stem) >= 3 and any(c.isalpha() for c in stem):
            return stem, int(match[2])


def _unit(q, scale):
    length = math.hypot(*q)
    if not .999 * scale <= length <= 1.001 * scale:
        raise ValueError('rotation')
    return tuple(v / length for v in q)


def _read(path, digest, seconds):
    data = path.read_bytes()
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError('changed clip')
    magic, ver, flags, dur, fps, nf, nb, na, height, rig, x, y, z = _HEADER.unpack_from(data)
    if ((magic, ver, rig, na, x, y, z) != (b'OANM', 2, 1, 0, 0, 0, 0)
            or nb not in (52, 56) or flags not in (1, 3) or nf < 2
            or not (math.isclose(dur, seconds, abs_tol=.00011) and .01 < fps < 241
                    and abs(dur * fps - nf + 1) <= .501)):
        raise ValueError('clip header')
    start, stride = 48 + nb*4, 40 + nb*8
    if (len(data) != start + stride*nf or
            struct.unpack_from('<%dI' % nb, data, 48) != tuple(range(nb))):
        raise ValueError('clip layout')

    def endpoint(frame):
        off = start + frame * stride
        t = struct.unpack_from('<10f', data, off)
        if not all(math.isfinite(v) for v in t):
            raise ValueError('transform')
        bones = tuple(_unit(q, 32767.) for q in struct.iter_unpack('<4h', data[off+40:off+stride]))
        return t[:3], _unit(t[3:7], 1.), t[7:], bones

    return endpoint(0), endpoint(nf - 1)


def _angle(a, b):
    return math.degrees(2 * math.acos(min(1., abs(sum(x*y for x, y in zip(a, b))))))


def _cost(a, b, kind):
    # Reject both absolute jumps and two small jumps in opposing directions.
    pos, rel, turn, rms, worst = _LIMITS[kind]
    displacement = []
    total = 0.
    for (_, end), (start, _) in zip(a, b):
        d = math.dist(end[0], start[0])
        if d > pos or abs(end[0][2]-start[0][2]) > pos*.68:
            return None
        displacement.append(tuple(x-y for x, y in zip(end[0], start[0])))
        rotation = _angle(end[1], start[1])
        if rotation > turn or math.dist(end[2], start[2]) > .075 or len(end[3]) != len(start[3]):
            return None
        angles = [_angle(x, y) for x, y in zip(end[3], start[3])]
        body = math.sqrt(sum(x*x for x in angles[:22])/22)
        if body > rms or max(angles[:22]) > worst or max(angles[22:]) > 100:
            return None
        total += d / pos + rotation / turn + body / rms + sum(angles[22:]) / (len(angles)-22) / 90
    relative = math.dist(*displacement)
    return total + relative/rel if relative <= rel else None


_SUPPORTED = frozenset("""
    FLOOR DOUBLE_BED SINGLE_BED BED MATTRESS SOFA LOVESEAT BENCH BENCH_OUTDOOR
    OTTOMAN CHAIR_DINING CHAIR_LIVING CHAIR_LOUNGE CHAIR_DESK CHAIR_STOOL STOOL
""".split())


def _eligible(r, p, venue, roles):
    d, slots = p['defn'], p['slots']
    return (r['quality'] == 'Review' and not r['notes'] and not r['annotations']
            and venue in _SUPPORTED and r['venue'] == ('floor' if venue == 'FLOOR' else 'furniture')
            and r['location'] == venue and d['locations'] == [venue]
            and (venue != 'FLOOR' or roles != 'male/female' or r.get('primary_floor') == 1)
            and roles in ('male/female', 'female/male', 'male/male', 'female/female')
            and r['role_pair'] == roles and r['age'] in ('unknown','adult declared')
            and r['category'] == d['category'] and r['category'] and r['activity'] != 'unknown'
            and r['id'] == p['id'] and r['source'] == p['package'] and p['package']
            and 0.5 <= r['seconds'] < 125
            and [(s['slot'], s['sex']) for s in slots] == list(enumerate(roles.split('/')))
            and slots[0]['actor'] != slots[1]['actor']
            and [a['actor_id'] for a in d['actors']] == [s['actor'] for s in slots]
            and r['clip0_sha256'] != r['clip1_sha256'])


def build(rows, plan, base, venue='FLOOR', roles='male/female'):
    """Return disjoint lists of 2–5 candidate IDs plus aggregate diagnostics."""
    base = pathlib.Path(base).resolve(strict=True)
    active, aliases, series, pool = {}, collections.defaultdict(set), collections.defaultdict(set), collections.defaultdict(set)
    bad = collections.Counter()
    # Include even unavailable IDs in disambiguation. A missing target is
    # never an invitation to play a different stage with a matching label.
    for sid, p in plan.items():
        d = p['defn']
        scope = p['package'], _key(d.get('author'))
        for field in ('stage_name', 'display_name'):
            name = _key(d.get(field))
            if name:
                aliases[scope, field, name].add(sid)
        number = _number(d.get('display_name'))
        if number:
            series[scope, number].add(sid)
    seen = set()
    for r in rows:
        sid = r['id']
        if sid in seen:
            raise ValueError('Duplicate scene ID')
        seen.add(sid)
        try:
            p = plan[sid]
            if not _eligible(r, p, venue, roles):
                bad['ineligible'] += 1
                continue
            d = p['defn']
            scope = p['package'], _key(d.get('author'))
            group = scope, tuple(s['actor'] for s in p['slots'])
            motion = r['clip0_sha256'], r['clip1_sha256']
            paths = [(base/(r['clip_prefix']+'_'+str(i)+'.oanim')).resolve(strict=True) for i in range(2)]
            if any(base not in x.parents or x.name != f'{sid}_{i}.oanim' for i,x in enumerate(paths)):
                raise ValueError('clip path')
            edge = tuple(_read(path, h, r['seconds']) for path,h in zip(paths, motion))
            refs = d.get('next_stages', [])
            if not isinstance(refs, list):
                raise ValueError('stage links')
            active[sid] = (r, group, motion, edge, refs, _number(d.get('display_name')))
            pool[group, r['activity']].add(sid)
        except (KeyError, TypeError, ValueError, OSError, struct.error):
            bad['invalid'] += 1

    edges = []
    authored = set()
    for sid, (r, group, motion, edge, refs, number) in active.items():
        scope = group[0]
        for ref in refs:
            key = _key(ref)
            targets = aliases.get((scope, 'stage_name', key)) or aliases.get((scope, 'display_name', key))
            if not targets or len(targets) != 1:
                bad['unresolved'] += 1
                continue
            dst = next(iter(targets))
            authored.add(dst)
            if dst in active:
                edges.append((0, sid, dst))
    for sid, (r, group, motion, edge, refs, number) in active.items():
        scope = group[0]
        if refs or sid in authored:
            continue
        if number and len(series[scope, number]) == 1:
            targets = series.get((scope, (number[0], number[1]+1)), ())
            if len(targets) == 1:
                dst = next(iter(targets))
                if dst in active and dst not in authored:
                    edges.append((1, sid, dst))
        elif not number and scope[1]:
            # Only same-author, same-activity pairs lacking a declared
            # progression can use the stricter pose-only fallback.
            for dst in pool[group, r['activity']]:
                if dst != sid and dst not in authored and not active[dst][4] and not active[dst][5]:
                    edges.append((2, sid, dst))

    ranked = []
    for kind, sid, dst in edges:
        a, b = active[sid], active[dst]
        if (a[1] != b[1] or a[2] == b[2] or sid == dst
                or a[0]['seconds'] + b[0]['seconds'] > 125):
            continue
        cost = _cost(a[3], b[3], kind)
        if cost is not None:
            ranked.append((kind, cost, sid, dst))
        else:
            bad['seam'] += 1

    # Each path has exactly one entry and one exit. A motion reused with
    # other tags can still be indexed, but never extends a path twice.
    paths, owners = {}, {}
    counts = collections.Counter()
    for kind, cost, a, b in sorted(ranked):
        left, right = paths.get(a, [a]), paths.get(b, [b])
        if left[-1] != a or right[0] != b or left is right:
            continue
        route = left + right
        if len(route) > 5 or sum(active[s][0]['seconds'] for s in route) > 125:
            continue
        motions = [active[s][2] for s in route]
        if len(set(motions)) < len(route) or any(owners.get(m, s) != s for m,s in zip(motions,route)):
            continue
        for sid,m in zip(route,motions):
            paths[sid] = route
            owners[m] = sid
        counts[('creator', 'series', 'pose')[kind]] += 1
    routes = sorted(v for k,v in paths.items() if v[0]==k)
    return routes, dict(venue=venue,roles=roles,indexed=len(rows), eligible=len(active), routed=len(paths), routes=len(routes),
                        links=dict(counts), rejected=dict(bad), lengths=dict(collections.Counter(map(len,routes))),
                        longest_seconds=round(max((sum(active[s][0]['seconds'] for s in path) for path in routes), default=0),4))


def _test():
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        base = pathlib.Path(tmp)
        rows = []
        plan = {}

        def add(i, *, where='FLOOR', sexes=('male','female'), title='', targets=(),
                package='pack', author='one', seconds=10., shift=0., bend=False):
            sid = f's{i}'
            row = dict(id=sid, venue='floor' if where=='FLOOR' else 'furniture', location=where,
                       quality='Review', notes='', annotations=0, primary_floor=int(where=='FLOOR'),
                       role_pair='/'.join(sexes), source=package, age='unknown', category='SOCIAL',
                       activity='social', seconds=seconds, clip_prefix=sid)
            slots = []
            for j, sex in enumerate(sexes):
                slots.append(dict(slot=j, actor=j, sex=sex))
                count = int(seconds*30)+1
                head = _HEADER.pack(b'OANM',2,3,seconds,30,count,52,0,1.,1,0,0,0)
                head += struct.pack('<52I', *range(52))
                q = struct.pack('<4h', 0,0,0,32767)
                bones = q*52
                if bend:
                    bones = q*7 + struct.pack('<4h',32767,0,0,0) + q*44
                pose = struct.pack('<10f', j*.45+shift,0,1.,0,0,0,1,0,0,.1) + bones
                middle = struct.pack('<10f', j*.45+shift,i*.001,1.,0,0,0,1,0,0,.1) + bones
                data = head + pose + middle*(count-2) + pose
                (base/f'{sid}_{j}.oanim').write_bytes(data)
                row[f'clip{j}_sha256'] = hashlib.sha256(data).hexdigest()
            rows.append(row)
            plan[sid] = dict(id=sid, package=package, slots=slots,
                             defn=dict(locations=[where], category='SOCIAL', author=author,
                                       actors=[dict(actor_id=0),dict(actor_id=1)], stage_name=sid,
                                       display_name=title, next_stages=list(targets)))
            return row

        def reset():
            rows.clear()
            plan.clear()

        def get(**kw):
            return build(rows,plan,base,**kw)[0]

        add(1,targets=['s2']);add(2,targets=['s3']);add(3,targets=['s1'])
        assert get() == [['s1','s2','s3']]
        assert get() == build(list(reversed(rows)),plan,base)[0]
        for field,value in [('quality','Inspect'), ('notes','warning'), ('annotations',1),
                            ('primary_floor',0), ('role_pair','male/unknown'), ('age','excluded marker')]:
            old = rows[1][field]
            rows[1][field] = value
            assert all('s2' not in path for path in get())
            rows[1][field] = old
        reset()
        add(1,title='Trial stage 1');add(2,title='Trial stage 2')
        assert get()==[['s1','s2']]
        plan['s1']['defn']['next_stages']=['missing']
        assert not get()
        reset()
        for i in range(1,10):
            add(i,targets=[f's{i+1}'])
        assert max(map(len,get()))==5
        reset()
        add(1,seconds=70);add(2,seconds=60)
        assert not get()
        for options in (dict(shift=.3), dict(bend=True), dict(author='other'),
                        dict(package='other'), dict(where='SOFA'), dict(sexes=('male','male'))):
            reset()
            add(1,targets=['s2']);add(2,**options)
            assert not get()
        reset()
        add(1);add(2)
        assert get()==[['s1','s2']]
        plan['s2']['slots'].reverse()
        assert not get()
        reset()
        for i in (1,2):
            add(i,where='SOFA',sexes=('female','female'))
        assert not get() and not get(venue='SOFA') and not get(venue='BENCH',roles='female/female')
        assert get(venue='SOFA',roles='female/female')==[['s1','s2']]
        (base/'s1_1.oanim').write_bytes(b'changed')
        assert not get(venue='SOFA',roles='female/female')
        reset()
        add(1,targets=['s2']);add(2);add(3)
        plan['s3']['defn']['stage_name']='s2'
        assert all('s1' not in path for path in get())
        reset()
        add(1);add(2)
        for i in [0,1]:
            (base/f's2_{i}.oanim').write_bytes((base/f's1_{i}.oanim').read_bytes())
            rows[1][f'clip{i}_sha256']=rows[0][f'clip{i}_sha256']
        assert not get()
        print('PASS authored, series, pose, slots, placement, flags, seams, duration, cycle, stale and duplicate checks')


if __name__ == '__main__':
    _test()
