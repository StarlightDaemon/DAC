// SPDX-License-Identifier: MIT
// Synthetic milliseconds and display IDs only. No windows, input hooks or device I/O.
void ThreeDisplayPolicy() {
    std::vector<std::string> ids{"A","B","C"};
    int rotations=0;
    do {
        const auto& video=ids[0];
        const auto& work=ids[1];
        const auto& idle=ids[2];
        auto desk=[&] {
            Controller c;
            c.config.automatic=true;
            c.config.timeout=10;
            c.Topology(ids,0);
            return c;
        };
        auto sample=[](Time now,const std::set<std::string>& targets,bool playing=true) {
            Media m;m.valid=true;m.at=now;
            if(playing)AddAudioContribution(m,Policy{},{"","player.exe",true},false,targets);
            return m;
        };
        auto quiet=[&](Time now){return sample(now,{},false);};
        auto black=[](const Controller& c,const std::string& id){return c.nodes.at(id).state==State::Black;};

        // A moving pointer on the work screen, then a pointer parked away from focus.
        auto c=desk();
        c.Activity(9000,true,work,{work},true);
        c.Tick(9999,sample(9999,{video}));
        Check(c.explanations.at(idle).remaining==1,"tri: last millisecond of idle countdown");
        c.Tick(10000,sample(10000,{video}));
        Check(black(c,idle)&&c.explanations.at(video).primary==Reason::Media&&
            c.explanations.at(work).remaining==9000,"tri: only unused screen covers during work and video");
        c.Activity(11000,true,idle,{work},true);
        Check(!black(c,idle)&&c.nodes.at(work).last==11000,"tri: default keyboard also wakes parked pointer display");

        c=desk();
        auto saved=Serialize(c.config);
        c.focusTyping=true;
        c.Activity(9000,true,idle,{work},true);
        c.Tick(10000,sample(10000,{video}));
        Check(black(c,idle)&&c.nodes.at(work).last==9000,"tri: focus typing lets parked screen time out");
        auto parked=c.nodes.at(idle);
        Check(c.Activity(11000,true,idle,{work},true)==1&&FeatureNodeSame(parked,c.nodes.at(idle)),
            "tri: typing does not wake the parked screen");
        Check(c.Activity(12000,false,idle,{work},true)==1&&!black(c,idle)&&c.nodes.at(work).last==11000,
            "tri: pointer still wakes its own display");
        Check(c.Activity(13000,true,idle,{},true)==1&&c.nodes.at(idle).last==13000,
            "tri: missing focus falls back to cursor");
        Check(c.Activity(14000,true,idle,{work},true,13500,false)==1&&c.nodes.at(idle).last==14000,
            "tri: stale focus cannot redirect typing");
        Check(c.Activity(15000,true,idle,{work,video},true)==2&&c.nodes.at(idle).last==14000,
            "tri: spanning foreground credits both displays");
        Check(Serialize(c.config)==saved,"tri: session toggle never persists");
        c.config.monitors[idle].hardware=true;
        Check(c.Activity(16000,true,idle,{work},true)==2,"tri: hardware target retains original wake path");
        c.config.monitors[idle].hardware=false;
        c.config.monitors[idle].input=2;
        Check(c.Activity(17000,true,idle,{work},true)==2,"tri: explicit cursor override wins");
        c.config.perInput=false;
        Check(c.Activity(18000,true,idle,{work},true)==3,"tri: global input remains shared");

        // One temporary reading hold, including its exact expiry and fresh idle interval.
        c=desk();
        Check(c.KeepAwake(video,1000,15),"tri: hold the static reference");
        c.Activity(9000,true,work,{work},true);
        c.Tick(10000,quiet(10000));
        auto peer=c.nodes.at(idle);
        Check(black(c,idle)&&c.explanations.at(video).primary==Reason::KeepAwake,"tri: scoped reading hold");
        for(Time t=15000;t<=915000;t+=5000){
            c.Activity(t,true,work,{work},true);
            c.Tick(t,quiet(t));
            if(t==900000)Check(c.explanations.at(video).remaining==1000,"tri: one second left on hold");
            if(t==905000)Check(c.explanations.at(video).remaining==10000,"tri: first poll after expiry restarts idle interval");
            Check(FeatureNodeSame(c.nodes.at(idle),peer)&&!black(c,work)&&black(c,video)==(t==915000),
                "tri: reading, typing and covered peer keep separate histories");
        }

        // Move the player to the covered screen, pause, then let the audio grace expire.
        c=desk();
        MediaGrace grace;
        c.Activity(9000,true,work,{work},true);
        c.Tick(10000,grace.Apply(sample(10000,{video}),1000));
        c.Tick(11000,grace.Apply(sample(11000,{idle}),1000));
        Check(c.explanations.at(video).remaining==9000&&c.explanations.at(idle).primary==Reason::Media,
            "tri: moved player opens destination and releases former display");
        c.Tick(13000,grace.Apply(quiet(13000),1000));
        Check(c.explanations.at(idle).primary==Reason::Media,"tri: pause grace includes two seconds");
        c.Tick(14000,grace.Apply(quiet(14000),1000));
        Check(c.explanations.at(idle).remaining==9000,"tri: pause grace ends");
        c.Activity(18000,true,work,{work},true);
        c.Tick(20000,quiet(20000));
        Check(black(c,video)&&!black(c,idle),"tri: original panel covers first");
        c.Tick(23000,quiet(23000));
        Check(black(c,idle)&&!black(c,work),"tri: paused panel covers after grace");
        peer=c.nodes.at(idle);
        auto typing=c.nodes.at(work);
        Check(c.Activity(23001,false,video,{work},true)==1&&!black(c,video)&&
            FeatureNodeSame(peer,c.nodes.at(idle))&&FeatureNodeSame(typing,c.nodes.at(work)),
            "tri: pointer wakes one covered panel without changing peers");

        c=desk();
        c.Activity(9000,true,work,{work},true);
        c.Tick(10000,sample(10000,{video,work}));
        Check(black(c,idle)&&c.nodes.at(video).state==State::Suppressed&&c.nodes.at(work).state==State::Suppressed,
            "tri: one browser process with windows on two panels");
        c.Tick(11000,sample(11000,{}));
        for(const auto& id:ids)Check(c.nodes.at(id).state==State::Suppressed&&
            c.explanations.at(id).primary==Reason::UnassignedMedia,"tri: audio without a window explains the global hold");
        c.config.monitors[idle].media=0;
        c.Tick(21000,sample(21000,{}));
        Check(black(c,idle)&&!black(c,video),"tri: explicit ignore-media override stays local");

        c=desk();
        c.config.nicknames[video]="Reference";
        c.config.monitors[video].timeout=20;
        c.Tick(10000,quiet(10000));
        c.Reset(11000);
        c.Topology({work,idle},12000);
        Check(!c.nodes.contains(video),"tri: disconnected identity removed");
        c.Topology({idle,work,video},13000);
        Check(c.Activity(13001,false,video,{},true,12999)==0,"tri: reject pre-resume event");
        c.Tick(23000,quiet(23000));
        Check(black(c,work)&&black(c,idle)&&c.explanations.at(video).remaining==10000&&
            c.config.nicknames.at(video)=="Reference","tri: reorder keeps timeout and name on stable identity");
        ++rotations;
    } while(std::next_permutation(ids.begin(),ids.end()));
    Check(rotations==6,"tri: all role assignments");
    puts("THREE DISPLAY PASS: 6 role orders, typing/video, reading, transfer/pause, shared and unassigned audio, selective wake, reconnect");
}
