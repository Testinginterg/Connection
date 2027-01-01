// SPDX-License-Identifier: GPL-3.0-only
// Called only after the normal external API agreement and adult checks.
static bool resolveFlow(Resolved& r) {
    using namespace connection_flow;
    if (r.peds.size()!=2 || !r.hasPlayer || r.hasAnchor || g_ui.isMenuOpen() ||
        g_seqPlayer.active() || g_seqRecorder.active() || g_tracks[0].active)
        return r.fail("scene_active","Close other scenes and the OStim menu first.");
    const auto a=nat::getEntityCoords(r.peds[0]);
    const auto b=nat::getEntityCoords(r.peds[1]);
    if (!social_lock::withinReach(a.x-b.x,a.y-b.y,a.z-b.z) ||
        nat::isPedInAnyVehicle(r.peds[0],true) || nat::isPedInAnyVehicle(r.peds[1],true))
        return r.fail("bad_participants","Stand together on level ground.");
    r.suppressAutoFurniture=true;
    if (r.node) {
        // A specific existing preference has its own prevalidated slot order.
        if (!r.slotsFixed || !r.node->furnitureType.empty())
            return r.fail("incompatible_animation","A ground pairing is required.");
        for (int i=0;i<2;i++) {
            auto clip=g_animCache.get(g_graph.animFileFor(*r.node,r.node->defaultSpeed,i));
            if (!clip || !clip->valid()) return r.fail("animation_not_found","Missing pairing clip.");
        }
        r.path={r.node};
        return true;
    }
    if (!catalog.loaded) return r.fail("no_scenes","Connection paths are unavailable.");
    std::string place="none";
    if (g_hasSelectedFurniture && g_selectedFurniture.valid && g_selectedFurniture.type!="none" &&
        !g_selectedFurniture.type.empty()) {
        const auto& f=g_selectedFurniture;
        if (!f.entity.valid() || !nat::doesEntityExist(f.entity))
            return r.fail("bad_anchor","Select a valid surface or current ground.");
        const auto pos=nat::getEntityCoords(f.entity);
        auto close=[&](const Vector3& q){
            const float x=f.pos.x-q.x,y=f.pos.y-q.y;
            return x*x+y*y<=6.25f && std::fabs(f.pos.z-q.z)<=1.4f;
        };
        if (!close(a) || !close(b) || !(std::hypot(pos.x-f.pos.x,pos.y-f.pos.y)<.25f) ||
            !(std::fabs(pos.z-f.pos.z)<1.6f))
            return r.fail("bad_anchor","Stand next to the selected surface.");
        place=f.type;
        if (place=="bed") {
            Vector3 lo{},hi{};
            if (!nat::getModelDimensions(nat::getEntityModel(f.entity),lo,hi))
                return r.fail("bad_anchor","Unknown bed size.");
            place=bedType(std::fabs(hi.x-lo.x),std::fabs(hi.y-lo.y));
        } else if (place!="chair" && place!="bench") {
            return r.fail("bad_anchor","Select a supported surface.");
        }
        r.hasAnchor=true;
        r.anchorSpot=f;
    }
    auto sex=[](Ped p){return vicepeds::isPedFemaleSmart(p)?'f':'m';};
    std::string roles{sex(r.peds[0]),sex(r.peds[1])};
    r.pool=place+"/"+roles;
    auto found=catalog.pools.find(r.pool);
    if (found==catalog.pools.end() && roles[0]!=roles[1]) {
        std::swap(roles[0],roles[1]);
        std::swap(r.peds[0],r.peds[1]);
        r.pool=place+"/"+roles;
        found=catalog.pools.find(r.pool);
    }
    if (found==catalog.pools.end()) return r.fail("incompatible_animation","No path fits this pair and surface.");
    auto path=found->second.peek();
    if (!path || !catalog.ready(*path)) return r.fail("animation_not_found","Check both clips for every stage.");
    r.path=*path;
    r.node=r.path.front();
    r.slotsFixed=true;
    return true;
}

static std::vector<Ped> flowPair;
static void checkFlow() {
    using namespace connection_flow;
    auto& s=session;
    auto& t=g_tracks[0];
    const auto& actors=g_thread.actors();
    const auto& f=g_thread.furniture();
    bool ok=!clipFailed && t.active && t.id==s.scene && t.origin==s.origin &&
        s.index<s.nodes.size() && g_thread.currentNode()==s.nodes[s.index] &&
        actors.size()==2 && t.peds.size()==2 && t.peds==flowPair && !g_thread.isAutoMode() &&
        !g_seqPlayer.active() && !g_seqRecorder.active() &&
        (!f.entity.valid() || nat::doesEntityExist(f.entity));
    bool player=false;
    for (size_t i=0;ok && i<2;++i) {
        const auto& actor=actors[i];
        ok=actor.ped==t.peds[i] && safety::isAdultLivingHumanPed(actor.ped) &&
           !nat::isPedInAnyVehicle(actor.ped,true) && g_skelMgr.getActorSkelObj(actor.ped)!=0;
        player=player || actor.ped==nat::playerPedId();
    }
    auto action=s.step(ok && player,g_thread.isPaused(),g_thread.sceneClipProgress(),g_thread.sceneElapsedSec());
    if (action==connection_flow::Action::Hold) return;
    if (action==connection_flow::Action::Advance && g_thread.changeNode(s.nodes[s.index]) && !clipFailed) return;
    s.done=true;
    t.elapsed=g_thread.sceneElapsedSec();
    const bool complete=action==connection_flow::Action::Finish;
    g_endReason[0]=complete?"connection_complete":"connection_interrupted";
    logLine(complete?"[Connection] sequence complete":"[Connection] sequence interrupted");
    stopActiveScene(false);
}
