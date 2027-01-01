-- Reply paths are per contact. Compose is read-only. Only a delivered reply advances a path.
local B={}
local R={}
local function add(id,text,reply,mood,nextNode)
 R[id]={outgoing=text,reply=reply,mood=mood,nextNode=nextNode}
end
add("day","What was the best part of your day?","Found a five in a jacket I haven't worn in years. Bought myself a coffee.","neutral","coffee")
add("rough","Long day over here. How's yours going?","Honestly? Same. Want to vent or be distracted?","neutral","rough")
add("fun","I need a ruling. Breakfast food at midnight, yes or no?","Yes, but only if the pancakes are the size of the plate.","positive","pancakes")
add("coffee","So the jacket's buying next time too?","That jacket is officially out of money. You're up.","positive","warm")
add("order","What's your coffee order? I'll remember it.","Iced with a little cinnamon. You really gonna remember that?","positive","promise")
add("story","What was the jacket doing in hiding?","I thought my sister took it. She hasn't let me live it down.","neutral","family")
add("cinnamon","Iced, cinnamon. Got it.","Okay, that was cute. I figured you'd forget before I hit send.","positive","warm")
add("forget","Already forgot. Something with milk?","I know you're joking. Still, I liked thinking you'd remember.","negative","repair")
add("sibling","You two close?","We fight over clothes, but she's the first person I call when something goes wrong.","positive","open")
add("caught","Please tell me you already blamed her.","I sent her a picture of the empty hanger. I'm never getting that one back.","neutral","warm")
add("vent","Can I vent for a minute? I don't need you to fix it.","Yeah. Tell me the part you've been replaying in your head.","positive","venting")
add("distract","Distract me. What's the weirdest thing you saw today?","A guy walking a parrot on a leash. The bird was giving directions.","neutral","bird")
add("listen","I can listen too. What happened on your end?","Work got messy. I needed somebody to ask me that, actually.","positive","support")
add("bird","Did the parrot know where it was going?","Better than the guy, apparently. He turned around twice.","positive","warm")
add("unsure","I don't know what to say, but I'm here.","That's plenty. I don't need a whole speech.","positive","warm")
add("advice","Want my take, or do you just need to get it out?","Just let me get it out for a bit. Thanks for asking.","positive","listening")
add("rush","You've got to get over it sometime.","I was trying to tell you how I feel. Forget it.","negative","repair")
add("walk","Want some company on a walk sometime?","I'd like that. Somewhere I can hear you without yelling.","positive","warm")
add("stack","Blueberries in the batter or on top?","In the batter. On top too, if you're taking requests.","positive","warm")
add("salt","Hear me out. Fries in the syrup.","I'm listening, but you're eating that by yourself.","neutral","warm")
add("chef","I make a decent stack. My kitchen gets wrecked though.","Deal. You cook, I'll stand there judging your technique.","positive","warm")
add("sweet","I caught myself smiling at my phone just now.","Well, now I'm doing it too.","positive","close")
add("flirt","You know I'm looking for an excuse to see you, right?","I was hoping you'd just say that.","positive","close")
add("push","You're taking forever to answer me.","I have things going on too. I don't like being rushed.","negative","repair")
add("apology","That came out wrong. I'm sorry. I should've listened.","Thanks for saying that. Let's slow down a little.","positive","reset")
add("space","I'll give you some room. We can talk later.","Okay. I appreciate that.","neutral","reset")
add("blame","You're making a big deal out of nothing.","I'm not doing this over text. I need some space.","negative","distance")
add("own","I reread what I sent. I was out of line.","I hear you. Give me a bit, okay?","neutral","reset")
add("light","Can we start over with something easy?","Sure. Tell me one good thing that happened today.","neutral","restart")
add("answer","Here's one. This conversation got a second chance.","You got me there. Let's keep the rest of the day easy.","positive","warm")
add("secret","What's something you'd only tell a friend?","I still call home when I can't sleep. Even if it's just to hear a familiar voice.","positive","homesick")
add("date","My favorite part of our date was when we both lost track of time.","Mine too. It felt easy being there with you.","positive","close")
add("drive","I'm still thinking about that drive. Next time you pick the route.","All right. Don't complain if we stop for snacks three times.","positive","warm")
add("dance","My feet are still recovering from that dance.","You kept up better than you think.","positive","warm")
add("again","I liked spending time with you. Can we do that again?","Yeah. Send me a time when you're free.","positive","warm")
add("slow","I like where this is going. No rush though.","Good. I'm enjoying getting to know you at my own pace.","positive","open")
add("tender","You make it easy for me to be honest.","I feel that too. I don't have to rehearse what I'm going to say.","positive","close")
add("quiet","Can we just sit somewhere quiet next time?","That actually sounds perfect right now.","positive","close")
add("snap","I snapped at somebody who was just trying to help.","That sucks. Do you still have a chance to make it right?","neutral","amends")
add("miss","I missed a call from somebody I haven't heard from in years. Haven't called back.","You could start with a text. You managed to send me one.","positive","amends")
add("lost","Everyone seems to have a plan. I'm just making it up as I go.","Half the people with a plan are making it up too. Me included.","positive","open")
add("call","Yeah. I'll call them when we get off here.","Good. Let me know how it goes.","positive","home")
add("draft","I've typed it out three times and deleted it.","Send the messy version. It probably sounds more like you.","positive","open")
add("stubborn","They can call me if it matters that much.","You asked me to listen, so I did. I'm going to leave it there.","negative","repair")
add("goon","Go on. I've got time.","I had to cover for someone again. I'm tired of being the one they always ask.","positive","overwork")
add("heard","Okay, no fixing it. I'm listening.","Thanks. I was starting to think I had to pretend it didn't bother me.","positive","open")
add("cover","Have they ever covered for you?","Once. That's the part that makes it hard to say no.","neutral","listening")
add("fair","You're allowed to say no, even when you've got the time.","I know. Helps to hear it from somebody else though.","positive","warm")
add("familiar","What do you miss the most about home?","The noise. Somebody was always in the kitchen arguing about dinner.","positive","warm")
add("awake","If you're up late, you can always call me.","Careful, I might take you up on that.","positive","warm")
add("afterbar","Next round's on me. Same place?","Only if we get the good seats this time.","positive","warm")
add("afterdance","Where'd you learn to move like that?","My living room. The furniture takes a beating.","positive","warm")
add("afterseat","I could've stayed there talking all night.","I liked that neither of us checked the time.","positive","open")
add("aftertalk","You make it look so easy talking to strangers.","Half the time I'm just hoping they say something back.","positive","open")
add("afterpause","I liked that we could just hang back for a bit.","Me too. I needed a minute away from the noise.","positive","open")
add("afterlean","I could people-watch with you all day.","Same, but next time you have to help me guess their stories.","positive","warm")
local recalls={drink="afterbar",dancefloor="afterdance",socialize="aftertalk",sit="afterseat",lean="afterlean",relax="afterpause"}
local paths={}

