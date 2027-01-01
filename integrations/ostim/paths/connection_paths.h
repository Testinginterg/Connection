// SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <sstream>
#include <fstream>
#include <set>
#include <map>
#include <cmath>

namespace connection_flow {
using Node = ostim::SceneNode;
using Path = std::vector<const Node*>;
struct Pool {
    std::vector<Path> series, singles;
    size_t count=0;
    const Path* peek() const {
        // Prefer curated series, periodically include a one-shot.
        if (!series.empty() && (singles.empty() || count%5!=4)) {
            auto i = singles.empty() ? count : count-count/5;
            return &series[i%series.size()];
        }
        if (singles.empty()) return nullptr;
        return &singles[(series.empty()?count:count/5)%singles.size()];
    }
};

inline bool validId(const std::string& s) {
    return s.size()==27 && s.compare(0,3,"cn_")==0 &&
        s.find_first_not_of("0123456789abcdef",3)==std::string::npos;
}
inline std::string surface(const std::string& key) {
    if (key=="double_bed" || key=="single_bed") return "bed";
    if (key=="none" || key=="bench" || key=="chair") return key;
    return {};
}
inline std::string bedType(float w,float d) {
    if (!std::isfinite(w) || !std::isfinite(d)) return {};
    float x=std::min(w,d),y=std::max(w,d);
    if (x<.85f || x>2.6f || y<1.65f || y>2.9f) return {};
    return x>=1.35f ? "double_bed" : "single_bed";
}
inline bool compatible(const Node* n,const std::string& place,const std::string& roles) {
    if (!n || !validId(n->id) || !n->hasAnimation || n->isTransition || !n->noRandomSelection ||
        n->actors.size()!=2 || !n->navigations.empty() || !n->actions.empty() ||
        n->speeds.size()!=1 || n->defaultSpeed!=0 || n->speeds.front().playbackSpeed!=1.f ||
        !std::isfinite(n->lengthSec) || n->lengthSec<.5f || n->lengthSec>125.f ||
        roles.size()!=2 || roles.find_first_not_of("mf")!=std::string::npos ||
        surface(place).empty() || (n->furnitureType.empty()?"none":n->furnitureType)!=surface(place)) return false;
    for (int i=0;i<2;++i)
        if (n->actors[i].intendedSex!=(roles[i]=='f'?"female":"male")) return false;
    return true;
}
struct Catalog {
    ostim::GraphTable graph;
    ostim::OAnimCache cache;
    std::map<std::string,Pool> pools;
    bool loaded=false;
    bool read(std::istream& in) {
        std::map<std::string,Pool> pending;
        std::set<std::string> used;
        std::string line;
        while (std::getline(in,line)) {
            if (line.size()>180 || used.size()>50000) return false;
            std::istringstream ss(line);
            std::string place,roles,id;
            if (!(ss>>place>>roles)) return false;
            Path p;
            double duration=0;
            while (ss>>id) {
                const auto* node=graph.findNode(id);
                if (p.size()>=5 || !compatible(node,place,roles) || id!=node->id ||
                    !used.insert(id).second || (duration+=node->lengthSec)>125.001) return false;
                for (int j=0;j<2;++j)
                    if (graph.animFileFor(*node,0,j)!=id+(j?"_1":"_0")) return false;
                p.push_back(node);
            }
            if (p.empty()) return false;
            Pool& pool=pending[place+"/"+roles];
            (p.size()==1?pool.singles:pool.series).push_back(p);
        }
        if (!in.eof() || pending.empty()) return false;
        pools.swap(pending);
        return true;
    }
    bool load(const std::string& root) {
        pools.clear(); loaded=false;
        std::ifstream input(std::filesystem::u8path(root)/"paths.txt");
        if (!input || !graph.load(root)) return false;
        cache.addSearchDir(root+"\\animations");
        return loaded=read(input);
    }
    bool ready(const Path& path) {
        if (!loaded || path.empty()) return false;
        for (auto n:path) for (int i=0;i<2;i++) {
            auto clip=cache.get(graph.animFileFor(*n,0,i));
            if (!clip || !clip->valid() || clip->sourceRig()!=1 || clip->header.numFrames<2 ||
                !std::isfinite(clip->header.duration) || std::fabs(clip->header.duration-n->lengthSec)>.002f) return false;
        }
        return true;
    }
};
enum class Action { Hold, Advance, Finish, Interrupt };
struct Session {
    Path nodes;
    std::string scene,origin;
    size_t index=0;
    bool done=false;
    Action step(bool valid, bool paused, float progress, float elapsed) {
        if (done) return Action::Hold;
        if (!valid || index>=nodes.size() || !std::isfinite(progress) || !std::isfinite(elapsed) || elapsed>270.f) {
            done=true;
            return Action::Interrupt;
        }
        if (paused || progress<1.f) return Action::Hold;
        if (++index<nodes.size()) return Action::Advance;
        done=true;
        return Action::Finish;
    }
};
inline Catalog catalog;
inline Session session;
inline bool clipFailed=false;
}
