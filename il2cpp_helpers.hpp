#pragma once
#include <dlfcn.h>
#include <string>

struct IL2CPP {
    void* (*domain_get)();
    void* (*domain_get_assemblies)(void*, size_t*);
    void* (*assembly_get_image)(void*);
    void* (*class_from_name)(void*, const char*, const char*);
    void* (*class_get_method_from_name)(void*, const char*, int);
    void* (*object_new)(void*);
    void* (*string_new)(const char*);
    void* (*runtime_invoke)(void*, void*, void**, void**);
};

extern IL2CPP g_il2cpp;
bool il2cpp_init();
void* il2cpp_find_method(const char* ns, const char* cls, const char* mtd, int argc);
void* il2cpp_method_ptr(void* method);
std::string il2cpp_string_to_std(void* str);