-- The intent is Jason's, not the relationship outcome. The same disagreement
-- can be welcome, awkward, or hurtful depending on context and who hears it.
local intent={}
local function route(node,p,n,i,...)
 paths[node]={p,n,i,...}
 intent[node]={[p]="positive",[n]="negative",[i]="indecisive"}
end
local function line(key,out,reply,mood,nextNode)
 assert(not R[key],key)
 add(key,out,reply,mood,nextNode or "home")
end
line("black","No coffee for me. That stuff keeps me up all night.","Tea then? I still want company on my break.","neutral","tea")
line("guess","Was it iced? I can picture the cup.","Getting warmer. Or colder, I guess. Iced with cinnamon.","neutral","promise")
line("peace","I wouldn't tell her she's right. You'd hear about it forever.","You two would get along a little too well.","neutral","warm")
line("rest","No venting for me. I'd just get worked up again.","I get it. Want to hear something completely ridiculous instead?","neutral","distraction")
line("wings","I don't buy it. A parrot on a leash?","I know how it sounds. I checked twice.","neutral","warm")
line("photos","Did you get a picture? I need to see this.","I tried. All I got was the back of my thumb.","neutral","warm")
line("savory","No pancakes for me. Fried eggs on toast any day.","Fine. Just don't look sad when I won't share.","neutral","breakfast")
line("portion","I'm undecided. Do I have to finish a whole stack?","What do you think I'm here for? We'll split it.","positive","breakfast")

line("backoff","I can't come out tonight. I need a quiet one.","Good call. My couch has been asking where I've been.","neutral","home")
line("pause","I don't want to rush things.","Glad you said it. Let's take it one day at a time.","positive","reset")
line("uncertain","I'm still figuring out what I want. Is that okay?","Yeah. I'd rather you tell me than leave me guessing.","neutral","open")
line("drop","I'd rather leave it alone for now.","Okay. Thanks for giving me room.","neutral","home")
line("chance","I don't know if I can fix it in a text.","You don't have to. Give me a little time.","neutral","reset")
line("later","Maybe tomorrow? I could use a little time too.","Tomorrow works. Get some rest.","neutral","home")
line("nothing","Honestly, I'm struggling to think of a good thing.","Still counts if it's small. Did you eat anything good?","neutral","snack")
line("rain","Nope. Got soaked on the way home.","Same here. I've got shoes drying under a fan.","neutral","home")
line("burnout","No, covering for them again isn't fair to you.","Exactly. I needed someone else to say it.","positive","open")
line("afraid","I'm not sure I'd know how to tell them no either.","That's the problem. I say yes before I even think about it.","neutral","open")
line("homebound","I don't miss my old neighborhood. Just a couple people in it.","Yeah. I guess when I say home I mean the people too.","positive","open")
line("memory","I can't decide if a call home would help or make it worse.","Both, sometimes. It beats staring at the ceiling.","neutral","warm")

