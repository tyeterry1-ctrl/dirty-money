// HardmodeSave: tells Hardmode Stash which save the game loaded and which one it wrote. Reads nothing and changes nothing.
// VODKA opens <root>\SARC0015~hash\v820\0 for every load, and writes v821.new\0 before renaming it to v821. Its own
// import of CreateFileW is the only thing watched, in this process only.
#include <windows.h>
#include <stdio.h>
typedef HANDLE(WINAPI*OpenFn)(LPCWSTR,DWORD,DWORD,LPSECURITY_ATTRIBUTES,DWORD,DWORD,HANDLE);
static void (*logLine)(const char*);static BOOL (*eventEmit)(const char*,const char*);
static OpenFn next;static void*volatile*slot;static volatile LONG inside;
static SRWLOCK lock=SRWLOCK_INIT;
static unsigned long long loadId,loadSave,loadVer,newSave,newVer;static wchar_t newDir[600];
// ...\SARC<n>~hash\v<m>\0 gives 1, ...\v<m>.new\0 gives 2. end: where the version's name ends.
static int parse(const wchar_t*p,unsigned long long*s,unsigned long long*v,size_t*end){
 size_t n=wcslen(p);if(n<20||n>=590||p[n-1]!='0'||(p[n-2]!='\\'&&p[n-2]!='/'))return 0;
 size_t e=n-2,i=e;while(i&&p[i-1]!='\\'&&p[i-1]!='/')i--;
 int kind=1;if(e-i>4&&!wcsncmp(p+e-4,L".new",4)){kind=2;e-=4;}
 if(i<2||p[i]!='v'||e-i<2||e-i>16)return 0;
 *v=0;for(size_t k=i+1;k<e;k++){if(p[k]<'0'||p[k]>'9')return 0;*v=*v*10+(p[k]-'0');}
 size_t c=i-1;while(c&&p[c-1]!='\\'&&p[c-1]!='/')c--;
 if(wcsncmp(p+c,L"SARC",4))return 0;
 size_t k=c+4;*s=0;for(;p[k]>='0'&&p[k]<='9'&&k<c+12;k++)*s=*s*10+(p[k]-'0');
 if(k==c+4||p[k]!='~')return 0;
 *end=e;return kind;
}
static HANDLE WINAPI onOpen(LPCWSTR path,DWORD access,DWORD share,LPSECURITY_ATTRIBUTES sa,DWORD how,DWORD flags,HANDLE tmpl){
 InterlockedIncrement(&inside);
 HANDLE h=next(path,access,share,sa,how,flags,tmpl);DWORD err=GetLastError();
 unsigned long long s,v;size_t e;int k;
 if(h!=INVALID_HANDLE_VALUE&&path&&(k=parse(path,&s,&v,&e))){
  AcquireSRWLockExclusive(&lock);
  if(k==1&&(access&GENERIC_READ)&&!(access&GENERIC_WRITE)){ // access 0 only asks for the size, at every autosave
   FILETIME f;GetSystemTimeAsFileTime(&f);unsigned long long id=((unsigned long long)f.dwHighDateTime<<32|f.dwLowDateTime)/10000;loadId=id>loadId?id:loadId+1;loadSave=s;loadVer=v;}
  else if(k==2&&(access&GENERIC_WRITE)){newSave=s;newVer=v;memcpy(newDir,path,e*sizeof*path);newDir[e]=0;}
  ReleaseSRWLockExclusive(&lock);
 }
 SetLastError(err);InterlockedDecrement(&inside);return h;
}
static int swap(void*from,void*to){
 DWORD old;if(!VirtualProtect((void*)slot,sizeof*slot,PAGE_READWRITE,&old))return 0;
 int ok=InterlockedCompareExchangePointer(slot,to,from)==from;
 VirtualProtect((void*)slot,sizeof*slot,old,&old);return ok;
}
#ifdef TEST
#define HOST L"test.exe"
#else
#define HOST L"vodka.exe"
#endif
static int start(void){
 // by name: for code in this process, "the main program" can be the game instead of VODKA
 char*b=(char*)GetModuleHandleW(HOST);if(!b)return 0;IMAGE_NT_HEADERS*nt=(void*)(b+((IMAGE_DOS_HEADER*)b)->e_lfanew);
 DWORD r=nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT].VirtualAddress;if(!r)return 0;
 for(IMAGE_IMPORT_DESCRIPTOR*d=(void*)(b+r);d->Name;d++){
  if(!d->OriginalFirstThunk)continue;
  IMAGE_THUNK_DATA*n=(void*)(b+d->OriginalFirstThunk),*a=(void*)(b+d->FirstThunk);
  for(;n->u1.AddressOfData;n++,a++)if(!IMAGE_SNAP_BY_ORDINAL(n->u1.Ordinal)&&!strcmp((char*)((IMAGE_IMPORT_BY_NAME*)(b+n->u1.AddressOfData))->Name,"CreateFileW")){
   slot=(void*volatile*)&a->u1.Function;next=(OpenFn)*slot;return swap((void*)next,(void*)onOpen);}
 }
 return 0;
}
static int stop(void){ // 1: safe to unload
 if(!slot)return 1;
 if(!swap((void*)onOpen,(void*)next))return 0;
 slot=NULL;Sleep(50);for(int i=0;i<200&&inside;i++)Sleep(1);return !inside;
}
static void tell(int beat){
 unsigned long long id,ls,lv,ns,nv;wchar_t d[600];char t[96];
 AcquireSRWLockExclusive(&lock);id=loadId;ls=loadSave;lv=loadVer;ns=newSave;nv=newVer;memcpy(d,newDir,sizeof d);ReleaseSRWLockExclusive(&lock);
 if(nv&&GetFileAttributesW(d)!=INVALID_FILE_ATTRIBUTES){ // renamed: the save is complete
  AcquireSRWLockExclusive(&lock);if(newVer==nv&&newSave==ns)newVer=0;ReleaseSRWLockExclusive(&lock);
  snprintf(t,sizeof t,"[%llu,%llu]",ns,nv);eventEmit("hardmode:save:written",t);
 }
 if(beat&&id){snprintf(t,sizeof t,"[%llu,%llu,%llu]",id,ls,lv);eventEmit("hardmode:save:loaded",t);}
}
#ifndef TEST
static void (*scriptRegister)(HMODULE,void(*)(void)),(*scriptUnregister)(HMODULE),(*scriptWait)(DWORD);
static void script(void){for(int i=0;;i++){tell(i%5==0);scriptWait(200);}}
static void bye(void){if(!stop()){HMODULE h;GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_PIN|GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS,(char*)onOpen,&h);}}
BOOL WINAPI DllMain(HMODULE m,DWORD why,LPVOID r){
 static int registered;
 if(why==DLL_PROCESS_ATTACH){
  HMODULE h=GetModuleHandleA("ViceHook.dll");if(!h)return FALSE;
  void(*unload)(HMODULE,void(*)(void))=(void*)GetProcAddress(h,"unloadHandlerRegister");
  scriptRegister=(void*)GetProcAddress(h,"scriptRegister");scriptUnregister=(void*)GetProcAddress(h,"scriptUnregister");
  scriptWait=(void*)GetProcAddress(h,"scriptWait");logLine=(void*)GetProcAddress(h,"logLine");eventEmit=(void*)GetProcAddress(h,"eventEmit");
  if(!unload||!scriptRegister||!scriptUnregister||!scriptWait||!logLine||!eventEmit)return FALSE;
  DisableThreadLibraryCalls(m);
  if(!start()){logLine("HardmodeSave: could not watch the saves, doing nothing");return FALSE;}
  char t[160];snprintf(t,sizeof t,"HardmodeSave: watching which save is loaded (vodka %p, main program %p)",(void*)GetModuleHandleW(HOST),(void*)GetModuleHandleW(NULL));logLine(t);
  unload(m,bye);scriptRegister(m,script);registered=1;
 }else if(why==DLL_PROCESS_DETACH&&registered)scriptUnregister(m);
 return TRUE;
}
#else
#define CHECK(x) do{if(!(x)){printf("FAIL line %d: %s | %s\n",__LINE__,#x,got);return 1;}}while(0)
static char got[400];static BOOL em(const char*n,const char*j){strcat(got,n+14);strcat(got,j);strcat(got," ");return 1;}
static HANDLE mk(const wchar_t*p,DWORD a){HANDLE h=CreateFileW(p,a,7,NULL,a&GENERIC_WRITE?CREATE_ALWAYS:OPEN_EXISTING,0,NULL);if(h!=INVALID_HANDLE_VALUE)CloseHandle(h);return h;}
int main(void){
 eventEmit=em;OpenFn was=CreateFileW;CHECK(start());
 wchar_t t[300],p[400],q[400];GetTempPathW(300,t);wcscat(t,L"hmsave");CreateDirectoryW(t,0);
 #define P(s) (swprintf(p,400,L"%ls\\%ls",t,s),p)
 CreateDirectoryW(P(L"SARC0015~f3ad35e1a05a7da0"),0);CreateDirectoryW(P(L"SARC0015~f3ad35e1a05a7da0\\v820.new"),0);
 CHECK(mk(P(L"SARC0015~f3ad35e1a05a7da0\\v820.new\\0"),GENERIC_WRITE)!=INVALID_HANDLE_VALUE);
 tell(1);CHECK(!got[0]);                               // not complete yet
 wcscpy(q,P(L"SARC0015~f3ad35e1a05a7da0\\v820.new"));CHECK(MoveFileExW(q,P(L"SARC0015~f3ad35e1a05a7da0\\v820"),0));
 tell(1);CHECK(!strcmp(got,"written[15,820] "));got[0]=0;tell(1);CHECK(!got[0]);
 CHECK(mk(P(L"SARC0015~f3ad35e1a05a7da0\\v820\\1"),GENERIC_READ)==INVALID_HANDLE_VALUE);
 SetLastError(0);CHECK(mk(P(L"SARC0015~f3ad35e1a05a7da0\\v821\\0"),GENERIC_READ)==INVALID_HANDLE_VALUE&&GetLastError()==ERROR_PATH_NOT_FOUND);
 tell(1);CHECK(!got[0]);                               // a file that isn't there is no load
 CHECK(mk(P(L"SARC0015~f3ad35e1a05a7da0\\v820\\0"),0)!=INVALID_HANDLE_VALUE);tell(1);CHECK(!got[0]); // a size check is no load
 CHECK(mk(P(L"SARC0015~f3ad35e1a05a7da0\\v820\\0"),GENERIC_READ)!=INVALID_HANDLE_VALUE);
 tell(0);CHECK(!got[0]);tell(1);CHECK(strstr(got,"loaded[")&&strstr(got,",15,820]"));unsigned long long one=loadId;
 mk(P(L"SARC0015~f3ad35e1a05a7da0\\v820\\0"),GENERIC_READ);CHECK(loadId>one);
 unsigned long long s,v;size_t e;const wchar_t*no[]={L"",L"0",L"C:\\0",L"C:\\a\\Player~333dc56ddffd8ea0\\v42\\0",L"C:\\a\\SARC0015\\v42\\0",L"C:\\a\\SARC0015~1\\vx\\0",L"C:\\a\\SARC~1234\\v1\\0",L"C:\\a\\SARC0015~1\\v1\\10",L"C:\\a\\SARC0015~1\\v\\0",L"\\v1111111111111111\\0"};
 for(int i=0;i<10;i++)if(parse(no[i],&s,&v,&e)){printf("FAIL junk %d\n",i);return 1;}
 CHECK(parse(L"\\\\?\\C:\\a\\SARC0002~f3\\v1\\0",&s,&v,&e)==1&&s==2&&v==1);
 DeleteFileW(P(L"SARC0015~f3ad35e1a05a7da0\\v820\\0"));RemoveDirectoryW(P(L"SARC0015~f3ad35e1a05a7da0\\v820"));RemoveDirectoryW(P(L"SARC0015~f3ad35e1a05a7da0"));RemoveDirectoryW(t);
 CHECK(stop()&&CreateFileW==was);
 puts("PASS: loads, finished saves, half-written saves, missing files, other files, clean removal");return 0;
}
#endif
