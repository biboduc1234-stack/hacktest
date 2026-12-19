TARGET := iphone:clang:latest:14.0
ARCHS := arm64 arm64e

include $(THEOS)/makefiles/common.mk

LIBRARY_NAME := SupremeMenu

SupremeMenu_FILES := SupremeMenu.mm ImGuiLayer.mm
SupremeMenu_CFLAGS := -fobjc-arc -std=c++17 -Iimgui -Iimgui/backends
SupremeMenu_FRAMEWORKS := UIKit Foundation Metal MetalKit QuartzCore
SupremeMenu_LDFLAGS := -undefined dynamic_lookup

include $(THEOS_MAKE_PATH)/library.mk