line("spill","Absolutely. Tell me what happened.","A guy walking a parrot on a leash. The bird was giving directions.","neutral","bird")
line("pass","No, I think I'm going to get some sleep.","Good night. Hope tomorrow treats you better.","neutral","home")
line("weird","Depends. How ridiculous are we talking?","A parrot giving directions to a guy holding its leash.","positive","bird")
line("tea","Tea works. You got a favorite?","Mint. I grow it in a coffee can on the windowsill.","positive","warm")
line("water","I think I'll stick with water. Still keeping you company.","Look at you being responsible. I'll save you a seat.","positive","warm")
line("iced","Maybe. Is iced tea on the menu?","Absolutely. Lemon on the side.","neutral","home")
line("eggs","I'll make enough eggs for both of us.","Runny yolks, please. I'll bring the toast.","positive","warm")
line("trade","No sharing? Then stay away from my hash browns.","Okay, okay, how about one pancake for half the hash browns?","positive","warm")
line("orderin","Could we just order in? I make a mess.","Only if you let me pick the place.","neutral","home")
line("bite","Yeah. Got a slice so hot I had to eat it folded.","That is the only way to eat a slice.","positive","warm")
line("empty","I skipped dinner. Bad idea.","Eat something, please. Even if it's just toast.","neutral","home")
line("cereal","Does cereal out of the box count?","Depends. Did you save me some?","positive","warm")
route("coffee","order","black","story","coffee")
route("promise","cinnamon","forget","guess")
route("family","sibling","peace","caught")
route("rough","listen","rest","vent","distract")
route("bird","bird","wings","photos")
route("pancakes","stack","savory","portion","salt","chef")
route("support","advice","rush","unsure")
route("open","walk","backoff","uncertain")
route("warm","sweet","push","uncertain","flirt","slow")
route("close","tender","pause","quiet","slow")
route("repair","apology","blame","space")
route("distance","own","drop","chance","space")
route("reset","light","drop","later")
route("restart","answer","rain","nothing")
route("amends","call","stubborn","draft")
route("listening","goon","rush","heard")
route("overwork","fair","burnout","afraid","cover")
route("homesick","familiar","homebound","memory","awake")
route("distraction","spill","pass","weird")
route("tea","tea","water","iced")
route("breakfast","eggs","trade","orderin")
route("snack","bite","empty","cereal")
-- Keep the first answer to "what's on your mind?" the concrete admission.
route("venting","miss","snap","lost")
paths.venting={"snap","miss","lost"}

-- First contact responds to the actual introduction. Persist only the row ID.
local starts={
 outgoing={"Got a little time before I head out. You?","Trying to pick somewhere to eat. I'm down to three places.",
   "Stuck in traffic. It's been one of those days.","Oof. Text me when you're parked. I'll be around.",
   "Trying to decide between a nap and dinner.","Dinner. You fall asleep now, you'll be up all night."},
 competitive={"I make a pretty good pool shot off the rail.","Careful. I'll remember that when you miss.",
   "I'm terrible at bragging. You'll have to judge for yourself.","I'll give you that one. I was waiting for a sales pitch.",
   "Does finding a parking spot on the first try count?","Around here? That's a gift."},
 creative={"A kid waved at me from the bus. Whole row joined in.","That's a good one. Bet the driver was laughing too.",
   "Can't think of one today. You have any luck?","I found a little blue shell with a hole in it. Might wear it.",
   "Does the rain stopping right when I got outside count?","Absolutely. That's practically a personal favor from the sky."},
 reserved={"I'm glad too. I almost talked myself out of it.","Really? I wrote that first text about five times.",
   "I'm usually no good at this texting thing.","Me either. Thanks for saying it first.",
   "Is it too early to ask how your day's going?","You're good. It got a little better just now."},
 relaxed={"Got a minute now. How's it going?","Just got my shoes off. Best part of the day.",
   "I can't talk long. Just wanted to say hey.","Hey back. Catch me when you get a break.",
   "I might have a minute. You still up for talking?","Yeah. I'm just sitting out here watching the street."},
}
for person,v in pairs(starts) do
 local k="hi_"..person
 line(k.."p",v[1],v[2],"positive","warm")
 line(k.."n",v[3],v[4],"neutral","home")
 line(k.."i",v[5],v[6],"neutral","open")
 route(k,k.."p",k.."n",k.."i")
