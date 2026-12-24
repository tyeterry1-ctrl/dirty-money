// HardmodeBag: removes loot from the carried bag, or resets money, only when Hardmode Stash asks.
// Idle otherwise. Offline story mode on build 1794606036 only. Loot goes one unit at a time, each one verified.
#include <windows.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef uint64_t U; typedef uint32_t D;
typedef union { U q[64]; D d[128]; } Buff;
typedef struct { U a,b; } Guid;
typedef struct { D id; U qty; Guid g; } Stack;
typedef struct { Guid g,parent; U qty; int cls; } Cash;
enum { MAXCASH=24 };
typedef struct { Guid bag; int bags,bad,n,c; Stack s[32]; Cash cash[MAXCASH]; U sum[3]; } Snap;
static void (*scriptRegister)(HMODULE,void(*)(void)),(*scriptUnregister)(HMODULE),(*scriptWait)(DWORD),(*nativeInit)(U),(*nativePush64)(U),(*logLine)(const char*);
static U *(*nativeCall)(void);
static D (*getGameVersion)(void);
static int (*nativeExists)(U);
static int64_t (*moneyGet)(int);
static BOOL (*moneyAdd)(int,int64_t);
static BOOL (*eventEmit)(const char*,const char*);
static int (*eventSubscribe)(HMODULE,const char*,void(*)(const char*,const char*,void*),void*);
static const U online=0xBD224F14ACBC17C1ULL,ped=0x6471F11FF69D8A77ULL,inventory=0x5C09919CEC2DCB5DULL,root=0xE7A37576779202C1ULL,child=0xD4C7C4BB3265B7A0ULL,use=0x57630A15EAAA0AC4ULL;
static const D BAG=0x0f8b3aa4,BAG2=0x8c703474,HOLDER=0xadd53a2d,BAGSLOT=0x2a0de6f6,LOOTSLOT=0xe2f17c38,CASH=0x7c407083;
static U invoke(U id,int n,U*v){nativeInit(id);for(int i=0;i<n;i++)nativePush64(v[i]);U*p=nativeCall();return p?p[0]:UINT64_MAX;}
static D current(void){
 if(invoke(online,0,NULL)!=0)return 0;
 nativeInit(ped);U*p=nativeCall();if(!p||!p[0])return 0;
 U v[]={p[0],p[1]};D id=(D)invoke(inventory,2,v);return id==0xffffffff?0:id;
}
static int same(Guid a,Guid b){return a.a==b.a&&a.b==b.b;}
static Guid visited[4096];static int used;
// The carried bag is whatever bag sits in the bag slot: there are several kinds.
// inBag: 1 directly in the carried bag, 3 deeper in it, 2 inside one stored elsewhere. A stored bag is not counted and can't pay.
static int isBag(D t){return t==BAG||t==BAG2;}
// The game keeps money in drawers: an account (wallet, BuckMe, savings) holds drawers, a drawer holds one cash item. When one
// is full it opens the next (BuckMe: 15,000, 85,000, 400,000 and on), so the account says whose money it is, not the drawer.
static const D ACCOUNTS[]={0x7b78a969,0x33d93b8c,0x3cc125de},ACCOUNTSLOT=0xc83ae766,DRAWER=0x58dd14da;
// account: -1, or 0 wallet, 1 BuckMe, 2 savings, when parent is one; drawer: the same, when parent is a drawer in one
static void walk(D inv,Guid parent,D ptype,int depth,int inBag,int account,int drawer,Snap*s){
 Buff in={0},out;in.q[0]=parent.a;in.q[1]=parent.b;
 int cash=0;
 for(int i=0;i<2048;i++){
  memset(&out,0,sizeof(out));U v[]={inv,(U)&in,i,(U)&out};
  D ok=(D)invoke(child,4,v);if(!ok)return;
  if(ok!=1||out.d[0]!=0x80000000||used>=4096||depth>9){s->bad=1;return;}
  Guid g={out.q[0],out.q[1]};
  for(int k=0;k<used;k++)if(same(g,visited[k])){s->bad=1;return;}
  visited[used++]=g;
  D t=out.d[4];U qty=out.q[6];
  int here=inBag;
  int worn=ptype==HOLDER&&out.d[9]==BAGSLOT;
  if(worn||isBag(t)){
   if(inBag||t==CASH){s->bad=1;return;}
   here=worn?1:2;
   if(worn){s->bags++;s->bag=g;}
  }else if(inBag==1)here=3;
  if(inBag==3)s->bad=1;
  if(inBag==2){if(t==CASH){s->bad=1;return;}}
  else if(inBag==1){
   if(out.d[9]!=LOOTSLOT||s->n>=32||!qty||qty>9999||t==CASH){s->bad=1;return;}
   for(int k=0;k<s->n;k++)if(s->s[k].id==t)s->bad=1;
   s->s[s->n++]=(Stack){t,qty,g};
  }else if(t==CASH){
   if(drawer<0||cash++||qty>0x7fffffff||s->c>=MAXCASH){s->bad=1;return;}
   int cls=drawer;
   s->sum[cls]+=qty;s->cash[s->c++]=(Cash){g,parent,qty,cls};
  }
  if(s->bad)return;
  int acc=-1;for(int k=0;k<3;k++)if(t==ACCOUNTS[k]&&out.d[9]==ACCOUNTSLOT)acc=k;
  walk(inv,g,t,depth+1,here,acc,out.d[9]==DRAWER?account:-1,s);if(s->bad)return;
 }
 s->bad=1;
}
// The account items are the truth. ViceHook's BuckMe figure can lag behind them, so only its wallet figure is compared.
static int scan(D inv,Snap*s){
 Buff zero={0},top={0};memset(s,0,sizeof(*s));used=0;
 U v[]={inv,(U)&zero,0x48c58e62,0xa1212100,(U)&top};
 if(!inv||current()!=inv||(D)invoke(root,5,v)!=1||top.d[0]!=0x80000000)return 0;
 walk(inv,(Guid){top.q[0],top.q[1]},0,0,0,-1,-1,s);
 int64_t w=moneyGet(0);
 // The wallet item may hold a little more than the game's own total. More than $1,000 apart, or less: not the wallet.
 if(s->bad||w<0||s->sum[0]<(U)w||s->sum[0]-(U)w>1000)return 0;
 return current()==inv;
}
// Just the bag's own contents: quick enough to poll.
static int peek(D inv,Guid bag,Stack*s){
 Buff in={0},out;in.q[0]=bag.a;in.q[1]=bag.b;int n=0;
 for(int i=0;i<33;i++){
  memset(&out,0,sizeof(out));U v[]={inv,(U)&in,i,(U)&out};
  D ok=(D)invoke(child,4,v);if(!ok)return n;
  if(ok!=1||out.d[0]!=0x80000000||n>=32)return -1;
  s[n++]=(Stack){out.d[4],out.q[6],{out.q[0],out.q[1]}};
 }
 return -1;
}
// What one cash item holds now: 0 when it is gone, -1 when it can't be read.
static int64_t held_by(D inv,Guid parent,Guid g){
 Buff in={0},out;in.q[0]=parent.a;in.q[1]=parent.b;
 for(int i=0;i<2048;i++){
  memset(&out,0,sizeof(out));U v[]={inv,(U)&in,i,(U)&out};
  D ok=(D)invoke(child,4,v);if(!ok)return 0;
  if(ok!=1||out.d[0]!=0x80000000)return -1;
  if(same((Guid){out.q[0],out.q[1]},g))return out.d[4]==CASH?(int64_t)out.q[6]:-1;
 }
 return -1;
}
static int match(const Stack*a,int an,const Stack*b,int bn){
 int live=0;
 for(int i=0;i<an;i++){if(!a[i].qty)continue;live++;int hit=0;for(int j=0;j<bn;j++)if(b[j].id==a[i].id&&b[j].qty==a[i].qty&&same(a[i].g,b[j].g))hit=1;if(!hit)return 0;}
 return live==bn;
}
static Buff reason,request;
static D submit(D inv,D type,Guid g,U qty){
 memset(&reason,0,sizeof reason);memset(&request,0,sizeof request);
 reason.q[2]=0x5c1d1191fbc36cf7ULL;
 request.q[0]=(U)&reason;request.q[1]=0x644afcbe;request.q[2]=(U)type<<32;request.q[3]=g.a;request.q[4]=g.b;request.q[5]=qty;
 U v[]={inv,(U)&request};return (D)invoke(use,2,v);
}
static int usable(void){return getGameVersion()==1794606036u&&nativeExists(use)&&nativeExists(child)&&nativeExists(root);}
enum { NONE=0, DONE=1, UNSURE=2, PART=3 };
typedef struct { U id; Guid bag; int n; D item[32]; U qty[32],take[32]; } Pay;
static Snap now;static U gone[32];
static int pay(const Pay*p){
 memset(gone,0,sizeof gone);
 if(!usable())return NONE;
 D inv=current();U before[3];
 if(!scan(inv,&now)||now.bags!=1||!same(now.bag,p->bag)||now.n!=p->n)return NONE;
 int64_t purse=moneyGet(0);
 memcpy(before,now.sum,sizeof before);
 Stack cur[32],got[32];U total=0;
 for(int i=0;i<p->n;i++){
  int hit=-1;for(int j=0;j<now.n;j++)if(now.s[j].id==p->item[i])hit=j;
  if(hit<0||now.s[hit].qty!=p->qty[i]||p->take[i]>p->qty[i])return NONE;
  for(int j=0;j<i;j++)if(p->item[j]==p->item[i])return NONE;
  cur[i]=now.s[hit];total+=p->take[i];
 }
 if(!total||total>500)return NONE;
 int stop=0;U count=0;
 for(int i=0;i<p->n&&!stop;i++)for(U u=0;u<p->take[i]&&!stop;u++){
  if(current()!=inv||moneyGet(0)!=purse){stop=1;break;}
  submit(inv,cur[i].id,cur[i].g,1);
  int seen=0;
  for(int t=0;t<80;t++){
   scriptWait(50);
   if(current()!=inv)return UNSURE;
   int k=peek(inv,p->bag,got);if(k<0)return UNSURE;
   if(match(cur,p->n,got,k))continue;
   cur[i].qty--;
   if(!match(cur,p->n,got,k))return UNSURE;
   seen=1;break;
  }
  if(seen){gone[i]++;count++;}else stop=1;
 }
 scriptWait(stop?3000:1000); // anything landing late shows up here
 if(!scan(inv,&now)||memcmp(now.sum,before,sizeof before))return UNSURE;
 // The game deletes a bag once it is empty, so no bag at all is right when everything was taken.
 int left=0;for(int i=0;i<p->n;i++)if(cur[i].qty)left=1;
 if(!(now.bags==0&&!left)&&(now.bags!=1||!same(now.bag,p->bag)||!match(cur,p->n,now.s,now.n)))return UNSURE;
 return count==total?DONE:count?PART:NONE;
}
typedef struct { U id; U want[3]; int savings; U keep; } Reset; // keep: BuckMe dollars that stay
// Wallet to 0 and BuckMe to 1: the account's last dollar stays so the game keeps the account.
static int reset(const Reset*r){
 if(!usable())return NONE;
 D inv=current();
 if(!scan(inv,&now)||memcmp(now.sum,r->want,sizeof now.sum))return NONE;
 Cash list[MAXCASH];U take[MAXCASH];int n=now.c,any=0,changed=0,stop=0;U left[3]={0,r->keep>1?r->keep:1,1};memcpy(list,now.cash,sizeof list);
 for(int i=0;i<n;i++){
  Cash*c=&list[i];take[i]=(c->cls==2&&r->savings!=1)||(c->cls==0&&r->savings==2)?0:c->qty; // savings 2: BuckMe only
  if(c->cls&&take[i]){U k=left[c->cls]<take[i]?left[c->cls]:take[i];left[c->cls]-=k;take[i]-=k;}
  if(take[i])any=1;
 }
 if(!any)return DONE;
 for(int i=0;i<n&&!stop;i++){
  if(!take[i])continue;
  if(current()!=inv||held_by(inv,list[i].parent,list[i].g)!=(int64_t)list[i].qty){stop=1;break;}
  submit(inv,CASH,list[i].g,take[i]);
  int64_t goal=list[i].qty-take[i];int seen=0;
  for(int t=0;t<80;t++){
   scriptWait(50);if(current()!=inv)return UNSURE;
   int64_t x=held_by(inv,list[i].parent,list[i].g);
   if(x==(int64_t)list[i].qty)continue;
   if(x!=goal)return UNSURE;
   list[i].qty=goal;seen=1;break;
  }
  if(seen)changed=1;else stop=1;
 }
 scriptWait(stop?3000:1000);
 if(!scan(inv,&now))return UNSURE;
 int live=0;
 for(int i=0;i<n;i++){
  if(!list[i].qty)continue;
  int hit=0;live++;for(int j=0;j<now.c;j++)if(same(now.cash[j].g,list[i].g)&&now.cash[j].qty==list[i].qty)hit=1;
  if(!hit)return UNSURE;
 }
 if(live!=now.c)return UNSURE;
 return stop?(changed?PART:NONE):DONE;
}
// Pays into BuckMe with ViceHook's own deposit, then checks that exactly this amount arrived and nothing else moved.
static int deposit(const Reset*r,U amount){
 if(!usable()||!amount||amount>16000000)return NONE;
 D inv=current();
 if(!scan(inv,&now)||memcmp(now.sum,r->want,sizeof now.sum))return NONE;
 BOOL ok=moneyAdd(2,(int64_t)amount);
 for(int t=0;t<(ok?20:6);t++){
  scriptWait(250);if(current()!=inv)return UNSURE;
  if(!scan(inv,&now))continue;
  if(now.sum[0]!=r->want[0]||now.sum[2]!=r->want[2])return UNSURE;
  if(now.sum[1]==r->want[1]+amount)return DONE;
  if(now.sum[1]!=r->want[1])return UNSURE;
 }
 if(!scan(inv,&now)||memcmp(now.sum,r->want,sizeof now.sum))return UNSURE;
 return ok?UNSURE:NONE; // accepted but never seen: it may still land
}
// Requests are flat JSON lists of whole numbers. Anything else is ignored.
static int numbers(const char*s,U*out,int cap){
 int n=0;if(!s||*s!='[')return -1;
 for(s++;;){
  while(*s==' ')s++;
  if(*s<'0'||*s>'9'||n>=cap)return -1;
  char*e;out[n++]=strtoull(s,&e,10);s=e;while(*s==' ')s++;
  if(*s==']')return s[1]?-1:n;
  if(*s++!=',')return -1;
 }
}
static int parsePay(const char*j,Pay*p){
 U v[6+96];int n=numbers(j,v,102);memset(p,0,sizeof *p);
 if(n<9||!v[0]||v[5]<1||v[5]>32||n!=6+3*(int)v[5])return 0;
 for(int i=1;i<5;i++)if(v[i]>0xffffffffULL)return 0;
 p->id=v[0];p->bag=(Guid){v[1]|v[2]<<32,v[3]|v[4]<<32};p->n=(int)v[5];
 for(int i=0;i<p->n;i++){if(v[6+3*i]>0xffffffffULL)return 0;p->item[i]=(D)v[6+3*i];p->qty[i]=v[7+3*i];p->take[i]=v[8+3*i];}
 return 1;
}
static int parseReset(const char*j,Reset*r){
 U v[6];int n=numbers(j,v,6);if(n<5||!v[0]||v[4]>2||(n==6&&v[4]!=2))return 0;
 *r=(Reset){v[0],{v[1],v[2],v[3]},(int)v[4],n==6?v[5]:1};return 1;
}
static Pay nextPay;static Reset nextReset;static volatile int job;static U lastId;
static void onPay(const char*n,const char*j,void*c){
 Pay p;if(!parsePay(j,&p))return;
 if(job||p.id==lastId){char t[64];if(p.id!=lastId){snprintf(t,sizeof t,"[%llu,0]",(unsigned long long)p.id);eventEmit("hardmode:bag:result",t);}return;}
 lastId=p.id;nextPay=p;job=1;
}
static void onReset(const char*n,const char*j,void*c){
 Reset r;if(!parseReset(j,&r))return;
 if(job||r.id==lastId){char t[64];if(r.id!=lastId){snprintf(t,sizeof t,"[%llu,0]",(unsigned long long)r.id);eventEmit("hardmode:money:result",t);}return;}
 lastId=r.id;nextReset=r;job=2;
}
static U nextAmount;
// [id, wallet, BuckMe, savings, amount]
static void onDeposit(const char*n,const char*j,void*c){
 U v[5];if(numbers(j,v,5)!=5||!v[0])return;
 if(job||v[0]==lastId){char t[64];if(v[0]!=lastId){snprintf(t,sizeof t,"[%llu,0]",(unsigned long long)v[0]);eventEmit("hardmode:money:result",t);}return;}
 lastId=v[0];nextReset=(Reset){v[0],{v[1],v[2],v[3]},0,1};nextAmount=v[4];job=4;
}
static U readId;
static void onRead(const char*n,const char*j,void*c){U v[1];if(numbers(j,v,1)==1&&v[0]&&!job){readId=v[0];job=3;}}
static void runJob(void){
 char t[1400];int at;
 if(job==1){
  int st=pay(&nextPay);U sum=0;
  at=snprintf(t,sizeof t,"[%llu,%d",(unsigned long long)nextPay.id,st);
  for(int i=0;i<nextPay.n;i++){at+=snprintf(t+at,sizeof t-at,",%u,%llu",nextPay.item[i],(unsigned long long)gone[i]);sum+=gone[i];}
  snprintf(t+at,sizeof t-at,"]");eventEmit("hardmode:bag:result",t);
  snprintf(t,sizeof t,"HardmodeBag: payment %llu status %d, %llu units removed",(unsigned long long)nextPay.id,st,(unsigned long long)sum);logLine(t);
 }else if(job==2){
  int st=reset(&nextReset);
  snprintf(t,sizeof t,"[%llu,%d]",(unsigned long long)nextReset.id,st);eventEmit("hardmode:money:result",t);
  snprintf(t,sizeof t,"HardmodeBag: money reset %llu status %d",(unsigned long long)nextReset.id,st);logLine(t);
 }
 else if(job==4){
  int st=deposit(&nextReset,nextAmount);
  snprintf(t,sizeof t,"[%llu,%d]",(unsigned long long)nextReset.id,st);eventEmit("hardmode:money:result",t);
  snprintf(t,sizeof t,"HardmodeBag: BuckMe deposit %llu status %d, $%llu",(unsigned long long)nextReset.id,st,(unsigned long long)nextAmount);logLine(t);
 }
 else if(job==3){
  int ok=usable()&&scan(current(),&now);
  snprintf(t,sizeof t,"[%llu,%d,%llu,%llu,%llu]",(unsigned long long)readId,ok,(unsigned long long)now.sum[0],(unsigned long long)now.sum[1],(unsigned long long)now.sum[2]);eventEmit("hardmode:money:balances",t);
 }
 job=0;
}
// Once after the start, read-only. The first moments after a load can be too early: up to five looks, 2 s apart, then the reason.
static void selfcheck(int*looks){
 if(*looks>=5)return;
 int ok=scan(current(),&now);int64_t figure=moneyGet(0);
 *looks=ok?5:*looks+1;if(*looks<5)return;
 char t[200];snprintf(t,sizeof t,"HardmodeBag self-check, read-only: %s, bags %d, cash stacks %d, odd item %d, wallet item %llu, wallet figure %lld",ok?"OK":"FAILED",now.bags,now.c,now.bad,(unsigned long long)now.sum[0],(long long)figure);logLine(t);
}
#ifndef MOCK
// The phone tile's id, kept by scripts/hardmode_phone.luau in its storage file beside the game layer's program.
static unsigned long long number(const char*b,const char*key){
 const char*a=strstr(b,key);if(!a)return 0;
 a+=strlen(key);while(*a&&(*a<'0'||*a>'9')&&*a!=',')a++;
 unsigned long long v=strtoull(a,NULL,10);return v<=0xffffffffULL?v:0;
}
// Tells the app the tile's id and how often it was tapped: every 2 seconds, and at once when the file changes.
static void tile(int always){
 static char path[MAX_PATH];static FILETIME seen;char b[512];DWORD n=0;
 if(!path[0]){DWORD k=GetModuleFileNameA(NULL,path,sizeof path);if(!k||k>=sizeof path-60){path[0]=0;return;}char*s=strrchr(path,'\\');if(!s){path[0]=0;return;}strcpy(s+1,"scripts\\.data\\hardmode_phone.json");}
 WIN32_FILE_ATTRIBUTE_DATA a;if(!GetFileAttributesExA(path,GetFileExInfoStandard,&a))return;
 if(!always&&!CompareFileTime(&a.ftLastWriteTime,&seen))return;
 HANDLE h=CreateFileA(path,GENERIC_READ,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,NULL,OPEN_EXISTING,0,NULL);
 if(h==INVALID_HANDLE_VALUE)return;
 BOOL ok=ReadFile(h,b,sizeof b-1,&n,NULL);CloseHandle(h);if(!ok||!n)return;b[n]=0;seen=a.ftLastWriteTime;
 char t[64];snprintf(t,sizeof t,"[%llu,%llu]",number(b,"\"app\""),number(b,"\"taps\""));eventEmit("hardmode:phone:app",t);
}
static void script(void){
 int checked=0;
 logLine("HardmodeBag ready, idle until Hardmode Stash asks");
 for(int tick=0;;tick++){
  if(tick%40==0&&usable()&&current()){
   eventEmit("hardmode:bag:ready","1");
   tile(1);
   if(!job)selfcheck(&checked);
  }
  else tile(0);
  if(job)runJob();
  scriptWait(50);
 }
}
static int registered;
#define LOAD(f) if(!(f=(void*)GetProcAddress(h,#f)))return FALSE
BOOL WINAPI DllMain(HMODULE m,DWORD why,LPVOID unused){
 if(why==DLL_PROCESS_ATTACH){HMODULE h=GetModuleHandleA("ViceHook.dll");if(!h)return FALSE;
  LOAD(scriptRegister);LOAD(scriptUnregister);LOAD(scriptWait);LOAD(nativeInit);LOAD(nativePush64);LOAD(nativeCall);LOAD(nativeExists);LOAD(getGameVersion);LOAD(moneyGet);LOAD(moneyAdd);LOAD(logLine);LOAD(eventEmit);LOAD(eventSubscribe);
  if(!eventSubscribe(m,"hardmode:bag:request",onPay,NULL)||!eventSubscribe(m,"hardmode:money:request",onReset,NULL)||!eventSubscribe(m,"hardmode:money:read",onRead,NULL)||!eventSubscribe(m,"hardmode:deposit:request",onDeposit,NULL))return FALSE;
  scriptRegister(m,script);registered=1;
 }else if(why==DLL_PROCESS_DETACH&&registered)scriptUnregister(m);
 return TRUE;
}
#else
#define CHECK(x) do{if(!(x)){printf("FAIL %s line %d: %s\n",label,__LINE__,#x);exit(1);}}while(0)
static const char*label="";
static U id,args[10],out[2];static int stored,nested,vanish;static D kind;static int pos,calls,isOnline,two,ignoreAfter,steal,coin,lateAt,late;static D invNow;
static U a,b,bank[12];static int extra,stray;static char sentName[64],sentJson[1400];
static const D P[]={0xed7f9a66,0x26457c8e,0x33894998,0x00fc0216,0xcfefdcf1,0xb84a2da6,0xa61b8949,0x6ab81283,0x88e64edf,0xdb44180c,0x1111,0x2222};
static const D S[]={0xf8248dc6,0x006854cf,0x81cc2559,0x9e5f7b71,0x937a1270,0x788d0627,0xa4373f43,0x8d339a67,0x3afc3978,0x33aff5cf,0x3333,0x4444};
static const int INSIDE[3][7]={{0,-1},{1,2,3,9,10,11,-1},{4,5,6,7,8,-1}}; // the drawers of each account
static D version(void){return 1794606036u;} static int exists(U h){return 1;}
static int lag,early,loose;static int64_t bal(int i){if(i==0&&early)return early<0?-1:0;if(i==2&&lag)return 260792;if(i==0)return bank[0]-loose;if(i==2)return bank[1]+bank[2]+bank[3]+bank[9]+bank[10]+bank[11];return bank[4]+bank[5]+bank[6]+bank[7]+bank[8];}
static BOOL emit(const char*n,const char*j){strcpy(sentName,n);strcpy(sentJson,j);return 1;}
static char said[1400];static int lines;static void lg(const char*s){strcpy(said,s);lines++;}
static void apply(U*r){D t=(D)(r[2]>>32),k=(D)(r[4]>>32);U q=r[5];if(t==0xfaef2a6a&&k==3)a-=q;else if(t==0x4d394efd&&k==4)b-=q;else if(t==CASH&&k>=100&&k<112)bank[k-100]-=q;else CHECK(!"bad target");}
static U held[8];
static void wt(DWORD ms){if(late&&(lateAt-=ms)<=0){late=0;apply(held);}}
static void init(U h){id=h;pos=0;} static void push(U x){args[pos++]=x;}
static void node(Buff*p,D key,D type,D slot,U q){p->d[0]=0x80000000;p->d[3]=key;p->d[4]=type;p->d[9]=slot;p->q[6]=q;out[0]=1;}
static U*run(void){
 out[0]=out[1]=0;
 if(id==online)out[0]=isOnline; else if(id==ped)out[0]=12; else if(id==inventory)out[0]=invNow;
 else if(id==root){((Buff*)args[4])->d[0]=0x80000000;out[0]=1;}
 else if(id==child){D k=((Buff*)args[1])->d[3],i=(D)args[2];Buff*p=(Buff*)args[3];
  if(k==0){if(i==0)node(p,1,HOLDER,5,1);else if(i<4)node(p,40+i,ACCOUNTS[i-1],ACCOUNTSLOT,1);else if(i==4&&two)node(p,8,HOLDER,5,1);else if(i==4&&stray)node(p,140,CASH,7,5);}
  else if(k>40&&k<44){int n=0;while(INSIDE[k-41][n]>=0)n++;if((int)i<n)node(p,21+INSIDE[k-41][i],P[INSIDE[k-41][i]],DRAWER,1);}
  else if(k==1&&!i&&(!vanish||a||b))stored?node(p,2,BAG,0x334bdc73,1):node(p,2,kind,BAGSLOT,1);
  else if(k==8&&!i)node(p,7,BAG,BAGSLOT,1);
  else if(k>20&&k<33){if(!i&&bank[k-21])node(p,100+k-21,CASH,S[k-21],bank[k-21]);else if(i==1&&extra==(int)k-21)node(p,150,CASH,9,5);}
  else if(k==2){D w=i;if(a){if(!w){node(p,3,0xfaef2a6a,LOOTSLOT,a);return out;}w--;}if(b&&!w)node(p,4,0x4d394efd,LOOTSLOT,b);}
  else if(k==4&&!i&&nested)node(p,9,nested==2?CASH:nested==3?BAG:0x1234,LOOTSLOT,1);
 }else if(id==use){U*r=(U*)args[1];calls++;
  CHECK(pos==2&&args[0]==invNow&&((U*)r[0])[2]==0x5c1d1191fbc36cf7ULL&&r[1]==0x644afcbe&&(D)r[2]==0&&(D)r[3]==0x80000000&&r[5]);
  out[0]=1;
  if(ignoreAfter>=0&&calls>ignoreAfter){if(lateAt){memcpy(held,r,48);late=1;}return out;}
  apply(r);if(steal==calls)b--;if(coin==calls)bank[0]++;}
 return out;
}
static int addMode;static BOOL addm(int w,int64_t n){CHECK(w==2);if(addMode==1)return 0;if(addMode==4)bank[9]+=n;else if(addMode!=2)bank[1]+=n;if(addMode==3)bank[0]++;return 1;}
static void fresh(const char*l){addMode=0;label=l;a=14;b=6;extra=-1;stray=0;U x[12]={11628,200000,60792,0,2000000,0,0,0,0,0,0,0};memcpy(bank,x,sizeof x);kind=BAG;early=lines=0;said[0]=0;vanish=stored=nested=lag=calls=isOnline=two=steal=coin=late=lateAt=0;ignoreAfter=-1;invNow=0xc0000002;job=0;lastId=0;sentJson[0]=0;}
static const char*ask="[7,2147483648,0,0,2,2,4209977962,14,13,1295601405,6,6]";
static void go(const char*j){onPay("",j,NULL);if(job)runJob();}
static void wipe(const char*j){onReset("",j,NULL);if(job)runJob();}
static void put(const char*j){onDeposit("",j,NULL);if(job)runJob();}
#define IS(x) CHECK(!strcmp(sentJson,x))
int main(void){
 nativeInit=init;nativePush64=push;nativeCall=run;getGameVersion=version;nativeExists=exists;moneyGet=bal;moneyAdd=addm;scriptWait=wt;eventEmit=emit;logLine=lg;
 fresh("pay");go(ask);IS("[7,1,4209977962,13,1295601405,6]");CHECK(a==1&&b==0&&calls==19&&bank[0]==11628);
 go(ask);CHECK(calls==19);
 fresh("empty bag");go("[7,2147483648,0,0,2,2,4209977962,14,14,1295601405,6,6]");IS("[7,1,4209977962,14,1295601405,6]");CHECK(!a&&!b);
 fresh("bag gone once empty");vanish=1;kind=BAG2;go("[7,2147483648,0,0,2,2,4209977962,14,14,1295601405,6,6]");IS("[7,1,4209977962,14,1295601405,6]");CHECK(!a&&!b);
 fresh("bag stays with loot in it");vanish=1;go(ask);IS("[7,1,4209977962,13,1295601405,6]");
 fresh("another bag instead");vanish=two=1;a=14;go(ask);CHECK(!calls);
 fresh("online");isOnline=1;go(ask);IS("[7,0,4209977962,0,1295601405,0]");CHECK(!calls);
 fresh("two bags");two=1;go(ask);CHECK(!calls&&strstr(sentJson,"[7,0"));
 fresh("stale count");a=13;go(ask);CHECK(!calls&&strstr(sentJson,"[7,0"));
 fresh("other bag");go("[7,2147483648,0,0,9,2,4209977962,14,13,1295601405,6,6]");CHECK(!calls&&strstr(sentJson,"[7,0"));
 fresh("missing stack");go("[7,2147483648,0,0,2,1,4209977962,14,13]");CHECK(!calls&&strstr(sentJson,"[7,0"));
 fresh("too many");go("[7,2147483648,0,0,2,2,4209977962,14,15,1295601405,6,0]");CHECK(!calls);
 fresh("nothing");go("[7,2147483648,0,0,2,2,4209977962,14,0,1295601405,6,0]");CHECK(!calls);
 fresh("refused");ignoreAfter=0;go(ask);IS("[7,0,4209977962,0,1295601405,0]");CHECK(calls==1&&a==14);
 fresh("stops partway");ignoreAfter=5;go(ask);IS("[7,3,4209977962,5,1295601405,0]");CHECK(a==9&&b==6&&calls==6);
 fresh("lands late");ignoreAfter=5;lateAt=5000;go(ask);CHECK(strstr(sentJson,"[7,2"));CHECK(a==8);
 fresh("other loot moves");steal=3;go(ask);CHECK(strstr(sentJson,"[7,2"));
 fresh("money moves");coin=2;go(ask);CHECK(calls==2&&strstr(sentJson,"[7,2"));
 const char*junk[]={"","[]","{}","[7","[7,1]","[0,2147483648,0,0,2,1,1,1,1]","[7,-1,0,0,2,1,1,1,1]","[7,2147483648,0,0,2,40,1,1,1]","[7,4294967296,0,0,2,1,1,1,1]","[7,2147483648,0,0,2,1,1,1,1]x","[1.5,2,3,4,5,1,1,1,1]","null"};
 for(int i=0;i<12;i++){fresh(junk[i]);go(junk[i]);wipe(junk[i]);CHECK(!calls&&!job&&!sentJson[0]);}
 fresh("reset");wipe("[8,11628,260792,2000000,0]");IS("[8,1]");CHECK(bank[0]==0&&bank[1]==1&&bank[2]==0&&bank[4]==2000000&&a==14&&b==6&&calls==3);
 fresh("reset savings");wipe("[8,11628,260792,2000000,1]");IS("[8,1]");CHECK(bal(0)==0&&bal(2)==1&&bal(3)==1);
 fresh("reset again");bank[0]=0;bank[1]=1;bank[2]=0;wipe("[8,0,1,2000000,0]");IS("[8,1]");CHECK(!calls);
 fresh("reset stale");wipe("[8,11627,260792,2000000,0]");IS("[8,0]");CHECK(!calls);
 fresh("reset online");isOnline=1;wipe("[8,11628,260792,2000000,0]");IS("[8,0]");CHECK(!calls);
 fresh("reset refused");ignoreAfter=0;wipe("[8,11628,260792,2000000,0]");IS("[8,0]");CHECK(bank[0]==11628);
 fresh("reset partway");ignoreAfter=1;wipe("[8,11628,260792,2000000,0]");IS("[8,3]");CHECK(!bank[0]&&bal(2)==260792);
 fresh("reset disturbed");coin=1;wipe("[8,11628,260792,2000000,0]");IS("[8,2]");
 fresh("reset no bag");a=b=0;wipe("[8,11628,260792,2000000,0]");IS("[8,1]");
 fresh("lagging BuckMe figure");lag=1;wipe("[8,11628,260792,2000000,0]");IS("[8,1]");CHECK(!bank[0]&&bank[1]==1&&!bank[2]&&bank[4]==2000000);
 fresh("as the user left it");lag=1;bank[0]=0;bank[1]=0;bank[2]=84991;bank[3]=160000;wipe("[8,0,244991,2000000,0]");IS("[8,1]");CHECK(bank[2]==1&&!bank[3]);
 fresh("pay with lag");lag=1;bank[1]=5;go(ask);IS("[7,1,4209977962,13,1295601405,6]");
 fresh("BuckMe only");lag=1;wipe("[8,11628,260792,2000000,2]");IS("[8,1]");CHECK(bank[0]==11628&&bank[1]==1&&!bank[2]&&bank[4]==2000000);
 fresh("read");lag=1;bank[1]=5;onRead("","[3]",NULL);runJob();IS("[3,1,11628,60797,2000000]");CHECK(!calls);
 fresh("stored bag reads");stored=1;onRead("","[3]",NULL);runJob();IS("[3,1,11628,260792,2000000]");CHECK(!calls);
 fresh("stored bag resets");stored=1;wipe("[8,11628,260792,2000000,0]");IS("[8,1]");CHECK(!bank[0]&&bank[1]==1&&!bank[2]&&bank[4]==2000000&&a==14&&b==6);
 fresh("stored bag can't pay");stored=1;go(ask);IS("[7,0,4209977962,0,1295601405,0]");CHECK(!calls);
 fresh("another kind of bag");kind=BAG2;go(ask);IS("[7,1,4209977962,13,1295601405,6]");CHECK(a==1&&b==0&&bank[0]==11628);
 fresh("a kind never seen");kind=0x12345678;go(ask);IS("[7,1,4209977962,13,1295601405,6]");CHECK(a==1&&b==0);
 fresh("another kind, odd contents");kind=BAG2;nested=1;go(ask);CHECK(!calls&&strstr(sentJson,"[7,0"));
 fresh("another kind, read and reset");kind=BAG2;wipe("[8,11628,260792,2000000,0]");IS("[8,1]");CHECK(a==14&&b==6);
 fresh("stored and carried");stored=two=1;onRead("","[3]",NULL);runJob();IS("[3,1,11628,260792,2000000]");
 fresh("stored, things inside loot");stored=nested=1;onRead("","[3]",NULL);runJob();IS("[3,1,11628,260792,2000000]");
 for(int i=2;i<4;i++){fresh("stored, cash or bag inside");stored=1;nested=i;wipe("[8,11628,260792,2000000,0]");IS("[8,0]");CHECK(!calls);}
 for(int i=1;i<4;i++){fresh("carried, odd contents");nested=i;go(ask);CHECK(!calls&&strstr(sentJson,"[7,0"));}
 fresh("read online");isOnline=1;onRead("","[3]",NULL);runJob();CHECK(!strncmp(sentJson,"[3,0,",5));
 fresh("deposit");put("[8,11628,260792,2000000,29250]");IS("[8,1]");CHECK(bal(2)==290042&&bank[0]==11628&&bal(3)==2000000&&a==14);put("[8,11628,260792,2000000,29250]");CHECK(bal(2)==290042);
 fresh("deposit stale");put("[8,11628,260791,2000000,29250]");IS("[8,0]");CHECK(bal(2)==260792);
 fresh("deposit nothing");put("[8,11628,260792,2000000,0]");IS("[8,0]");
 fresh("deposit too big");put("[8,11628,260792,2000000,99000000]");IS("[8,0]");CHECK(bal(2)==260792);
 fresh("deposit online");isOnline=1;put("[8,11628,260792,2000000,5]");IS("[8,0]");CHECK(bal(2)==260792);
 fresh("deposit refused");addMode=1;put("[8,11628,260792,2000000,5]");IS("[8,0]");CHECK(bal(2)==260792);
 fresh("deposit never seen");addMode=2;put("[8,11628,260792,2000000,5]");IS("[8,2]");
 fresh("deposit disturbed");addMode=3;put("[8,11628,260792,2000000,5]");IS("[8,2]");
 fresh("deposit junk");put("[8,11628,260792,2000000]");CHECK(!sentJson[0]&&!job);
 fresh("sweep keeps clean money");wipe("[8,11628,260792,2000000,2,60000]");IS("[8,1]");CHECK(bal(2)==60000&&bank[0]==11628&&bal(3)==2000000);
 fresh("sweep keeps across stacks");wipe("[8,11628,260792,2000000,2,230000]");IS("[8,1]");CHECK(bal(2)==230000);
 fresh("sweep nothing to take");wipe("[8,11628,260792,2000000,2,300000]");IS("[8,1]");CHECK(!calls&&bal(2)==260792);
 fresh("only a sweep keeps money");wipe("[8,11628,260792,2000000,0,5000]");CHECK(!sentJson[0]);
 loose=83;fresh("83 over: read");bank[0]=83;onRead("","[3]",NULL);runJob();IS("[3,1,83,260792,2000000]");CHECK(!calls);
 fresh("83 over: deposit");bank[0]=83;put("[8,83,260792,2000000,29250]");IS("[8,1]");CHECK(bal(2)==290042&&bank[0]==83&&bal(3)==2000000);
 fresh("83 over: BuckMe pays");bank[0]=83;wipe("[8,83,260792,2000000,2,254292]");IS("[8,1]");CHECK(bal(2)==254292&&bank[0]==83&&bal(3)==2000000);
 fresh("83 over: loot pays");go(ask);IS("[7,1,4209977962,13,1295601405,6]");CHECK(bank[0]==11628);
 fresh("83 over: money moves");coin=2;go(ask);CHECK(calls==2&&strstr(sentJson,"[7,2"));
 fresh("83 over: deposit disturbed");addMode=3;put("[8,11628,260792,2000000,5]");IS("[8,2]");
 loose=1001;fresh("too far apart");put("[8,11628,260792,2000000,5]");IS("[8,0]");CHECK(bal(2)==260792);
 loose=-1;fresh("item under the total");put("[8,11628,260792,2000000,5]");IS("[8,0]");CHECK(bal(2)==260792);
 loose=0;
 fresh("busy");onPay("",ask,NULL);onReset("",  "[9,11628,260792,2000000,0]",NULL);IS("[9,0]");CHECK(job==1&&!strcmp(sentName,"hardmode:money:result"));
#define LOG(x) CHECK(lines==1&&!strcmp(said,"HardmodeBag self-check, read-only: " x))
 {int k=0;fresh("check at once");for(int i=0;i<20;i++)selfcheck(&k);LOG("OK, bags 1, cash stacks 4, odd item 0, wallet item 11628, wallet figure 11628");CHECK(k==5);}
 for(int bad=1;bad<5;bad++){int k=0;fresh("wallet figure late");early=1;for(int i=0;i<bad;i++){selfcheck(&k);CHECK(!lines&&k==i+1);}early=0;for(int i=0;i<20;i++)selfcheck(&k);LOG("OK, bags 1, cash stacks 4, odd item 0, wallet item 11628, wallet figure 11628");}
 {int k=0;fresh("wallet figure never right");early=1;for(int i=0;i<4;i++){selfcheck(&k);CHECK(!lines);}for(int i=0;i<20;i++)selfcheck(&k);LOG("FAILED, bags 1, cash stacks 4, odd item 0, wallet item 11628, wallet figure 0");}
 {int k=0;fresh("no wallet figure");early=-1;for(int i=0;i<20;i++)selfcheck(&k);LOG("FAILED, bags 1, cash stacks 4, odd item 0, wallet item 11628, wallet figure -1");}
 {int k=0;fresh("odd item");nested=1;for(int i=0;i<20;i++)selfcheck(&k);CHECK(lines==1&&strstr(said,"FAILED, bags 1,")&&strstr(said,"odd item 1,"));}
 {int k=0;fresh("not in story mode yet");isOnline=1;for(int i=0;i<4;i++)selfcheck(&k);CHECK(!lines);isOnline=0;selfcheck(&k);LOG("OK, bags 1, cash stacks 4, odd item 0, wallet item 11628, wallet figure 11628");}
 {int k=0;fresh("no money at all");memset(bank,0,sizeof bank);selfcheck(&k);LOG("OK, bags 1, cash stacks 0, odd item 0, wallet item 0, wallet figure 0");}
 {int k=0;U was[9];fresh("the check only reads");memcpy(was,bank,sizeof was);early=1;for(int i=0;i<20;i++)selfcheck(&k);early=0;CHECK(!calls&&!job&&!lastId&&!sentJson[0]&&a==14&&b==6&&!memcmp(was,bank,sizeof was));}
 {int k=0;fresh("a payment after failed looks");early=1;for(int i=0;i<3;i++)selfcheck(&k);early=0;go(ask);IS("[7,1,4209977962,13,1295601405,6]");lines=0;for(int i=0;i<9;i++)selfcheck(&k);CHECK(lines==1&&strstr(said,"OK, bags 1"));}
 // over $500,000 the game opens a fourth BuckMe drawer (seen 2026-12-23: 414,052 and 136,000 came to 550,052)
 #define FULL bank[0]=83;loose=83;bank[1]=15000;bank[2]=85000;bank[3]=314052
 fresh("a new drawer");FULL;addMode=4;put("[9,83,414052,2000000,136000]");IS("[9,1]");CHECK(bal(2)==550052);
 fresh("read with it");FULL;bank[3]=400000;bank[9]=50052;onRead("","[5]",NULL);runJob();IS("[5,1,83,550052,2000000]");
 fresh("two more drawers");FULL;bank[3]=400000;bank[9]=500000;bank[10]=1000000;bank[11]=7;onRead("","[5]",NULL);runJob();IS("[5,1,83,2000007,2000000]");
 fresh("BuckMe pays from all of them");FULL;bank[3]=400000;bank[9]=50052;wipe("[8,83,550052,2000000,2,500000]");IS("[8,1]");CHECK(bal(2)==500000&&bank[0]==83&&bal(3)==2000000);
 fresh("two cash items in one drawer");loose=0;extra=2;onRead("","[5]",NULL);runJob();CHECK(strstr(sentJson,"[5,0,"));
 fresh("cash outside the accounts");loose=0;stray=1;onRead("","[5]",NULL);runJob();CHECK(strstr(sentJson,"[5,0,"));loose=0;
 puts("PASS: self-check, 5 looks");
 puts("PASS: plugin payments, refusals, partial, late, disturbed, junk requests, money reset, savings option");return 0;
}
#endif
