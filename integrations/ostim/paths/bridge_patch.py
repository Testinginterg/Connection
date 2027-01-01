# SPDX-License-Identifier: GPL-3.0-only
"""Patch a separate ConnectionOStim 0.3.0 source copy for private completion events.

Run python bridge_patch.py INPUT_BRIDGE NEW_DIRECTORY, then run build.cmd
from the new directory with the matching development toolchain available.
"""
from pathlib import Path
import os, stat, tempfile

FILES=('bridge.cpp','bridge_test.cpp','social_tests.inc','build.cmd','json_mini.h',
       'ostim_external_api.h','vise.h','LICENSE')

PROOF=r'''// The event thread only queues raw events. This runs on the owning script tick.
static bool actionList(string_view value){
 if(value.empty()||value.size()>100)return false;
 size_t count=1;bool needLetter=true;
 for(const char c:value){
  if(c>='a'&&c<='z'){needLetter=false;continue;}
  if(needLetter||(c!='_'&&c!=','))return false;
  if(c==','&&++count>5)return false;
  needLetter=true;
 }
 return !needLetter;
}
static bool privatePath(string_view surface,string_view ids){
 if(!job.id.preference.empty()){
  const char* expected=preferenceId(job.id.preference);
  return expected&&surface=="none"&&ids==expected;
 }
 if(surface!="none"&&surface!="bed"&&surface!="chair"&&surface!="bench")return false;
 string_view used[5];size_t count=0;
 for(;;){
  const size_t comma=ids.find(',');
  const auto id=ids.substr(0,comma);
  if(count==5||id.size()!=27||!id.starts_with("cn_")||
     id.find_first_not_of("0123456789abcdef",3)!=string_view::npos)return false;
  for(size_t i=0;i<count;++i)if(used[i]==id)return false;
  used[count++]=id;
  if(comma==string_view::npos)return true;
  ids.remove_prefix(comma+1);
 }
}
static CompletionProof privateCompletion(const JsonValue& e){
 if(job.phase!=Phase::Active||job.cancelled||!job.id.animation.empty()||!job.id.valid()||
    job.scene.empty()||e["event"].asString()!="scene.ended"||e["sceneId"].asString()!=job.scene||
    e["origin"].asString()!="connection."+job.id.key||e["reason"].asString()!="connection_complete"||
    !e["durationSec"].isNumber()||!(e["durationSec"].asNumber()>0.)||
    (e.has("socialCompleted")&&(!e["socialCompleted"].isBool()||yes(e["socialCompleted"])))||
    (e.has("social")&&(!e["social"].isString()||!e["social"].asString().empty())))return {};
 const auto& trace=e["connectionTrace"];
 if(!trace.isString()||trace.sVal.size()<8||trace.sVal.size()>147)return {};
 const string_view text=trace.sVal;
 if((text[0]!='0'&&text[0]!='1')||text[1]!='|')return {};
 const size_t slot=text[0]-'0';
 const auto& pair=e["participants"];
 if(!pair.isArray()||pair.aVal.size()!=2||pair.aVal[slot].asString()!=job.id.player||
    pair.aVal[1-slot].asString()!=job.id.partner)return {};
 const size_t sep=text.find('|',2);
 if(sep==string_view::npos||!privatePath(text.substr(2,sep-2),text.substr(sep+1)))return {};
 CompletionProof proof{trace.sVal,{}};
 const auto& actions=e["connectionActions"];
 if(actions.isString()&&actionList(actions.sVal))proof.actions=actions.sVal;
 return proof;
}
'''

def replace(s,before,after):
    if s.count(before)!=1:raise ValueError('Unexpected v28 bridge near '+before[:48])
    return s.replace(before,after)

