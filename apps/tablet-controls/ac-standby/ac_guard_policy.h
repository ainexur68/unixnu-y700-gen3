#ifndef AC_GUARD_POLICY_H
#define AC_GUARD_POLICY_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct {
    uint64_t generation;
    int armed,held,suspended;
} ACGuard;
enum { GUARD_NONE=0, GUARD_ARM=1, GUARD_RELEASE=2, GUARD_ACQUIRE=3 };
typedef struct {
    int enabled,ac,asleep,system_sleeping,safe;
} ACInputs;
// All calls serialized on main queue. No I/O or timer inside policy.
int ac_event(ACGuard *g, ACInputs in);
int ac_deadline(ACGuard *g, ACInputs in, uint64_t token);
int ac_manual(ACGuard *g);
void ac_user_wake(ACGuard *g);
int ac_wake_edge(ACGuard *g);
int ac_should_watch(ACGuard *g,uint64_t token);
void ac_acquire_result(ACGuard *g,int ok);
#ifdef __cplusplus
}
#endif
#endif
