// SPDX-License-Identifier: BSD-2-Clause-Patent
#import <AppKit/AppKit.h>
#import <CoreGraphics/CoreGraphics.h>
#import <IOKit/ps/IOPowerSources.h>
#import <IOKit/IOKitLib.h>
#import <IOKit/IOMessage.h>
#import <IOKit/pwr_mgt/IOPMLib.h>
#include "ac_guard_policy.h"

@interface TBACStandbyGuard : NSObject {
@public ACGuard policy;
    BOOL enabled, systemSleeping;
    IOPMAssertionID assertion;
    CFRunLoopSourceRef supplySource;
    NSMutableArray<id> *tokens;
    IONotificationPortRef interestPort;
    io_service_t rootService,wranglerService;
    io_object_t rootInterest,wranglerInterest;
    dispatch_source_t heldWatch;
    uint64_t recheckGeneration;

}
-(void)evaluate:(int)screenOverride;
-(void)manualRelease;
-(void)setEnabled:(BOOL)value;
-(void)rootMessage:(uint32_t)message;
-(void)wranglerMessage:(uint32_t)message;
-(void)nativeWakeEdge;
-(void)scheduleRecheck;
-(void)startHeldWatch;
-(void)stopHeldWatch;
-(void)setupInterests;
-(void)removeInterests;
@end
static int externalAC(void) {
    CFTypeRef info=IOPSCopyPowerSourcesInfo();
    if(!info)return -1;
    CFStringRef type=IOPSGetProvidingPowerSourceType(info);
    int result=type?(CFEqual(type,CFSTR("AC Power"))?1:0):-1;
    if(result==1) {
        // Unknown/critically low battery is fail-closed, including weak external supply.
        CFArrayRef list=IOPSCopyPowerSourcesList(info);
        BOOL known=NO;
        if(list) {
            for(CFIndex i=0;i<CFArrayGetCount(list);++i) {
                NSDictionary *desc=(__bridge NSDictionary*)IOPSGetPowerSourceDescription(info,CFArrayGetValueAtIndex(list,i));
                if(![desc[@"Type"] isEqual:@"InternalBattery"])continue;
                NSNumber *cap=desc[@"Current Capacity"], *max=desc[@"Max Capacity"];
                if([cap isKindOfClass:NSNumber.class] && [max isKindOfClass:NSNumber.class] && max.doubleValue>0 && cap.doubleValue>=0 && cap.doubleValue<=max.doubleValue && cap.doubleValue*100/max.doubleValue>=15)known=YES;
            }
            CFRelease(list);
        }
        if(!known)result=-1;
    }
    CFRelease(info);
    return result;
}
static int displayAsleep(void) {
    CGDirectDisplayID d=CGMainDisplayID();
    if(!d||!CGDisplayIsOnline(d))return -1;
    return CGDisplayIsAsleep(d)?1:(CGDisplayIsActive(d)?0:-1);
}
static int thermalSafe(void) {
    NSProcessInfoThermalState state=NSProcessInfo.processInfo.thermalState;
    return state==NSProcessInfoThermalStateNominal||state==NSProcessInfoThermalStateFair;
}
// Public SDK macros; value from XNU IOPMPrivate.h (root general-interest message).
static const uint32_t kTBUserActiveChanged=iokit_family_msg(sub_iokit_powermanagement,0x400);
static void rootChanged(void *context,io_service_t service,natural_t type,void *argument) {
    (void)service;(void)argument;
    [(__bridge TBACStandbyGuard*)context rootMessage:type];
}
static void wranglerChanged(void *context,io_service_t service,natural_t type,void *argument) {
    (void)service;(void)argument;
    [(__bridge TBACStandbyGuard*)context wranglerMessage:type];
}
static void supplyChanged(void *context) {
    TBACStandbyGuard *guard=(__bridge TBACStandbyGuard*)context;
    // Source is explicitly scheduled on the main runloop.
    [guard evaluate:-1];
}
@implementation TBACStandbyGuard
-(instancetype)init {
    if(!(self=[super init]))return nil;
    tokens=[NSMutableArray array];assertion=kIOPMNullAssertionID;
    return self;
}
// A root user-active edge or wrangler powered-on is a release hint, never an
// authoritative off indication. CG may lag the edge; the existing 5s arm always
// confirms actual CG display asleep before a new assertion.
-(void)scheduleRecheck {
    const uint64_t gen=++recheckGeneration;
    __weak TBACStandbyGuard *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{
        TBACStandbyGuard *owner=weakSelf;
        if(!owner||!owner->enabled||gen!=owner->recheckGeneration)return;
        if(!owner->systemSleeping&&displayAsleep()==0)ac_user_wake(&owner->policy);
        [owner evaluate:-1];
    });
}
-(void)nativeWakeEdge {
    if(!enabled)return;
    [self apply:ac_wake_edge(&policy)];
    if(assertion!=kIOPMNullAssertionID)[self releaseAssertion];
    if(!systemSleeping&&displayAsleep()==0)ac_user_wake(&policy);
    [self scheduleRecheck];
}
-(void)rootMessage:(uint32_t)message {
    if(!enabled||message!=kTBUserActiveChanged)return;
    CFTypeRef active=rootService?IORegistryEntryCreateCFProperty(rootService,CFSTR("IOPMUserIsActive"),kCFAllocatorDefault,0):NULL;
    const int value=active && CFGetTypeID(active)==CFBooleanGetTypeID()?(CFBooleanGetValue((CFBooleanRef)active)?1:0):-1;
    if(active)CFRelease(active);
    if(value!=0){if(policy.held)NSLog(@"AC standby release via root user-active edge (%d)",value);[self nativeWakeEdge];}else [self scheduleRecheck];
}
-(void)wranglerMessage:(uint32_t)message {
    if(!enabled)return;
    if(message==kIOMessageDeviceHasPoweredOn){if(policy.held)NSLog(@"AC standby release via display wrangler wake");[self nativeWakeEdge];}
    else if(message==kIOMessageDeviceWillPowerOff)[self scheduleRecheck];
}
-(void)setupInterests {
    interestPort=IONotificationPortCreate(kIOMainPortDefault);
    if(!interestPort)return;
    CFRunLoopSourceRef source=IONotificationPortGetRunLoopSource(interestPort);
    if(!source){IONotificationPortDestroy(interestPort);interestPort=nullptr;return;}
    CFRunLoopAddSource(CFRunLoopGetMain(),source,kCFRunLoopCommonModes);
    rootService=IOServiceGetMatchingService(kIOMainPortDefault,IOServiceMatching("IOPMrootDomain"));
    wranglerService=IOServiceGetMatchingService(kIOMainPortDefault,IOServiceMatching("IODisplayWrangler"));
    IOReturn rr=rootService?IOServiceAddInterestNotification(interestPort,rootService,kIOGeneralInterest,rootChanged,(__bridge void*)self,&rootInterest):kIOReturnNotFound;
    IOReturn wr=wranglerService?IOServiceAddInterestNotification(interestPort,wranglerService,kIOGeneralInterest,wranglerChanged,(__bridge void*)self,&wranglerInterest):kIOReturnNotFound;
    NSLog(@"AC standby native interests: root=%x wrangler=%x (delivery not assumed)",rr,wr);
}
-(void)removeInterests {
    if(rootInterest){IOObjectRelease(rootInterest);rootInterest=0;}
    if(wranglerInterest){IOObjectRelease(wranglerInterest);wranglerInterest=0;}
    if(rootService){IOObjectRelease(rootService);rootService=0;}
    if(wranglerService){IOObjectRelease(wranglerService);wranglerService=0;}
    if(interestPort){
        CFRunLoopSourceRef source=IONotificationPortGetRunLoopSource(interestPort);
        if(source)CFRunLoopRemoveSource(CFRunLoopGetMain(),source,kCFRunLoopCommonModes);
        IONotificationPortDestroy(interestPort);interestPort=nullptr;
    }
}
-(void)stopHeldWatch {
    if(heldWatch){dispatch_source_cancel(heldWatch);heldWatch=nil;}
}
-(void)startHeldWatch {
    [self stopHeldWatch];
    const uint64_t generation=policy.generation;
    heldWatch=dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER,0,0,dispatch_get_main_queue());
    // Safety check only while an assertion is held. At most 1/30Hz; no poll when lit/off.
    dispatch_source_set_timer(heldWatch,dispatch_time(DISPATCH_TIME_NOW,30*NSEC_PER_SEC),30*NSEC_PER_SEC,NSEC_PER_SEC);
    __weak TBACStandbyGuard *weakSelf=self;
    dispatch_source_set_event_handler(heldWatch,^{
        TBACStandbyGuard *owner=weakSelf;
        if(owner&&ac_should_watch(&owner->policy,generation)){
            const int asleep=displayAsleep();
            if(asleep==0 && !owner->systemSleeping){NSLog(@"AC standby missed display edge; held safety check releasing");ac_user_wake(&owner->policy);}
            [owner evaluate:asleep];
        }
    });
    dispatch_resume(heldWatch);
}
-(ACInputs)inputs:(int)screenOverride {
    return {enabled && supplySource!=nullptr,externalAC(),screenOverride>=0?screenOverride:displayAsleep(),systemSleeping,thermalSafe()};
}
-(void)releaseAssertion {
    [self stopHeldWatch];
    if(assertion==kIOPMNullAssertionID)return;
    IOReturn rc=IOPMAssertionRelease(assertion);
    if(rc==kIOReturnSuccess){assertion=kIOPMNullAssertionID;return;}
    // Best effort turn-off when release service races. Do not acquire a second assertion.
    IOReturn off=IOPMAssertionSetProperty(assertion,kIOPMAssertionLevelKey,(__bridge CFTypeRef)@(kIOPMAssertionLevelOff));
    if(off!=kIOReturnSuccess)NSLog(@"AC standby assertion release failed (%x/%x); exit app to clear owner",rc,off);
}
-(void)apply:(int)action {
    if(action==GUARD_RELEASE){[self releaseAssertion];return;}
    if(action!=GUARD_ARM)return;
    const uint64_t generation=policy.generation;
    __weak TBACStandbyGuard *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        TBACStandbyGuard *owner=weakSelf;
        if(!owner)return;
        ACInputs current=[owner inputs:-1];
        int step=ac_deadline(&owner->policy,current,generation);
        if(step!=GUARD_ACQUIRE){[owner apply:step];return;}
        if(owner->assertion!=kIOPMNullAssertionID){ac_acquire_result(&owner->policy,0);return;}
        IOPMAssertionID id=kIOPMNullAssertionID;
        IOReturn result=IOPMAssertionCreateWithName(CFSTR("PreventSystemSleep"),kIOPMAssertionLevelOn,CFSTR("Tablet Controls: AC-only unattended display-off"),&id);
        const BOOL acquired=result==kIOReturnSuccess && id!=kIOPMNullAssertionID;
        if(acquired)owner->assertion=id;
        ac_acquire_result(&owner->policy,acquired);
        // Re-read actual AC/display after native call, release if conditions changed.
        if(acquired){[owner evaluate:-1];if(owner->policy.held)[owner startHeldWatch];}
    });
}
-(void)evaluate:(int)screenOverride {
    if(!enabled && assertion==kIOPMNullAssertionID)return;
    ACInputs in=[self inputs:screenOverride];
    int a=ac_event(&policy,in);
    [self apply:a];
    // Native release can fail; keep the ID and retry only on later events.
    if(!policy.held && assertion!=kIOPMNullAssertionID && a!=GUARD_RELEASE)[self releaseAssertion];
}
-(void)manualRelease {
    [self apply:ac_manual(&policy)];
    if(assertion!=kIOPMNullAssertionID)[self releaseAssertion];
}
-(void)setEnabled:(BOOL)value {
    if(value==enabled){if(value)[self evaluate:-1];else [self manualRelease];return;}
    if(!value){
        enabled=NO;++recheckGeneration;[self manualRelease];[self removeInterests];
        if(supplySource){CFRunLoopRemoveSource(CFRunLoopGetMain(),supplySource,kCFRunLoopCommonModes);CFRelease(supplySource);supplySource=nullptr;}
        for(id token in tokens){[NSWorkspace.sharedWorkspace.notificationCenter removeObserver:token];[NSNotificationCenter.defaultCenter removeObserver:token];}
        [tokens removeAllObjects];return;
    }
    enabled=YES;
    // Re-enabling after explicit user action is a fresh opt-in.
    policy.suspended=0;
    supplySource=IOPSNotificationCreateRunLoopSource(supplyChanged,(__bridge void*)self);
    if(!supplySource){enabled=NO;return;}
    CFRunLoopAddSource(CFRunLoopGetMain(),supplySource,kCFRunLoopCommonModes);
    [self setupInterests];
    __weak TBACStandbyGuard *weakSelf=self;
    NSNotificationCenter *ws=NSWorkspace.sharedWorkspace.notificationCenter;
    // Event sources only. No periodic timer or CPU assertion while screen is lit.
    auto add=[&](NSNotificationName name,void(^block)(TBACStandbyGuard*)){
        id token=[ws addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){TBACStandbyGuard *owner=weakSelf;if(owner)block(owner);}];
        [tokens addObject:token];
    };
    add(NSWorkspaceScreensDidSleepNotification,^(TBACStandbyGuard *o){[o evaluate:-1];});
    add(NSWorkspaceScreensDidWakeNotification,^(TBACStandbyGuard *o){if(!o->systemSleeping)ac_user_wake(&o->policy);[o evaluate:0];});
    add(NSWorkspaceSessionDidBecomeActiveNotification,^(TBACStandbyGuard *o){if(!o->systemSleeping&&displayAsleep()==0)ac_user_wake(&o->policy);[o evaluate:-1];});
    add(NSWorkspaceSessionDidResignActiveNotification,^(TBACStandbyGuard *o){[o evaluate:-1];});
    add(NSWorkspaceWillSleepNotification,^(TBACStandbyGuard *o){o->systemSleeping=YES;[o manualRelease];});
    add(NSWorkspaceDidWakeNotification,^(TBACStandbyGuard *o){o->systemSleeping=NO;[o evaluate:-1];});
    [tokens addObject:[NSNotificationCenter.defaultCenter addObserverForName:NSProcessInfoThermalStateDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){TBACStandbyGuard *o=weakSelf;if(o)[o evaluate:-1];}]];
    [self evaluate:-1];
}
@end
static TBACStandbyGuard *gGuard;
extern "C" int tc_ac_standby_enable(int value) {
    if(!NSThread.isMainThread)return 0;
    if(value && !gGuard)gGuard=[TBACStandbyGuard new];
    [gGuard setEnabled:value!=0];
    return gGuard?gGuard->enabled==!!value:!value;
}
extern "C" int tc_ac_standby_release(void) {
    if(!NSThread.isMainThread)return 0;
    [gGuard manualRelease];
    return !gGuard||gGuard->assertion==kIOPMNullAssertionID;
}