def patched(s):
    s=replace(s,'static void result(const string& key,const string& state,const string& message,const JsonValue* social=nullptr){',
              '''// Only a live terminal emission can carry proof. Never cache or log raw IDs.
struct CompletionProof {string trace,actions;};
static void result(const string& key,const string& state,const string& message,
                   const JsonValue* social=nullptr,const CompletionProof& proof={}){''')
    s=replace(s,' if(social)out["social"]=*social;', ''' if(social)out["social"]=*social;
 if(state=="ended"&&!proof.trace.empty()){
  out["trace"]=proof.trace;
  if(!proof.actions.empty())out["actions"]=proof.actions;
 }''')
    s=replace(s,'static void finish(const string& state,const string& message){',
              'static void finish(const string& state,const string& message,const CompletionProof& proof={}){')
    s=replace(s,'result(recent.back().id.key,state,message);','result(recent.back().id.key,state,message,nullptr,proof);')
    marker='static void consume(const string& raw,Time now){'
    s=replace(s,marker,PROOF+marker)
    s=replace(s,'finish("ended","OStim sequence ended.");','finish("ended","OStim sequence ended.",privateCompletion(e));')
    # A matching cancellation can arrive before the tick drains the provider's end
    # callback. Mark it first, preserving social cancellation and the v28 replies.
    begin=s.index('static void dispatch(string_view name,const JsonValue& body,Time now){')
    first=s.index(' service(now);',begin)
    start=s.index(' // Only an absent field is a generic request.',first)
    end=s.index(' if(name==names[1]){',start)
    mark=' if(name==names[4]&&busy()&&job.id.animation.empty()&&job.id==id)job.cancelled=true;\n'
    s=s[:first]+s[start:end]+mark+s[first:start]+s[end:]
    return replace(s,'info->version=sv("0.3.0")','info->version=sv("0.4.0")')

def test_source(s):
    marker=" key('a');dispatch(names[2],ask,32103);"
    return replace(s,marker,'#include "completion_tests.inc"\n'+marker)

def social_tests(s):
    marker=' activeText="[]";infoText=originalInfo;caps=requiredCaps;'
    return replace(s,marker,''' // A gesture must never convey private trace or action data.
 for(bool privateReason:{false,true}){
  queue("hug");publish(snapshot());
  auto mixed=ending();
  mixed["connectionTrace"]="1|none|cn_"+string(24,'a');
  mixed["connectionActions"]="hug";
  if(privateReason){mixed["reason"]="connection_complete";mixed["socialCompleted"]=false;}
  fire(ostim::dumpJson(mixed,0));service(t++);
  assert(!busy()&&state()==(privateReason?"failed":"ended"));
  assert(!replies.back().has("trace")&&!replies.back().has("actions"));
 }
'''+marker)

def ordinary(path,folder=False):
    st=path.lstat()
    if (getattr(st,'st_file_attributes',0)&stat.FILE_ATTRIBUTE_REPARSE_POINT or
            not (stat.S_ISDIR(st.st_mode) if folder else stat.S_ISREG(st.st_mode))):
        raise RuntimeError('Expected an ordinary path: '+str(path))
    return path

def stage(source, target):
    ordinary(source,True)
    base=ordinary(target.parent,True)
    if os.path.lexists(base/'installed.json') or os.path.lexists(target):
        raise FileExistsError('Refusing to replace existing bridge or installed staging tree')
    files={n:ordinary(source/n).read_bytes() for n in FILES}
    for name,fn in [('bridge.cpp',patched),('bridge_test.cpp',test_source),('social_tests.inc',social_tests)]:
        files[name]=fn(files[name].decode('utf-8-sig').replace('\r\n','\n')).encode('utf8')
    files['completion_tests.inc']=TESTS.encode('utf8')
    with tempfile.TemporaryDirectory(dir=base) as tmp:
        candidate=Path(tmp)/'bridge'
        candidate.mkdir()
        for name,data in files.items():(candidate/name).write_bytes(data)
        if os.path.lexists(target) or os.path.lexists(base/'installed.json'):raise FileExistsError(target)
        candidate.rename(target)
    return target

