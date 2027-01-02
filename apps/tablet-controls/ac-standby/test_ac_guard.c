// SPDX-License-Identifier: BSD-2-Clause-Patent
#include "ac_guard_policy.h"
#include <assert.h>
int main(void){
 ACInputs x={1,1,1,0,1};ACGuard g={0};
 assert(ac_event(&g,(ACInputs){0,1,1,0,1})==GUARD_NONE);
 assert(ac_event(&g,x)==GUARD_ARM);uint64_t t=g.generation;
 assert(ac_event(&g,x)==GUARD_NONE);assert(ac_deadline(&g,x,t+1)==GUARD_NONE);
 assert(ac_deadline(&g,x,t)==GUARD_ACQUIRE);ac_acquire_result(&g,1);
 assert(ac_event(&g,x)==GUARD_NONE);
 assert(ac_event(&g,(ACInputs){1,0,1,0,1})==GUARD_RELEASE);
 assert(ac_event(&g,x)==GUARD_ARM);t=g.generation;
 assert(ac_manual(&g)==GUARD_NONE);assert(ac_deadline(&g,x,t)==GUARD_NONE);assert(ac_event(&g,x)==GUARD_NONE);
 assert(ac_event(&g,(ACInputs){1,1,0,0,1})==GUARD_NONE);assert(ac_event(&g,x)==GUARD_NONE);ac_user_wake(&g);assert(ac_event(&g,x)==GUARD_ARM);t=g.generation;
 assert(ac_deadline(&g,x,t)==GUARD_ACQUIRE);ac_acquire_result(&g,0);assert(ac_event(&g,x)==GUARD_NONE);
 assert(ac_event(&g,(ACInputs){1,1,0,0,1})==GUARD_NONE);assert(ac_event(&g,x)==GUARD_NONE);ac_user_wake(&g);assert(ac_event(&g,x)==GUARD_ARM);t=g.generation;
 assert(ac_deadline(&g,x,t)==GUARD_ACQUIRE);ac_acquire_result(&g,1);
 assert(ac_event(&g,(ACInputs){1,1,1,1,1})==GUARD_RELEASE);
 assert(ac_event(&g,(ACInputs){1,1,1,0,0})==GUARD_NONE);
 assert(ac_event(&g,(ACInputs){1,-1,1,0,1})==GUARD_NONE);
 assert(ac_event(&g,(ACInputs){1,1,-1,0,1})==GUARD_NONE);
 ac_user_wake(&g);assert(ac_event(&g,x)==GUARD_ARM);t=g.generation;
 assert(ac_deadline(&g,(ACInputs){1,0,1,0,1},t)==GUARD_NONE);
 return 0;
}
