#import <UIKit/UIKit.h>
#import <substrate.h>
#import <dlfcn.h>
#import <string.h>
#import <vector>
#import <string>
#import <cctype>
#import "il2cpp_helpers.hpp"
#import "ImGuiLayer.h"

struct CheatState {
    bool unlimitedGold, unlockWeapons, godMode, oneHitKill, noCooldown, fastMove;
    int goldValue;
};
CheatState g_cheat = {};
std::vector<std::string> g_dumpLines;
std::string g_status = "waiting il2cpp...";
int g_hooks_installed = 0;

IL2CPP g_il2cpp;

static size_t (*p_image_get_class_count)(void*);
static void* (*p_image_get_class)(void*, size_t);
static const char* (*p_image_get_name)(void*);
static const char* (*p_class_get_name)(void*);
static const char* (*p_class_get_namespace)(void*);
static void* (*p_class_get_methods)(void*, void**);
static const char* (*p_method_get_name)(void*);

bool il2cpp_init() {
    void* h = RTLD_DEFAULT;
    g_il2cpp.domain_get = (decltype(g_il2cpp.domain_get))dlsym(h, "il2cpp_domain_get");
    g_il2cpp.domain_get_assemblies = (decltype(g_il2cpp.domain_get_assemblies))dlsym(h, "il2cpp_domain_get_assemblies");
    g_il2cpp.assembly_get_image = (decltype(g_il2cpp.assembly_get_image))dlsym(h, "il2cpp_assembly_get_image");
    g_il2cpp.class_from_name = (decltype(g_il2cpp.class_from_name))dlsym(h, "il2cpp_class_from_name");
    g_il2cpp.class_get_method_from_name = (decltype(g_il2cpp.class_get_method_from_name))dlsym(h, "il2cpp_class_get_method_from_name");
    g_il2cpp.object_new = (decltype(g_il2cpp.object_new))dlsym(h, "il2cpp_object_new");
    g_il2cpp.string_new = (decltype(g_il2cpp.string_new))dlsym(h, "il2cpp_string_new");
    g_il2cpp.runtime_invoke = (decltype(g_il2cpp.runtime_invoke))dlsym(h, "il2cpp_runtime_invoke");

    p_image_get_class_count = (decltype(p_image_get_class_count))dlsym(h, "il2cpp_image_get_class_count");
    p_image_get_class = (decltype(p_image_get_class))dlsym(h, "il2cpp_image_get_class");
    p_image_get_name = (decltype(p_image_get_name))dlsym(h, "il2cpp_image_get_name");
    p_class_get_name = (decltype(p_class_get_name))dlsym(h, "il2cpp_class_get_name");
    p_class_get_namespace = (decltype(p_class_get_namespace))dlsym(h, "il2cpp_class_get_namespace");
    p_class_get_methods = (decltype(p_class_get_methods))dlsym(h, "il2cpp_class_get_methods");
    p_method_get_name = (decltype(p_method_get_name))dlsym(h, "il2cpp_method_get_name");

    return g_il2cpp.domain_get && g_il2cpp.class_get_method_from_name && p_image_get_class;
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

void* il2cpp_method_ptr(void* method) { return *(void**)method; }

std::string il2cpp_string_to_std(void* str) {
    if (!str) return "";
    int len = *(int*)((char*)str + 0x10);
    uint16_t* chars = (uint16_t*)((char*)str + 0x14);
    std::string r;
    if (len <= 0 || len > 512) return "";
    r.reserve(len);
    for (int i = 0; i < len; i++) {
        uint16_t c = chars[i];
        if (c == 0) break;
        r.push_back((char)(c & 0xFF));
    }
    return r;
}

static bool contains_ci(const std::string& hay, const std::string& needle) {
    std::string h = hay, n = needle;
    for (auto& c : h) c = (char)tolower((unsigned char)c);
    for (auto& c : n) c = (char)tolower((unsigned char)c);
    return h.find(n) != std::string::npos;
}

static bool is_mission_key(const std::string& k) {
    return contains_ci(k, "quest") || contains_ci(k, "mission") ||
           contains_ci(k, "task") || contains_ci(k, "challenge") ||
           contains_ci(k, "achiev") || contains_ci(k, "stage") ||
           contains_ci(k, "level") || contains_ci(k, "win") ||
           contains_ci(k, "kill") || contains_ci(k, "progress") ||
           contains_ci(k, "complete") || contains_ci(k, "unlock") ||
           contains_ci(k, "weapon") || contains_ci(k, "skin") ||
           contains_ci(k, "character") || contains_ci(k, "boss");
}

static int (*orig_GetInt)(void*, int);
static int hook_GetInt(void* key, int def) {
    std::string k = il2cpp_string_to_std(key);
    if (g_cheat.unlimitedGold && (contains_ci(k, "coin") || contains_ci(k, "gold") ||
                                  contains_ci(k, "money") || contains_ci(k, "cash"))) {
        return g_cheat.goldValue;
    }
    if (g_cheat.unlockWeapons && is_mission_key(k)) {
        return 9999;
    }
    return orig_GetInt(key, def);
}

static void (*orig_SetInt)(void*, int);
static void hook_SetInt(void* key, int v) {
    std::string k = il2cpp_string_to_std(key);
    if (g_cheat.unlimitedGold && (contains_ci(k, "coin") || contains_ci(k, "gold") ||
                                  contains_ci(k, "money"))) {
        v = g_cheat.goldValue;
    }
    if (g_cheat.unlockWeapons && is_mission_key(k)) {
        v = 9999;
    }
    orig_SetInt(key, v);
}

static float (*orig_GetFloat)(void*, float);
static float hook_GetFloat(void* key, float def) {
    std::string k = il2cpp_string_to_std(key);
    if (g_cheat.unlockWeapons && is_mission_key(k)) return 9999.0f;
    return orig_GetFloat(key, def);
}

static bool ret_false_fn() { return false; }
static bool ret_true_fn() { return true; }
static int ret_9999_fn() { return 9999; }

static void applyAutoUnlock() {
    void* domain = g_il2cpp.domain_get();
    size_t count = 0;
    void* asms = g_il2cpp.domain_get_assemblies(domain, &count);
    void** arr = (void**)asms;
    for (size_t i = 0; i < count; i++) {
        void* img = g_il2cpp.assembly_get_image(arr[i]);
        const char* imgName = p_image_get_name ? p_image_get_name(img) : "";
        if (!imgName || strstr(imgName, "Assembly-CSharp") == nullptr) continue;
        size_t cc = p_image_get_class_count(img);
        for (size_t c = 0; c < cc; c++) {
            void* klass = p_image_get_class(img, c);
            const char* cname = p_class_get_name(klass);
            if (!cname) continue;
            std::string cls(cname);
            bool relevant = contains_ci(cls, "weapon") || contains_ci(cls, "shop") ||
                            contains_ci(cls, "item") || contains_ci(cls, "store") ||
                            contains_ci(cls, "skin") || contains_ci(cls, "character") ||
                            contains_ci(cls, "unlock") || contains_ci(cls, "purchase") ||
                            contains_ci(cls, "iap") || contains_ci(cls, "inventory") ||
                            contains_ci(cls, "playerdata") || contains_ci(cls, "save") ||
                            contains_ci(cls, "coin") || contains_ci(cls, "money") ||
                            contains_ci(cls, "quest") || contains_ci(cls, "mission") ||
                            contains_ci(cls, "task") || contains_ci(cls, "achiev") ||
                            contains_ci(cls, "challenge");
            if (!relevant) continue;
            void* iter = nullptr;
            while (true) {
                void* m = p_class_get_methods(klass, &iter);
                if (!m) break;
                const char* mname = p_method_get_name(m);
                if (!mname) continue;
                std::string mtd(mname);
                void* ptr = il2cpp_method_ptr(m);
                if (!ptr) continue;
                if (mtd == "IsLocked" || mtd == "get_IsLocked" || mtd == "IsLock") {
                    MSHookFunction(ptr, (void*)ret_false_fn, nullptr);
                    g_hooks_installed++;
                } else if (mtd == "IsUnlocked" || mtd == "get_IsUnlocked" || mtd == "IsBought" ||
                           mtd == "get_IsBought" || mtd == "IsPurchased" || mtd == "IsOwned" ||
                           mtd == "get_IsOwned" || mtd == "IsAvailable" || mtd == "IsFree" ||
                           mtd == "IsCompleted" || mtd == "get_IsCompleted" ||
                           mtd == "IsMissionComplete" || mtd == "IsQuestComplete" ||
                           mtd == "IsAchievementUnlocked" || mtd == "IsClaimed" ||
                           mtd == "CanUnlock" || mtd == "CanClaim" || mtd == "CanBuy") {
                    MSHookFunction(ptr, (void*)ret_true_fn, nullptr);
                    g_hooks_installed++;
                } else if (mtd == "GetProgress" || mtd == "get_Progress" ||
                           mtd == "GetCount" || mtd == "get_Count" ||
                           mtd == "GetCurrentProgress" || mtd == "GetValue") {
                    MSHookFunction(ptr, (void*)ret_9999_fn, nullptr);
                    g_hooks_installed++;
                }
            }
        }
    }
}

void runDump() {
    if (!g_il2cpp.domain_get) { g_status = "il2cpp not init"; return; }
    g_dumpLines.clear();
    void* domain = g_il2cpp.domain_get();
    size_t count = 0;
    void* asms = g_il2cpp.domain_get_assemblies(domain, &count);
    void** arr = (void**)asms;
    for (size_t i = 0; i < count && g_dumpLines.size() < 600; i++) {
        void* img = g_il2cpp.assembly_get_image(arr[i]);
        const char* imgName = p_image_get_name ? p_image_get_name(img) : "";
        if (!imgName || strstr(imgName, "Assembly-CSharp") == nullptr) continue;
        size_t cc = p_image_get_class_count(img);
        for (size_t c = 0; c < cc && g_dumpLines.size() < 600; c++) {
            void* klass = p_image_get_class(img, c);
            const char* cname = p_class_get_name(klass);
            const char* nsn = p_class_get_namespace(klass);
            if (!cname) continue;
            std::string full = std::string(nsn ? nsn : "") + "." + cname;
            if (!(contains_ci(full, "weapon") || contains_ci(full, "player") ||
                  contains_ci(full, "game") || contains_ci(full, "shop") ||
                  contains_ci(full, "enemy") || contains_ci(full, "char") ||
                  contains_ci(full, "save") || contains_ci(full, "coin") ||
                  contains_ci(full, "money") || contains_ci(full, "quest") ||
                  contains_ci(full, "mission") || contains_ci(full, "task"))) continue;
            g_dumpLines.push_back("C: " + full);
            void* iter = nullptr;
            while (g_dumpLines.size() < 600) {
                void* m = p_class_get_methods(klass, &iter);
                if (!m) break;
                const char* mname = p_method_get_name(m);
                if (mname) g_dumpLines.push_back("   M: " + std::string(mname));
            }
        }
    }
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:@"suprememenu_dump.txt"];
    std::string out;
    for (auto &s : g_dumpLines) { out += s; out += "\n"; }
    [[NSString stringWithUTF8String:out.c_str()] writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    g_status = "dump: " + std::to_string(g_dumpLines.size()) + " lines";
}

static void installHooks() {
    if (!il2cpp_init()) {
        g_status = "waiting il2cpp...";
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC),
                       dispatch_get_main_queue(), ^{ installHooks(); });
        return;
    }
    void* m = il2cpp_find_method("UnityEngine", "PlayerPrefs", "GetInt", 2);
    if (m) MSHookFunction(il2cpp_method_ptr(m), (void*)hook_GetInt, (void**)&orig_GetInt);
    m = il2cpp_find_method("UnityEngine", "PlayerPrefs", "SetInt", 2);
    if (m) MSHookFunction(il2cpp_method_ptr(m), (void*)hook_SetInt, (void**)&orig_SetInt);
    m = il2cpp_find_method("UnityEngine", "PlayerPrefs", "GetFloat", 2);
    if (m) MSHookFunction(il2cpp_method_ptr(m), (void*)hook_GetFloat, (void**)&orig_GetFloat);
    applyAutoUnlock();
    g_status = "hooks: " + std::to_string(g_hooks_installed);
}

__attribute__((constructor))
static void init_menu() {
    g_cheat.goldValue = 999999;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        installHooks();
        [[ImGuiLayer shared] start];
    });
}
