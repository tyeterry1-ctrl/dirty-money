#include <cstdio>
#include <cstdint>
#ifndef STASH_TEST
#include "main.h"
#endif

// All handlers and tick() run on the ViceHook script thread. Never wait in a handler.
static int active, lastId, initial, target, polls;

static bool offline() {
    if (!gameStoryKnown()) return false;
    nativeInit(0xBD224F14ACBC17C1ull); // PLAYER::IS_PLAYER_ONLINE
    auto result = nativeCall();
    return result && !result[0];
}

static void reply(int id, int status) {
    char json[64];
    std::snprintf(json, sizeof json, "[%d,%d]", id, status);
    eventEmit("hardmode:wallet:result", json);
}

static void request(const char*, const char* json, void*) {
    // Lua sends an integer array. Bound each field before conversion.
    int id, from, to, consumed=0;
    if (!json || sscanf_s(json," [ %9d , %5d , %5d ] %n",&id,&from,&to,&consumed)!=3 ||
        !consumed || json[consumed] || id<=0 || id<=lastId) return;
    lastId=id;
    if (active || from<0 || from>20000 || to<0 || to>20000 || from==to ||
        !offline() || moneyGet(VH_MONEY_WALLET)!=from) {
        reply(id,0);
        return;
    }
    if (!moneyAdd(VH_MONEY_WALLET,to-from)) {
        reply(id,moneyGet(VH_MONEY_WALLET)==from ? 0 : -1);
        return;
    }
    active=id;
    initial=from;
    target=to;
    polls=0;
}

static void tick() {
    if (!active) return;
    const auto now=offline() ? moneyGet(VH_MONEY_WALLET) : -1;
    if (now==initial && ++polls<60) return;
    reply(active,now==target ? 1 : -1);
    active=0;
}

#ifndef STASH_TEST
static HMODULE plugin;
static void run() {
    const int sub=eventSubscribe(plugin,"hardmode:wallet:request",request,nullptr);
    unsigned frames=0;
    for (;;) {
        if (sub && frames++%20==0)
            eventEmit("hardmode:wallet:ready",offline() ? "1" : "0");
        tick();
        WAIT(50);
    }
}
BOOL APIENTRY DllMain(HMODULE module,DWORD reason,LPVOID) {
    if (reason==DLL_PROCESS_ATTACH) {
        plugin=module;
        scriptRegister(module,run);
    } else if (reason==DLL_PROCESS_DETACH) scriptUnregister(module);
    return TRUE;
}
#endif
