// SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include "connection_paths.h"

namespace connection_flow {
struct Trace {
    std::string path,actions;
};
inline std::string category(const std::string& value) {
    static const std::map<std::string,std::string> known={
        {"teasing / kiss","kiss"},{"teasing / hug","embrace"},{"teasing / kiss, hug","embrace"},
        {"teasing / cuddle","cuddle"},{"teasing / hold hands","hold_hands"},{"teasing / dance","dance"},
        {"teasing / massage","massage"},{"teasing","teasing"},{"vaginal","vaginal"},{"oraljob","oral"},
        {"anal","anal"},{"handjob","manual"},{"footjob","feet"},{"climax","climax"}
    };
    auto it=known.find(value);
    return it!=known.end()?it->second:"other";
}
inline std::string preference(const std::string& value) {
    static const std::map<std::string,std::string> ids={
        {"ostim2pstandingcuddlefrombehindmf","cling"},{"ostim2pstandingholdingchinkissmf","guide"},
        {"ostim2pmissionarykissfootmf","feet"},{"ostim2pcowgirlholdinghipmf","lead"},
        {"ostim2pstandingkissembracemf","embrace"}
    };
    auto it=ids.find(value);
    return it==ids.end()?std::string{}:it->second;
}
struct MemoryIndex {
    std::map<std::string,std::string> actions;
    bool load(const std::string& dir,const Catalog& library) {
        actions.clear();
        ostim::JsonValue data;
        if (!library.loaded || !ostim::loadJsonFile(dir+"/catalog/catalog.json",data) ||
            data["schema"].asNumber()!=1 || data["scenes"].asArray().size()>50000) return false;
        std::map<std::string,std::string> pending;
        for (const auto& row:data["scenes"].asArray()) {
            auto status=row["status"].asString();
            if (status!="Sequence" && status!="Single") continue;
            auto id=row["id"].asString();
            if (!validId(id) || !pending.emplace(id,category(row["activity"].asString())).second) return false;
        }
        size_t count=0;
        for (const auto& pair:library.pools)
            for (auto group:{&pair.second.series,&pair.second.singles})
                for (const auto& path:*group) for (auto n:path) {
                    if (!pending.count(n->id)) return false;
                    ++count;
                }
        if (pending.size()!=count || !count) return false;
        actions.swap(pending);
        return true;
    }
    Trace receipt(const Session& s,const std::string& id,const std::string& origin,
        const std::string& reason,int slot,const std::string& surface) const {
        if (reason!="connection_complete" || !s.done || s.index!=s.nodes.size() ||
            s.nodes.empty() || s.nodes.size()>5 || s.scene!=id || s.origin!=origin ||
            id.empty() || origin.empty() || slot<0 || slot>1) return {};
        auto place=surface.empty()?std::string("none"):surface;
        if (place!="none" && place!="bed" && place!="chair" && place!="bench") return {};
        Trace trace{std::to_string(slot)+"|"+place+"|",{}};
        std::set<std::string> seen;
        for (auto n:s.nodes) {
            if (!n || (n->furnitureType.empty()?"none":n->furnitureType)!=place ||
                !seen.insert(n->id).second) return {};
            auto it=actions.find(n->id);
            auto action=it==actions.end()?preference(n->id):it->second;
            if (action.empty() || (it==actions.end() && s.nodes.size()!=1)) return {};
            if (!trace.actions.empty()) { trace.path+=','; trace.actions+=','; }
            trace.path+=n->id;
            trace.actions+=action;
        }
        return trace;
    }
};
inline MemoryIndex memories;
}