TESTS=r'''// Verify the ordinary queue, provider callback and deferred result path.
{
 Time t=1100000;
 unsigned serial=3000;
 activeText="[]";
 const string aId="cn_"+string(24,'a'),bId="cn_"+string(24,'b');
 const string trace="0|none|"+aId+","+bId;
 const string actions="lean_in,turn";
 const string full="1|bench|"+aId+","+bId+",cn_"+string(24,'c')+",cn_"+string(24,'d')+",cn_"+string(24,'e');
 assert(full.size()==147);
 auto begin=[&](const char* alias=nullptr){
  auto q=ask;
  q["key"]=string(28,'c')+std::to_string(++serial);
  if(alias)q["animation"]=alias;
  dispatch(names[2],q,t++);
  assert(job.phase==Phase::Validating&&state()=="pending");
  complete("validate");dispatch(names[3],q,t++);
  assert(job.phase==Phase::Starting&&state()=="pending");
  return q;
 };
 auto event=[&](const JsonValue& q){
  auto e=JsonValue::object();
  e["event"]="scene.ended";e["sceneId"]="session1";
  e["reason"]="connection_complete";e["durationSec"]=1.25;e["socialCompleted"]=false;
  e["origin"]="connection."+q["key"].asString();
  e["participants"]=JsonValue::Array{q["player"],q["partner"]};
  e["connectionTrace"]=trace;e["connectionActions"]=actions;
  return e;
 };
 auto clean=[](const JsonValue& r){return !r.has("trace")&&!r.has("actions");};
 auto check=[&](const JsonValue& q,const string& wanted,const string& tags){
  const auto& r=replies.back();
  assert(!busy()&&r["state"].asString()=="ended"&&r["key"].asString()==q["key"].asString());
  assert(r["message"].asString()=="OStim sequence ended."&&yes(r["ok"]));
  assert(!r.has("participants")&&!r.has("connectionTrace")&&!r.has("connectionActions"));
  if(wanted.empty())assert(clean(r));else assert(r["trace"].asString()==wanted);
  if(tags.empty())assert(!r.has("actions"));else assert(r["actions"].asString()==tags);
 };
 auto end=[&](const JsonValue& q,const JsonValue& e,const string& want="",const string& tags=""){
  const auto count=replies.size();
  complete("start");fire(ostim::dumpJson(e,0));fire(ostim::dumpJson(e,0));
  service(t++); // rapid start, finish and duplicate end on the same pump
  assert(replies.size()==count+2&&replies[count]["state"].asString()=="active"&&clean(replies[count]));
  check(q,want,tags);
  const auto st=starts;
  dispatch(names[2],q,t++); // replay returns the terminal message, never a second credit
  assert(starts==st&&replies.size()==count+3);check(q,"","");
 };
 auto q=begin();auto e=event(q);
 end(q,e,trace,actions);
 q=begin();e=event(q);
 std::swap(e["participants"].aVal[0],e["participants"].aVal[1]);
 e["connectionTrace"]=full;e["connectionActions"]="a,b,c,d,e";
 end(q,e,full,"a,b,c,d,e");
 for(const char* surface:{"none","bed","chair","bench"}){
  q=begin();e=event(q);
  const string path=string("0|")+surface+"|"+aId;
  e["connectionTrace"]=path;e.oVal.erase("connectionActions");
  end(q,e,path);
 }
 for(const auto& p:preferences){
  q=begin(p.alias);e=event(q);
  const string expected=string("0|none|")+p.id;
  e["connectionTrace"]=expected;
  end(q,e,expected,actions);
  q=begin(p.alias);e=event(q);end(q,e); // imported IDs on a named request
 }
 for(const string& bad:std::vector<string>{"0|none|"+string(preferences[1].id),
        "0|bed|"+string(preferences[0].id),"0|none|"+string(preferences[0].id)+","+aId}){
  q=begin(preferences[0].alias);e=event(q);e["connectionTrace"]=bad;end(q,e);
 }
 for(const string& bad:std::vector<string>{"","0|none|",trace+",",trace+"|x","0|none|"+aId+","+aId,
    "0|none|"+aId.substr(1),"0|bed|cn_"+string(24,'A'),"0|none|cn_"+string(24,'x'),
    "0|unknown|"+aId,"2|none|"+aId,"10|none|"+aId,"1|none|"+aId,
    "0|none|"+string(preferences[0].id),full+",cn_"+string(24,'f'),"0|none|"+aId+string(1,'\0')}){
  q=begin();e=event(q);e["connectionTrace"]=bad;end(q,e);
 }
 for(int k=0;k<17;++k){
  q=begin();e=event(q);
  switch(k){
   case 0:e["origin"]="connection."+string(32,'a');break;
   case 1:e.oVal.erase("origin");break;
   case 2:e["participants"].aVal[0]=q["partner"];break;
   case 3:e["participants"].aVal[1]=string(32,'f');break;
   case 4:e["participants"].aVal.push_back(q["partner"]);break;
   case 5:e.oVal.erase("participants");break;
   case 6:e["reason"]="connection_interrupted";break;
   case 7:e["reason"]="social_complete";break;
   case 8:e["durationSec"]=0;break;
   case 9:e["durationSec"]="5";break;
   case 10:e.oVal.erase("durationSec");break;
   case 11:e["connectionTrace"]=true;break;
   case 12:e.oVal.erase("connectionTrace");break;
   case 13:e["socialCompleted"]=true;break;
   case 14:e["social"]="hug";break;
   case 15:e["reason"]="unknown";break;
   case 16:e=JsonValue::object();e["event"]="scene.ended";e["sceneId"]="session1";break;
  }
  end(q,e);
 }
 for(const string& bad:std::vector<string>{"","a,,b","a,","_a","a_","a__b","x,_b","a,b,c,d,e,f",
       "Hello","multi word","abc1","one,two|three",string(101,'a')}){
  q=begin();e=event(q);e["connectionActions"]=bad;end(q,e,trace);
 }
 q=begin();e=event(q);e["connectionActions"]=true;end(q,e,trace);
 q=begin();e=event(q);e["connectionActions"]=string(100,'a');end(q,e,trace,string(100,'a'));
 q=begin();e=event(q);fire(ostim::dumpJson(e,0));service(t++); // end before start
 assert(busy()&&job.phase==Phase::Starting&&clean(replies.back()));
 complete("start");service(t++);assert(busy()&&state()=="active");
 auto wrong=e;wrong["sceneId"]="elsewhere";
 fire(ostim::dumpJson(wrong,0));service(t++);assert(busy()&&state()=="active"&&clean(replies.back()));
 fire(ostim::dumpJson(e,0));service(t++);check(q,trace,actions);
 q=begin();e=event(q);dispatch(names[4],q,t++);end(q,e); // queued cancellation
 q=begin(preferences[0].alias);e=event(q);e["connectionTrace"]="0|none|"+string(preferences[0].id);
 complete("start");service(t++);
 fire(ostim::dumpJson(e,0));dispatch(names[4],q,t++);check(q,"",""); // cancel and queued completion
 q=begin();e=event(q);complete("start");service(t++);dispatch(names[4],q,t++);
 fire(ostim::dumpJson(e,0));service(t++);check(q,"","");
 q=begin();e=event(q);complete("start");service(t++);service(t+=1100);
 assert(!busy()&&state()=="ended"&&clean(replies.back())); // poll loss
 fire(ostim::dumpJson(e,0));service(t++);assert(clean(replies.back()));
 puts("PASS private completion: same-pump ordering, exact session, ordered participants, all preferences, cancellation, stale proof, strict paths, optional actions and single credit");
}
'''

if __name__=='__main__':
    if not __debug__:raise RuntimeError('Assertions required')
    import argparse
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source",type=Path)
    parser.add_argument("target",type=Path)
    args=parser.parse_args()
    print('Staged bridge and native tests at',stage(args.source,args.target))
