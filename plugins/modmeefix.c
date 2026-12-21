// ModmeeFix: lets Modmee find the running game. ViceHook keeps a read-only copy of the game's file in memory to compare
// code with. Modmee looks for the game by its header, meets that copy first, and calls into it, which can't run.
// This hides the copy's header page, in this process only. ViceHook reads the code behind it, never the header.
#include <windows.h>
#include <stdio.h>
static int isGame(const BYTE*p,SIZE_T n){
 if(n<0x1000||p[0]!='M'||p[1]!='Z')return 0;
 LONG e=((const IMAGE_DOS_HEADER*)p)->e_lfanew;if(e<=0||e>0xc00)return 0;
 const IMAGE_NT_HEADERS64*h=(const void*)(p+e);
 return h->Signature==IMAGE_NT_SIGNATURE&&h->FileHeader.Machine==IMAGE_FILE_MACHINE_AMD64&&h->OptionalHeader.SizeOfImage>=(64u<<20);
}
// Hides every big program image that is mapped read-only and was never loaded as a module. Returns how many.
static int hide(void**where,int*how){
 MEMORY_BASIC_INFORMATION m;int n=0;
 for(BYTE*a=NULL;VirtualQuery(a,&m,sizeof m)==sizeof m;a=(BYTE*)m.BaseAddress+m.RegionSize){
  if(m.State!=MEM_COMMIT||m.Type!=MEM_IMAGE||m.BaseAddress!=m.AllocationBase||m.AllocationProtect!=PAGE_READONLY||m.Protect!=PAGE_READONLY)continue;
  HMODULE owner=NULL;
  if(GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS|GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,(LPCWSTR)m.BaseAddress,&owner)&&owner)continue;
  if(!isGame(m.BaseAddress,m.RegionSize))continue;
  DWORD old;*where=m.BaseAddress;
  if(VirtualProtect(m.BaseAddress,0x1000,PAGE_WRITECOPY,&old)){memset(m.BaseAddress,0,0x1000);VirtualProtect(m.BaseAddress,0x1000,PAGE_READONLY,&old);*how=1;n++;}
  else if(VirtualProtect(m.BaseAddress,0x1000,PAGE_NOACCESS,&old)){*how=2;n++;}
 }
 return n;
}
#ifndef TEST
BOOL WINAPI DllMain(HMODULE me,DWORD why,LPVOID r){
 if(why!=DLL_PROCESS_ATTACH)return TRUE;
 HMODULE h=GetModuleHandleA("ViceHook.dll");if(!h)return FALSE;
 void(*logLine)(const char*)=(void*)GetProcAddress(h,"logLine");
 DisableThreadLibraryCalls(me);
 void*at=NULL;int how=0,n=hide(&at,&how);char t[160];
 snprintf(t,sizeof t,n?"ModmeeFix: ViceHook's copy of the game at %p is hidden from Modmee (%d, way %d)":"ModmeeFix: no copy of the game to hide",at,n,how);
 if(logLine)logLine(t);
 return TRUE;
}
#else
#define CHECK(x) do{if(!(x)){printf("FAIL line %d: %s (error %lu)\n",__LINE__,#x,GetLastError());return 1;}}while(0)
// What a careful scanner sees: readable image regions that start with the game's header.
static int seen(BYTE*want){MEMORY_BASIC_INFORMATION m;int n=0;for(BYTE*a=NULL;VirtualQuery(a,&m,sizeof m)==sizeof m;a=(BYTE*)m.BaseAddress+m.RegionSize)
 if(m.State==MEM_COMMIT&&m.BaseAddress==m.AllocationBase&&!(m.Protect&(PAGE_NOACCESS|PAGE_GUARD))&&m.Type==MEM_IMAGE&&isGame(m.BaseAddress,m.RegionSize)&&(!want||want==m.BaseAddress))n++;return n;}
int wmain(int c,wchar_t**v){
 HANDLE f=CreateFileW(v[1],GENERIC_READ,7,NULL,OPEN_EXISTING,0,NULL);CHECK(f!=INVALID_HANDLE_VALUE);
 HANDLE m=CreateFileMappingW(f,NULL,PAGE_READONLY|SEC_IMAGE_NO_EXECUTE,0,0,NULL);CHECK(m);
 BYTE*copy=MapViewOfFile(m,FILE_MAP_READ,0,0,0);CHECK(copy);
 HMODULE real=LoadLibraryExW(v[1],NULL,DONT_RESOLVE_DLL_REFERENCES);CHECK(real&&(BYTE*)real!=copy);
 CHECK(seen(NULL)==2);
 BYTE code[4096];memcpy(code,copy+0x381A000,4096);
 void*at=NULL;int how=0;CHECK(hide(&at,&how)==1&&at==copy);
 CHECK(seen(NULL)==1&&seen((BYTE*)real)==1);
 CHECK(!memcmp(code,copy+0x381A000,4096)&&copy[0x1000]==copy[0x1000]);
 CHECK(hide(&at,&how)==0&&seen((BYTE*)real)==1);
 printf("PASS way %d, copy %p hidden, real %p untouched\n",how,copy,real);return 0;
}
#endif
