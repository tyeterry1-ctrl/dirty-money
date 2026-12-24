// Clothes for the heist jobs, over ViceHook's events: single pieces over what a ped wears, and its own look back.
// heist:outfit {"op":"list","to":"<hex>:<hex>"}                          logs the worn pieces, <variant><item> in hex
// heist:outfit {"op":"wear","to":"<hex>:<hex>","items":"<16 hex>,.."}    saves TO's look, puts the pieces over it
// heist:outfit {"op":"back","to":"<hex>:<hex>"}                          puts TO's saved look back
// Several people at once, each with their own saved look. A piece only goes on while the game has it loaded: if one is
// not, the clothes are left alone. If anything takes a piece off again (another mod, a shop, a mission), the own look
// goes straight back on, so nobody is left undressed, and heist:outfit:lost {"to":"..","ok":..} says so.
// Answers with heist:outfit:done {"op":..,"ok":true|false,"items":".."}. In memory only, never a file or the save.
#include <windows.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
typedef struct { uint64_t a,b; } Ped;
static void (*nInit)(uint64_t); static void (*nPush)(uint64_t); static uint64_t* (*nCall)(void);
static void (*waitMs)(DWORD); static void (*unreg)(HMODULE); static void (*say)(const char*);
static uint32_t (*save)(Ped); static BOOL (*apply)(Ped,uint32_t); static void (*letgo)(uint32_t);
static BOOL (*emit)(const char*,const char*); static int (*feature)(const char*);
static struct { char op[8]; Ped to; uint64_t items[16]; int n; } q[8]; static int head,tail; // script thread only
// The game unloads the single pieces of a look a second after dressing, and leaves them out of any copy made later:
// dressing from such a copy loses hair, trousers, a head. A look that is built stays whole. So both looks, the ped's
// own and the one with the extra pieces, are built once while everything is loaded, kept, and only switched between.
typedef struct { uint64_t v[256]; int n; } Look;
#define PEOPLE 4
typedef struct {
    uint32_t own,extra;
    Look shown;                 // what the game lists once the own look is back on: still the same clothes?
    uint64_t put[16]; int nput;
    Ped owner; int dressed;
} State;
// Kept in named memory of this process, so a reload of the mods (which reloads this file) does not lose the own looks.
static State* P;
static BOOL remember(void){
    char n[64]; snprintf(n,sizeof n,"Local\\HeistOutfit-2-%lu",GetCurrentProcessId());
    HANDLE h=CreateFileMappingA(INVALID_HANDLE_VALUE,NULL,PAGE_READWRITE,0,sizeof(State)*PEOPLE,n); // never closed: it has to outlive the plugin
    P=h?MapViewOfFile(h,FILE_MAP_ALL_ACCESS,0,0,sizeof(State)*PEOPLE):NULL;
    return P!=NULL;
}
// The game is still dressing a ped after outfitApply returns, so an outfit is let go a minute later, not at once.
static struct { uint32_t id; ULONGLONG at; } old[32];
static void later(uint32_t id){
    int k=0; for(int i=0;i<32;i++){ if(!old[i].id){ k=i; break; } if(old[i].at<old[k].at) k=i; }
    if(old[k].id) letgo(old[k].id);
    old[k].id=id; old[k].at=GetTickCount64()+60000;
}
static int ped(const char* json,const char* key,Ped* p){
    char k[16]; snprintf(k,sizeof k,"\"%s\":\"",key);
    const char* s=strstr(json,k); unsigned long long a,b;
    if(!s||sscanf(s+strlen(k),"%16llx:%16llx",&a,&b)!=2) return 0;
    p->a=a; p->b=b; return 1;
}
static void onAsk(const char* name,const char* json,void* ctx){
    int n=(tail+1)%8; if(!json||n==head) return;
    memset(&q[tail],0,sizeof q[tail]);
    if(!ped(json,"to",&q[tail].to)) return;
    if(strstr(json,"\"op\":\"back\"")) strcpy(q[tail].op,"back");
    else if(strstr(json,"\"op\":\"list\"")) strcpy(q[tail].op,"list");
    else if(strstr(json,"\"op\":\"wear\"")){
        const char* s=strstr(json,"\"items\":\""); if(!s) return;
        s+=9; unsigned long long v; int used;
        while(q[tail].n<16&&sscanf(s,"%16llx%n",&v,&used)==1){ q[tail].items[q[tail].n++]=v; s+=used; if(*s!=',') break; s++; }
        if(!q[tail].n) return;
        strcpy(q[tail].op,"wear");
    } else return;
    tail=n;
}
static BOOL insert(uint32_t c,uint64_t item){
    nInit(0x015459341C6A1F83ull); nPush(c); nPush(item&0xFFFFFFFFull); nCall(); // the same piece in another state (a mask down) would refuse it
    nInit(0x702229C7017811F7ull); nPush(c); nPush(item); return nCall()[0]&0xFF;
}
// Whether the ped wears this piece right now. The list of a copied look can leave pieces out.
static BOOL wears(Ped p,uint64_t item){ nInit(0xB9548C32BD16DC09ull); nPush(p.a); nPush(p.b); nPush(item&0xFFFFFFFFull); return nCall()[0]&0xFF; }
// The pieces of a look: the game writes 24 bytes to OUT, a pointer to its array first, good until the next wait
static int pieces(uint32_t c,uint64_t* to,int cap,int body){
    static uint64_t out[16] __attribute__((aligned(16))); memset(out,0,sizeof out);
    nInit(0x279EBA5C6B88DD2Full); nPush(c); nPush((uint64_t)out); nPush(body);
    if(!(nCall()[0]&0xFF)||!out[0]) return 0;
    unsigned char head_[0x28]; SIZE_T got; HANDLE me=GetCurrentProcess();
    if(!ReadProcessMemory(me,(void*)out[0],head_,sizeof head_,&got)) return 0;
    int n=*(int*)(head_+8); if(n<0||n>256||*(int*)(head_+0x10)!=8) return 0;
    if(n>cap) n=cap;
    return ReadProcessMemory(me,(void*)(out[0]+0x28),to,n*8,&got)?n:0;
}
static int worn(Ped p,Look* l){ uint32_t c=save(p); if(!c) return 0; l->n=pieces(c,l->v,256,1); letgo(c); return l->n; }
static int same(const Look* a,const Look* b){
    if(a->n!=b->n) return 0;
    for(int i=0;i<a->n;i++){ int k=0; while(k<b->n&&b->v[k]!=a->v[i]) k++; if(k==b->n) return 0; }
    return 1;
}
// Puts a look that was built before on a ped, without asking the game to build it again
static BOOL switchTo(Ped to,uint32_t c){
    nInit(0xAFA09F8BEEEE7FB7ull); nPush(c); uint64_t* r=nCall(); uint64_t a=r[0],b=r[1]&0xFFFFFFFFull;
    nInit(0xFCB8DFE9665755DBull); nPush(a); nPush(b); if(!(nCall()[0]&0xFF)) return FALSE;
    nInit(0x33E80177B03DA5B6ull); nPush(to.a); nPush(to.b); nPush(a); nPush(b); nPush(0);
    return nCall()[0]&0xFF;
}
static BOOL alive(Ped p){ nInit(0xD1F0E9882BD42914ull); nPush(p.a); nPush(p.b); return nCall()[0]&0xFF; }
static State* find(Ped p){ for(int i=0;i<PEOPLE;i++) if(P[i].own&&P[i].owner.a==p.a&&P[i].owner.b==p.b) return &P[i]; return NULL; }
static void forget(State* s){ if(s->own) later(s->own); if(s->extra) later(s->extra); memset(s,0,sizeof *s); }
static State* room(void){
    for(int i=0;i<PEOPLE;i++) if(!P[i].own) return &P[i];
    for(int i=0;i<PEOPLE;i++) if(!alive(P[i].owner)||!P[i].dressed){ forget(&P[i]); return &P[i]; }
    return NULL;
}
static BOOL allOn(State* s){ for(int i=0;i<s->nput;i++) if(!wears(s->owner,s->put[i])) return FALSE; return TRUE; }
// The own look, at once when the game still has it built, else through ViceHook's loader
static BOOL ownBack(State* s){ return switchTo(s->owner,s->own)||apply(s->owner,s->own); }
static BOOL back(State* s){
    if(!s||!s->dressed) return TRUE;
    if(!alive(s->owner)){ forget(s); return TRUE; }
    int some=0; for(int i=0;i<s->nput;i++) some|=wears(s->owner,s->put[i]);
    if(some&&!ownBack(s)) return FALSE;                   // none left: other clothes since then, nothing to take off
    s->dressed=0;
    if(some){ waitMs(1800); worn(s->owner,&s->shown); }
    return TRUE;
}
// Waits until every piece shows. If they don't, the own look goes back on.
static BOOL settle(State* s){
    for(int i=0;i<20;i++){ if(!alive(s->owner)){ forget(s); return FALSE; } if(allOn(s)) return TRUE; waitMs(50); }
    say("Heist outfits: the pieces did not go on, own clothes back"); ownBack(s); s->dressed=0;
    return FALSE;
}
static BOOL wear(Ped to,const uint64_t* items,int n){
    static Look now;
    State* s=find(to);
    int before=s&&s->extra&&s->nput==n&&!memcmp(s->put,items,n*8);
    if(s&&s->dressed){
        if(before&&allOn(s)) return TRUE;
        if(!back(s)) return FALSE;                        // other pieces: undone first
    }
    if(before&&worn(to,&now)&&same(&now,&s->shown)&&switchTo(to,s->extra)){ s->dressed=1; return settle(s); }
    uint32_t c=save(to),mix=c?save(to):0; BOOL ok=mix!=0;
    for(int i=0;ok&&i<n;i++) if(!insert(mix,items[i])){ ok=FALSE; say("Heist outfits: a piece is not loaded, clothes left alone"); }
    if(ok&&!s&&!(s=room())){ ok=FALSE; say("Heist outfits: too many people dressed"); }
    // its own look goes on first: if that fails nothing has changed
    if(!ok||!apply(to,c)){ if(c) later(c); if(mix) later(mix); return FALSE; }
    if(s->own) forget(s);
    s->own=c; s->extra=mix; s->owner=to; memcpy(s->put,items,n*8); s->nput=n;
    if(!apply(to,mix)){ ownBack(s); return FALSE; }
    s->dressed=1;
    return settle(s);
}
// Every frame: whoever lost a piece gets their own clothes back at once
static void guard(void){
    for(int i=0;i<PEOPLE;i++){
        State* s=&P[i]; if(!s->dressed) continue;
        if(!alive(s->owner)){ forget(s); continue; }
        if(allOn(s)) continue;
        Ped who=s->owner; BOOL ok=ownBack(s); s->dressed=0;
        say(ok?"Heist outfits: something took a piece off, own clothes back":"Heist outfits: something took a piece off, own clothes refused");
        char t[96]; snprintf(t,sizeof t,"{\"to\":\"%llx:%llx\",\"ok\":%s}",(unsigned long long)who.a,(unsigned long long)who.b,ok?"true":"false");
        emit("heist:outfit:lost",t);
    }
}
static void run(void){
    static char t[2600];
    snprintf(t,sizeof t,"Heist outfits: ready (2), the game's outfit loader %s",feature&&feature("outfitApply")?"found":"not found"); say(t);
    for(;;){
        waitMs(0); guard();
        for(int i=0;i<32;i++) if(old[i].id&&GetTickCount64()>old[i].at){ letgo(old[i].id); old[i].id=0; }
        while(head!=tail){
            char op[8]; strcpy(op,q[head].op); Ped to=q[head].to; uint64_t items[16]; int n=q[head].n; memcpy(items,q[head].items,sizeof items); head=(head+1)%8;
            BOOL ok=FALSE; static uint64_t got[128]; int have=0;
            if(!strcmp(op,"list")){
                uint32_t c=save(to);
                if(c){ have=pieces(c,got,128,0); letgo(c); ok=have>0; }
            } else if(!strcmp(op,"wear")) ok=wear(to,items,n);
            else ok=back(find(to));
            int k=snprintf(t,sizeof t,"{\"op\":\"%s\",\"ok\":%s,\"items\":\"",op,ok?"true":"false");
            for(int i=0;i<have;i++) k+=snprintf(t+k,sizeof t-k,"%s%016llx",i?",":"",(unsigned long long)got[i]);
            snprintf(t+k,sizeof t-k,"\"}");
            emit("heist:outfit:done",t);
            guard();
        }
    }
}
#ifndef TEST
BOOL WINAPI DllMain(HMODULE mod,DWORD why,LPVOID reserved){
    if(why==DLL_PROCESS_ATTACH){
        HMODULE h=GetModuleHandleW(L"ViceHook.dll"); if(!h) return FALSE;
        void (*reg)(HMODULE,void(*)(void))=(void*)GetProcAddress(h,"scriptRegister");
        int (*sub)(HMODULE,const char*,void(*)(const char*,const char*,void*),void*)=(void*)GetProcAddress(h,"eventSubscribe");
        waitMs=(void*)GetProcAddress(h,"scriptWait"); unreg=(void*)GetProcAddress(h,"scriptUnregister"); say=(void*)GetProcAddress(h,"logLine");
        save=(void*)GetProcAddress(h,"outfitSave"); apply=(void*)GetProcAddress(h,"outfitApply"); letgo=(void*)GetProcAddress(h,"outfitRelease");
        emit=(void*)GetProcAddress(h,"eventEmit"); feature=(void*)GetProcAddress(h,"getHookFeature");
        nInit=(void*)GetProcAddress(h,"nativeInit"); nPush=(void*)GetProcAddress(h,"nativePush64"); nCall=(void*)GetProcAddress(h,"nativeCall");
        if(!remember()||!nInit||!nPush||!nCall||!reg||!sub||!waitMs||!unreg||!say||!save||!apply||!letgo||!emit) return FALSE;
        DisableThreadLibraryCalls(mod);
        sub(mod,"heist:outfit",onAsk,NULL); reg(mod,run);
    } else if(why==DLL_PROCESS_DETACH&&!reserved&&unreg) unreg(mod);
    return TRUE;
}
#endif
