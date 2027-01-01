// SPDX-License-Identifier: GPL-3.0-only
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <iostream>
#include "src/oanim.h"
#include "src/ostim_graph.h"
#include "src/connection_memory.h"
#define CHECK(x) do { if (!(x)) {std::cerr<<"FAIL "<<__LINE__<<" "<<#x<<std::endl;return 1;} } while(0)
int main(int argc,char**argv) {
    using namespace connection_flow;
    CHECK(argc==2 && catalog.load(argv[1]) && memories.load(argv[1],catalog));
    size_t paths=0,steps=0;
    for(const auto& pair:catalog.pools) for(auto group:{&pair.second.series,&pair.second.singles})
        for(const auto& path:*group) {
            Session s{path,"id","origin"};
            auto place=path.front()->furnitureType;
            auto get=[&](){return memories.receipt(s,"id","origin","connection_complete",1,place);};
            CHECK(get().path.empty());
            for (auto n:path) {
                CHECK(s.nodes[s.index]==n && get().path.empty());
                s.step(true,false,1,0);
                ++steps;
            }
            auto r=get();
            CHECK(r.path.starts_with("1|") && r.actions.find("other")==std::string::npos);
            CHECK(1+std::count(r.actions.begin(),r.actions.end(),',')==path.size());
            CHECK(memories.receipt(s,"id","origin","connection_complete",0,place).path.starts_with("0|"));
            CHECK(memories.receipt(s,"id","origin","api_stop",1,place).path.empty());
            CHECK(memories.receipt(s,"id","origin","connection_complete",-1,place).path.empty());
            CHECK(memories.receipt(s,"id","other","connection_complete",1,place).path.empty());
            CHECK(memories.receipt(s,"other","origin","connection_complete",1,place).path.empty());
            CHECK(memories.receipt(s,"id","origin","connection_complete",1,"wrong").path.empty());
            --s.index;
            CHECK(get().path.empty());
            ++paths;
        }
    Node named;
    named.id="ostim2pstandingkissembracemf";
    Session s{{&named},"id","origin",1,true};
    CHECK(memories.receipt(s,"id","origin","connection_complete",0,"none").actions=="embrace");
    named.id="unknown";
    CHECK(memories.receipt(s,"id","origin","connection_complete",0,"none").path.empty());
    std::cout<<"PASS completion evidence for "<<paths<<" paths and "<<steps<<" steps, both slots, cancellations, invalid metadata"<<std::endl;
}