end
-- Keyed to the six delivered questions per topic. Each row works for both
-- the interested and casual NPC versions of that turn.
local threads={
 music={
 {"I'll take the low part. You handle the chorus.","No solos for me. I'm the guy tapping the wheel.","Can I hum the bits I don't know?",
  "Deal. First time we sound good, I'm calling it a miracle.","That's the entire rhythm section sorted.","I was counting on it. I make up half the words."},
 {"You've got an audience right here.","I'm drawing the line at singing at a red light.","What if somebody starts singing back?",
  "Then I'd better give you a show.","Fair. Save it for the highway.","Then we've got a band."},
 {"I'll come in with a ridiculous drum fill.","No ballads. I can't get through one with a straight face.","Should we start with something slow?",
  "Drum solo before the first verse? Bold.","Fine, but now you have to make me laugh.","Sure. Gives us time to find the key."},
 {"Now I want to hear you do it.","No way I'm keeping a straight face either.","Are we even going to remember where we're headed?",
  "Only if you promise to join in.","Good. I'd hate to be the only one laughing.","Probably not. Better put the directions on."},
 {"A little live music sounds good to me.","I won't go if I can't hear myself think.","Do you ever go to shows alone?",
  "I love hearing them warm up before the first song.","We can always listen from outside.","Sometimes. I usually know someone by the end of the set."},
 {"Save me a spot next to you.","I can't stand having people packed in around me.","Would we still hear each other there?",
  "You can have the seat with the better view.","I know a place with a patio out back.","Between songs, absolutely. During, we'll see."}},
 food={
 {"That's my kind of midnight stop.","I can't do a whole meal that late.","Would they look at me funny if I went back for seconds?",
  "Good. Now I'm hungry again.","We can split something. I always order too much.","I think they'd remember your name."},
 {"All right, I'll try the hot stuff.","Nope. I'm leaving that bottle right where it is.","How hot are we talking?",
  "One drop first. Trust me on this.","Good. More for me.","Hot enough that you'll need a minute."},
 {"Okay, I'll keep a drink handy.","I'm done taking chances with hot sauce.","Would ice cream work?",
  "Get the big one.","Probably smart. I learned the hard way.","Sounds like an excuse for dessert. I'm in."},
 {"I'd eat a plate of that right now.","I don't trust myself anywhere near a stove.","How many tries did it take to get that right?",
  "Good, because I can't cook for just one.","You can keep me company while I cook.","Enough that I keep a spare pan around."},
 {"I'll even dry the dishes.","No promises about getting the pans spotless.","Do I get to taste it while it cooks?",
  "You just got invited back.","Soak them first. Works almost every time.","One bite. You're not getting dinner out of the pan."},
 {"Save me the last bite.","No dessert for me. I'm full just thinking about it.","Would you split one of each?",
  "You'd better get to it before I do.","All right. I'll take yours too.","Finally, somebody with a plan."}},
 sports={
 {"I want to see that shot for myself.","You talk a big game. I don't buy it yet.","How much practice do I get?",
  "Stand under the basket. You can get the rebound.","Good. I play better with a doubter.","Two shots. Then I'm keeping score."},
 {"Okay, you've got a deal.","No prizes. I want you to remember the score.","Is it too late to ask for a best of three?",
  "Shake on it first. No excuses later.","Oh, I'll remember. Will you?","Planning for a loss already?"},
 {"I'll use every practice shot I get.","Forget practice. Let's go straight to the game.","Do layups count as practice?",
  "I'll give you a tip if you want one.","I like the confidence. Let's see it.","Sure. Just don't hang on the rim."},
 {"I'd watch a whole game with you.","I can't stay still for an entire game.","Can I ask questions during the game?",
  "Good. I need someone to yell at the screen with.","We can catch the last quarter. That's when it gets good.","Yeah. Just give me a second if it's a close one."},
 {"I'll be cheering right beside you.","No chance I stay calm in the last minute.","How loud do you get if it goes to overtime?",
  "Then we might need to warn the neighbors.","Good. I hate being the only one pacing.","Depends who's winning."},
 {"I'll bring enough for everybody.","No sharing my last handful of chips.","Do we need actual food or just snacks?",
  "You're getting the best seat in the house.","Fine. I'll bring my own bag.","Both. Nobody wants to leave at halftime."}},
 cars={
 {"I know a road like that. Almost no traffic.","No detours for me if I'm stuck behind a bus.","Is it worth getting up early for?",
  "Quiet roads are getting hard to find.","That's when I turn off and try a side street.","Once the sun's up, yeah. Before that I need coffee."},
 {"I can see you in a convertible.","I wouldn't trust that roof in a storm.","What color would you go with?",
  "I can see the insurance bill too.","You're probably right. I'd still take it.","Dark green. The kind you only notice in the sun."},
 {"Sunset with the top down sounds good.","No chance I'm sitting on hot leather.","Would you keep the roof down in a little rain?",
  "You get about twenty perfect minutes out of it.","Bring a towel. I'm serious.","Only until the first drop goes down my neck."},
 {"All right. You'll have to show me where to start.","Hands off my car. I'm attached to the mess.","How much is this going to cost me?",
  "Give me an afternoon. I'll make a list.","Even the old receipts?","Depends. How much are you willing to do yourself?"},
 {"I'll hold one end of the tape.","No stripes then. I like keeping a low profile.","Just one down the middle?",
  "If it's crooked I'm blaming you.","That's probably better for resale anyway.","Sure, if we're both sober enough to find the middle."},
 {"I'm happy with that arrangement.","No shortcuts through anybody's backyard, okay?","Want to switch halfway?",
  "Good. I'll take care of the snacks too.","All right. I'll save my shortcuts for another day.","Yeah. I like getting a turn to stare out the window."}},
 travel={
 {"A weekend by the water sounds perfect.","I don't want a whole weekend away. Maybe a day trip.","Do we have to make reservations?",
  "Just imagine waking up to the waves.","I could do a day trip. Less to pack.","For a bed, yes. For everything else, no."},
 {"I'll make sure there's room for that.","No way I'm checking a bag. I'll pack light.","Should I bring a spare?",
  "Thanks. I always come back with more than I took.","You say that now. Wait till you start picking out shoes.","One extra never hurt anybody."},
 {"I'm following you as soon as we get there.","I refuse to set an alarm on vacation.","How early do we have to be there?",
  "Then keep up. I get excited on my first day away.","Fair. We can let the sun do the work.","Give it an hour after sunrise. It'll still be quiet."},
 {"I like leaving a little room for surprises.","No schedules for me once we're there.","What if we both want to do different things?",
  "The best part of my last trip wasn't on the map.","That's fine. Just tell me where we're sleeping.","Then we meet for dinner and swap stories."},
 {"An extra night sounds good to me.","I can't risk missing work for a ferry.","Do you think we could talk somebody into taking us across?",
  "Good. I never want to leave on the last day.","Then we take the early one. I'll set two alarms.","Maybe. You do the talking, I'll hold the bags."},
 {"I'm keeping mine somewhere I can see it.","I don't want to carry anything else home.","Would a picture be enough?",
  "Leave a little space for the next trip.","At least make sure you have both shoes.","Yeah. Get one of us before we get sunburned."}},
 movies={
 {"That works. You get first pick.","No sequels though. I'm tired of catching up.","Could we find one that's scary and funny?",
  "Don't say that unless you mean it. I have a list.","Agreed. I like knowing how it ends in one sitting.","I know a few where the scary parts are funny by accident."},
 {"I'll whisper. Promise.","I can't promise to keep quiet through bad acting.","Do the previews count?",
  "Good. I'm sitting right next to you.","Then we'd better watch it somewhere we won't get thrown out.","No. That's when we decide what we're seeing next."},
 {"Let's both guess the ending before it starts.","I'm keeping my guess to myself.","Can we change our minds halfway through?",
  "Write it down so neither of us cheats.","Fine. But I want to hear it when the lights come on.","Once. After that you're stuck with it."},
 {"I'll get a big bucket.","No sharing popcorn. I know how this goes.","Would you try something sweet with it?",
  "Get napkins too. I always forget.","Fair. I tend to eat mine before the movie starts.","Sure. Just keep it on your side first."},
 {"I like hanging around when the lights come on.","I'm out as soon as the credits roll.","Do you look up the extra scenes beforehand?",
  "Yeah. You can hear everybody's opinions all at once.","I'll meet you outside. Save me a minute.","No, I'm too scared I'll read the ending."},
 {"I'll put some thought into my pick.","I'm vetoing anything over two hours.","Do we have to tell each other in advance?",
  "Good. I'll take your pick seriously too.","Fine. I'm not sitting through an intermission either.","Surprise me. I'll try to do the same."}},
}
local echo={
 music={"Let's pick something with a chorus we both know.","Okay, I know one. You get the second verse.",
 "I'm vetoing anything I have to sing alone.","Duet it is. We'll go down together.",
 "Can I change my pick halfway through?","Once. After that it's my turn."},
 food={"Let's split a plate. You pick the good stuff.","Half for you, half for me. I'll leave you the crispy bits.",
 "I'm not doing the last dish. I always get stuck with it.","I can live with that. Hand me the towel.",
 "Should we start with something small?","Sure. We can always get another plate."},
 sports={"One friendly game, just the two of us.","All right. First to five gets bragging rights.",
 "Don't go easy on me. I'd hate that.","I wasn't planning to. Now you've got me curious.",
 "Could we start without keeping score?","For a few minutes. After that I can't help it."},
 cars={"I vote for the coast road. Windows down.","Same. I love that stretch where you can smell the salt.",
 "No highway for me. Too many people in a hurry.","Back roads it is. I'll keep an eye out for turns.",
 "You think it'd be nicer after dark?","Maybe. You can see the lights across the water then."},
 travel={"I'd take a weekend with you somewhere by the water.","Yeah. Two days with no errands sounds pretty good.",
 "No packed itinerary. I'm leaving room to sleep in.","Fine by me. I'll find breakfast when I get up.",
 "Would a single day away be enough?","Some days a couple hours would do it."},
 movies={"Let's each pick a movie and flip for who goes first.","Deal. I call heads.",
 "No scrolling through trailers all night. Pick one and hit play.","You're right. That's how I lost last Friday.",
 "What if we can't agree on one?","Then we take turns. You can complain during the credits."},
}

