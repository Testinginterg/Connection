# SPDX-License-Identifier: GPL-3.0-only
"""Extend a separate provider source tree after patch_paths.py has been applied."""
from pathlib import Path
import shutil
def sub(src,key,value):
    if src.count(key)!=1:
        raise ValueError('Unexpected provider source near '+key[:55])
    return src.replace(key,value)

def patch(root):
    src=Path(root)/'src'
    main=src/'OStimGTA.cpp'
    engine=src/'external_api_engine.inc'
    a=main.read_text('utf8')
    b=engine.read_text('utf8')
    a=sub(a,'#include "connection_paths.h"','#include "connection_paths.h"\n#include "connection_memory.h"')
    a=sub(a,'if (ready) {\n            // Change the starting', '''if (ready) {
            const bool indexed=connection_flow::memories.load(pjoin(g_cfg.dataDir,"Connection"),connection_flow::catalog);
            logLine(indexed?"[Connection] memory categories ready":"[Connection] memory index unavailable");
            // Change the starting''')
    b=sub(b,'if (g_endReason[g].empty() || reason=="social_complete")','if (g_endReason[g].empty() || reason=="social_complete" || reason=="connection_complete")')
    start=b.index('    hub.emit("scene.ended", ev(t).str("reason"')
    end=b.index('    if (g_cfg.redressOnEnd)',start)
    original=b[start:end]
    assert original.count('hub.emit(')==1 and 'boolean("socialCompleted", reason=="social_complete")' in original
    b=b[:start]+'''    auto ended=ev(t);
    ended.str("reason",reason).number("durationSec",t.elapsed).boolean("hadAftercare",t.aftercare)
         .boolean("socialCompleted", reason=="social_complete")
         .str("origin",t.origin).raw("participants",extapi::arrayOf(who));
    if (g==0 && reason=="connection_complete" && t.peds.size()==2 && t.peds[0]!=t.peds[1] &&
        t.elapsed>0 && std::isfinite(t.elapsed) && social_lock::origin(t.origin) &&
        safety::isAdultLivingHumanPed(t.peds[0]) && safety::isAdultLivingHumanPed(t.peds[1])) {
        const auto player=nat::playerPedId();
        const int slot=t.peds[0]==player?0:(t.peds[1]==player?1:-1);
        const auto proof=connection_flow::memories.receipt(connection_flow::session,t.id,t.origin,reason,slot,t.furnType);
        if (!proof.path.empty()) ended.str("connectionTrace",proof.path).str("connectionActions",proof.actions);
    }
    hub.emit("scene.ended",ended.done());
'''+b[end:]
    shutil.copyfile(Path(__file__).with_name('connection_memory.h'),src/'connection_memory.h')
    main.write_bytes(a.encode('utf8'))
    engine.write_bytes(b.encode('utf8'))
if __name__=='__main__':
    import sys
    patch(sys.argv[1])
