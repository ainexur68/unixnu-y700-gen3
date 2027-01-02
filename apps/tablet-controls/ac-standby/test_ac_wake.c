// SPDX-License-Identifier: BSD-2-Clause-Patent
#include "ac_guard_policy.h"
#include <assert.h>
static int wake(ACGuard*g,ACInputs stale_cg){
#ifdef BEFORE
 // Old ACStandbyGuard has no lower-layer wake event: even evaluate with stale CG holds.
 return ac_event(g,stale_cg);
#else
 (void)stale_cg;
 return ac_wake_edge(g);
#endif
}
int main(void){
 ACGuard g={0};ACInputs off={1,1,1,0,1};
#ifndef BEFORE
 ACInputs on={1,1,0,0,1};
#endif
 assert(ac_event(&g,off)==GUARD_ARM);uint64_t t=g.generation;
 assert(ac_deadline(&g,off,t)==GUARD_ACQUIRE);ac_acquire_result(&g,1);
#ifndef BEFORE
 assert(ac_should_watch(&g,t));assert(!ac_should_watch(&g,t+1));
#endif
 // Native wake arrives before CG becomes active: release immediately, not after refresh.
 assert(wake(&g,off)==GUARD_RELEASE);
#ifndef BEFORE
 assert(!ac_should_watch(&g,t));assert(ac_deadline(&g,off,t)==GUARD_NONE);
 assert(ac_event(&g,on)==GUARD_NONE);ac_user_wake(&g);
 assert(ac_event(&g,off)==GUARD_ARM);t=g.generation;
 assert(ac_deadline(&g,off,t)==GUARD_ACQUIRE);ac_acquire_result(&g,1);
 assert(ac_manual(&g)==GUARD_RELEASE);assert(ac_wake_edge(&g)==GUARD_NONE);
 // Ambiguous wake edge must not clear manually suspended latch.
 assert(ac_event(&g,off)==GUARD_NONE);ac_user_wake(&g);
 assert(ac_event(&g,off)==GUARD_ARM);t=g.generation;
 assert(ac_deadline(&g,(ACInputs){1,0,1,0,1},t)==GUARD_NONE);
 assert(ac_event(&g,(ACInputs){1,1,1,0,0})==GUARD_NONE);
#endif
 return 0;
}
