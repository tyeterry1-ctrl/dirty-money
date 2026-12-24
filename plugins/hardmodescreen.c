// HardmodeScreen: keeps a ViceHook phone layer on the phone without the game's own screen flashing through.
// ViceHook draws its layer after the command list that ends the phone's UI pass has run. If that list also draws the
// phone itself, the phone shows the game's screen for that frame. So each picture ViceHook finishes is kept in a
// texture, and is copied onto the phone's screen inside the game's own list, right where the UI pass ends.
// Idle unless ViceHook drew on the phone in the last few frames. Copies only: no pipeline state of the game's is touched.
#define COBJMACROS
#define INITGUID
#include <windows.h>
#include <stdio.h>
#include <d3d12.h>
#include <dxgi1_4.h>
typedef void (STDMETHODCALLTYPE *BarrierFn)(ID3D12GraphicsCommandList7*,UINT32,const D3D12_BARRIER_GROUP*);
static void (*logLine)(const char*);
static BarrierFn next;static void *volatile*slot;  // slot: where ViceHook's hook on Barrier keeps its handler
static char *hookBase,*hookEnd;                 // ViceHook.dll
static SRWLOCK lock=SRWLOCK_INIT;
static ID3D12Resource *target,*kept;            // the phone's screen (compared only, never used later), and our copy
static D3D12_RESOURCE_DESC keptDesc;
static volatile LONG have,taken,given,failed,inside;
static volatile ULONGLONG lastDraw;
static void say(const char*f,...){char b[256];va_list v;va_start(v,f);vsnprintf(b,sizeof b,f,v);va_end(v);if(logLine)logLine(b);}
static D3D12_BARRIER_GROUP group(const D3D12_TEXTURE_BARRIER*t){D3D12_BARRIER_GROUP g={0};g.Type=D3D12_BARRIER_TYPE_TEXTURE;g.NumBarriers=1;g.pTextureBarriers=t;return g;}
static int keep(ID3D12GraphicsCommandList7*l,ID3D12Resource*r){
 D3D12_RESOURCE_DESC d;r->lpVtbl->GetDesc(r,&d);
 if(kept&&d.Format==keptDesc.Format)return 1;
 if(failed||d.Width!=512||d.Height!=1024||d.MipLevels!=1||d.DepthOrArraySize!=1||d.SampleDesc.Count!=1)return 0;
 if(kept){failed=1;return 0;}                   // the format never changes in practice; a texture in use is not freed
 ID3D12Device*dev=NULL;if(FAILED(ID3D12GraphicsCommandList7_GetDevice(l,&IID_ID3D12Device,(void**)&dev)))return 0;
 D3D12_HEAP_PROPERTIES hp={0};hp.Type=D3D12_HEAP_TYPE_DEFAULT;
 keptDesc=d;d.Flags=D3D12_RESOURCE_FLAG_NONE;d.Alignment=0;d.Layout=D3D12_TEXTURE_LAYOUT_UNKNOWN;
 HRESULT hr=ID3D12Device_CreateCommittedResource(dev,&hp,D3D12_HEAP_FLAG_NONE,&d,D3D12_RESOURCE_STATE_COMMON,NULL,&IID_ID3D12Resource,(void**)&kept);
 ID3D12Device_Release(dev);
 if(FAILED(hr)){kept=NULL;failed=1;say("HardmodeScreen: no texture (0x%08lX), doing nothing",(unsigned long)hr);return 0;}
 return 1;
}
// Whole-texture copy between the phone's screen (left as t leaves it) and ours (always in the common layout)
static void copy(ID3D12GraphicsCommandList7*l,const D3D12_TEXTURE_BARRIER*t,int give){
 D3D12_TEXTURE_BARRIER b[2];memset(b,0,sizeof b);
 b[0]=*t;b[0].Flags=0;b[0].SyncBefore=t->SyncAfter;b[0].AccessBefore=t->AccessAfter;b[0].LayoutBefore=t->LayoutAfter;
 b[0].SyncAfter=D3D12_BARRIER_SYNC_COPY;b[0].AccessAfter=give?D3D12_BARRIER_ACCESS_COPY_DEST:D3D12_BARRIER_ACCESS_COPY_SOURCE;
 b[0].LayoutAfter=give?D3D12_BARRIER_LAYOUT_COPY_DEST:D3D12_BARRIER_LAYOUT_COPY_SOURCE;
 b[1]=(D3D12_TEXTURE_BARRIER){D3D12_BARRIER_SYNC_COPY,D3D12_BARRIER_SYNC_COPY,D3D12_BARRIER_ACCESS_COMMON,give?D3D12_BARRIER_ACCESS_COPY_SOURCE:D3D12_BARRIER_ACCESS_COPY_DEST,
  D3D12_BARRIER_LAYOUT_COMMON,D3D12_BARRIER_LAYOUT_COMMON,kept,{0xffffffff,0,0,0,0,0},0};
 D3D12_BARRIER_GROUP g=group(b);g.NumBarriers=2;next(l,1,&g);
 if(give)ID3D12GraphicsCommandList7_CopyResource(l,t->pResource,kept);else ID3D12GraphicsCommandList7_CopyResource(l,kept,t->pResource);
 for(int i=0;i<2;i++){D3D12_TEXTURE_BARRIER o=b[i];b[i].SyncBefore=o.SyncAfter;b[i].SyncAfter=o.SyncBefore;b[i].AccessBefore=o.AccessAfter;b[i].AccessAfter=o.AccessBefore;b[i].LayoutBefore=o.LayoutAfter;b[i].LayoutAfter=o.LayoutBefore;}
 next(l,1,&g);
}
#ifdef TRACE
typedef struct{ULONGLONG t;void*l,*r;DWORD tid;unsigned lb,la,sb,sa,ab,aa,fl,sub;int ours;}Ev;
#define EVN 40000
static Ev ev[EVN];static volatile LONG evn;static volatile LONG tracing;
static void trace(ID3D12GraphicsCommandList7*l,const D3D12_TEXTURE_BARRIER*t,int ours){
 LONG k=InterlockedIncrement(&evn)-1;if(k>=EVN)return;FILETIME f;GetSystemTimePreciseAsFileTime(&f);
 ev[k]=(Ev){((ULONGLONG)f.dwHighDateTime<<32|f.dwLowDateTime),l,t->pResource,GetCurrentThreadId(),t->LayoutBefore,t->LayoutAfter,t->SyncBefore,t->SyncAfter,t->AccessBefore,t->AccessAfter,t->Flags,t->Subresources.IndexOrFirstMipLevel,ours};
}
static void dump(void){
 char p[MAX_PATH];HMODULE h;GetModuleHandleExA(6,(char*)trace,&h);GetModuleFileNameA(h,p,sizeof p);strcpy(strrchr(p,'\\'),"\\HardmodeScreen.trace.txt");
 FILE*f=fopen(p,"w");if(!f)return;LONG n=evn<EVN?evn:EVN;
 for(LONG i=0;i<n;i++){Ev*e=ev+i;fprintf(f,"%llu %lu %p %p lay %x>%x sync %x>%x acc %x>%x fl %x sub %x %s\n",(e->t/10000)%86400000ULL,e->tid,e->l,e->r,e->lb,e->la,e->sb,e->sa,e->ab,e->aa,e->fl,e->sub,e->ours?"OURS":"game");}
 fclose(f);say("HardmodeScreen: trace written, %ld events, kept %ld, given %ld",n,taken,given);
}
#endif
static int fromHook(void){
 void*f[12];int n=CaptureStackBackTrace(1,12,f,NULL);
 for(int i=0;i<n;i++)if((char*)f[i]>=hookBase&&(char*)f[i]<hookEnd)return 1;
 return 0;
}
static void STDMETHODCALLTYPE onBarrier(ID3D12GraphicsCommandList7*l,UINT32 n,const D3D12_BARRIER_GROUP*g){
 InterlockedIncrement(&inside);
 next(l,n,g);
 if(!failed)
  for(UINT32 i=0;i<n;i++)if(g[i].Type==D3D12_BARRIER_TYPE_TEXTURE)for(UINT32 j=0;j<g[i].NumBarriers;j++){
   const D3D12_TEXTURE_BARRIER*t=&g[i].pTextureBarriers[j];
#ifdef TRACE
   if(tracing==1&&t->pResource){D3D12_RESOURCE_DESC d;t->pResource->lpVtbl->GetDesc(t->pResource,&d);if(d.Width==512&&d.Height==1024&&d.Dimension==D3D12_RESOURCE_DIMENSION_TEXTURE2D)trace(l,t,fromHook());}
#endif
   if(t->LayoutBefore!=D3D12_BARRIER_LAYOUT_RENDER_TARGET||t->LayoutAfter==D3D12_BARRIER_LAYOUT_RENDER_TARGET||!t->pResource)continue;
   if(t->SyncAfter==D3D12_BARRIER_SYNC_SPLIT||t->SyncAfter==D3D12_BARRIER_SYNC_NONE)continue;
   if(t->pResource!=target){D3D12_RESOURCE_DESC d;t->pResource->lpVtbl->GetDesc(t->pResource,&d);if(d.Width!=512||d.Height!=1024||d.Dimension!=D3D12_RESOURCE_DIMENSION_TEXTURE2D)continue;}
   int ours=fromHook();                         // PandaMart may sit in between, so the whole call stack counts
   if(!ours&&(!have||t->pResource!=target||GetTickCount64()-lastDraw>=250))continue;
   if(ID3D12GraphicsCommandList7_GetType(l)!=D3D12_COMMAND_LIST_TYPE_DIRECT)continue;
   AcquireSRWLockExclusive(&lock);
   if(ours){
    if(keep(l,t->pResource)){copy(l,t,0);if(target!=t->pResource)target=t->pResource;have=1;lastDraw=GetTickCount64();
     if(InterlockedIncrement(&taken)==1)say("HardmodeScreen: the phone's picture is kept");}
   }else if(have&&t->pResource==target){copy(l,t,1);if(InterlockedIncrement(&given)==1)say("HardmodeScreen: the phone's picture goes in with the game's own drawing");}
   ReleaseSRWLockExclusive(&lock);
  }
 InterlockedDecrement(&inside);
}
static int swap(void*from,void*to){
 DWORD old;if(!VirtualProtect((void*)slot,sizeof*slot,PAGE_EXECUTE_READWRITE,&old))return 0;
 int ok=InterlockedCompareExchangePointer(slot,to,from)==from;
 VirtualProtect((void*)slot,sizeof*slot,old,&old);return ok;
}
// ViceHook's hook on a function is a jump to a small relay, which jumps to an address kept right behind it
static int readable(const void*p,size_t n){MEMORY_BASIC_INFORMATION m;return VirtualQuery(p,&m,sizeof m)&&m.State==MEM_COMMIT&&!(m.Protect&(PAGE_NOACCESS|PAGE_GUARD))&&(char*)p+n<=(char*)m.BaseAddress+m.RegionSize;}
static void**relay(unsigned char*p){
 if(readable(p,5)&&p[0]==0xEB&&p[1]==0xF9&&readable(p-5,5))p-=5;
 if(!readable(p,5)||p[0]!=0xE9)return NULL;
 p+=5+*(int*)(p+1);
 if(!readable(p,14)||p[0]!=0xFF||p[1]!=0x25)return NULL;
 void**at=(void**)(p+6+*(int*)(p+2));
 return readable(at,8)&&(char*)*at>=hookBase&&(char*)*at<hookEnd?at:NULL;
}
// PandaMart puts a wrapper of its own on each kind of command list, and ViceHook then hooks only one of the wrappers, so
// lists of the other kind pass it by: that is the flicker. Both wrappers end in the same function of D3D12Core.dll.
// Its address is what the file has where the running copy now has the wrapper.
static void*underneath(void*fn){
 HMODULE core=GetModuleHandleA("D3D12Core.dll");if(!core)return NULL;
 IMAGE_NT_HEADERS*nt=(void*)((char*)core+((IMAGE_DOS_HEADER*)core)->e_lfanew);char*end=(char*)core+nt->OptionalHeader.SizeOfImage;
 if((char*)fn>=(char*)core&&(char*)fn<end)return fn;
 wchar_t path[MAX_PATH];if(!GetModuleFileNameW(core,path,MAX_PATH))return NULL;
 HANDLE file=CreateFileW(path,GENERIC_READ,FILE_SHARE_READ|FILE_SHARE_DELETE,NULL,OPEN_EXISTING,0,NULL);if(file==INVALID_HANDLE_VALUE)return NULL;
 DWORD size=GetFileSize(file,NULL);HANDLE map=CreateFileMappingW(file,NULL,PAGE_READONLY,0,0,NULL);char*img=map?MapViewOfFile(map,FILE_MAP_READ,0,0,0):NULL;
 if(map)CloseHandle(map);CloseHandle(file);if(!img)return NULL;
 IMAGE_NT_HEADERS*fnt=(void*)(img+((IMAGE_DOS_HEADER*)img)->e_lfanew);
 void*found=NULL;IMAGE_SECTION_HEADER*sec=IMAGE_FIRST_SECTION(fnt);int ns=fnt->FileHeader.NumberOfSections;
 if(fnt->FileHeader.TimeDateStamp!=nt->FileHeader.TimeDateStamp||fnt->OptionalHeader.SizeOfImage!=nt->OptionalHeader.SizeOfImage)ns=0;
 for(int i=0;i<ns&&!found;i++)if(!memcmp(sec[i].Name,".rdata",7)||!memcmp(sec[i].Name,".data",6))
  for(DWORD o=0;o+8<=sec[i].Misc.VirtualSize&&o+8<=sec[i].SizeOfRawData&&sec[i].PointerToRawData+o+8<=size;o+=8)if(*(void**)((char*)core+sec[i].VirtualAddress+o)==fn){
   ULONGLONG rva=*(ULONGLONG*)(img+sec[i].PointerToRawData+o)-fnt->OptionalHeader.ImageBase;
   for(int k=0;k<ns;k++)if((sec[k].Characteristics&IMAGE_SCN_MEM_EXECUTE)&&rva>=sec[k].VirtualAddress&&rva<sec[k].VirtualAddress+sec[k].Misc.VirtualSize)found=(char*)core+rva;
   if(found)break;
  }
 UnmapViewOfFile(img);return found;
}
static int (*hookInstall)(HMODULE,void*,void*,void**,const void*,int);static BOOL (*hookRemove)(int);static int hookId;static HMODULE self;
// 1: started, 0: ViceHook has not hooked the phone yet, -1: cannot work here
static int start(void){
 HMODULE vh=GetModuleHandleA("ViceHook.dll"),dll=GetModuleHandleA("d3d12.dll"),dxgi=GetModuleHandleA("dxgi.dll");
 if(!vh)return -1;if(!dll||!dxgi)return 0;
 IMAGE_NT_HEADERS*nt=(void*)((char*)vh+((IMAGE_DOS_HEADER*)vh)->e_lfanew);hookBase=(char*)vh;hookEnd=hookBase+nt->OptionalHeader.SizeOfImage;
 if(!logLine)logLine=(void*)GetProcAddress(vh,"logLine");
 HRESULT(WINAPI*mk)(IUnknown*,D3D_FEATURE_LEVEL,REFIID,void**)=(void*)GetProcAddress(dll,"D3D12CreateDevice");
 HRESULT(WINAPI*mf)(REFIID,void**)=(void*)GetProcAddress(dxgi,"CreateDXGIFactory1");
 IDXGIFactory4*f=NULL;IDXGIAdapter*w=NULL;ID3D12Device*d=NULL;ID3D12CommandAllocator*a=NULL;ID3D12GraphicsCommandList*l=NULL;ID3D12GraphicsCommandList7*l7=NULL;
 int ok=mk&&mf&&SUCCEEDED(mf(&IID_IDXGIFactory4,(void**)&f))&&SUCCEEDED(IDXGIFactory4_EnumWarpAdapter(f,&IID_IDXGIAdapter,(void**)&w))&&
  SUCCEEDED(mk((IUnknown*)w,D3D_FEATURE_LEVEL_11_0,&IID_ID3D12Device,(void**)&d))&&
  SUCCEEDED(ID3D12Device_CreateCommandAllocator(d,D3D12_COMMAND_LIST_TYPE_DIRECT,&IID_ID3D12CommandAllocator,(void**)&a))&&
  SUCCEEDED(ID3D12Device_CreateCommandList(d,0,D3D12_COMMAND_LIST_TYPE_DIRECT,a,NULL,&IID_ID3D12GraphicsCommandList,(void**)&l))&&
  SUCCEEDED(ID3D12GraphicsCommandList_QueryInterface(l,&IID_ID3D12GraphicsCommandList7,(void**)&l7));
 unsigned char*slotFn=ok?(unsigned char*)l7->lpVtbl->Barrier:NULL;int got=ok?0:-1;
 if(ok&&hookInstall&&hookRemove&&slotFn){  // straight onto the function under every wrapper, if nothing has hooked it
  void*u=underneath(slotFn);if(u&&(hookId=hookInstall(self,u,(void*)onBarrier,(void**)&next,NULL,0))>0){got=1;say("HardmodeScreen: under every wrapper");}else hookId=0;
 }
 if(ok&&got!=1&&(slot=(void*volatile*)relay((unsigned char*)l7->lpVtbl->Barrier))){next=(BarrierFn)*slot;got=swap((void*)next,(void*)onBarrier)?1:-1;if(got<0)slot=NULL;}
 if(l7)ID3D12GraphicsCommandList7_Release(l7);if(l)ID3D12GraphicsCommandList_Release(l);if(a)ID3D12CommandAllocator_Release(a);
 if(d)ID3D12Device_Release(d);if(w)IDXGIAdapter_Release(w);if(f)IDXGIFactory4_Release(f);
 static int told;
 if(!got&&!told++){unsigned char*p=ok?slotFn:NULL;char hx[60]="";if(readable(p,16))for(int i=0;i<16;i++)sprintf(hx+i*3,"%02X ",p[i]);say("HardmodeScreen: waiting (device %d, function %p: %s)",ok,p,hx);}
 if(got)say(got>0?"HardmodeScreen: ready":"HardmodeScreen: could not start, doing nothing");return got;
}
static int stop(void){ // 1: safe to unload
 if(hookId){if(!hookRemove(hookId)){failed=1;return 0;}hookId=0;Sleep(50);for(int i=0;i<200&&inside;i++)Sleep(1);return !inside;}
 if(!slot)return 1;
 if(!swap((void*)onBarrier,(void*)next)){failed=1;return 0;}
 slot=NULL;Sleep(50);for(int i=0;i<200&&inside;i++)Sleep(1);return !inside;
}
#ifndef MOCK
static void (*scriptRegister)(HMODULE,void(*)(void)),(*scriptUnregister)(HMODULE),(*scriptWait)(DWORD);
static HMODULE me;
static void pin(void){HMODULE h;GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_PIN|GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS,(char*)onBarrier,&h);}
// Steam's overlay and ViceHook's hook in the game's picture do not go together: the game drops to 3 frames a second on the loading
// screen. With the overlay in the game nothing here may make ViceHook hook, and Dirty Money is told to leave its phone app off.
static BOOL(*tellAll)(const char*,const char*);static int steam;
static void rest(int ms){for(;ms>0;ms-=1000){if(tellAll)tellAll("hardmode:screen",steam?"1":"0");scriptWait(ms<1000?ms:1000);}}
static void script(void){
 tellAll=(void*)GetProcAddress(GetModuleHandleA("ViceHook.dll"),"eventEmit");
 {int o=GetModuleHandleA("gameoverlayrenderer64.dll")!=NULL,q=GetModuleHandleA("gta6-custom-radio.asi")!=NULL;steam=o&&q;if(o&&!q)say("HardmodeScreen: Steam's overlay is in the game, without the radio plugin: the phone app stays on");}
 if(steam){say("HardmodeScreen: Steam's overlay is in the game, the phone app stays off");for(;;)rest(60000);}
 static BOOL(*phoneOpen)(void);phoneOpen=(void*)GetProcAddress(GetModuleHandleA("ViceHook.dll"),"phoneScreenOpen");
 say("HardmodeScreen: script started");rest(5000);if(phoneOpen)phoneOpen();      // makes ViceHook put its hooks in
 int got=0;for(int i=0;i<20&&!(got=start());i++){rest(3000);if(phoneOpen)phoneOpen();}
 if(!got)say("HardmodeScreen: ViceHook's phone hook was not found, doing nothing");
#ifdef TRACE
 for(;;){scriptWait(200);if(!tracing&&have&&GetTickCount64()-lastDraw<200){tracing=1;say("HardmodeScreen: tracing");for(int i=0;i<30&&evn<EVN;i++)scriptWait(1000);tracing=2;scriptWait(200);dump();}}
#else
 for(;;)rest(60000);
#endif
}
static void bye(void){if(!stop())pin();}         // still in use by someone: stay loaded, doing nothing
BOOL WINAPI DllMain(HMODULE m,DWORD why,LPVOID r){
 static int registered;
 if(why==DLL_PROCESS_ATTACH){
  HMODULE h=GetModuleHandleA("ViceHook.dll");if(!h)return FALSE;
  void(*unload)(HMODULE,void(*)(void))=(void*)GetProcAddress(h,"unloadHandlerRegister");
  scriptRegister=(void*)GetProcAddress(h,"scriptRegister");scriptUnregister=(void*)GetProcAddress(h,"scriptUnregister");
  scriptWait=(void*)GetProcAddress(h,"scriptWait");logLine=(void*)GetProcAddress(h,"logLine");
  if(!unload||!scriptRegister||!scriptUnregister||!scriptWait||!logLine)return FALSE;
  hookInstall=(void*)GetProcAddress(h,"hookInstall");hookRemove=(void*)GetProcAddress(h,"hookRemove");self=m;
  me=m;DisableThreadLibraryCalls(m);unload(m,bye);scriptRegister(m,script);registered=1;
 }else if(why==DLL_PROCESS_DETACH&&registered)scriptUnregister(m);
 return TRUE;
}
#endif
