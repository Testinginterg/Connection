"""Apply the Connection path extension to a separate speed- and social-enabled provider source tree."""
from pathlib import Path
import shutil

def sub(s,old,new,n=1):
    if s.count(old)!=n: raise ValueError(('Unexpected source',old,s.count(old)))
    return s.replace(old,new)

def patch(root):
    src=Path(root)/'src'
    here=Path(__file__).resolve().parent
    cpp=src/'OStimGTA.cpp'
    engine=src/'external_api_engine.inc'
    thread=src/'ostim_thread.h'
    a,b,c=[f.read_text('utf8') for f in (cpp,engine,thread)]
    c=sub(c,'std::string social_;','std::string social_;\n    bool connectionFlow_=false;')
    c=sub(c,'bool isSocial() const','bool isConnectionFlow() const { return connectionFlow_; }\n    bool isSocial() const')
    c=sub(c,'const ThreadCallbacks& cb, const std::string& social = {})','const ThreadCallbacks& cb, const std::string& social = {}, bool flow=false)')
    c=sub(c,'social_ = social;', 'social_ = social;\n        connectionFlow_=flow;')
    c=sub(c,'social_.clear();','social_.clear();\n        connectionFlow_=false;')
    c=sub(c,'if (!social.empty()) { actors_.clear(); return false; }','if (flow) { actors_.clear(); return false; }\n            if (!social.empty()) { actors_.clear(); return false; }')
    c=sub(c,'a, isSocial() || resetPositionOnEnd_', 'a, isSocial() || isConnectionFlow() || resetPositionOnEnd_')
    c=sub(c,'if (isSocial()) {\n            phaseSec_', '''if (isConnectionFlow()) {
            if (!paused_) phaseSec_ += dtSec * currentPlaybackSpeed();
            publishSnapshot();
            return;
        }
        if (isSocial()) {
            phaseSec_''')
    c=sub(c,'const bool  loopNode  = !currentNode_->isTransition;', 'const bool  loopNode  = !isConnectionFlow() && !currentNode_->isTransition;')
    c=sub(c,'if (currentNode_->isTransition) maxDur =','if (isConnectionFlow() || currentNode_->isTransition) maxDur =')
    c=sub(c,'if (!isSocial() && autoUndress_)','if (!isSocial() && autoUndress_ && !isConnectionFlow())')
    c=sub(c,'if (!isSocial() && undressAtStart_ &&','if (!isSocial() && undressAtStart_ && !isConnectionFlow() &&')
    j=c.index('void washActorsDirt(')
    c=c[:j]+c[j:].replace('if (isSocial()) return;', 'if (isSocial() || isConnectionFlow()) return;',1)

    a=sub(a,'#include "external_api.h"','#include "external_api.h"\n#include "connection_paths.h"')
    a=sub(a,'const bool graphOk = g_graph.load(g_cfg.dataDir);','''const bool graphOk = g_graph.load(g_cfg.dataDir);
    if (graphOk && !g_cfg.dataDir.empty()) {
        const bool ready=connection_flow::catalog.load(pjoin(g_cfg.dataDir,"Connection"));
        if (ready) {
            // Change the starting point across game sessions without breaking authored order.
            const auto seed=GetTickCount64();
            for (auto& entry:connection_flow::catalog.pools) {
                auto rotate=[&](auto& rows) {
                    if (rows.size()>1) std::rotate(rows.begin(),rows.begin()+seed%rows.size(),rows.end());
                };
                rotate(entry.second.series);
                rotate(entry.second.singles);
            }
        }
        logLine(ready?"[Connection] paths ready":"[Connection] paths absent or invalid");
    }''')
    a=sub(a,'const std::string& social = {}) {\n    if (g_thread.isSocial()) return false;', '''const std::string& social = {}, bool flow=false, bool imported=false) {
    if (g_thread.isSocial() || g_thread.isConnectionFlow()) return false;
    if (flow && (!social.empty() || !explicitNode || !preserveSlotOrder ||
        !suppressAutoFurniture || g_thread.isActive() || peds.size()!=2)) return false;''')
    a=sub(a,'if (!social.empty()) return false;','if (flow || !social.empty()) return false;')
    a=sub(a,'if (!social.empty()) {','if (flow || !social.empty()) {',2)
    a=sub(a,'const bool ok = g_thread.start(peds, furnPtr, startNode, g_graph, g_alignDB, callbacks, social);','''if (flow) {
        connection_flow::clipFailed=false;
        callbacks.onPlayAnim=[imported](int slot, Ped ped, const std::string& stem,
                                       float phase,float speed,bool,bool blend) {
            auto clip=(imported?connection_flow::catalog.cache:g_animCache).get(stem);
            if (!clip || !clip->valid() || (imported && clip->sourceRig()!=1) ||
                !g_skelMgr.setActorAnim(slot,ped,clip,phase,speed,false,blend,nullptr)) {
                connection_flow::clipFailed=true;
                g_skelMgr.clearActor(ped);
            }
        };
    }
    auto& source=imported?connection_flow::catalog.graph:g_graph;
    const bool ok = g_thread.start(peds,furnPtr,startNode,source,g_alignDB,callbacks,social,flow);''')
    a=sub(a,'if (!g_skelMgr.getActorSkelObj(ped)) {\n                g_thread.stop(false);','if ((flow && connection_flow::clipFailed) || !g_skelMgr.getActorSkelObj(ped)) {\n                g_thread.stop(false);')
    a=sub(a,'if (g_thread.isSocial()) {','if (g_thread.isSocial() || g_thread.isConnectionFlow()) {',2)
    a=sub(a,'else if (!g_socialInput.load()) tickSequences(dtSec);','else if (g_thread.isConnectionFlow()) extapi_engine::checkFlow();\n            else if (!g_socialInput.load()) tickSequences(dtSec);')

    b=sub(b,'std::string      social;', 'std::string      social;\n    connection_flow::Path path;\n    std::string pool;')
    b=sub(b,'static bool resolve(const std::string& json, Resolved& r) {','#include "connection_run.inc"\n\nstatic bool resolve(const std::string& json, Resolved& r) {')
    b=sub(b,'if (r.origin.empty() || r.origin.size() > 48)', '''if (r.social.empty() && social_lock::origin(r.origin) && !resolveFlow(r)) return false;
    if (r.origin.empty() || r.origin.size() > 48)''')
    b=sub(b,'r.suppressAutoFurniture, r.social))','r.suppressAutoFurniture, r.social, !r.path.empty(), !r.pool.empty()))')
    b=sub(b,'track(0, GetTickCount64());\n        return hub.complete(c, true, g_tracks[0].id, "", "");','''track(0, GetTickCount64());
        if (!r.path.empty()) {
            flowPair=r.peds;
            connection_flow::session={r.path,g_tracks[0].id,r.origin};
            if (!r.pool.empty()) ++connection_flow::catalog.pools.at(r.pool).count;
            logLine("[Connection] sequence started");
        }
        return hub.complete(c, true, g_tracks[0].id, "", "");''')
    b=sub(b,'if (th.isSocial() && c.op!=Op::Stop)', 'if (th.isConnectionFlow() && c.op!=Op::Stop) return no("unsupported","sequence is locked");\n    if (th.isSocial() && c.op!=Op::Stop)')
    b=sub(b,'if (th.isSocial()) return "[]";','if (th.isSocial() || th.isConnectionFlow()) return "[]";')
    b=sub(b,'if (th.isSocial()) return 0LL;', 'if (th.isSocial() || th.isConnectionFlow()) return 0LL;')
    for name in ['connection_run.inc','connection_paths.h']:
        shutil.copyfile(here/name,src/name)
    for f,s in zip((cpp,engine,thread),(a,b,c)):
        f.write_bytes(s.encode('utf8'))

if __name__=='__main__':
    import sys
    patch(sys.argv[1])
