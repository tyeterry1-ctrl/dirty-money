// Dirty Money update notice. No game data, downloads, redirects or remote code. Opens one fixed page when the player asks.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <winhttp.h>
#include <shellapi.h>
#include <objbase.h>
#include <wchar.h>
#include <stdio.h>
#include <time.h>

static const wchar_t prefix[]=L"https://github.com/tyeterry1-ctrl/dirty-money/releases/tag/v";
static int version(const wchar_t *s,char *out){
    if(wcsncmp(s,prefix,wcslen(prefix))) return 0;
    s+=wcslen(prefix);
    int n=0;
    for(int part=0;part<3;part++){
        int digits=0;
        while(*s>=L'0' && *s<=L'9'){
            if(++digits>5) return 0;
            out[n++]=(char)*s++;
        }
        if(!digits) return 0;
        if(part<2){ if(*s++!=L'.') return 0; out[n++]='.'; }
    }
    out[n]=0;
    return *s==0;
}
static int latest(char *out){
    HINTERNET session=WinHttpOpen(L"DirtyMoney-Update",WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY,NULL,NULL,0);
    if(!session) return 0;
    WinHttpSetTimeouts(session,3000,3000,4000,4000);
    HINTERNET server=WinHttpConnect(session,L"github.com",INTERNET_DEFAULT_HTTPS_PORT,0);
    HINTERNET req=server?WinHttpOpenRequest(server,L"HEAD",L"/tyeterry1-ctrl/dirty-money/releases/latest",
        NULL,NULL,NULL,WINHTTP_FLAG_SECURE|WINHTTP_FLAG_REFRESH):NULL;
    DWORD off=WINHTTP_DISABLE_REDIRECTS|WINHTTP_DISABLE_COOKIES|WINHTTP_DISABLE_AUTHENTICATION;
    wchar_t location[256]={0};
    DWORD size=sizeof(location),status=0,len=sizeof(status);
    int ok=req && WinHttpSetOption(req,WINHTTP_OPTION_DISABLE_FEATURE,&off,sizeof(off))
        && WinHttpSendRequest(req,NULL,0,NULL,0,0,0) && WinHttpReceiveResponse(req,NULL)
        && WinHttpQueryHeaders(req,WINHTTP_QUERY_STATUS_CODE|WINHTTP_QUERY_FLAG_NUMBER,NULL,&status,&len,NULL)
        && (status==302 || status==301 || status==307 || status==308)
        && WinHttpQueryHeaders(req,WINHTTP_QUERY_LOCATION,NULL,location,&size,NULL)
        && version(location,out);
    if(req) WinHttpCloseHandle(req);
    if(server) WinHttpCloseHandle(server);
    WinHttpCloseHandle(session);
    return ok;
}
// Claim the day's request before connecting. A failed check keeps the last good tag.
static void check(const wchar_t *file,int enabled,long long now,int (*fetch)(char *)){
    if(now<=0) return;
    HANDLE h=CreateFileW(file,GENERIC_READ|GENERIC_WRITE,0,NULL,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,NULL);
    if(h==INVALID_HANDLE_VALUE) return;
    char buf[80]={0},old[20]={0},fresh[20]={0};
    DWORD bytes;
    long long last=0;
    if(ReadFile(h,buf,sizeof(buf)-1,&bytes,NULL)) sscanf(buf,"%lld %17[0-9.]",&last,old);
    if(!enabled || last<=0 || last>now || now-last>=86400){
        int n=snprintf(buf,sizeof(buf),"%lld %s\n",enabled?now:0,enabled?old:"");
        SetFilePointer(h,0,NULL,FILE_BEGIN);
        int saved=WriteFile(h,buf,n,&bytes,NULL) && bytes==n && SetEndOfFile(h);
        CloseHandle(h);
        if(saved && enabled && fetch(fresh)){
            h=CreateFileW(file,GENERIC_WRITE,0,NULL,CREATE_ALWAYS,FILE_ATTRIBUTE_NORMAL,NULL);
            if(h!=INVALID_HANDLE_VALUE){
                n=snprintf(buf,sizeof(buf),"%lld %s\n",now,fresh);
                WriteFile(h,buf,n,&bytes,NULL);
                CloseHandle(h);
            }
        }
    } else CloseHandle(h);
}
#ifndef TEST
static DWORD WINAPI worker(void *ref){
    wchar_t path[1024];
    DWORD n=GetModuleFileNameW((HMODULE)ref,path,900);
    if(n && n<900){
        wchar_t *tail=wcsrchr(path,L'\\');
        if(tail){
            wcscpy(tail+1,L"ViceHook.ini");
            int enabled=GetPrivateProfileIntW(L"updates",L"check",0,path)==1;
            wcscpy(tail+1,L"scripts\\hardmode_stash\\update.txt");
            check(path,enabled,time(NULL),latest);
        }
    }
    FreeLibraryAndExitThread((HMODULE)ref,0);
}
// Enter on the update row. The address is fixed, so an event can't open anything else.
static DWORD WINAPI browse(void *ref){
    CoInitializeEx(NULL,COINIT_APARTMENTTHREADED|COINIT_DISABLE_OLE1DDE);
    ShellExecuteW(NULL,L"open",L"https://github.com/tyeterry1-ctrl/dirty-money/releases/latest",NULL,NULL,SW_SHOWNORMAL);
    CoUninitialize();
    FreeLibraryAndExitThread((HMODULE)ref,0);
}
static void onOpen(const char *name,const char *json,void *ctx){
    static ULONGLONG last;
    ULONGLONG now=GetTickCount64();
    if(last && now-last<3000) return;
    last=now;
    HMODULE ref=NULL;
    if(GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS,(LPCWSTR)browse,&ref)){
        HANDLE h=CreateThread(NULL,0,browse,ref,0,NULL);
        if(h) CloseHandle(h); else FreeLibrary(ref);
    }
}
static void (*waitMs)(DWORD);
static void (*unreg)(HMODULE);
static void run(void){
    HMODULE ref=NULL;
    if(GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS,(LPCWSTR)worker,&ref)){
        HANDLE h=CreateThread(NULL,0,worker,ref,0,NULL);
        if(h) CloseHandle(h); else FreeLibrary(ref);
    }
    for(;;) waitMs(3600000);
}
BOOL WINAPI DllMain(HMODULE mod,DWORD why,LPVOID reserved){
    if(why==DLL_PROCESS_ATTACH){
        HMODULE hook=GetModuleHandleW(L"ViceHook.dll");
        if(!hook) return FALSE;
        void (*reg)(HMODULE,void(*)(void))=(void*)GetProcAddress(hook,"scriptRegister");
        waitMs=(void*)GetProcAddress(hook,"scriptWait");
        unreg=(void*)GetProcAddress(hook,"scriptUnregister");
        if(!reg||!waitMs||!unreg) return FALSE;
        DisableThreadLibraryCalls(mod);
        int (*sub)(HMODULE,const char*,void(*)(const char*,const char*,void*),void*)=(void*)GetProcAddress(hook,"eventSubscribe");
        if(sub) sub(mod,"hardmode:updates:open",onOpen,NULL);
        reg(mod,run);
    } else if(why==DLL_PROCESS_DETACH && !reserved && unreg) unreg(mod);
    return TRUE;
}
#endif