local function trio(node,items,p,n,i,destination)
 for index,id in ipairs({p,n,i}) do
  line(id,items[2*index-1],items[2*index],if index==1 then "positive" else "neutral",destination)
 end
 route(node,p,n,i)
end
for t,rows in pairs(threads) do
 for j,v in ipairs(rows) do
  local key=t..j
  trio(key,{v[1],v[4],v[2],v[5],v[3],v[6]},key.."p",key.."n",key.."i",t.."_echo")
 end
 trio(t.."_echo",echo[t],t.."_link",t.."_no",t.."_maybe","home")
end
-- Respect an explicit dislike. A thoughtful change of subject can repair the
-- last impression without forcing the conversation into an apology loop.
trio("declined",{
 "Okay. What do you like doing when you've got time to yourself?","I go sit outside when the street gets quiet. No plans, no noise.",
 "Fair enough. Let's drop it.","Thanks. I was worried you'd try to sell me on it.",
 "Want to pick the next subject?","Tell me one good thing that happened today."},
 "instead","dropit","yourpick","home")
R.instead.nextNode="porch";R.yourpick.nextNode="restart"
trio("porch",{
 "I like it out there right after it rains.","That smell is half the reason I go out.",
 "I wouldn't want company either. Enjoy it.","Thanks. I'll catch you later.",
 "Mornings or evenings?","Evenings. I need some time alone after work."},
 "rainfall","timeout","time","home")
