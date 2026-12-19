TARGET := iphone:clang:latest:14.0
ARCHS := arm64 arm64e

include $(THEOS)/makefiles/common.mk

LIBRARY_NAME := SupremeMenu

SupremeMenu_FILES := SupremeMenu.mm ImGuiLayer.mm \
    imgui/imgui.cpp \
    imgui/imgui_draw.cpp \
    imgui/imgui_tables.cpp \
    imgui/imgui_widgets.cpp \
    imgui/imgui_impl_metal.mm

SupremeMenu_CFLAGS := -fobjc-arc -std=c++17 -Iimgui -Iimgui/backends
SupremeMenu_CCFLAGS := -std=c++17 -Iimgui -Iimgui/backends
SupremeMenu_OBJCFLAGS := -fobjc-arc -Iimgui -Iimgui/backends
SupremeMenu_FRAMEWORKS := UIKit Foundation Metal MetalKit QuartzCore
SupremeMenu_LDFLAGS := -undefined dynamic_lookup -Wl,-not_for_dyld_shared_cache
LD_SHARED_CACHE_ELIGIBLE := NO

include $(THEOS_MAKE_PATH)/library.mk
