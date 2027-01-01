local Feedback={}
local labels={hands="Held hands",hug="Shared a hug",kiss="Shared a kiss",date="Went on a date",greet="Introduction",talk="Conversation",speech="Spoken line",text="Chat",dance="Shared dance",
 hangout="Time together",drive="Drive",ask="Date invitation",missed="Missed invitation",plan="Made plans",contact="Exchanged numbers",cancel="Changed plans",selfie="Partner pose",repair="Cleared the air"}
function Feedback.read(c,v)
 local m=c.memory
 v.memoryScore=m and m.score or 0
 if m then
  v.lastInteraction=labels[m.lastInteraction] or m.lastInteraction
  v.lastGrade=m.lastGrade
 end
end
function Feedback.reply(t,mood,grade)
 if t=="ask_no" or t=="ask_yes" then return "ask",0 end
 if t=="stale_invitation" then return "missed",0 end
 if t=="plan_hangout" or t=="plan_drive" then return "plan",0 end
 local k=if t=="b_apology" or t=="b_own" then "repair" else "text"
 if grade~=nil then return k,grade end
 local score=if mood=="positive" then 2 elseif mood=="negative" then -2 else 0
 if t=="b_blame" or t=="b_rush" then score=-3 end
 return k,score
end
-- Only a confirmed event is graded. A decline or a cancelled action is not hostility.
function Feedback.commit(memory,bridge,c,h,clock,kind,grade)
 if not c then return false end
 grade=math.clamp(math.floor(grade),-4,4)
 if kind=="talk" then
  if c.lastTalkCredit and clock-c.lastTalkCredit<90 then return false end
 elseif kind=="selfie" then
  if c.lastPoseCredit and clock-c.lastPoseCredit<180 then return false end
 end
 local ok,sent=memory.record(bridge,c,h,kind,grade,nil,grade)
 if ok then
  if kind=="talk" then c.lastTalkCredit=clock elseif kind=="selfie" then c.lastPoseCredit=clock end
 end
 return ok,sent
end
return Feedback