R.time.nextNode="porchlate"
trio("porchlate",{
 "Then I'll let you have your evening. Talk soon.","Yeah. Text me tomorrow.",
 "I won't keep you up.","Thanks. I'm about ready to fall asleep.",
 "Better if I text you another time?","Give me a bit. I'll be around later."},
 "evening","sleep","check","home")

-- Same intent, different personalities. These are context-specific reactions.
local voices={
 day={
  creative="Found a five in my old jacket. Bought a coffee and drew the view from the window.",
  competitive="Scored a coffee with five bucks I found in my jacket. Calling that a win.",
  relaxed="Coffee on the porch. My old jacket had a five in the pocket, so it paid.",
  outgoing="My old jacket bought me coffee! Found a five in it and told the whole line.",
  reserved="A quiet coffee. Found five bucks in an old jacket on my way out."},
 rough={
  creative="Same. I've been staring at the same page for hours. Need to vent or want a distraction?",
  outgoing="Pretty bad too. You want to talk it out or should I tell you a ridiculous story?",
  relaxed="Long one here too. We can vent for a bit or talk about something else.",
  competitive="Rough. I hate feeling like I got nothing done. You need to vent or be distracted?",
  reserved="Mine wasn't great either. I can listen. Or try to take your mind off it."},
 fun={
  creative="Yes. Let me make the pancakes. I can almost get them to look like little fish.",
  outgoing="Absolutely. You know where they make those huge late-night pancakes?",
  relaxed="Yeah. The only thing better than pancakes in bed is pancakes before bed.",
  competitive="Yes. Bet I can finish a stack of pancakes before you.",
  reserved="Depends. If it's a quiet booth and a plate of pancakes, yes."},
 order={
  competitive="Iced with cinnamon. Bet you can't remember that tomorrow.",
  creative="Iced. A little cinnamon on top. Think you can picture it?",
  outgoing="Iced coffee, a little cinnamon. Wait, you're actually going to remember?",
  relaxed="Iced with a little cinnamon. No pressure if you forget.",
  reserved="Iced with cinnamon. Nobody ever asks me that."},
 advice={
  creative="Let me get it out first. It's hard to explain while I'm still in it.",
  competitive="Just listen for now. I've already given myself enough advice.",
  outgoing="Let me vent first. You might want to get comfortable.",
  reserved="I just want someone to listen for a minute. Thanks for asking.",
  relaxed="I think I just need to talk it out."},
 apology={
  competitive="You owned it. I respect that. Let's try again.",
  creative="Thank you. I had a whole reply typed out. I'm glad I didn't send it.",
  reserved="Thanks. I'm still a little hurt. Can we take it slow?",
  outgoing="I appreciate that. I'd rather keep talking than stay mad.",
  relaxed="Thanks for saying it. Let's take a breath and start again."},
}
local negativeWelcome={
 competitive={sports=true,movies=true,black=true,trade=true},
 reserved={music=true,travel=true,movies=true,rest=true,drop=true,dropit=true},
 relaxed={food=true,cars=true,travel=true,backoff=true,rest=true},
 outgoing={sports=true,food=true,trade=true,black=true},
 creative={movies=true,music=true,cars=true,rest=true},
}
local introText={
 outgoing="Hey! Glad we got to talking. What are you up to?",
 relaxed="Hey, it's me. Text when you get a minute.",
 competitive="You seem fun. What's something you're good at?",
 reserved="Hey. I'm glad you reached out.",
 creative="Hi! Tell me one good thing about your day.",
}
local relaunch={
 day={"Anything make you smile today?","You get a chance to stop for coffee today?"},
 rough={"You ever have a day you just want to do over?","Please tell me your day went better than mine."},
 fun={"Would you judge me if I made breakfast at midnight?","Still up for pancakes after dark?"},
}
local function recent(c,text)
 local rows=c.messages or {}
 for k=#rows,math.max(1,#rows-11),-1 do
  if rows[k].text==text then return true end
 end
 return false
