#import <UIKit/UIKit.h>
#import <substrate.h>
#import "il2cpp_helpers.hpp"
#import "ImGuiLayer.h"

struct CheatState {
    bool unlimitedGold, unlockWeapons, godMode, oneHitKill, noCooldown, fastMove;
    int goldValue;
};
CheatState g_cheat = {};

IL2CPP g_il2cpp;

bool il2cpp_init() {
    void* h = dlopen("/System/Library/Frameworks/UnityFramework.framework/UnityFramework",
                     RTLD_LAZY);
    if (!h) return false;
    g_il2cpp.domain_get = (decltype(g_il2cpp.domain_get))dlsym(h, "il2cpp_domain_get");
    g_il2cpp.domain_get_assemblies = (decltype(g_il2cpp.domain_get_assemblies))dlsym(h, "il2cpp_domain_get_assemblies");
    g_il2cpp.assembly_get_image = (decltype(g_il2cpp.assembly_get_image))dlsym(h, "il2cpp_assembly_get_image");
    g_il2cpp.class_from_name = (decltype(g_il2cpp.class_from_name))dlsym(h, "il2cpp_class_from_name");
    g_il2cpp.class_get_method_from_name = (decltype(g_il2cpp.class_get_method_from_name))dlsym(h, "il2cpp_class_get_method_from_name");
    g_il2cpp.object_new = (decltype(g_il2cpp.object_new))dlsym(h, "il2cpp_object_new");
    g_il2cpp.string_new = (decltype(g_il2cpp.string_new))dlsym(h, "il2cpp_string_new");
    g_il2cpp.runtime_invoke = (decltype(g_il2cpp.runtime_invoke))dlsym(h, "il2cpp_runtime_invoke");
    return g_il2cpp.domain_get && g_il2cpp.class_get_method_from_name;
}

void* il2cpp_find_method(const char* ns, const char* cls, const char* mtd, int argc) {
    void* domain = g_il2cpp.domain_get();
    size_t count = 0;
    void* asms = g_il2cpp.domain_get_assemblies(domain, &count);
    void** arr = (void**)asms;
    for (size_t i = 0; i < count; i++) {
        void* img = g_il2cpp.assembly_get_image(arr[i]);
        void* klass = g_il2cpp.class_from_name(img, ns, cls);
        if (klass) {
            void* m = g_il2cpp.class_get_method_from_name(klass, mtd, argc);
            if (m) return m;
        }
    }
    return nullptr;
}
void* il2cpp_method_ptr(void* method) {
    return *(void**)method;
}

std::string il2cpp_string_to_std(void* str) {
    if (!str) return "";
    int len = *(int*)((char*)str + 8);
    uint16_t* chars = (uint16_t*)((char*)str + 12);
    std::string r;
    r.reserve(len);
    for (int i = 0; i < len && chars[i]; i++) r.push_back((char)chars[i]);
    return r;
}

static int (*orig_GetInt)(void*, void*, int);
static int hook_GetInt(void* key, void* inst, int def) {
    if (g_cheat.unlimitedGold) {
        std::string k = il2cpp_string_to_std(key);
        if (k.find("coin") != std::string::npos ||
            k.find("gold") != std::string::npos ||
            k.find("Coin") != std::string::npos ||
            k.find("Gold") != std::string::npos) {
            return g_cheat.goldValue;
        }
    }
    return orig_GetInt(key, inst, def);
}

static void (*orig_SetInt)(void*, void*, int, void*);
static void hook_SetInt(void* key, void* inst, int v, void* m) {
    if (g_cheat.unlimitedGold) {
        std::string k = il2cpp_string_to_std(key);
        if (k.find("coin") != std::string::npos ||
            k.find("gold") != std::string::npos) {
            v = g_cheat.goldValue;
        }
    }
    orig_SetInt(key, inst, v, m);
}

static void installHooks() {
    if (!il2cpp_init()) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC),
                       dispatch_get_main_queue(), ^{ installHooks(); });
        return;
    }
    void* m = il2cpp_find_method("UnityEngine", "PlayerPrefs", "GetInt", 2);
    if (m) MSHookFunction(il2cpp_method_ptr(m), (void*)hook_GetInt, (void**)&orig_GetInt);
    m = il2cpp_find_method("UnityEngine", "PlayerPrefs", "SetInt", 3);
    if (m) MSHookFunction(il2cpp_method_ptr(m), (void*)hook_SetInt, (void**)&orig_SetInt);
}

__attribute__((constructor))
static void init_menu() {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        installHooks();
        [[ImGuiLayer shared] start];
    });
}
