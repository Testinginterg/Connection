// SPDX-License-Identifier: GPL-3.0-only
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <cassert>
#include <iostream>
#include <cstdlib>
#include <limits>
#include "src/oanim.h"
#include "src/ostim_graph.h"
#include "src/connection_paths.h"

namespace cf = connection_flow;
using cf::Action;
// Avoid assertion dialogs in unattended Windows builds, including /DNDEBUG.
#define FLOW_CHECK(test) do { if (!(test)) { std::cerr << "FAIL line " << __LINE__ << " " << #test << std::endl; std::exit(1); } } while (0)

int main(int argc, char** argv) {
    FLOW_CHECK(argc == 2);
    auto& c = cf::catalog;
    FLOW_CHECK(c.load(argv[1]) && c.loaded && !c.pools.empty());
    size_t linked=0, singles=0, nodes=0, advances=0, finishes=0;
    cf::Path sample;
    std::string place, roles;
    for (const auto& [key, pool] : c.pools) {
        linked += pool.series.size();
        singles += pool.singles.size();
        for (auto group : {&pool.series, &pool.singles}) for (const auto& path : *group) {
            if (!c.ready(path)) {
                std::cerr << "Clip failure in " << key << " " << path.front()->id << std::endl;
                return 1;
            }
            if (path.size()>1 && sample.empty()) {
                sample=path;
                place=key.substr(0,key.find('/'));
                roles=key.substr(key.find('/')+1);
            }
            cf::Session s;
            s.nodes=path;
            float elapsed=0;
            for (const auto* n : path) {
                FLOW_CHECK(!s.done && s.nodes.at(s.index)==n);
                FLOW_CHECK(s.step(true,false,.95f,elapsed)==Action::Hold);
                elapsed += n->lengthSec;
                FLOW_CHECK(s.step(true,true,1.f,elapsed)==Action::Hold && s.nodes.at(s.index)==n);
                bool last=s.index+1==path.size();
                FLOW_CHECK(s.step(true,false,1.f,elapsed)==(last ? Action::Finish : Action::Advance));
                if (last) ++finishes; else ++advances;
                ++nodes;
            }
            FLOW_CHECK(s.done && s.index==path.size() && s.step(true,false,1.f,elapsed)==Action::Hold);
        }
    }
    FLOW_CHECK(linked && singles && advances+finishes==nodes && finishes==linked+singles);
    const auto *a=sample[0], *b=sample[1];
    const std::string prefix=place+" "+roles+" ", row=prefix+a->id+"\n";
    auto reject = [&](const std::string& bad) {
        std::istringstream in(bad);
        FLOW_CHECK(!c.read(in) && c.loaded && c.pools.at(place+"/"+roles).series.front()==sample);
    };
    reject(""); reject(prefix); reject(prefix+"cn_123"); reject(prefix+a->id+"z");
    reject(prefix+"cn_000000000000000000000000");
    reject(row+row); reject(prefix+a->id+" "+b->id+" "+a->id);
    reject("other "+roles+" "+a->id);
    reject((place=="none" ? "chair " : "none ")+roles+" "+a->id);
    reject(place+" mx "+a->id);
    std::string wrong=roles;
    wrong[0]=wrong[0]=='m'?'f':'m';
    reject(place+" "+wrong+" "+a->id);
    FLOW_CHECK(cf::bedType(.85f,1.65f)=="single_bed" && cf::bedType(2.f,1.349f)=="single_bed");
    FLOW_CHECK(cf::bedType(1.35f,2.f)=="double_bed" && cf::bedType(2.9f,2.6f)=="double_bed");
    const float nanValue=std::numeric_limits<float>::quiet_NaN();
    FLOW_CHECK(cf::bedType(.84f,2.f).empty() && cf::bedType(1.f,1.64f).empty());
    FLOW_CHECK(cf::bedType(2.61f,2.7f).empty() && cf::bedType(2.f,2.91f).empty() && cf::bedType(nanValue,2.f).empty());
    cf::Pool p;
    FLOW_CHECK(!p.peek());
    p.series={{a,b},{b,a}};
    p.count=3; FLOW_CHECK(p.peek()==&p.series[1]);
    p.singles={{a},{b}};
    size_t seriesTurn=0, singleTurn=0;
    for (p.count=0; p.count<20; ++p.count) {
        const auto* expected=p.count%5==4 ? &p.singles[singleTurn++%2] : &p.series[seriesTurn++%2];
        FLOW_CHECK(p.peek()==expected && p.peek()==expected);
    }
    FLOW_CHECK(seriesTurn==16 && singleTurn==4);
    p.series.clear(); p.count=3; FLOW_CHECK(p.peek()==&p.singles[1]);
    auto interrupt=[&](bool valid,float progress,float elapsed) {
        cf::Session s; s.nodes=sample;
        FLOW_CHECK(s.step(true,false,1.f,1.f)==Action::Advance);
        FLOW_CHECK(s.step(valid,true,progress,elapsed)==Action::Interrupt && s.done);
        FLOW_CHECK(s.step(true,false,1.f,2.f)==Action::Hold && s.index==1);
    };
    interrupt(false,1.f,2.f); interrupt(true,1.f,271.f);
    interrupt(true,nanValue,1.f); interrupt(true,1.f,nanValue);
    std::cout << "PASS pools=" << c.pools.size() << " linked=" << linked << " singles=" << singles
              << " nodes=" << nodes << " clips=" << nodes*2 << " advances=" << advances
              << " finishes=" << finishes << " malformed, beds, rotation, pause and interruption\n";
}