end
local function nodeFor(c)
 local messages=c.messages or {}
 local last=messages[#messages]
 if c.replyAnchor and (not last or last.who~="them" or last.text~=c.replyAnchor) then return "home" end
 if not c.path and last and last.who=="them" and introText[c.personality]==last.text then return "hi_"..c.personality end
 return c.path or "home"
end
local function relation(c)
 local score=((c.friendship or 0)+(c.trust or 0)+(c.attraction or 0))/3
 local memory=c.memory and c.memory.score or 0
 return score,math.clamp(memory,-100,100)
end

function B.options(c,more)
 local choices={}
 if not c or not c.matched or (c.texting and c.texting.queue and #c.texting.queue>0) then return choices end
 local node=nodeFor(c)
 local score,history=relation(c)
 local limit=if more then 8 else 3
 local function one(key)
  if #choices>=limit or key==c.lastBranch then return end
  for _,v in ipairs(choices) do if v.id=="b_"..key then return end end
  local text=R[key].outgoing
  if relaunch[key] and recent(c,text) then
   local variants=relaunch[key]
   text=if recent(c,variants[1]) then variants[2] else variants[1]
  end
  local tone=intent[node] and intent[node][key] or "topic"
  table.insert(choices,{id="b_"..key,label=text,tone=tone})
 end
 for _,key in ipairs(paths[node] or {}) do one(key) end
 if node~="distance" and node~="repair" then
  if recalls[c.outingTopic] then one(recalls[c.outingTopic]) end
  if node=="home" then
   if (c.dates or 0)>0 then one("date")
   elseif c.lastActivityKind=="drive" then one("drive")
   elseif c.lastDance then one("dance")
   elseif c.lastActivity then one("again") end
  end
  if score>=35 and history>=2 and node~="homesick" then one("secret") end
  one("day");one("rough");one("fun")
 end
 return choices
end
function B.compose(c,t,r)
 if type(t)~="string" or string.sub(t,1,2)~="b_" then return nil end
 local choice
 for _,v in ipairs(B.options(c,true)) do if v.id==t then choice=v;break end end
 if not choice then return nil end
 local id=t:sub(3)
 local v=R[id];local score,history=relation(c)
 local reply,mood=v.reply,v.mood
 local voice=voices[id] and voices[id][c.personality]
 if voice then reply=voice end
 local topic=id:match("^(%a+)[1-6][pni]$") or id:match("^(%a+)_")
 local welcomes=negativeWelcome[c.personality]
 if choice.tone=="negative" and mood=="neutral" and welcomes and welcomes[topic or id] then
  mood="positive"
  if id=="sports1n" then reply="Finally, somebody's calling my bluff. Now I really want to play you."
  elseif id=="music1n" then reply="Perfect. Honestly I hate having to sing in front of people too."
  elseif id=="movies1n" then reply="Thank you. I miss stories that end when the credits roll."
  elseif id=="rest" then reply="Good call. I could use a laugh myself. Want to hear something ridiculous?"
  elseif id=="black" then reply="Honest answer. I like that. How about tea instead?" end
 elseif choice.tone=="indecisive" and topic and threads[topic] and
      (c.personality=="creative" or c.personality=="reserved") and history>=0 then mood="positive"
 end
 if id=="flirt" or id=="tender" then
  if history<0 or score<15 or (c.texting and (c.texting.vibe or 0)<0) then
   reply="I like talking to you, but that's a little fast for me.";mood="negative"
  elseif score<30 or (c.personality=="reserved" and score<40) then
   reply="Let's keep getting to know each other first, okay?";mood="neutral"
  elseif score>=55 and history>=4 then
   local a=c.texting or {}
   if (a.vibe or 0)>=2 and (a.mutual or (c.dates or 0)>0) and (c.attraction or 0)>=75 and (c.trust or 0)>=65 then
    local bold={outgoing="I almost sent you a voice note. You'd have heard me grinning through the whole thing.",
     reserved="I keep typing what I want to do when I see you. Maybe I'll whisper it instead.",
     creative="I keep picturing a long goodnight kiss. I haven't worked out the rest of the evening.",
     competitive="Bet I can get you to blush before we even say hello.",
     relaxed="I could spend a whole evening on the couch with you and never find the remote."}
    reply=bold[c.personality] or reply
   else reply="Then say when. I've been wanting to see you all day." end
  end
 elseif id=="sweet" and (score<15 or history<0) then
  reply="Ha, glad I could make your day a little better.";mood="neutral"
 elseif id=="apology" and history<=-5 then
  reply="Thanks. I need to see you actually listen next time.";mood="neutral"
 elseif id=="secret" and c.personality=="competitive" then
  reply="I still practice what to say before I call home. Even my own family.";mood="positive"
 elseif id=="listen" and c.personality=="creative" then
  reply="I scrapped a whole week's work. I needed to tell somebody.";mood="positive"
 elseif topic and threads[topic] and id==topic.."_link" and history<0 then
  mood="neutral";reply="Maybe another time. I think we should take things a little slower."
 end
 -- Do not replay the same anecdote word-for-word on a recent revisit.
 if recent(c,reply) then
  if id=="day" then
   local line="Still thinking about that coffee my old jacket paid for."
   reply=if recent(c,line) then "Yeah. Bought another cup. Checked that jacket again, just in case." else line
  elseif id=="rough" then reply="Another long one? I'm here. Listening or distractions this time?"
  elseif id=="fun" then reply="Still yes. I haven't changed my mind about midnight pancakes."
  elseif id=="order" then reply="Same as before. Iced with cinnamon. You checking your notes?"
  elseif id=="cinnamon" then reply="You still remember. I like that."
  elseif voice and voice~=v.reply then reply=v.reply
  end
 end
 return {outgoing=choice.label,reply=reply,mood=mood}
end
function B.delivered(c,t,mood)
 local id=if type(t)=="string" and string.sub(t,1,2)=="b_" then string.sub(t,3) else nil
 local row=id and R[id]
 local last=c.messages and c.messages[#c.messages]
 c.replyAnchor=if last and last.who=="them" then last.text else nil
 if row then
  c.lastBranch=id;c.path=row.nextNode
  if recalls[c.outingTopic]==id then c.outingTopic=nil end
  if mood=="negative" and id~="blame" then c.path="repair"
  elseif (id=="flirt" or id=="tender") and mood=="neutral" then c.path="reset"
  elseif id=="sweet" and mood=="neutral" then c.path="home" end
 elseif threads[t] then
  local turns=c.texting and c.texting.turns
  local n=turns and turns[t] or 1
  c.lastBranch=nil
  if mood=="negative" then c.path="declined"
  elseif mood==nil and c.texting and c.texting.softExit then
   c.path=({"porch","porchlate","home"})[(n-2)%3+1]
  elseif c.texting and c.texting.replyTopic==t and c.texting.replyNode then
   c.path=t..c.texting.replyNode
  else c.path=t..((n-1)%6+1) end
 elseif t=="cool_off" then c.path="declined";c.lastBranch=nil
 else
  -- Invitations, cancellations and unrelated messages supersede old prompts.
  c.path=if mood=="negative" then "repair" elseif mood=="positive" then "warm" else "home"
  c.lastBranch=nil
 end
end
return B
