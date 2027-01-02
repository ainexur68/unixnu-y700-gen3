#include "ac_guard_policy.h"
static int eligible(ACGuard *g, ACInputs in){
    return in.enabled && in.ac==1 && in.asleep==1 && !in.system_sleeping && in.safe==1 && !g->suspended;
}
static int clear(ACGuard *g){
    ++g->generation;g->armed=0;
    if(g->held){g->held=0;return GUARD_RELEASE;}return GUARD_NONE;
}
int ac_event(ACGuard *g, ACInputs in){
    // Explicit session/display wake clears the manual latch, not a transient read.
    if(!eligible(g,in))return clear(g);
    if(g->held||g->armed)return GUARD_NONE;
    ++g->generation;g->armed=1;return GUARD_ARM;
}
int ac_deadline(ACGuard *g, ACInputs in, uint64_t token){
    if(!g->armed||token!=g->generation)return GUARD_NONE;
    if(!eligible(g,in))return clear(g);
    g->armed=0;
    return GUARD_ACQUIRE;
}
int ac_manual(ACGuard *g){g->suspended=1;return clear(g);}
void ac_user_wake(ACGuard *g){g->suspended=0;}
// A kernel/user-active wake indication must release even if CG is still reporting dark.
int ac_wake_edge(ACGuard *g){return clear(g);}
int ac_should_watch(ACGuard *g,uint64_t token){return g->held && token==g->generation;}
void ac_acquire_result(ACGuard *g,int ok){
    g->held=ok!=0;
    // Failed native acquire is not repeatedly retried while the screen is dark.
    if(!ok)g->suspended=1;
}
// Scalar C ABI for Swift. No ABI dependence on Swift struct layout.
#include <stdlib.h>
void *ac_policy_create(void){return calloc(1,sizeof(ACGuard));}
void ac_policy_free(void *p){free(p);}
uint64_t ac_policy_generation(void *p){return ((ACGuard*)p)->generation;}
int ac_policy_event(void*p,int e,int ac,int asleep,int sleep,int safe){
    ACInputs in={e,ac,asleep,sleep,safe};return ac_event(p,in);
}
int ac_policy_deadline(void*p,int e,int ac,int asleep,int sleep,int safe,uint64_t token){
    ACInputs in={e,ac,asleep,sleep,safe};return ac_deadline(p,in,token);
}
int ac_policy_manual(void*p){return ac_manual(p);}
void ac_policy_result(void*p,int ok){ac_acquire_result(p,ok);}
